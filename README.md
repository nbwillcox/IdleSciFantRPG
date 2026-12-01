# Idle SciFi RPG

An idle sci-fantasy roguelite. Battles run on their own in an FF3-style active time battle system: up to 4 active units on the left, enemies on the right, and rotating sci-fi environments that fade in and out.

**Status:** v1.0. An endless idle roguelite with a title screen and starter pick, 20 recruitable units with skills, 8 enemy types and 2 bosses, permanent upgrades, ascension with Rift Shards and Perks, a holo glass UI with accent schemes, offline progress, records, and save backup. See [ARCHITECTURE.md](ARCHITECTURE.md).

**Play:** https://nbwillcox.github.io/IdleSciFantRPG/ (deployed by GitHub Actions on every push to `main`).

**Art gallery:** https://nbwillcox.github.io/IdleSciFantRPG/gallery/ â€” every hero, enemy, boss, background, and icon in the game, in tabs. Also linked from the title menu and the in-game Settings panel.

## Stack

- Godot 4.7.2 standard build, GDScript only
- Compatibility renderer, 1920x1080 design on desktop; phones and tablets get their own layout
- Web build (single-threaded) for GitHub Pages

## Controls

- **Mouse:** click the top bar (Gear, Upgrades, Ascend, the speeds, Blitz, Records, Settings). Hover a unit or a gear piece for its details.
- **Gear:** each bag piece has EQUIP, a lock that PROTECTS it (bulk sales, auto-sell, and a full bag then leave it alone; selling it by hand asks first), and SELL for that one piece. Hovering a piece lists every stat that would change against what the selected unit wears. Artifacts each carry one of thirteen effects, named on their badge and explained in their tooltip; some build toward critical hits that chain, others toward Bleed; JOURNAL lists the bases and effects found so far. Loot notices in the log say whether a drop is an upgrade and for whom.
- **Guide:** the panel at the bottom right (under the status strip on phones) shows the objective to work on, the next thing to buy, and what the next ascension unlocks. One-time hints appear there; click or tap one to dismiss it.
- **Ascending:** the confirmation lists in plain numbers what you gain, lose, and keep (levels, stages, pieces, protected pieces), and one confirmation ascends once. From the first ascension the Ascension screen's DOCTRINE button offers one permanent choice for the save: Precision (critical hits that chain), Attrition (hits that bleed), or Bastion (a shield at the start of every battle).
- **Time away:** the party fights on at 1x while the game is closed, for up to 8 hours (more with Long Watch). The return summary says how long you were away, whether the cap cut it short, what was earned, and what happened: bosses beaten, artifacts found, pieces sold or thrown away, and whether ascension opened. If the device clock went backward, no time is counted and the save takes the current time.
- **Being here:** the small dot beside the stage is filled while you are playing and a hollow ring when you are away (the window lost focus, the tab is hidden, or ten minutes passed without a key, click, or tap). Your squad fights on either way; the endgame's rifts and events only move while you are here.
- **Saves and achievements:** if the save cannot be read, the game keeps that file under another name and loads the last good copy; the title screen says what happened. A save from a newer version of the game is never loaded or written over. Twelve achievements are kept in the save and listed under Records. Steam achievements and Steam Cloud are not part of this build, and Settings says so.
- **Enemy power:** past stage 250 enemies grow faster the deeper you go, and every ascension makes the next run's enemies a little tougher (the Ascension screen shows by how much; your own bonus always grows faster). A single hit never takes more than a fifth of a boss's health; a held hit reads CAPPED. A save from before this change regroups once at the deepest stage its squad can hold and says so in the log.
- **Speed:** battles start at 1x. 2x unlocks at the first ascension and 4x at the second; Blitz (a 16x rush to the next boss) at the first and Auto blitz at the second. Locked controls stay visible, greyed, and say when they unlock.
- **Manual command:** the MANUAL button in the top bar (M, or the left shoulder button; on phones, MANUAL COMMAND in the pause menu) turns the idle battle into a classic turn-based fight. Each unit waits for your command: Attack, its skill, Defend (half damage until its next turn), Flee (normal waves only: one stage back), or Auto for that turn. Attack and aimed skills move a cursor over the enemies (arrows or d-pad, Confirm, Back; or tap a unit, twice to confirm) and show its health and the damage to expect. ITEM uses a supply (Medkit, Nano-Revive, Overclock Shot, Shield Cell, Purge, Rift Bomb, Focus Scope) for the unit's turn: bosses you beat while playing leave some, and the Gear screen's SUPPLIES button sells them for gold. Automatic play never uses them. SWAP trades the unit for one in your reserve. While manual is on, kills pay 10% more gold, victories 10% more XP, and a boss's drop is one tier better (up to Legendary). Manual plays at 1x, needs you at the game, and drops back to automatic play when you leave; nothing about it is saved. Settings, COMBAT STYLE picks Wait (the fight waits for each command), Active (enemies keep acting while you choose), or Turn-based (nothing moves between turns).
- **Rift Incursions:** about every 25 minutes of play a rift opens for 12 minutes: a tear appears over the field and the guide shows RIFT OPEN with its modifier and the time left. Press it (or MODES in the top bar, O, the right shoulder button, or MODES AND RIFTS in the pause menu), pick a tier, and ENTER: 5 to 8 waves and a boss at your current stage's strength, under the rift's rule (enemies reflect damage, no healing, one unit only, and seven more). Waves and the boss pay Void Cores, kept even if you leave or are thrown out; a clear can also leave a supply or an artifact. Clearing a tier opens the next, up to 10; from tier 5 two rules apply. MODES also holds the reward track: 30 steps of supplies, small permanent bonuses, and three accent colors. Rifts open, count down, and are fought only while you are at the game.
- **The Gauntlet:** in MODES, open from 3 ascensions or 20 different bosses beaten. Every boss back to back, 64 waves in an order of its own each run; each wave is a step stronger and every tenth is a super boss. Your squad's health carries from fight to fight with a small heal, and a fallen unit stays down unless an item brings it back. Waves 10, 20, 30, 40, 50, and 64 pay Void Cores. PAUSE THE RUN puts it down at the start of its wave (leaving the game does the same) and RESUME picks it up. Winning wave 10 opens the trophy shelf (Records, TROPHIES): every boss you have beaten, on a pedestal.
- **Weekly season:** in MODES. Every week (Monday to Sunday, UTC) has one rule set, the same for everyone: a fixed starter, two banned units, and one or two modifiers. START THE SEASON RUN begins a fresh run from stage 1 at 1x with that starter; your main run waits untouched and comes back when you leave. Your score is the deepest stage you reach in 3 hours of play, which you can spread over the week. Stages 25, 50, 75, and 100 pay Void Cores, and 100 also unlocks that week's accent color and a season badge (shown on the title screen). Records, SEASONS lists your best score for the last 12 weeks. Scores stay on this device: there is no online leaderboard.
- **Transcendence:** from 25 ascensions. It resets ascensions and their bonus, Rift Shards, Rift Perks, levels, the stage, and all gear but relics (sold for gold), and pays Star Fragments: one per ascension spent and one per 100 stages of the deepest stage since the last transcendence. Everything else stays, and nothing you unlocked locks again. Each of the first five transcendences also raises Rift Pressure for good. Star Fragments buy stars in the Constellation: 45 permanent stars in five realms (Vanguard, Tempest, Fracture, Hemorrhage, Oracle), each needing the star before it on its path. Open it from ASCEND, CONSTELLATION, or with its own key (T, or Back on a controller; rebindable): it shows your fragments, the star maps, and TRANSCEND, which lists everything in numbers and asks once. Seven stars are keystones: a fifth unit in the squad, a free first command in manual battles, a choice of two modifier sets for each rift, chains on critical hits, Bleed on every hit, runs that start at stage 50, and one change of doctrine per transcendence.
- **Keyboard / controller:** arrows or d-pad move, Enter or A confirms, Esc or B goes back. In battle: I / U / A / R open Gear, Upgrades, Ascension, Records; Esc or Start opens Settings; Page Up / Page Down (RT / LT) step the speed; B (Y) starts or stops a blitz, N (X) toggles auto blitz, M (LB) toggles manual command, O (RB) opens Modes. Every binding can be changed in Settings â†’ Keyboard and Controller.
- **Phone or tablet (web build):** the game lays itself out for the screen, upright or sideways.
  - Upright, the actions (Gear, Upgrades, Ascend, speed, Blitz, Auto) are a dock at the bottom and the log is a one-line ticker above it; tap the ticker to open the full log.
  - Sideways, the actions sit in the top bar.
  - The pause button (top right) opens the pause menu: Resume, Gear, Records, Settings, Keyboard and Controller, Save and Exit. The fight waits while it is open.
  - The speed button steps through the speeds you have unlocked with each tap (2x from the first ascension, 4x from the second); until then it shows a small lock, and a tap tells you when the next speed unlocks.
  - Hold a finger on a unit, a gear row, or a button for its details (what hover shows on desktop).
  - Drag any list to scroll it; a flick keeps it gliding.
  - Settings has Reduce effects (on by default on phones) and Vibration (where the browser can vibrate).
  - Add it to the home screen from the browser's menu to play full screen.

## Run

- Double-click `Play.bat` to run the game from source, or open the folder in Godot 4.7.2 and press Play (main scene `src/scenes/boot.tscn`).
- Tests (run `--import` once on a fresh clone so class names resolve):
  `Godot_v4.7.2-stable_win64_console.exe --headless --path . --import`
  `Godot_v4.7.2-stable_win64_console.exe --headless --path . -s res://tests/run_all.gd`
  To run only some test files, name them after `--`: `... -s res://tests/run_all.gd -- test_save test_trust` (`.gd` may be left off; a name that matches no test file fails the run).
- Web export: `--headless --path . --export-release "Web" build/web/index.html`, then `--headless --path . --export-pack "Web Music" build/web/music.pck` (music loads after boot), copy `web/manifest.webmanifest` into `build/web`, then serve `build/web` with any static server.
- Windows build: `--headless --path . --export-release "Windows Desktop" build/windows/IdleSciFiRPG.exe` (one self-contained exe). CI also attaches it to each workflow run as an artifact.
- Sim cost: `-s res://tools/perf_report.gd` (microseconds per tick).
- Power curve: `-s res://tools/power_curve.gd -- --stages=500,3000 --asc=0,10 --relics=0,6` (a strong party against a wave, a boss, and a super boss; see `docs/power_baseline.md`).
- Balance report: `-s res://tools/balance_report.gd -- --hours=10 --seed=1 --target=250`; try a tuning without editing data with `--set=gold_base=6,regroup_victories=5` (integer fields of `data/balance.tres`).

Dev-only arguments (after `--`):

- Run setup: `--new --seed=N --party=N --stage=N --level=N --gold=N --regroup=N --artifacts=N --ascensions=N --shards=N --perks=id:level,id:level --mythic=<id> --relics=N --transcends=N --fragments=N --stars=id,id|all --blitz --auto-blitz` (`--party=5` with `--stars=v_fifth_seat` fields five; `--blitz` starts a blitz rush at once and needs `--ascensions=1` or more; `--auto-blitz` turns auto blitz on and needs `--ascensions=2` or more). Any of them skips the title and starts a new run shaped by them.
- View only: `--open=Gear|Recruit|Ascension|Settings` (skips the title and opens that panel), `--offline=SECONDS` (plays that much time away when the battle starts), `--env=<id> --weather=N --tod=N`, `--title=starters|settings` (opens that title-screen view), `--scheme=VIOLET` (previews an accent scheme), `--nav=wake,down,right,accept,cancel` (presses those keys after start-up, for keyboard focus checks), `--layout=mobile|desktop` (forces the phone or desktop layout; the web build also reads `?layout=`).
- Power curve: `-s res://tools/power_curve.gd -- --stages=500,3000 --asc=0,10 --relics=0,6` (a strong party against a wave, a boss, and a super boss; see `docs/power_baseline.md`).
- Balance report: `--start=<unit id>` picks the first unit.

**A dev run never touches your save.** A launch with any argument after `--` that starts with `--` is a dev run, whether the argument is one of the above, a mistyped one, or one the game does not know. Your save and the copies beside it are not read, copied, backed up, or written, and the settings file is read but never written, so nothing a dev run changes (volumes, the scheme, key bindings) is kept. Without `--save=`, saving is off and the run is a fresh one: the run-setup arguments and `--open=` go straight to a battle, and the others open the title screen with no Continue.

- `--save=user://probe_<name>/save.json` gives a dev run a save of its own. Saving stays on, in that file, with its temp file, good copy, and migration backups beside it. Only a `.json` path under `user://probe_` is accepted. Anything else (your save, an absolute path, `res://`, a path with `..`) is refused: the game prints why and quits with exit code 1 before any save is read. When a save is at that path the run loads it (Continue on the title, or at once with `--open=` or a run-setup argument). Run-setup arguments then shape only a new run: the first one on that path, or one started over with `--new`, which erases the save there. A new run is written at once.
- `--save-from=res://tests/fixtures/save_v1_rich.json` (only with `--save=`, only a `.json` file of the project) is copied to the probe path first when no save is there yet, so an old save goes through the real load, migration, and backup. Example: `-- --save=user://probe_check/save.json --save-from=res://tests/fixtures/save_v1_rich.json --open=Gear`.
- Delete the `probe_*` folders from the user data folder (`%APPDATA%/Godot/app_userdata/Idle SciFi RPG`) when you are done.
- The arguments only count after the `--` separator. Without it Godot takes them as its own, the game never sees them, and the launch is an ordinary one on your save.

## Content pipeline

- Art: `python tools/comfy/gen_art.py generate|process|sheet` (SDXL 1.0 base + RealESRGAN through the local ComfyUI; prompts and seeds in `tools/comfy/art_jobs.json`). Re-roll a plate with `plates <env id> --seeds=1,2,3`, which renders candidates and a review sheet into `build/raw_art`.
- Music: `python tools/comfy/gen_music.py generate`, then `encode` with ComfyUI's Python (ACE-Step 1.5; `tools/comfy/music_jobs.json`). Re-roll a track with `candidates <track id> --seeds=1,2,3`.
- Render one kind of job at a time: SDXL and ACE-Step do not fit in 12 GB of VRAM together, and an interleaved queue swaps models on every job.
- Sound effects: `-s res://tools/gen_sfx.gd` (synthesized in code; `-- --only=gunshot,slash` renders a few). After `--import`, `-s res://tools/gen_sfx.gd -- --reel` writes `build/sfx_preview/sfx_preview.wav` (every sound, rapid-fire repeats, and a real fight) with cue times in `sfx_preview.txt`.
- Theme: `python tools/gen_theme.py src/ui/theme.tres`.
- Game icon and boot splash: `python tools/gen_brand.py` (writes `assets/brand/game_icon.png` and `splash_screen.png`).
- Art gallery: `-s res://tools/gen_gallery.gd -- --out=build/web/gallery` (CI runs it on every deploy). Any image added under `assets/` joins the gallery automatically: art a unit, enemy, or environment uses takes its in-game name and text, and other images go to their folder's tab.

## License

All rights reserved. No license is granted for use, copying, modification, or distribution, commercial or personal. See [LICENSE](LICENSE). Third-party fonts keep their own licenses; see [THIRD_PARTY.md](THIRD_PARTY.md).
