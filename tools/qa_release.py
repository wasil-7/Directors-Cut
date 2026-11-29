"""Run actual Godot checks against a live FastAPI engine; diagnostics fail QA."""
import argparse
import os
from pathlib import Path
import re
import subprocess
import sys
import time
sys.path.insert(0, str(Path(__file__).resolve().parent))
from launch import godot_binary, healthy

ROOT = Path(__file__).resolve().parents[1]


def run(scripts, native=False):
    godot = Path(godot_binary())
    console = godot.with_name(godot.stem + "_console.exe")
    if console.exists():
        godot = console
    env = os.environ.copy()
    env.update(OLLAMA_ENABLED="0", DIRECTORS_CUT_API_URL="http://127.0.0.1:8769")
    env.pop("DIRECTORS_CUT_AUTOSTART", None)
    with (ROOT / "qa-backend.log").open("w", encoding="utf-8") as log:
        backend = subprocess.Popen([sys.executable, "-m", "uvicorn", "app.main:app", "--host", "127.0.0.1", "--port", "8769"], cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT)
        try:
            for _ in range(100):
                if backend.poll() is not None:
                    raise RuntimeError("QA backend did not start")
                if healthy(env["DIRECTORS_CUT_API_URL"]):
                    break
                time.sleep(.1)
            for script in scripts:
                command = [str(godot), "--path", "client", "--script", "res://tests/" + script]
                if not native:
                    command.append("--headless")
                result = subprocess.run(command, cwd=ROOT, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=120)
                output = result.stdout + result.stderr
                print(output, end="", flush=True)
                if result.returncode or re.search(r"(?m)^(?:ERROR:|WARNING:|SCRIPT ERROR:)", output):
                    raise RuntimeError(f"Godot QA failed: {script}")
        finally:
            backend.terminate()
            backend.wait(timeout=10)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("scripts", nargs="*", default=["autoload_smoke.gd", "menu_smoke.gd", "runtime_smoke.gd"])
    parser.add_argument("--native", action="store_true")
    args = parser.parse_args()
    run(args.scripts, args.native)
