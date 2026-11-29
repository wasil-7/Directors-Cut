"""Bootstrap dependencies, start FastAPI, run Godot, and clean up owned processes."""
import argparse
import importlib.util
import json
import os
import re
from pathlib import Path
import shutil
import subprocess
import sys
import time
from urllib.request import urlopen
import venv

ROOT = Path(__file__).resolve().parents[1]


def python_runtime():
    for folder in [".venv", "venv"]:
        candidate = ROOT / folder / ("Scripts/python.exe" if os.name == "nt" else "bin/python")
        if candidate.exists():
            return candidate
    folder = ROOT / ".venv"
    print("Creating Python environment...", flush=True)
    venv.EnvBuilder(with_pip=True).create(folder)
    return folder / ("Scripts/python.exe" if os.name == "nt" else "bin/python")


def godot_binary():
    configured = os.getenv("GODOT_BIN")
    candidates = [configured] if configured else []
    candidates += [shutil.which(name) for name in ["godot", "godot4", "godot.exe"]]
    if os.name == "nt":
        candidates += [str(p) for p in (Path.home() / "Downloads").glob("Godot*/*win64.exe")]
    for candidate in candidates:
        if candidate and Path(candidate).is_file():
            version = subprocess.check_output([candidate, "--version"], text=True).strip()
            pieces = version.split(".")
            if int(pieces[0]) == 4 and int(pieces[1]) >= 3:
                return str(candidate)
    raise RuntimeError("Godot 4.3+ was not found. Set GODOT_BIN to the full executable path.")


def healthy(url):
    try:
        with urlopen(url + "/", timeout=0.3) as response:
            return json.load(response).get("status") == "Engine Operational"
    except (OSError, ValueError):
        return False


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Check dependencies and engine without launching")
    parser.add_argument("--smoke", action="store_true", help="Run Godot runtime integration checks headlessly")
    parser.add_argument("--backend-only", action="store_true")
    parser.add_argument("--offline", action="store_true", help="Use fallback taunts without contacting Ollama")
    parser.add_argument("--port", type=int, default=8000)
    args = parser.parse_args()
    runtime = python_runtime()
    if Path(sys.executable).resolve() != runtime.resolve():
        return subprocess.call([str(runtime), str(Path(__file__).resolve()), *sys.argv[1:]], cwd=ROOT)
    if not all(importlib.util.find_spec(name) for name in ["fastapi", "uvicorn"]):
        subprocess.check_call([str(runtime), "-m", "pip", "install", "-r", str(ROOT / "requirements.txt")])
    godot = None if args.backend_only else godot_binary()
    if args.smoke and godot and os.name == "nt":
        console = Path(godot).with_name(Path(godot).stem + "_console.exe")
        if console.exists():
            godot = str(console)
    if args.check:
        print(f"Python: {runtime}\nGodot: {godot or 'backend only'}\nProject: {ROOT / 'client'}")
        return 0
    env = os.environ.copy()
    if args.offline:
        env["OLLAMA_ENABLED"] = "0"
    url = f"http://127.0.0.1:{args.port}"
    env["DIRECTORS_CUT_API_URL"] = url
    backend = None
    log = None
    try:
        if not healthy(url):
            log = (ROOT / "backend.log").open("a", encoding="utf-8")
            flags = subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0
            backend = subprocess.Popen([str(runtime), "-m", "uvicorn", "app.main:app", "--host", "127.0.0.1", "--port", str(args.port)], cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT, creationflags=flags)
            for _ in range(100):
                if backend.poll() is not None:
                    raise RuntimeError("Backend exited. Check backend.log; the port may be occupied.")
                if healthy(url):
                    break
                time.sleep(0.1)
            else:
                raise RuntimeError("Backend did not become ready. Check backend.log.")
        print(f"Engine ready at {url}", flush=True)
        if args.backend_only:
            if backend:
                return backend.wait()
            print("An existing Director's Cut backend is already running.")
            return 0
        command = [godot, "--path", str(ROOT / "client")]
        if args.smoke:
            command += ["--headless", "--script", "res://tests/runtime_smoke.gd"]
        if args.smoke:
            result = subprocess.run(command, cwd=ROOT, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace")
            output = result.stdout + result.stderr
            print(output, end="")
            return result.returncode or (1 if re.search(r"(?m)^(?:ERROR:|WARNING:|SCRIPT ERROR:)", output) else 0)
        return subprocess.call(command, cwd=ROOT, env=env)
    finally:
        if backend and backend.poll() is None:
            backend.terminate()
            try:
                backend.wait(timeout=5)
            except subprocess.TimeoutExpired:
                backend.kill()
                backend.wait()
        if log:
            log.close()


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except KeyboardInterrupt:
        raise SystemExit(130)
    except (RuntimeError, OSError, subprocess.SubprocessError) as error:
        print(f"Launch failed: {error}", file=sys.stderr)
        raise SystemExit(1)
