"""Cuts the mythic bosses and their relic icons from the paintings in art/mythic.

source_N.webp are the user's paintings (transparent background, 1254 x 1254), never modified.
<id>.webp are the generated ones (tools/mythic/gen_mythic_art.py: SDXL, keyed, seeds and picks
in tools/comfy/art_jobs.json).
Writes assets/sprites/mythic/<id>.webp (battle sprites, facing right like every boss
sprite), assets/gear/<relic id>.png (256 x 256 icons cropped from the painting) and
art/mythic/contact_sheet.png for review. Run with the system Python (PIL, numpy):
    python tools/mythic/cut_mythic.py
"""
import io
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SPRITE_HEIGHT = 640
PAD = 0.03
ICON = 256

# id, source, flip (mirror so the art faces right), relic crops: (relic id, box x0 y0 x1 y1 in source px)
MYTHICS = [
    ("varkhul", "art/mythic/source_1.webp", True, [
        ("stormantler_glaive", (500, 30, 880, 470)),
        ("tempest_mane_mantle", (110, 260, 600, 760)),
        ("broken_fetter", (540, 790, 790, 1040)),
    ]),
    ("pyrathrax", "art/mythic/source_2.webp", True, [
        ("cataclysm_talon", (470, 920, 830, 1250)),
        ("rubyheart_aegis", (320, 540, 720, 920)),
        ("emberwing_pinion", (730, 20, 1250, 600)),
    ]),
    ("thalassor", "art/mythic/thalassor.webp", False, [
        ("armada_keel", (770, 150, 1100, 445)),
    ]),
    ("horolyth", "art/mythic/horolyth.webp", False, [
        ("mainspring_halo", (455, 270, 615, 480)),
    ]),
    ("myxara", "art/mythic/myxara.webp", True, [
        ("lantern_shroud", (395, 70, 920, 435)),
    ]),
    ("syzygy", "art/mythic/syzygy.webp", False, [
        ("eclipse_gauntlet", (110, 480, 262, 815)),
    ]),
]


def trimmed(img: Image.Image) -> Image.Image:
    alpha = np.array(img)[:, :, 3]
    ys, xs = np.nonzero(alpha > 8)
    return img.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))


def fit(img: Image.Image, side: int, pad: float) -> Image.Image:
    inner = round(side * (1.0 - 2.0 * pad))
    scale = inner / max(img.size)
    size = (max(1, round(img.width * scale)), max(1, round(img.height * scale)))
    small = img.convert("RGBa").resize(size, Image.Resampling.LANCZOS).convert("RGBA")
    return small


def sprite(src: Image.Image, flip: bool) -> Image.Image:
    img = trimmed(src)
    if flip:
        img = img.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    small = fit(img, SPRITE_HEIGHT, PAD)
    pad = round(SPRITE_HEIGHT * PAD)
    canvas = Image.new("RGBA", (small.width + 2 * pad, small.height + 2 * pad), (0, 0, 0, 0))
    canvas.paste(small, (pad, pad))
    return canvas


def icon(src: Image.Image, box: tuple) -> Image.Image:
    part = trimmed(src.crop(box))
    small = fit(part, ICON, 0.04)
    canvas = Image.new("RGBA", (ICON, ICON), (0, 0, 0, 0))
    canvas.paste(small, ((ICON - small.width) // 2, (ICON - small.height) // 2))
    return canvas


def main() -> int:
    os.makedirs(os.path.join(ROOT, "assets/sprites/mythic"), exist_ok=True)
    tiles = []
    for mythic_id, source, flip, relics in MYTHICS:
        src = Image.open(os.path.join(ROOT, source)).convert("RGBA")
        art = sprite(src, flip)
        buf = io.BytesIO()
        art.save(buf, "WEBP", quality=92, method=4)
        with open(os.path.join(ROOT, "assets/sprites/mythic", mythic_id + ".webp"), "wb") as f:
            f.write(buf.getvalue())
        tiles.append(art)
        for relic_id, box in relics:
            pic = icon(src, box)
            pic.save(os.path.join(ROOT, "assets/gear", relic_id + ".png"), optimize=True)
            tiles.append(pic)
    width = sum(t.width for t in tiles) + 10 * len(tiles)
    sheet = Image.new("RGBA", (width, SPRITE_HEIGHT + 20), (40, 36, 48, 255))
    x = 5
    for t in tiles:
        sheet.alpha_composite(t, (x, 10))
        x += t.width + 10
    sheet.save(os.path.join(ROOT, "art/mythic/contact_sheet.png"))
    print("wrote", len(tiles), "images")
    return 0


if __name__ == "__main__":
    sys.exit(main())
