"""Materialize an Ollama model store for an offline portable build."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from urllib.request import urlopen

ROOT = Path(__file__).resolve().parents[2] / ".build-cache"
MODEL = "qwen3.5"
TAG = "0.8b"
STORE = ROOT / "models"


def fetch(layer):
    digest = layer["digest"]
    destination = STORE / "blobs" / digest.replace(":", "-")
    destination.parent.mkdir(parents=True, exist_ok=True)
    if not destination.exists():
        partial = destination.with_suffix(".partial")
        subprocess.check_call(["curl.exe", "--silent", "--show-error", "--fail", "--retry", "3", "-L", "-o", str(partial), f"https://registry.ollama.ai/v2/library/{MODEL}/blobs/{digest}"])
        partial.replace(destination)
    checksum = hashlib.file_digest(destination.open("rb"), "sha256").hexdigest()
    if checksum != digest.split(":")[1] or destination.stat().st_size != layer["size"]:
        raise RuntimeError(f"Model layer checksum/size mismatch: {digest}")
    print(f"Verified {layer.get('mediaType', 'config')}: {destination.stat().st_size:,} bytes", flush=True)


if __name__ == "__main__":
    raw = urlopen(f"https://registry.ollama.ai/v2/library/{MODEL}/manifests/{TAG}").read()
    manifest = json.loads(raw)
    with ThreadPoolExecutor(max_workers=3) as pool:
        list(pool.map(fetch, [manifest["config"], *manifest["layers"]]))
    output = STORE / "manifests" / "registry.ollama.ai" / "library" / MODEL / TAG
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_bytes(raw)
    print(f"Offline model store complete: {MODEL}:{TAG}", flush=True)
