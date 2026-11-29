# Director's Cut

A local single-player adversarial card game: a Godot 4 arena talks to a Python/FastAPI rules and AI engine. Win nine matches across three phases while villains invade, change the board, and taunt your play.

## Run

Requirements: Python 3.11+ with pip/venv, and Godot 4.3+ (tested here with Python 3.14 and Godot 4.7.1). Set `GODOT_BIN` to the full Godot executable path if it is not on PATH. Windows also detects extracted Godot downloads under your Downloads folder.

- Windows: double-click `start_game.bat`, or run `start_game.bat --offline`.
- Linux/macOS: run `./start_game.sh`; use `--offline` for fallback taunts.
- Check setup: `python tools/launch.py --check`.
- Backend only: `python tools/launch.py --backend-only`.

The launcher creates `.venv` when no environment exists, installs backend dependencies when missing, waits for FastAPI readiness, and starts the Godot arena. Closing Godot stops the backend started by that launcher. It can reuse a running Director's Cut backend without stopping it. Errors are recorded in `backend.log`. `--port 8001` selects a different local port.

Manual launch is also supported:

```sh
python -m venv .venv
# Activate .venv using your shell's standard activation command.
python -m pip install -r requirements.txt
python -m uvicorn app.main:app --host 127.0.0.1 --port 8000
# In another terminal:
godot --path client
```

`DIRECTORS_CUT_API_URL` configures the client when launching it manually; default `http://127.0.0.1:8000`. The Python launcher sets this automatically for its selected port.

## Play

Click a card matching the discard's color or value. A Wild opens a color picker; cancel to return to your hand. Draw adds one card and ends your turn. The opponent's action chain resolves before input unlocks. The discard, hand and villain count all come from the backend response; failed requests preserve the displayed board for retry.

This game's 108-card deck contains 80 number cards, 24 colored actions and four Wilds. In a two-player duel, Skip/Hold and Reverse retain your turn. Reverse also flips direction. +2 draws two for the opponent and skips them; penalties do not stack. Wild chooses an active color without changing the card itself. Playing your final card wins immediately, before any further penalty or villain ability. UNO is announced automatically at one card. Depleted decks recycle discards while keeping the current top card; if neither player can draw or play, the match ends in a stalemate.

Win three matches per phase. Invasion chances per eligible turn are 15%, 35% and 85%, with one/two/three invasions allowed per phase. Each match has at most one invading villain, who stays until the match ends. The final match guarantees Voldemort. A loss or stalemate ends the campaign; New Campaign restarts it.

After each non-final victory, Next Match opens an intermission question:

| Choice | Persistent effect |
| --- | --- |
| A: Tactical gamble | One fewer starting player card, minimum four; difficulty +0.15. |
| B: Steady hands | Difficulty -0.10, minimum 0.5. |
| C: Spotlight | Force the next invasion; two additional starting villain cards, maximum six extra. |

Search depth rises with phase, is adjusted by difficulty, and stays between one and three. The first A or B choice changes phase-one search depth immediately. The HUD shows your current modifiers and the remaining invasion risk. Continue reopens a cancelled intermission. Sound On/Off mutes the procedural effects.

## Villains and search

Thanos, Voldemort and System Protocol use Minimax, treating opposing moves as adversarial. Joker and Vader use Expectimax, averaging the legal opponent choices uniformly. Both engines follow the actual actor, use the same action transitions as gameplay, and score from the villain's perspective. This is bounded perfect-information board search with an opponent-policy chance model; it does not claim to solve hidden-hand probabilities.

Signature abilities trigger on the villain's first opportunity, then no more often than every six resolved card/draw turns:

| Villain | Signature effect |
| --- | --- |
| Thanos | The Snap moves half the draw deck to the recyclable discard reserve. |
| Joker | Anarchy swaps the player and villain hands. |
| Vader | Force Choke makes the player draw two. |
| Voldemort | Avada Kedavra makes the player draw three and removes one villain card, while retaining at least one. |

The original hero/debuff helper interfaces remain in `abilities.py` for compatibility; the release's playable signature system is `AbilityManager.apply_signature`. There is no separate hero-power input in this duel.

## Optional local Ollama

The game is fully playable with fallback taunts. To use generated taunts, install [Ollama](https://ollama.com/download), start its local service, and prepare the [default model](https://ollama.com/library/qwen3.5:4b):

```sh
ollama serve
# In another terminal, if the model is not already installed:
ollama pull qwen3.5:4b
# Warm the model before starting the game:
ollama run qwen3.5:4b
```

No API key is required. Set environment variables before launching:

| Variable | Default | Purpose |
| --- | --- | --- |
| `OLLAMA_ENABLED` | `1` | Set `0` to use fallback lines immediately. |
| `OLLAMA_URL` | `http://localhost:11434` | Ollama base URL. |
| `OLLAMA_MODEL` | `qwen3.5:4b` | Local model name. |
| `OLLAMA_TIMEOUT` | `1.5` | Request timeout in seconds, clamped to 0.1–5. |

Calls follow the [Ollama generate API](https://docs.ollama.com/api/generate), with non-streaming output and a short token budget. Prompts include public board counts, UNO threats, current discard/color, recent events and campaign context. A timeout, missing model, invalid response or unavailable service selects a fallback taunt and opens a 30-second retry cooldown. Cold model loads may exceed the timeout; warm the model first.

Live generation with qwen was **not verified on this machine** because no local Ollama service responded. Successful transport was verified with a controlled local HTTP endpoint; fallback and failure behavior were tested separately.

## Architecture and API

```text
client/                        Godot scene, input, HUD, modals, CRT shader, portraits, audio
app/models.py                  Pydantic board and campaign contracts
app/rules.py                   Deck, legality, draws, recycling and turn transitions
app/ai_engine.py                Minimax and Expectimax using shared transitions
app/abilities.py                Villain signature effects and cooldowns
app/campaign.py                 Three phases, invasion caps, progression and MCQs
app/llm_engine.py               Local Ollama adapter and fallback lines
app/main.py                    FastAPI endpoints
```

| Route | Request | Result |
| --- | --- | --- |
| `GET /` | None | Engine health/version. |
| `POST /campaign/start` | None | New campaign and dealt board. |
| `POST /game/start` | None | Standalone dealt board. |
| `POST /game/evaluate_turn` | `game_state`, `campaign`, `action`, optional `card_id` / `chosen_color` | Updated board/campaign, events, taunt, result and intermission question. |
| `POST /campaign/mcq_choice` | `campaign`, `choice: {question_id, selected_option}` | Apply A/B/C, advance once and deal the next match. |
| `POST /campaign/mcq` | Same | Compatibility alias. |

Actions are `Draw`, `PLAY_CARD`, or `AI` for a board already on an AI turn. Turn indexes are one-based. AI actions are fully resolved in the response. Full request schemas are available at `/docs` while the server runs. Illegal moves and invalid MCQs return 422; completed-match requests return 409.

This is a local client-carried-state design. The API validates card identity and board shape, but has no account authentication, remote authoritative session store, anti-cheat, or save/resume storage. Restarting the client starts a new campaign.

## Verify

```sh
python -m pip install -r requirements-dev.txt
python -m pytest -q
python tools/launch.py --smoke --offline
# Or, with a backend already running:
godot --headless --path client --editor --import --quit
godot --headless --path client --script res://tests/runtime_smoke.gd
```

Current checkpoint: 34 Python tests pass, covering turn/draw validation, action/Wild rules, search, signatures, conservation, full matches against every villain, nine-match progression, MCQ effects, and Ollama success/failure transport paths. Godot runtime checks pass against a real FastAPI process: start, draw lock, duplicate-click prevention, AI/top-card/count sync, winning Wild selection, victory, intermission, next deal and transport-error recovery. Native OpenGL rendering and procedural audio initialized successfully; the arena was captured and visually inspected at 1280×720. Windows startup and cleanup were exercised; the POSIX launcher has syntax validation only. Two dependency deprecation warnings remain in the installed Python test stack.

## Checkpoints and project history

The original backend work and separate Godot sources were preserved before implementation. Phase 2 completed the live core loop; Phase 3 added actions/abilities, the campaign, local LLM integration and polish in sequential cohorts with atomic Conventional Commits. Each cohort was tested and pushed to the private remote. A plain-English maintainer journey guide is kept one level above the repository as `../DIRECTORS_CUT_GUIDE.md`, intentionally outside Git. The original Godot folder under Documents/Sem4/AI/new-game-project was left intact; `client/` is the maintained release copy.
