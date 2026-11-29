# Director's Cut

A short, cinematic card campaign with four playable heroes, invading villains and local AI dialogue.

## Play on Windows

Use the complete **DirectorsCut-Windows.zip** release, not the source-code ZIP.

1. Extract the whole folder.
2. Double-click **DirectorsCut.exe**.
3. Let the included local AI prepare itself, then choose a hero.
4. Start with Iron Man if this is your first game. Open **HOW TO PLAY** for the quick guide.

Python, Godot, Ollama and the Qwen model are included in the portable build. No separate installation or first-run model download is required. Local dialogue is part of the release: the launcher checks a real generated response before opening the game. Windows 10/11 64-bit and at least 8 GB RAM are required; 12 GB is recommended. Dialogue uses the CPU so a specific graphics-card brand is not required.

## The basics

Match the discard's color or number/symbol. Glowing cards are playable. Draw takes one card and passes your turn. Skip, Reverse and +2 let you play again. Wild asks you to choose a color.

Every hero has one free power per match. Iron Man removes two cards; Batman removes one and blocks enemy powers; Luke makes the enemy draw three and changes the active color; Harry removes cards after enemy draw pressure. The menu and field manual explain each power.

There are three phases with three matches each. Invasion chances are 15%, 35% and 85% per eligible action after a four-turn safe opening, with normal phase caps of one, two and three invasions. Spotlight (C) and the final encounter override the normal safe opening and cap. The last enemy stays hidden in the manual until encountered.

Matches have limits of 24, 28 and 32 resolved turns by phase. At the limit, the smaller hand wins; ties favor the player. Retry keeps earlier wins. Enemy powers are limited, and Joker exchanges one card rather than entire hands.

The full rules, hero/enemy portraits and phase explanations are available inside the game. F1 opens the manual; Escape opens the hero menu. The sound button mutes all effects.

## Develop from source

The development launcher expects Python 3.11+ and Godot 4.3+. This path is for contributors; friends should receive the complete portable release.

```sh
python -m pip install -r requirements-dev.txt
python -m pytest -q
python tools/launch.py --check
python tools/launch.py --smoke --offline
```

`--offline` is a developer-test option, not the portable game's launch path. The portable launcher always starts and verifies its included local model. `GODOT_BIN` selects an installed development engine; `DIRECTORS_CUT_API_URL` selects the development API URL.

## What lives where

- `app/`: Pydantic contracts, shared rules, Minimax/Expectimax, hero/villain powers, campaign, FastAPI and background dialogue.
- `client/`: Godot arena, hero menu, field manual, downloaded portraits, procedural cards/audio, CRT/aura shaders and tweens.
- `tests/`: Python rule, campaign, balance and dialogue tests.
- `client/tests/`: live Godot/client-server and visual checks.
- `tools/portable_entry.py`: frozen Windows launcher and backend entry point.
- `tools/build_portable.py`: release-folder and ZIP assembly.
- `verification/`: measured balance and portable-build evidence.

Minimax/Expectimax choose card moves. Ollama writes short persona lines from public match facts in the background; it does not control card legality. The portable model is Qwen 3.5 0.8B to make CPU-only sharing practical. Development configurations can select another model using `OLLAMA_MODEL` and `OLLAMA_URL`.

This is a local single-player game with client-carried state, not an authenticated online multiplayer service. The frozen launcher starts private loopback ports and stops only its own processes when the game closes.

See [PORTABLE_BUILD.md](PORTABLE_BUILD.md) for reproduction and [ASSET_CREDITS.md](ASSET_CREDITS.md) for portrait/runtime sources. The personal learning guide remains outside Git at `../DIRECTORS_CUT_GUIDE.md`.
