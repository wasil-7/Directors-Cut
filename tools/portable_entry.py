"""Windows portable launcher: included AI runtime, model, backend and Godot."""
import argparse
import json
import os
from pathlib import Path
import queue
import re
import socket
import stat
import subprocess
import sys
import threading
import time
from urllib.request import Request, urlopen

ROOT = Path(sys.executable).parent if getattr(sys, "frozen", False) else Path(__file__).resolve().parents[1]
MODEL = "qwen3.5:0.8b"
PROCESSES = []
CANCELLED = threading.Event()


def free_port():
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        return sock.getsockname()[1]


def http_json(url, payload=None, timeout=3):
    request = Request(url, data=json.dumps(payload).encode() if payload is not None else None,
                      headers={"Content-Type": "application/json"})
    with urlopen(request, timeout=timeout) as response:
        return json.load(response)


def spawn(command, env, logfile, hidden=True):
    flags = subprocess.CREATE_NO_WINDOW if os.name == "nt" and hidden else 0
    process = subprocess.Popen(command, cwd=ROOT, env=env, stdout=logfile, stderr=subprocess.STDOUT, creationflags=flags)
    PROCESSES.append(process)
    return process


def cleanup():
    for process in reversed(PROCESSES):
        if process.poll() is None:
            process.terminate()
    for process in reversed(PROCESSES):
        if process.poll() is None:
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()
    PROCESSES.clear()


def wait_ready(url, process, seconds=40):
    until = time.monotonic() + seconds
    while time.monotonic() < until and not CANCELLED.is_set():
        if process.poll() is not None:
            raise RuntimeError("A game component stopped. Please check the logs folder.")
        try:
            return http_json(url)
        except (OSError, ValueError):
            time.sleep(0.15)
    raise RuntimeError("A game component did not become ready. Please check the logs folder.")


def prepare_model_store(folder):
    # Windows extracted folders may carry a read-only flag that breaks Ollama cleanup.
    root = folder.resolve()
    for path in [root, *root.rglob("*")]:
        if path.is_dir() and path.resolve().is_relative_to(root):
            path.chmod(stat.S_IREAD | stat.S_IWRITE | stat.S_IEXEC)


def run_game(smoke=False, status=lambda text: None):
    logs = ROOT / "logs"
    logs.mkdir(exist_ok=True)
    env = os.environ.copy()
    ollama_port, engine_port = free_port(), free_port()
    ollama_url = f"http://127.0.0.1:{ollama_port}"
    api_url = f"http://127.0.0.1:{engine_port}"
    env.update(OLLAMA_HOST=f"127.0.0.1:{ollama_port}", OLLAMA_MODELS=str(ROOT / "models"),
               OLLAMA_URL=ollama_url, OLLAMA_MODEL=MODEL, OLLAMA_ENABLED="1", OLLAMA_ASYNC="1", OLLAMA_NOPRUNE="1",
               OLLAMA_TIMEOUT="15", OLLAMA_CHAT="1", OLLAMA_CONTEXT_LENGTH="2048", OLLAMA_NUM_PARALLEL="1",
               DIRECTORS_CUT_API_URL=api_url, OLLAMA_NO_CLOUD="1")
    model_manifest = ROOT / "models/manifests/registry.ollama.ai/library/qwen3.5/0.8b"
    if not model_manifest.exists():
        raise RuntimeError("The model files are missing. Extract the complete ZIP before playing.")
    prepare_model_store(ROOT / "models")
    try:
        with (logs / "ollama.log").open("a", encoding="utf-8") as ai_log, (logs / "engine.log").open("a", encoding="utf-8") as engine_log, (logs / "client.log").open("a+", encoding="utf-8") as client_log:
            status("Starting your included local AI...")
            ai = spawn([str(ROOT / "runtime/ollama/ollama.exe"), "serve"], env, ai_log)
            wait_ready(ollama_url + "/api/tags", ai)
            status("Preparing the director's voice. First launch can take a moment...")
            start = time.monotonic()
            warmup = http_json(ollama_url + "/api/chat", {"model": MODEL,
                "messages": [{"role": "system", "content": "You are the host of Director's Cut, a fictional card game."},
                             {"role": "user", "content": "Welcome the player in one short sentence. No other information."}],
                "stream": False, "think": False, "keep_alive": "10m", "options": {"num_predict": 24, "num_ctx": 2048}}, timeout=180)
            welcome = str(warmup.get("message", {}).get("content", "")).strip()
            if not welcome:
                raise RuntimeError("The local AI returned no dialogue. Please check logs/ollama.log.")
            warmup_seconds = round(time.monotonic() - start, 2)
            status("Connecting the game engine...")
            command = [sys.executable, "--engine", "--port", str(engine_port)] if getattr(sys, "frozen", False) else [sys.executable, str(Path(__file__).resolve()), "--engine", "--port", str(engine_port)]
            backend = spawn(command, env, engine_log)
            wait_ready(api_url + "/", backend)
            # Verify a real turn produces a real Ollama line, not just a warmup.
            if smoke:
                status("Checking a complete turn and generated dialogue...")
                data = http_json(api_url + "/campaign/start", {"hero_id": "iron_man"})
                response = http_json(api_url + "/game/evaluate_turn", {"game_state": data["game_state"], "campaign": data["campaign"], "action": "Draw"}, timeout=20)
                id = response["dialogue_id"]
                deadline = time.monotonic() + 45
                dialogue = {}
                while time.monotonic() < deadline:
                    dialogue = http_json(api_url + "/dialogue/" + id)
                    if dialogue.get("status") == "ready":
                        break
                    time.sleep(0.2)
                if dialogue.get("source") != "ollama" or not dialogue.get("text"):
                    raise RuntimeError(f"Real generated dialogue check failed: {dialogue}")
                report = {"model": MODEL, "warmup_seconds": warmup_seconds, "warmup": welcome, "turn_dialogue": dialogue, "api_url": api_url, "offline_model_included": True}
                (ROOT / "portable-check.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
            status("Opening Director's Cut...")
            base = [str(ROOT / "runtime/godot/Godot.exe"), "--path", str(ROOT / "client")]
            scripts = ["autoload_smoke.gd", "menu_smoke.gd", "runtime_smoke.gd", "release_flow.gd"] if smoke else [None]
            completed = []
            for script in scripts:
                client_log.flush()
                client_log.seek(0, 2)
                offset = client_log.tell()
                engine_logfile = logs / "godot-session.log"
                engine_logfile.unlink(missing_ok=True)
                game = base + ["--log-file", str(engine_logfile)]
                if smoke:
                    env.pop("DIRECTORS_CUT_AUTOSTART", None)
                    env["DIRECTORS_CUT_SMOKE_REPORT"] = str(ROOT / "gameplay-check.json")
                    game += ["--headless", "--script", "res://tests/" + script]
                client = spawn(game, env, client_log, hidden=smoke)
                try:
                    result = client.wait(timeout=120 if smoke else None)
                except subprocess.TimeoutExpired as error:
                    raise RuntimeError("A packaged Godot check timed out: " + script) from error
                client_log.seek(offset)
                output = client_log.read()
                if engine_logfile.exists():
                    output += engine_logfile.read_text(encoding="utf-8", errors="replace")
                if result or (smoke and re.search(r"(?m)^(?:ERROR:|WARNING:|SCRIPT ERROR:)", output)):
                    raise RuntimeError("Godot failed " + str(script or "normal launch") + ": " + output[-3000:])
                if smoke:
                    completed.append(script)
            if smoke:
                path = ROOT / "gameplay-check.json"
                if not path.exists() or json.loads(path.read_text()).get("failures") != 0:
                    raise RuntimeError("The packaged gameplay checks did not finish successfully.")
                report["godot_checks"] = completed
                report["godot_diagnostics"] = 0
                (ROOT / "portable-check.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
            return 0
    finally:
        cleanup()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--engine", action="store_true")
    parser.add_argument("--port", type=int)
    parser.add_argument("--smoke", action="store_true")
    args = parser.parse_args()
    if args.engine:
        (ROOT / "logs").mkdir(exist_ok=True)
        # Windowed frozen Python has no console streams; uvicorn needs a log stream.
        sys.stdout = (ROOT / "logs/engine-detail.log").open("a", encoding="utf-8", buffering=1)
        sys.stderr = sys.stdout
        import uvicorn
        from app.main import app
        uvicorn.run(app, host="127.0.0.1", port=args.port, log_level="info", loop="asyncio", http="h11", ws="none")
        return
    if args.smoke:
        try:
            run_game(True)
        except Exception as error:
            (ROOT / "portable-error.txt").write_text(str(error), encoding="utf-8")
            raise
        return
    import tkinter as tk
    from tkinter import messagebox, ttk
    window = tk.Tk()
    window.title("Director's Cut")
    window.geometry("640x270")
    window.resizable(False, False)
    window.configure(bg="#121214")
    tk.Label(window, text="DIRECTOR'S CUT", font=("Segoe UI", 27, "bold"), fg="#00e5ff", bg="#121214").pack(pady=(35, 15))
    text = tk.StringVar(value="Preparing your game...")
    tk.Label(window, textvariable=text, font=("Segoe UI", 11), fg="#e1eff3", bg="#121214", wraplength=580).pack(pady=10)
    progress = ttk.Progressbar(window, mode="indeterminate", length=520)
    progress.pack(pady=20)
    progress.start(12)
    events = queue.Queue()
    def worker():
        try:
            run_game(status=lambda value: events.put(("status", value)))
            events.put(("done", ""))
        except Exception as error:
            events.put(("error", str(error)))
    def poll():
        try:
            while True:
                kind, value = events.get_nowait()
                if kind == "error":
                    window.withdraw()
                    messagebox.showerror("Director's Cut", value)
                    window.destroy()
                    return
                if kind == "done":
                    window.destroy()
                    return
                text.set(value)
                if value.startswith("Opening"):
                    window.withdraw()
        except queue.Empty:
            pass
        window.after(80, poll)
    def cancel():
        CANCELLED.set()
        cleanup()
        window.destroy()
    window.protocol("WM_DELETE_WINDOW", cancel)
    threading.Thread(target=worker, daemon=True).start()
    window.after(80, poll)
    window.mainloop()


if __name__ == "__main__":
    main()
