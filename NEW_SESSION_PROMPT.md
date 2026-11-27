PROJECT: Idle SciFi RPG (post-1.0 polish)

You are continuing an endless idle roguelite built in Godot 4.7.2 with GDScript. Project folder: K:\Idle SciFi RPG. Repo: https://github.com/nbwillcox/IdleSciFantRPG (public, branch `main`). Live build: https://nbwillcox.github.io/IdleSciFantRPG/ (GitHub Actions tests, exports, and deploys on every push to `main`).

Read ARCHITECTURE.md (v1.0, the design source of truth), README.md, and THIRD_PARTY.md first. If this prompt and ARCHITECTURE.md disagree, stop and ask me.

This is a hobby project, not a AAA studio. Prefer small, fun, visible improvements over big new systems. Keep the game light and fast.

## Where things stand (1.0 shipped 2026-11-26)
1.0 is live on Pages, and the Windows exe is a CI artifact (IdleSciFantasy-windows). ARCHITECTURE.md section 21 logs every change since v0.2.
- Flow: title screen (Continue, New Game with a pick of 4 random starters, Settings, Credits, Quit on desktop) -> battle. Settings -> Save and Exit returns to the title.
- Sim (src/core): FF-style ATB, 20 units (channels MELEE / RANGED / CASTER; flavors GUN_MAGIC, MAGITEK, MAGICAL_ENGINEERING, STEAMPUNK), skills, 8 stage-gated enemy types, 2 alternating bosses (Null Warden, Clockwork Colossus), regroup, loot with six rarities and junk selling, gold upgrades, ascension with Rift Shards and six Rift Perks, lifetime records, offline catch-up.
- UI: holo glass menus, five accent schemes, hand-drawn SVG icons, branded web loader.
- Balance: level 250 at ~7h45m-8h20m at 1x without ascending. Sim cost 23-61 us per tick.
- Tests: 145 headless tests, all passing.
- Tools: balance_report.gd, perf_report.gd, gen_art.py, gen_music.py, gen_sfx.gd, gen_theme.py.
- Settled: "Idle SciFi RPG" is the working name (project.godot already uses it). Music is accepted as is.

## Hard constraints (unchanged)
- Godot 4.7.2 standard build, GDScript only, static typing everywhere (untyped declarations are errors), Compatibility renderer, single-threaded web export.
- Editor: K:\Godot\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64.exe; use the _console.exe beside it for headless runs. Never use the mono build.
- src/core: no Nodes, no wall-clock time, no file I/O, integer math only, no tunable numeric literals. Audio and visuals must never change sim results.
- Colors only from src/ui/theme.tres (tokens in ARCHITECTURE.md sections 3 and 12).
- Ask before adding third-party code, assets, sounds, or models, and before downloading anything. The repo is all rights reserved.
- ComfyUI and model work stay on K:. Do not write to C:\Users\nicho\Documents\ComfyUI. Use only local ComfyUI nodes, never the paid API nodes.
- Commit and push only when I ask. Pushing to main deploys the live site.
- My desktop save and the localhost:8060 browser save are real play; never erase them.

## How to work
- After adding any class_name script or new asset, run `--headless --path . --import` before tests.
- Tests: `Godot_v4.7.2-stable_win64_console.exe --headless --path "K:\Idle SciFi RPG" -s res://tests/run_all.gd` (exit 0 = pass). The runner disables saves and audio playback.
- Visual checks: `--path . --resolution 1920x1080 --fixed-fps 10 --write-movie <scratch>/f.png --quit-after N -- --party=4 --stage=N --level=N --open=Gear`. Dev arguments start a fresh run with saving off.
- Web check: export to build/web, serve with `.claude/launch.json` ("web-build", port 8060), keep the browser pane visible, and force `fetch(url, {cache:'reload'})` on index.pck/wasm/js after re-exporting or the browser runs a stale build.
- Play.bat in the project root launches the desktop game.
- Work in a do, verify, test loop. Add a headless test for every rule you add or change. Keep changes small and reviewable. Log each change in ARCHITECTURE.md section 21.

## Next work
Start with 1. For 2 and 3, propose an order and confirm with me before starting.

### 1. Audio pass (sound effects)
Music is fine. The sound effects need work: gunshots should sound like gunshots, slashes like slashes, spells like spells.
- Today: tools/gen_sfx.gd synthesizes 16 WAVs at 22,050 Hz from note lists (sine, square, noise, saw, linear pitch slides). src/autoload/audio.gd plays one generic `hit` for every HIT event, whoever attacks. It plays one `skill` for every skill, and HEAL and SHIELD share `heal`. Sounds are listed in data/audio.tres (AudioCatalog.sfx).
- Goal: attack sounds by attacker. RANGED gets a gunshot (sharp crack, low thump, short tail), MELEE gets a slash (swept-noise whoosh plus a metal ring or impact), and CASTER gets a spell (shimmer, bell or FM tones, rising sweep). Enemies and bosses can share these or have their own grunts and impacts. Give skills, shields, summons, and enrage their own sounds where it helps.
- HIT events carry KEY_SRC (combatant index) and FLAG_ENEMY. Audio can look up the attacker's channel, and flavor if useful, from the event plus the battle roster. Do not touch sim logic for this.
- Suggested approach: upgrade gen_sfx.gd with filters (low, high, and band pass), FM, exponential pitch and amp envelopes, layered transients, a little saturation, and a short reverb tail. Render 2-3 variants per attack sound and add a small random pitch or volume spread at playback so rapid combat doesn't sound repetitive. Check the SFX bus mix (levels against music, a limiter, voice caps) so heavy fights don't clip. Bump the sample rate if it helps the crack and shimmer.
- If code synthesis can't get there, propose options (for example a local sound-generation model) and ask before downloading anything.
- Verify: render a preview reel (all sounds back to back, one file in the project folder) for me to listen to before wiring them in. Add tests that every channel maps to an existing sound, every catalog sound loads, peaks stay under the limit, and lengths stay within bounds. Confirm the web build still plays them.

### 2. Small polish batch
- Displayed name: the title screen and web loader show "IDLE / SCIFANTASY", the credits say "IDLE SCIFANTASY", and the Windows exe is "Idle SciFantasy". Align these to "Idle SciFi RPG", and keep or drop the tagline "An endless rift roguelite" (ask).
- Hit feedback to match the new audio: per-channel hit flashes or sparks, a boss intro card, and optional light screen shake (setting, off by default).
- Keyboard and controller navigation for menus (focus order, gamepad confirm and back).
- Phone and tablet browsers: check touch and small-screen layout on the web build. Fix anything broken; no full mobile redesign.
- Web load size (~14 MB first load): try lighter plate compression and lazy-loading plates.

### 3. Ideas backlog (confirm before starting any)
- More bosses (a third boss in the rotation, or a rarer milestone boss).
- Achievements built on the existing lifetime records, with small rewards or cosmetic accent schemes.
- A third music track per environment family (each has two today).
- QoL: auto-sell junk toggle, gear compare on hover, a "what's new" note on the title screen.
- Publish the Windows exe as a GitHub Release when a version tag is pushed.

Report at the end of each milestone in under 300 words: what changed, files touched, exact test output, export or deploy result, open questions, and any conflict with ARCHITECTURE.md.
