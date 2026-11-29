# DIRECTOR'S CUT

**Your hand. Your hero. Your final cut.**

A single-player, UNO-inspired card campaign where villains invade the table, heroes bend the rules, and a local AI director talks back.

![Director's Cut main menu](docs/media/main-menu.png)

## Take the table

- **Four heroes:** Iron Man, Batman, Luke Skywalker and Harry Potter, each with a free power every match.
- **Nine matches, three phases:** Tactical → Aggressive → Ruthless. Invaders change the table and bring their own search strategy, color theme and signature sting.
- **Three hearts:** spend one on defeat, retry the current match with your earlier wins intact, and start a new run when the hearts run out.
- **A complete game shell:** Continue, character cards, visual rules codex, phase briefings and an Escape pause menu.
- **Arcade feel:** original looping music, card impacts, UNO horns, villain takeovers and hero effects.
- **Make it comfortable:** display modes, FPS controls, separate audio sliders, color-assist modes, CRT and shake toggles. Settings and campaign progress save locally.

![The arena with a fanned hand and three-heart HUD](docs/media/battle-arena.png)

## How to play

1. Choose **PLAY → NEW CAMPAIGN**, pick a hero, then **ENGAGE** after the phase briefing. Iron Man is a friendly first choice.
2. Match the discard's **color or number/symbol**. Glowing cards are legal. Empty your hand to win; drawing takes one card and ends your turn.
3. **Skip, Reverse and +2** give another turn in this two-player duel. +2 also makes the enemy draw two. **Wild** lets you pick the active color.
4. Use your **HERO POWER** once per match. It is a free action. The codex shows exactly what each power does.
5. Win three matches in each phase. Between wins, choose a modifier: fewer cards with sharper opponents, easier search, or a forced invasion with a larger enemy hand.
6. Lose a match? **RETRY MATCH** spends no additional heart; the defeat already spent one. Three defeats end the run. **CONTINUE CAMPAIGN** restores your saved board, including remaining hearts.

Starting hands grow from 5 to 6 to 7 across phases before modifiers. Random invasion chances rise from 15% to 35% to 85% per eligible action after four safe turns, with normal phase caps of 1 / 2 / 3. Spotlight and the final encounter override those limits. The final enemy stays hidden until encountered.

Matches end after 24 / 28 / 32 resolved turns if nobody empties their hand: the smaller hand wins, and ties favor you. **F1** opens Rules; **Escape** pauses. The sound button mutes all audio.

![A villain invasion takes over the center of the screen](docs/media/invasion.png)

## Download and play on Windows

Get **DirectorsCut-Windows.zip** from the shared release package. GitHub's **Code → Download ZIP** contains source, not the playable package. The repository is private, so sharing its URL alone does not grant access.

1. Extract the **whole ZIP**.
2. Open **DirectorsCut.exe**.
3. Let the included local AI prepare, then press **PLAY**.

The portable package includes Python, Godot, CPU Ollama and the complete Qwen 3.5 0.8B model. No separate installations or first-run model download are required. Target: Windows 10/11 **64-bit**, 8 GB RAM minimum, 12 GB recommended, and roughly 4 GB free for the archive plus extracted folder. CPU dialogue avoids a GPU-vendor requirement; startup speed depends on the computer. The current package is supplied separately from Git history.

## Run from source

Requires **Python 3.10+** and **Godot 4.x, version 4.3 or newer**. The checked build uses Python 3.14 and Godot 4.7.1. Ollama is optional for source development; the portable release includes it.

```powershell
git clone https://github.com/wasil-7/Directors-Cut.git
cd Directors-Cut
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements-dev.txt
$env:GODOT_BIN = 'C:\path\to\Godot.exe'
.\.venv\Scripts\python.exe tools/launch.py --check
.\.venv\Scripts\python.exe tools/launch.py --offline
```

After setup, **start_game.bat** is the Windows source launcher. Without Ollama, the game uses short fallback lines. For generated dialogue, run Ollama, pull a model and set `OLLAMA_MODEL` before launching without `--offline`; `OLLAMA_URL` selects the server. Search and card legality work independently of generated dialogue. See [PORTABLE_BUILD.md](PORTABLE_BUILD.md) to reproduce the included-model Windows package.

---

## Under the hood

![Godot 4](https://img.shields.io/badge/Godot_4-478CBF?logo=godotengine&logoColor=white)
![GDScript](https://img.shields.io/badge/GDScript-355570?logo=godotengine&logoColor=white)
![GLSL](https://img.shields.io/badge/GLSL-5586A4?logo=opengl&logoColor=white)
![Python](https://img.shields.io/badge/Python-3776AB?logo=python&logoColor=white)
![FastAPI](https://img.shields.io/badge/FastAPI-009688?logo=fastapi&logoColor=white)
![Pydantic](https://img.shields.io/badge/Pydantic-E92063?logo=pydantic&logoColor=white)
![Ollama](https://img.shields.io/badge/Ollama-222222?logo=ollama&logoColor=white)
![Git](https://img.shields.io/badge/Git-F05032?logo=git&logoColor=white)

| Tool | What it contributes |
| --- | --- |
| Godot 4 / GDScript | Native menus, async HTTP, portraits, fanned cards, tweens, persistent settings and campaign saves |
| GLSL | CRT, color assistance, villain aura and invasion glitches |
| Python / FastAPI | Turn resolution, campaign progression, hearts, powers and background dialogue endpoints |
| Pydantic | Validated cards, boards, turn requests and campaign contracts |
| Minimax / Expectimax | Bounded adversarial/chance search with threat, hand-value and color heuristics |
| Ollama / Qwen | Local persona lines from public match facts; never chooses legal moves |
| Git / pytest / PyInstaller | Atomic changes, rule and integration checks, portable Windows runtime |

![Client, engine, shared search and asynchronous dialogue architecture](docs/media/architecture.svg)

### From AI UNO assignment to Director's Cut

The starting point was a **three-player Python/Tkinter UNO assignment**, with pygame audio and Minimax/Expectimax opponents. It brought together legal moves, adversarial search and a desktop interface in one Python program.

The next step moved the rules and search behind **FastAPI**, using explicit board contracts instead of widget state. That made it possible to exercise the same game loop from tests and a separate client.

**Godot** became the presentation layer: hero powers, invading villains, a nine-match campaign, shaders, music and a complete menu shell. The original three-player exercise became a two-player campaign. Ollama adds personality alongside the engine; shared transitions still decide what happens to every card.

### What I learned

- **Separate the turn from its presentation.** One resolved board plus an event list lets UI, audio and callouts agree about what happened.
- **Keep slow work off the UI path.** Async HTTP and dialogue polling let the cards respond while the local model writes a line. Reconnection uses fallback banter instead of freezing the match.
- **Search needs a useful evaluation function.** High-value shedding, dominant colors and one-card threats matter as much as depth. Hidden-hand sampling prevents peeking; private simulation randomness leaves the real deck untouched.
- **Treat effects as a pipeline.** Global color assistance/CRT, arena glitches and independent audio buses allow consistent settings, music ducking and accessible alternatives.
- **Persistence belongs at a clear boundary.** Save completed server responses atomically, keep phase briefings separate from gameplay, and restore the exact board rather than redealing on Continue.

### Verify and explore

```powershell
.\.venv\Scripts\python.exe -m pytest -q
.\.venv\Scripts\python.exe tools/qa_release.py autoload_smoke.gd menu_smoke.gd runtime_smoke.gd release_flow.gd
# Add --native for a visible OpenGL pass.
```

`app/` owns rules and search; `client/` owns presentation; `tests/` and `client/tests/` cover both sides. [Verification evidence](verification/requirements.md) records the checks and their limits, including sampled balance results. This is a local game with client-carried state, rather than an authenticated multiplayer service.

Portrait sources and runtime licenses are recorded in [ASSET_CREDITS.md](ASSET_CREDITS.md). This is a personal fan project; the characters belong to their respective owners. Music and stings are generated by [the audio synthesis script](tools/synthesize_audio.py).
