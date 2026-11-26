PROJECT: Idle SciFi RPG (working title "Idle SciFantasy 2026")

You are continuing an endless idle roguelite built in Godot 4.7.2 with GDScript. Project folder: K:\Idle SciFi RPG. Repo: https://github.com/nbwillcox/IdleSciFantRPG (public, branch `main`). Live build: https://nbwillcox.github.io/IdleSciFantRPG/ (GitHub Actions tests, exports, and deploys on every push to `main`).

Read ARCHITECTURE.md (v0.2, the design source of truth), README.md, and THIRD_PARTY.md first. If this prompt and ARCHITECTURE.md disagree, stop and ask me.

## Where things stand
Milestones M0-M10 are built and deployed:
- Core sim (src/core, RefCounted, integer math, no Nodes or I/O): ability scores and mods, linear growth, linear XP curve, ATB (base fill 40, ZEAL-scaled), hit resolution (AGI dodge, 90-110% variance, RES reduction, min 1), stage loop (victory +1, wipe -3 floor 1, boss every 10th), gold per kill, gear (weapon/armor/accessory, item level = stage), six rarity tiers with the +25-per-20-stages ramp, red artifacts from the third ascension (first one unannounced), recruiting (1000 x 2^(n-1), 10-unit roster including the starter), ascension (from level 50, +10% all stats per ascension, additive), environments (8 plates, weighted rotation skipping the last 3, 10-20 min holds, 2.5 s crossfade, cosmetic time of day and weather), saves (user://save.json, temp-then-rename, autosave 30 s and on focus loss), offline catch-up (8 h cap, chunked, summary panel), named RNG streams saved as strings.
- Autoloads: Events, Data, Game, SaveService, EnvDirector, Audio.
- Views: battle scene plus overlay panels (Gear, Upgrades/Recruit, Ascension, Sound, Offline summary). Views read events and query Game; they never compute damage, gold, drops, or XP.
- Content: 20 units, 5 enemies (Null Warden boss), 14 gear bases, 8 environments, all in data/*.tres and indexed by data/catalog.tres. Every tunable number is in data/balance.tres.
- Assets: SDXL sprites and plates (tools/comfy/gen_art.py, art_jobs.json), ACE-Step 1.5 music (tools/comfy/gen_music.py, music_jobs.json), synth SFX (tools/gen_sfx.gd), Orbitron and Rajdhani fonts (OFL), theme from tools/gen_theme.py.
- Balance: an idle player who hires as gold allows reaches level 250 in about 7h41m-7h57m at 1x (tools/balance_report.gd). Enemy ability scores grow per stage so party speed and mods cannot run away.
- Tests: 88 headless tests, all passing. First load is about 20 MB compressed.

## Deviations from ARCHITECTURE.md (approved or flagged, not yet written into the doc)
- Music ships as 96 kbps MP3, not OGG (no good Vorbis encoder locally).
- SFX are synthesized in code, not by ACE-Step.
- Sprites are cut out with a code-based key (fitted background + flood fill + hole removal) instead of a background-removal model.
- Spawn, drop, recruit, and unlock events carry an extra "def" key; ATB gauges go out as a reused array per frame instead of event dictionaries.
- Enemy ability scores grow with stage (new balance field enemy_growth_per_stage).
- Added data/skills/, data/catalog.tres, data/audio.tres, THIRD_PARTY.md, .gitattributes.
Propose a short ARCHITECTURE.md v0.3 update covering these, and wait for my OK before editing the doc.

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
1. Live-test feedback: fix anything I report from the Pages build (first-load time, audio unlock on first click, layout in non-16:9 windows).
2. Balance follow-ups: the solo early game wipes often (about 40 per hour); gold piles up late with nothing to buy after the roster is full. Propose a gold sink, for example permanent upgrades in the Upgrades menu, before building it.
3. Skills and passives: SkillDef.effects is the extension point. Design one passive and one active per channel, data-driven, deterministic, and tested.
4. Content polish: re-roll plates that contain human silhouettes (crystal_steppe, rune_observatory, skyrail_district, clockwork_canyon); run a listening pass on the music and re-roll weak tracks by seed.
5. UX: tooltips on gear and units, a reset-save option in the Sound panel, a short first-run explainer.

Report at the end of each milestone in under 300 words: what changed, files touched, exact test output, export or deploy result, open questions, and any conflict with ARCHITECTURE.md.
