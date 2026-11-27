PROJECT: Idle SciFi RPG (working title "Idle SciFantasy 2026")

You are continuing an endless idle roguelite built in Godot 4.7.2 with GDScript. Project folder: K:\Idle SciFi RPG. Repo: https://github.com/nbwillcox/IdleSciFantRPG (public, branch `main`). Live build: https://nbwillcox.github.io/IdleSciFantRPG/ (GitHub Actions tests, exports, and deploys on every push to `main`).

Read ARCHITECTURE.md (v0.6, the design source of truth), README.md, and THIRD_PARTY.md first. If this prompt and ARCHITECTURE.md disagree, stop and ask me.

## Where things stand
Milestones M0-M12 are built (M12 not yet committed unless git log says otherwise):
- Core sim (src/core, RefCounted, integer math, no Nodes or I/O): ability scores and mods, linear growth, linear XP curve, ATB (base fill 40, ZEAL-scaled), hit resolution (AGI dodge, 90-110% variance, RES reduction, min 1), stage loop (victory +1, wipe -3 floor 1, boss every 10th), gold per kill, gear (weapon/armor/accessory, item level = stage), six rarity tiers with the +25-per-20-stages ramp, red artifacts from the third ascension (first one unannounced), recruiting (1000 x 2^(n-1), 10-unit roster including the starter), ascension (from level 50, +10% all stats per ascension, additive), environments (8 plates, weighted rotation skipping the last 3, 10-20 min holds, 2.5 s crossfade, cosmetic time of day and weather), saves (user://save.json, temp-then-rename, autosave 30 s and on focus loss), offline catch-up (8 h cap, chunked, summary panel), named RNG streams saved as strings.
- Autoloads: Events, Data, Game, SaveService, EnvDirector, Audio.
- Views: battle scene plus overlay panels (Gear, Upgrades/Recruit, Ascension, Sound, Offline summary). Views read events and query Game; they never compute damage, gold, drops, or XP.
- Content: 20 units, 5 enemies (Null Warden boss), 14 gear bases, 8 environments, all in data/*.tres and indexed by data/catalog.tres. Every tunable number is in data/balance.tres.
- Assets: SDXL sprites and plates (tools/comfy/gen_art.py, art_jobs.json), ACE-Step 1.5 music (tools/comfy/gen_music.py, music_jobs.json), synth SFX (tools/gen_sfx.gd), Orbitron and Rajdhani fonts (OFL), theme from tools/gen_theme.py.
- Balance: an idle player who hires as gold allows (and buys the cheapest upgrade once the roster is full) reaches level 250 in about 7h38m-8h12m at 1x over seeds 1-5 (tools/balance_report.gd; try tunings with --set=field=value). Enemy ability scores grow per stage so party speed and mods cannot run away.
- Tests: 128 headless tests, all passing. First load is about 20.5 MB compressed (wasm 10.2 MB, pck 10.2 MB, of which about 7 MB is music).

M11 post-launch pass (2026-11-26; see ARCHITECTURE.md v0.4 and its section 21 log):
- Layout: the battlefield is a centered 1920x1080 box (fine at 4:3 and ultrawide); floating numbers stay below the top bar; the web build shows "click anywhere to turn on sound" until the first input; the offline panel is sized to its content.
- Regroup rule: after a wipe the party repeats its knocked-back stage for regroup_victories (10) wins before pushing on. First-hour wipes fell from ~43 to ~15. gold_base 2 -> 8 (first hire under 30 min), xp_curve_per_level 52 -> 72.
- Gold sink: four permanent upgrade tracks in the Upgrades menu (data/upgrades/: +1% max HP, damage, gold per kill, victory XP per level). Price = 1000 x 1.2^level, kept through ascension. Linear prices caused runaway growth after the roster filled; geometric prices keep it linear.
- Skills (data/skills/, SkillDef + SkillEffect): per channel one active and one passive. Melee: Cleave (every 3rd turn, 60% to all foes), Bulwark (+15% HP). Ranged: Twin Shot (every 3rd turn, 2 x 80%), Quickdraw (battles start with a half-full gauge). Caster: Mending Pulse (every 4th turn if an ally is hurt, heal 200% of attack), Attunement (+15% damage). New events: skill (has "def") and heal.
- UX: themed tooltips on gear (bag, equipped) and units (roster, recruit, battle slots); a two-press reset-save button in the Sound panel; a one-time welcome panel for new runs (older saves skip it). Menus rebuild only when their content key changes, so tooltips survive gold ticks.
- Junk selling: a Gear-panel button sells every bag piece no roster unit would use (artifacts kept). Price = (sell_base + sell_per_item_level x iL) x rarity sell_pct.
- Play.bat in the project root runs the game from source (double-click).

M12 UI art pass (2026-11-26):
- Title screen first (Continue / New Game / Settings / Quit); nothing runs until the player picks. New Game offers four random starters (Recruiting.starter_choices); the rest stay in the pool. Every starter reaches level 250 in about 6.5-8.5 h.
- Holo glass UI: shared frosted-glass shader (src/fx/glass.gdshader via GlassPanel), corner brackets, scanlines, sweep; hand-drawn SVG icons (assets/ui/icons/); glass top bar and log; ground rings under units; holographic portraits; holographic logo shader.
- Accent schemes (CYAN, AZURE, VIOLET, EMERALD, ICE) recolor the whole theme at runtime (UiTheme); glass density slider; reduce motion; full screen; screen shake and damage-number toggles. Preferences live in user://settings.cfg (Settings autoload).
- Settings replaces the Sound panel; in game it adds Save and Exit to Main Menu.

Enemy skills and web music pack (2026-11-26, v0.6):
- Every enemy has a skill; the Null Warden boss sweeps the party, calls two Scrap Drones below 60% HP, and enrages below 30% (reactive skills, SUMMON and SELF_DAMAGE_PCT effects). xp_curve_per_level 66 keeps level 250 at about 7h45m-8h at 1x.
- Music is a separate web pack (music.pck, preset "Web Music") downloaded after boot; first load is about 13.7 MB compressed. CI exports both packs.
- Content: all 8 plates re-rolled without people (art_jobs.json now has background_negative; seeds pinned; clockwork_canyon prompt rewritten). wilds_1 and arcane_1 music re-rolled (seeds 4311, 4511) after an objective pass (quiet intros); nobody has listened to them yet. Tools gained `gen_art.py plates`, `gen_art.py process <id>`, and `gen_music.py candidates`.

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
1. Live-test feedback on the post-launch pass, including a listening pass on wilds_1 and arcane_1.
2. UI art pass follow-ups from my feedback (glass density defaults, scheme set, title copy and game name).
3. More enemy variety: new archetypes and a second boss with its own mechanic (the reactive/summon system supports it). Needs new SDXL sprites.
4. Ascension depth: something new each ascension (a new skill tier, enemy modifiers, or an ascension-only upgrade track). Propose before building.

Report at the end of each milestone in under 300 words: what changed, files touched, exact test output, export or deploy result, open questions, and any conflict with ARCHITECTURE.md.
