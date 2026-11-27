PROJECT: Idle SciFi RPG (working title "Idle SciFantasy 2026")

You are continuing an endless idle roguelite built in Godot 4.7.2 with GDScript. Project folder: K:\Idle SciFi RPG. Repo: https://github.com/nbwillcox/IdleSciFantRPG (public, branch `main`). Live build: https://nbwillcox.github.io/IdleSciFantRPG/ (GitHub Actions tests, exports, and deploys on every push to `main`).

Read ARCHITECTURE.md (v1.0, the design source of truth), README.md, and THIRD_PARTY.md first. If this prompt and ARCHITECTURE.md disagree, stop and ask me.

## Where things stand (v1.0, 2026-11-26)
The game is feature-complete for 1.0; ARCHITECTURE.md (v1.0) is the full spec and its section 21 logs every change since v0.2.
- Flow: title screen (Continue, New Game with a pick of 4 random starters, Settings, Credits, Quit on desktop) -> battle. Settings -> Save and Exit returns to the title.
- Sim (src/core): FF-style ATB, 20 units with one active and one passive skill per channel, 8 stage-gated enemy types with skills, 2 alternating bosses (Null Warden summons and enrages; Clockwork Colossus shields and overclocks), regroup after wipes, loot with six rarities and junk selling, gold upgrades (geometric prices), ascension (+10% stats, +25% XP each) paying Rift Shards for six Rift Perks, lifetime records, offline catch-up.
- UI: holo glass (frosted spiral-blur menus, solid-glass bars), five accent schemes, glass density, tooltips, hand-drawn SVG icons, branded web loader.
- Platforms: web on GitHub Pages (music.pck loads after boot; first load ~14 MB compressed) and a self-contained Windows exe (CI artifact).
- Balance: level 250 at ~7h45m-8h20m at 1x without ascending; ascending every 2-4 h beats never ascending by hour 20. Sim cost 23-61 us per tick.
- Tests: 145 headless tests, all passing.
- Tools: balance_report.gd (--set, --start, --ascend, --ascend_every_min), perf_report.gd, gen_art.py (generate/process/plates/sheet), gen_music.py (generate/candidates/encode), gen_sfx.gd, gen_theme.py.

## Hard constraints (unchanged)
- Godot 4.7.2 standard build, GDScript only, static typing everywhere (untyped declarations are errors), Compatibility renderer, single-threaded web export.
- Editor: K:\Godot\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64.exe; use the _console.exe beside it for headless runs. Never use the mono build.
- src/core: no Nodes, no wall-clock time, no file I/O, integer math only, no tunable numeric literals.
- Colors only from src/ui/theme.tres (tokens in ARCHITECTURE.md sections 3 and 12).
- Ask before adding third-party code, assets, or models, and before downloading anything. The repo is all rights reserved.
- ComfyUI and model work stay on K:. Do not write to C:\Users\nicho\Documents\ComfyUI. Use only local ComfyUI nodes, never the paid API nodes.
- Commit and push only when I ask. Pushing to main deploys the live site.

## How to work
- After adding any class_name script or new asset, run `--headless --path . --import` before tests.
- Tests: `Godot_v4.7.2-stable_win64_console.exe --headless --path "K:\Idle SciFi RPG" -s res://tests/run_all.gd` (exit 0 = pass). The runner disables saves and audio playback.
- Visual checks: `--path . --resolution 1920x1080 --fixed-fps 10 --write-movie <scratch>/f.png --quit-after N -- --party=4 --stage=N --level=N --env=<id> --weather=N --tod=N --open=Gear`. Dev arguments start a fresh run with saving off.
- Web check: export to build/web, serve it with `.claude/launch.json` ("web-build", port 8060), and keep the browser pane visible or frames pause.
- Work in a do, verify, test loop. Add a headless test for every rule you add or change. Keep changes small and reviewable.

## Next work (confirm priorities with me first)
1. Live feedback on 1.0 (play the Pages build and the Windows exe), including a listening pass on wilds_1 and arcane_1.
2. Naming: the title screen and loader say IDLE / SCIFANTASY with the tagline "An endless rift roguelite" (placeholders from the working title).
3. Post-1.0 ideas: more bosses (every 30th stage), achievements, a third environment family of music, controller/keyboard navigation for menus.

Report at the end of each milestone in under 300 words: what changed, files touched, exact test output, export or deploy result, open questions, and any conflict with ARCHITECTURE.md.
