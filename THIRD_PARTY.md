# Third-party notices

Everything in this repository is all rights reserved (see LICENSE) except the items below, which keep their own licenses.

## Godot Engine

The game is built with the Godot Engine 4.7.2 (MIT license):

> Copyright (c) 2014-present Godot Engine contributors. Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.
> Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions: The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED.

The engine's full license text, including its third-party components, is shown in game under Title → Credits (from `Engine.get_license_text()`).

## Fonts

| Font | Files | License | Source |
|---|---|---|---|
| Orbitron (Reserved Font Name "Orbitron"), Copyright 2018 The Orbitron Project Authors | `src/ui/fonts/orbitron/Orbitron-Variable.ttf` | SIL Open Font License 1.1 (`src/ui/fonts/orbitron/OFL.txt`) | github.com/google/fonts, `ofl/orbitron` |
| Rajdhani, Copyright (c) 2014 Indian Type Foundry | `src/ui/fonts/rajdhani/Rajdhani-{Medium,SemiBold,Bold}.ttf` | SIL Open Font License 1.1 (`src/ui/fonts/rajdhani/OFL.txt`) | github.com/google/fonts, `ofl/rajdhani` |

The fonts are unmodified. The Orbitron file was renamed from `Orbitron[wght].ttf`. The art gallery page (`/gallery/` on the live site) serves the same files with their `OFL.txt` beside them.

## Generated assets and the models behind them

Sprites, background plates, and music were generated locally; no third-party art or audio is included. The models used:

| Model | Used for | License |
|---|---|---|
| Stability AI SDXL 1.0 base (`sd_xl_base_1.0.safetensors`) | Sprites and background plates | CreativeML Open RAIL++-M |
| xinntao Real-ESRGAN x4plus (`RealESRGAN_x4plus.pth`) | Upscaling background plates | BSD-3-Clause |
| ACE-Step 1.5 turbo all-in-one (`ace_step_1.5_turbo_aio.safetensors`, Comfy-Org) | Music | See the ACE-Step 1.5 model card |

Sound effects are synthesized in code by `tools/gen_sfx.gd`. The game icon and splash screen are drawn in code by `tools/gen_brand.py` with the fonts above. Prompts, seeds, and workflow settings are in `tools/comfy/`.
