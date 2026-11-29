# Release requirement evidence

| Requested outcome | Evidence |
| --- | --- |
| Audit current scene/scripts/shaders/Git before editing | Audited baseline cf0d3f3; preserved history; changes start at 5d35eb5. |
| Rebalanced fair search | rebalance-40-seeds.json: 480 novice-policy games across heroes/phases; Phase 1 wins 67.5-85.0%. `test_ai_strategy.py` checks high-value shedding, threat pressure, hidden-hand sampling and private simulation randomness. |
| All four playable characters and powers | Hero-selection menu; app/abilities.py; live Godot hero-power check; manual Heroes tab. |
| Understandable rules and all phases/chances | Field Manual Quick Start, Heroes, Enemies and Campaign tabs; manually inspected in extracted ZIP. Spotlight/final-encounter exceptions to normal caps and safe openings are documented and tested. |
| Hide final character until encounter | Godot runtime checks assert hidden and revealed manual states. |
| Real character imagery from the internet | Eight local portrait PNGs, portrait_sources.json, ASSET_CREDITS.md; graphical menu/arena review. An unimported PNG runtime probe verifies replacement images load without the editor. |
| Cinematic charcoal/neon arena and villain themes | battle_arena.tscn/gd, aura and CRT shaders, arena_backdrop.gd; native OpenGL screenshots and manual review. |
| Fanned hover-lift cards, shadows and impacts | render_board/animate_card/card_style; actual mouse input in packaged arena. |
| Invasion and hero-power sounds | sfx.gd contains distinct synthesized streams; native audio initialized and gameplay invokes them. |
| Working included Ollama, not a recipient setup option | portable_entry.py requires model warmup before opening Godot; live-personas.json and extracted-zip.json record real source=ollama outputs. |
| Extract-and-play Windows ZIP | release-manifest.json checksum; the final stage folder and fresh ZIP extraction each passed the complete bundled smoke run, including live Ollama dialogue, menu/continue, runtime and heart-retry flows. No installer or model-pull command exists in recipient startup. |
| Simple personal explanation outside Git | ../DIRECTORS_CUT_GUIDE.md rewritten with the actual old notebook, purposes of each tool, architecture, creativity, phases and packaging. |
| API/gameplay compatibility and checks | 64 Python tests; original turn routes and MCQ alias remain; live Godot HTTP runtime flow, release flow and all display modes/resolutions/FPS caps pass. |

The fresh extraction test used the bundled frozen Python backend, Godot runtime, CPU Ollama libraries and verified offline model store. Child PATH/proxy isolation was not performed, so that test is not claimed. Windows hardware outside this machine was not independently exercised. Two upstream Python test-stack deprecation warnings remain.
