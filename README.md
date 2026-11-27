# Idle SciFi RPG

An idle sci-fantasy roguelite. Battles run on their own in an FF3-style active time battle system: up to 4 active units on the left, enemies on the right, and rotating sci-fi environments that fade in and out.

**Status:** playable v0.5 (milestones M0-M12): title screen, starter pick, holo glass UI with accent schemes, settings. See [ARCHITECTURE.md](ARCHITECTURE.md).

**Play:** https://nbwillcox.github.io/IdleSciFantRPG/ (deployed by GitHub Actions on every push to `main`).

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
- Balance report: `-s res://tools/balance_report.gd -- --hours=10 --seed=1 --target=250`; try a tuning without editing data with `--set=gold_base=6,regroup_victories=5` (integer fields of `data/balance.tres`).

Dev-only arguments (after `--`): `--new --seed=N --party=N --stage=N --level=N --gold=N --offline=SECONDS --open=Gear|Recruit|Ascension|Settings --env=<id> --weather=N --tod=N`. Any run-setup argument (or `--open=`) skips the title and starts a fresh run with saving turned off. `--title=starters|settings` opens that title-screen view; `--scheme=VIOLET` previews an accent scheme without saving it. Balance report: `--start=<unit id>` picks the first unit.

## Content pipeline

- Art: `python tools/comfy/gen_art.py generate|process|sheet` (SDXL 1.0 base + RealESRGAN through the local ComfyUI; prompts and seeds in `tools/comfy/art_jobs.json`). Re-roll a plate with `plates <env id> --seeds=1,2,3`, which renders candidates and a review sheet into `build/raw_art`.
- Music: `python tools/comfy/gen_music.py generate`, then `encode` with ComfyUI's Python (ACE-Step 1.5; `tools/comfy/music_jobs.json`). Re-roll a track with `candidates <track id> --seeds=1,2,3`.
- Render one kind of job at a time: SDXL and ACE-Step do not fit in 12 GB of VRAM together, and an interleaved queue swaps models on every job.
- Sound effects: `-s res://tools/gen_sfx.gd` (synthesized in code).
- Theme: `python tools/gen_theme.py src/ui/theme.tres`.

## License

All rights reserved. No license is granted for use, copying, modification, or distribution, commercial or personal. See [LICENSE](LICENSE). Third-party fonts keep their own licenses; see [THIRD_PARTY.md](THIRD_PARTY.md).
