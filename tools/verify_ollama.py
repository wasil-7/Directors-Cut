"""Check real persona generation using the packaged local runtime and model."""
import json
import os
from pathlib import Path
import socket
import subprocess
import sys
import time
from urllib.request import urlopen
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from app.llm_engine import TrashTalkEngine
from tools.portable_entry import prepare_model_store

folder = Path(__file__).resolve().parents[2] / "releases/DirectorsCut-Windows"
with socket.socket() as sock:
    sock.bind(("127.0.0.1", 0))
    port = sock.getsockname()[1]
env = os.environ.copy()
env.update(OLLAMA_HOST=f"127.0.0.1:{port}", OLLAMA_MODELS=str(folder / "models"), OLLAMA_NO_CLOUD="1", OLLAMA_NOPRUNE="1")
prepare_model_store(folder / "models")
report = {}
with (folder / "logs/persona-check.log").open("w", encoding="utf-8") as log:
    process = subprocess.Popen([str(folder / "runtime/ollama/ollama.exe"), "serve"], env=env, stdout=log, stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW)
    try:
        url = f"http://127.0.0.1:{port}"
        for _ in range(100):
            if process.poll() is not None:
                raise RuntimeError("Packaged Ollama exited")
            try:
                urlopen(url + "/api/tags", timeout=0.3).close()
                break
            except OSError:
                time.sleep(0.1)
        os.environ.update(OLLAMA_URL=url, OLLAMA_MODEL="qwen3.5:0.8b", OLLAMA_ENABLED="1", OLLAMA_TIMEOUT="15", OLLAMA_CHAT="1")
        for villain in ["vader", "thanos", "joker", "voldemort"]:
            TrashTalkEngine._retry_after = 0
            start = time.monotonic()
            text = TrashTalkEngine.generate_taunt(villain, "Red 7", "play", {"card_counts": {"human": 3, "villain": 5}, "uno_threat": False})
            assert TrashTalkEngine.last_source == "ollama", f"Fallback used for {villain}: {text}"
            report[villain] = {"text": text, "seconds": round(time.monotonic() - start, 2), "source": TrashTalkEngine.last_source}
            print(villain, json.dumps(report[villain], ensure_ascii=True), flush=True)
    finally:
        process.terminate()
        process.wait(timeout=10)
output = Path(__file__).resolve().parents[1] / "verification/live-personas.json"
output.write_text(json.dumps(report, indent=2), encoding="utf-8")
