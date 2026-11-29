"""Exercise a real packaged game and verify its shipped model files."""
import argparse
import hashlib
import json
from pathlib import Path
import platform
import subprocess
import time
from urllib.request import urlopen


def check(folder, runs):
    folder = folder.resolve()
    results = []
    for _ in range(runs):
        for name in ["portable-check.json", "gameplay-check.json", "portable-error.txt"]:
            (folder / name).unlink(missing_ok=True)
        start = time.monotonic()
        process = subprocess.run([str(folder / "DirectorsCut.exe"), "--smoke"], cwd=folder, timeout=240, creationflags=subprocess.CREATE_NO_WINDOW)
        if process.returncode:
            error = folder / "portable-error.txt"
            raise RuntimeError(error.read_text(encoding="utf-8") if error.exists() else f"Portable test exited {process.returncode}")
        ai = json.loads((folder / "portable-check.json").read_text(encoding="utf-8"))
        gameplay = json.loads((folder / "gameplay-check.json").read_text(encoding="utf-8"))
        assert ai["turn_dialogue"]["source"] == "ollama" and ai["turn_dialogue"]["text"]
        assert gameplay["failures"] == 0
        assert ai["godot_diagnostics"] == 0 and len(ai["godot_checks"]) == 4
        try:
            urlopen(ai["api_url"] + "/", timeout=1)
        except OSError:
            stopped = True
        else:
            raise RuntimeError("Owned backend was left running")
        results.append({"elapsed_seconds": round(time.monotonic() - start, 2), "live_dialogue": ai, "gameplay": gameplay, "owned_backend_stopped": stopped})
        print("Verified packaged run", len(results), json.dumps(results[-1]), flush=True)
    manifest = json.loads((folder / "models/manifests/registry.ollama.ai/library/qwen3.5/0.8b").read_text(encoding="utf-8"))
    hashes = {}
    for layer in [manifest["config"], *manifest["layers"]]:
        file = folder / "models/blobs" / layer["digest"].replace(":", "-")
        with file.open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha256").hexdigest()
        assert digest == layer["digest"].split(":")[1] and file.stat().st_size == layer["size"]
        hashes[file.name] = digest
    return {"platform": platform.platform(), "packaged_runs": results, "model_blob_sha256": hashes,
            "validation_scope": "Real bundled executable/runtime/model paths. PATH/proxy isolation was not performed."}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("folder", type=Path)
    parser.add_argument("--runs", type=int, default=2)
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    report = check(args.folder, args.runs)
    if args.report:
        args.report.write_text(json.dumps(report, indent=2), encoding="utf-8")
