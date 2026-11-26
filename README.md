# Idle SciFi RPG

An idle sci-fantasy roguelite. Battles run on their own in an FF3-style active time battle system: up to 4 active units on the left, enemies on the right, and rotating sci-fi environments that fade in and out.

**Status:** playable v0.1 (milestones M0-M10). See [ARCHITECTURE.md](ARCHITECTURE.md).

**Play:** https://nbwillcox.github.io/IdleSciFantRPG/ (deployed by GitHub Actions on every push to `main`).

## Stack

- Godot 4.7.2 standard build, GDScript only
- Compatibility renderer, 1920x1080 design
- Web build (single-threaded) for GitHub Pages

## Run

- Open the folder in Godot 4.7.2 and press Play (main scene `src/scenes/boot.tscn`).
- Tests (run `--import` once on a fresh clone so class names resolve):
  `Godot_v4.7.2-stable_win64_console.exe --headless --path . --import`
  `Godot_v4.7.2-stable_win64_console.exe --headless --path . -s res://tests/run_all.gd`
- Web export: `--headless --path . --export-release "Web" build/web/index.html`, then serve `build/web` with any static server.
- Balance report: `-s res://tools/balance_report.gd -- --hours=10 --seed=1 --target=250`

Dev-only arguments (after `--`): `--new --seed=N --party=N --stage=N --level=N --gold=N --offline=SECONDS --open=Gear|Recruit|Ascension|Sound --env=<id> --weather=N --tod=N`. Any run-setup argument starts a fresh run with saving turned off.

## Content pipeline

- Art: `python tools/comfy/gen_art.py generate|process|sheet` (SDXL 1.0 base + RealESRGAN through the local ComfyUI; prompts and seeds in `tools/comfy/art_jobs.json`).
- Music: `python tools/comfy/gen_music.py generate`, then `encode` with ComfyUI's Python (ACE-Step 1.5; `tools/comfy/music_jobs.json`).
- Sound effects: `-s res://tools/gen_sfx.gd` (synthesized in code).
- Theme: `python tools/gen_theme.py src/ui/theme.tres`.

## License

All rights reserved. No license is granted for use, copying, modification, or distribution, commercial or personal. See [LICENSE](LICENSE). Third-party fonts keep their own licenses; see [THIRD_PARTY.md](THIRD_PARTY.md).
