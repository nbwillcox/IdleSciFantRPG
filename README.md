# Idle SciFi RPG

An idle sci-fantasy roguelite. Battles run on their own in an FF3-style active time battle system: up to 4 active units on the left, enemies on the right, and rotating sci-fi environments that fade in and out.

**Status:** v1.0. An endless idle roguelite with a title screen and starter pick, 20 recruitable units with skills, 8 enemy types and 2 bosses, permanent upgrades, ascension with Rift Shards and Perks, a holo glass UI with accent schemes, offline progress, records, and save backup. See [ARCHITECTURE.md](ARCHITECTURE.md).

**Play:** https://nbwillcox.github.io/IdleSciFantRPG/ (deployed by GitHub Actions on every push to `main`).

**Art gallery:** https://nbwillcox.github.io/IdleSciFantRPG/gallery/ — every hero, enemy, boss, background, and icon in the game, in tabs. Also linked from the title menu and the in-game Settings panel.

## Stack

- Godot 4.7.2 standard build, GDScript only
- Compatibility renderer, 1920x1080 design
- Web build (single-threaded) for GitHub Pages

## Run

- Double-click `Play.bat` to run the game from source, or open the folder in Godot 4.7.2 and press Play (main scene `src/scenes/boot.tscn`).
- Tests (run `--import` once on a fresh clone so class names resolve):
  `Godot_v4.7.2-stable_win64_console.exe --headless --path . --import`
  `Godot_v4.7.2-stable_win64_console.exe --headless --path . -s res://tests/run_all.gd`
- Web export: `--headless --path . --export-release "Web" build/web/index.html`, then `--headless --path . --export-pack "Web Music" build/web/music.pck` (music loads after boot), then serve `build/web` with any static server.
- Windows build: `--headless --path . --export-release "Windows Desktop" build/windows/IdleSciFiRPG.exe` (one self-contained exe). CI also attaches it to each workflow run as an artifact.
- Sim cost: `-s res://tools/perf_report.gd` (microseconds per tick).
- Balance report: `-s res://tools/balance_report.gd -- --hours=10 --seed=1 --target=250`; try a tuning without editing data with `--set=gold_base=6,regroup_victories=5` (integer fields of `data/balance.tres`).

Dev-only arguments (after `--`): `--new --seed=N --party=N --stage=N --level=N --gold=N --ascensions=N --blitz --auto-blitz --offline=SECONDS --open=Gear|Recruit|Ascension|Settings --env=<id> --weather=N --tod=N` (`--blitz` starts a blitz rush at once and needs `--ascensions=1` or more; `--auto-blitz` turns auto blitz on and needs `--ascensions=2` or more). Any run-setup argument (or `--open=`) skips the title and starts a fresh run with saving turned off. `--title=starters|settings` opens that title-screen view; `--scheme=VIOLET` previews an accent scheme without saving it. `--nav=wake,down,right,accept,cancel` presses those keys after start-up (keyboard focus checks). Balance report: `--start=<unit id>` picks the first unit.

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
