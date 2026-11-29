# Windows portable build

The release is a complete folder, not a single standalone game binary. The user extracts the ZIP and opens DirectorsCut.exe. It includes a frozen Python/FastAPI runtime, Godot, CPU Ollama libraries, imported game assets and a complete offline Qwen model store.

## Reproduce

Run from the repository root on Windows:

```powershell
.\venv\Scripts\python.exe -m pip install -r requirements-build.txt
.\venv\Scripts\python.exe tools/fetch_model.py
.\venv\Scripts\python.exe -m PyInstaller --noconfirm --windowed --onedir --name DirectorsCut --distpath ..\.build-cache\frozen-shell --workpath ..\.build-cache\pyinstaller --specpath ..\.build-cache --paths . --collect-submodules uvicorn --collect-submodules app tools/portable_entry.py
# Place the official Ollama v0.40.19 Windows amd64 ZIP in ../.build-cache/.
# Import the Godot project so all portrait resources are ready.
godot --headless --path client --editor --import --quit
.\venv\Scripts\python.exe tools/build_portable.py
..\releases\DirectorsCut-Windows\DirectorsCut.exe --smoke
.\venv\Scripts\python.exe tools/build_portable.py --zip
```

`build_portable.py` currently locates the Godot 4.7.1 executable under the maintainer's Downloads folder. Set its `GODOT` constant to your engine path when reproducing on another build machine. The game recipient does not need this build toolchain.

The official [Ollama archive](https://github.com/ollama/ollama/releases/tag/v0.40.19) is checked against its published SHA-256. CPU libraries and their licenses are retained; CUDA/ROCm/Vulkan directories are excluded to reduce size and avoid a GPU-vendor requirement. `fetch_model.py` downloads the official registry manifest and verifies every model blob's SHA-256 and size before publishing the offline manifest. Qwen's model license is included in the release.

## Verify the actual artifact

1. Run the frozen EXE with `--smoke`; it must warm the included Qwen model, obtain a real generated line through `/game/evaluate_turn` and `/dialogue/{id}`, and complete the autoload, menu/pause/continue, runtime and three-heart release-flow checks with zero Godot diagnostics.
2. Inspect `portable-check.json` and `gameplay-check.json`; require dialogue source `ollama` and zero gameplay failures.
3. Create the ZIP, extract it into a fresh directory, and run the extracted EXE. Confirm from the launch code and runtime logs that it uses the included absolute executable/model paths. A child-environment PATH/proxy isolation test was rejected by automatic approval review during this build, so do not claim that test was performed.
4. Check that all owned processes exit, that model blobs match the shipped manifest, and that the ZIP's SHA-256 matches its sidecar.
5. Open the normal graphical launcher and inspect the actual exported folder's menu, manual and arena.

The launcher refuses to silently skip an absent/broken model at startup. Unexpected runtime dialogue failures can use a temporary safety line while reporting reconnection, rather than freezing the card game. This resilience does not make installing or enabling Ollama an optional step for recipients; the runtime and model are included and started automatically.

Hardware variation still affects startup and generation latency. Minimum target is Windows 10/11 x64 with 8 GB RAM and enough free disk for extraction; CPU inference avoids requiring a particular GPU. No claim of testing every possible Windows computer is made.
