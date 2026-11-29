"""Assemble the Windows package from verified local runtime/model caches."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT.parent / ".build-cache"
OUT = ROOT.parent / "releases" / "DirectorsCut-Windows"
GODOT = Path.home() / "Downloads/Godot_v4.7.1-stable_win64.exe/Godot_v4.7.1-stable_win64.exe"


def assemble():
    frozen = CACHE / "frozen-shell/DirectorsCut"
    if not (frozen / "DirectorsCut.exe").exists():
        raise RuntimeError("Build the frozen launcher first; see PORTABLE_BUILD.md")
    shutil.copytree(frozen, OUT, dirs_exist_ok=True)
    target = OUT / "runtime/godot"
    target.mkdir(parents=True, exist_ok=True)
    shutil.copy2(GODOT, target / "Godot.exe")
    runtime = OUT / "runtime/ollama"
    runtime.mkdir(parents=True, exist_ok=True)
    # CPU build is portable across GPU vendors and avoids gigabytes of CUDA libraries.
    with zipfile.ZipFile(CACHE / "ollama-windows-amd64.zip") as archive:
        for info in archive.infolist():
            if info.is_dir() or "/cuda_" in info.filename or "/vulkan" in info.filename or "/rocm" in info.filename:
                continue
            destination = runtime / info.filename
            if not destination.resolve().is_relative_to(runtime.resolve()):
                raise RuntimeError("Unsafe archive path")
            destination.parent.mkdir(parents=True, exist_ok=True)
            with archive.open(info) as source, destination.open("wb") as output:
                shutil.copyfileobj(source, output)
    shutil.copytree(CACHE / "models", OUT / "models", dirs_exist_ok=True)
    shutil.copytree(CACHE / "licenses", OUT / "licenses", dirs_exist_ok=True)
    manifest = json.loads((CACHE / "models/manifests/registry.ollama.ai/library/qwen3.5/0.8b").read_text())
    for layer in manifest["layers"]:
        if layer["mediaType"].endswith("license"):
            shutil.copy2(CACHE / "models/blobs" / layer["digest"].replace(":", "-"), OUT / "licenses/QWEN_LICENSE.txt")
    # Include Godot's imported resource cache so first launch requires no editor import.
    shutil.copytree(ROOT / "client", OUT / "client", dirs_exist_ok=True,
                    ignore=shutil.ignore_patterns("editor", "shader_cache"))
    for name in ["ASSET_CREDITS.md", "README.md", "PORTABLE_BUILD.md"]:
        shutil.copy2(ROOT / name, OUT / name)
    shutil.copytree(ROOT / "docs", OUT / "docs", dirs_exist_ok=True)
    python_license = Path(sys.base_prefix) / "LICENSE.txt"
    if python_license.exists():
        shutil.copy2(python_license, OUT / "licenses/PYTHON_LICENSE.txt")
    (OUT / "PLAY ME.txt").write_text("DIRECTOR'S CUT\n\n1. Extract the whole ZIP.\n2. Double-click DirectorsCut.exe.\n3. Press PLAY, then NEW CAMPAIGN. Pick a hero and ENGAGE.\n\nEverything needed is included. The local AI prepares itself automatically.\nUse RULES for the visual guide. ESC pauses a match. Each run has three hearts.\nWindows 10/11 64-bit; 8 GB RAM minimum, 12 GB recommended.\nNo Python, Godot or Ollama installation and no first-run download is needed.\n", encoding="utf-8")
    print(f"Assembled {OUT}", flush=True)


def archive():
    output = OUT.parent / "DirectorsCut-Windows.zip"
    with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as bundle:
        for file in sorted(OUT.rglob("*")):
            if not file.is_file() or "logs" in file.parts or file.name in ["portable-error.txt", "portable-check.json", "gameplay-check.json"]:
                continue
            bundle.write(file, file.relative_to(OUT.parent))
    digest = hashlib.file_digest(output.open("rb"), "sha256").hexdigest()
    output.with_suffix(".zip.sha256").write_text(f"{digest}  {output.name}\n", encoding="ascii")
    print(f"ZIP: {output} ({output.stat().st_size:,} bytes)\nSHA256: {digest}", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--zip", action="store_true")
    args = parser.parse_args()
    archive() if args.zip else assemble()
