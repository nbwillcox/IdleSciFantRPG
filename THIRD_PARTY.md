# Third-party notices

Everything in this repository is all rights reserved (see LICENSE) except the items below, which keep their own licenses.

## Fonts

| Font | Files | License | Source |
|---|---|---|---|
| Orbitron (Reserved Font Name "Orbitron"), Copyright 2018 The Orbitron Project Authors | `src/ui/fonts/orbitron/Orbitron-Variable.ttf` | SIL Open Font License 1.1 (`src/ui/fonts/orbitron/OFL.txt`) | github.com/google/fonts, `ofl/orbitron` |
| Rajdhani, Copyright (c) 2014 Indian Type Foundry | `src/ui/fonts/rajdhani/Rajdhani-{Medium,SemiBold,Bold}.ttf` | SIL Open Font License 1.1 (`src/ui/fonts/rajdhani/OFL.txt`) | github.com/google/fonts, `ofl/rajdhani` |

The fonts are unmodified. The Orbitron file was renamed from `Orbitron[wght].ttf`.

## Generated assets and the models behind them

Sprites, background plates, and music were generated locally; no third-party art or audio is included. The models used:

| Model | Used for | License |
|---|---|---|
| Stability AI SDXL 1.0 base (`sd_xl_base_1.0.safetensors`) | Sprites and background plates | CreativeML Open RAIL++-M |
| xinntao Real-ESRGAN x4plus (`RealESRGAN_x4plus.pth`) | Upscaling background plates | BSD-3-Clause |
| ACE-Step 1.5 turbo all-in-one (`ace_step_1.5_turbo_aio.safetensors`, Comfy-Org) | Music | See the ACE-Step 1.5 model card |

Sound effects are synthesized in code by `tools/gen_sfx.gd`. Prompts, seeds, and workflow settings are in `tools/comfy/`.
