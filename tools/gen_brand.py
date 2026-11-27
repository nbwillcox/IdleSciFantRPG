"""Brand art for Idle SciFi RPG (ARCHITECTURE.md section 18): the game icon and the boot splash.

    python tools/gen_brand.py            # writes assets/brand/game_icon.png and assets/brand/splash_screen.png

The icon is a rift crystal (cyan half, magenta half: sci-fi and fantasy) inside a glowing hex on a
dark tile. The splash repeats the web loader (web/shell.html): corner brackets, IDLE, SCIFI RPG,
and the tagline, with the icon beside the name. Colors are the theme tokens (section 12); type is
the game's own Orbitron and Rajdhani. Drawn at 4x and scaled down for clean edges.
"""

import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "brand")
ORBITRON = os.path.join(ROOT, "src", "ui", "fonts", "orbitron", "Orbitron-Variable.ttf")
RAJDHANI_SEMIBOLD = os.path.join(ROOT, "src", "ui", "fonts", "rajdhani", "Rajdhani-SemiBold.ttf")

INK = (11, 15, 30)
PANEL = (20, 27, 51)
DEEP = (22, 34, 74)  # #16224A, the loader's glow
TEXT = (255, 255, 255)
TEXT_2 = (201, 214, 255)
CYAN = (0, 240, 255)
MAGENTA = (255, 46, 154)

KICKER = "IDLE"
TITLE = "SCIFI RPG"
TAGLINE = "AN ENDLESS RIFT ROGUELITE"

ICON_PX = 512  # twice the largest exe icon size; Godot writes it as the web favicon as is
SPLASH_W, SPLASH_H = 1920, 1080
SS = 4  # supersampling factor


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(len(a)))


def radial(size, center, radius, inner, outer, stop=1.0):
    """RGB image: inner color at center fading to outer at `stop` x radius (ellipse via radius pair)."""
    w, h = size
    small = (max(1, w // 8), max(1, h // 8))
    img = Image.new("RGB", small)
    px = img.load()
    cx, cy = center[0] / 8, center[1] / 8
    rx, ry = radius[0] / 8, radius[1] / 8
    for y in range(small[1]):
        for x in range(small[0]):
            d = math.hypot((x - cx) / rx, (y - cy) / ry) / stop
            px[x, y] = lerp(inner, outer, min(1.0, d))
    return img.resize(size, Image.BICUBIC)


def vertical(size, top, bottom, start=0.0):
    w, h = size
    img = Image.new("RGB", (1, h))
    for y in range(h):
        t = max(0.0, (y / max(1, h - 1) - start) / max(1e-6, 1.0 - start))
        img.putpixel((0, y), lerp(top, bottom, t))
    return img.resize(size)


def glow(layer, radius, strength):
    """Blurred copy of an RGBA layer's light, for a soft halo under it."""
    halo = layer.filter(ImageFilter.GaussianBlur(radius))
    if strength != 1.0:
        alpha = halo.getchannel("A").point(lambda a: int(min(255, a * strength)))
        halo.putalpha(alpha)
    return halo


def _union(a, b):
    out = a.copy()
    out.paste(255, (0, 0), b)
    return out


def hex_points(cx, cy, r):
    return [(cx + r * math.sin(math.radians(a)), cy - r * math.cos(math.radians(a))) for a in range(0, 360, 60)]


# ---------- Icon ----------

def draw_icon(px, ss=SS):
    """The icon at `px` square (RGBA, transparent corners), drawn at `ss` x and scaled down."""
    n = px * ss
    c = n / 2
    tile = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    inset = n * 0.04
    corner = n * 0.2
    mask = Image.new("L", (n, n), 0)
    ImageDraw.Draw(mask).rounded_rectangle((inset, inset, n - inset, n - inset), corner, fill=255)
    fill = radial((n, n), (c, n * 0.42), (n * 0.62, n * 0.62), (34, 52, 112), INK)
    tile.paste(fill, (0, 0), mask)
    # Rim.
    ImageDraw.Draw(tile).rounded_rectangle((inset, inset, n - inset, n - inset), corner,
                                           outline=TEXT_2 + (38,), width=int(n * 0.008))

    art = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)
    # Hex frame.
    hex_r = n * 0.335
    stroke = int(n * 0.062)
    pts = hex_points(c, c, hex_r)
    # Start and end mid-edge so every corner gets a proper joint.
    mid = ((pts[-1][0] + pts[0][0]) / 2, (pts[-1][1] + pts[0][1]) / 2)
    d.line([mid] + pts + [mid], fill=CYAN + (255,), width=stroke, joint="curve")
    # Rift crystal: a tall diamond split down the middle.
    top, bottom = (c, c - n * 0.235), (c, c + n * 0.235)
    left, right = (c - n * 0.135, c), (c + n * 0.135, c)
    crystal = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    left_mask = Image.new("L", (n, n), 0)
    ImageDraw.Draw(left_mask).polygon([top, left, bottom], fill=255)
    right_mask = Image.new("L", (n, n), 0)
    ImageDraw.Draw(right_mask).polygon([top, right, bottom], fill=255)
    crystal.paste(vertical((n, n), (190, 255, 255), CYAN), (0, 0), left_mask)
    crystal.paste(vertical((n, n), (255, 160, 210), MAGENTA), (0, 0), right_mask)
    # Bright seam: the rift, kept inside the crystal's tips.
    seam = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    ImageDraw.Draw(seam).line([top, bottom], fill=TEXT + (255,), width=int(n * 0.014))
    crystal.alpha_composite(Image.composite(seam, Image.new("RGBA", (n, n)), _union(left_mask, right_mask)))
    art.alpha_composite(crystal)

    out = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    out.alpha_composite(tile)
    out.alpha_composite(Image.composite(glow(art, n * 0.03, 1.6), Image.new("RGBA", (n, n)), mask))
    out.alpha_composite(art)
    return out.resize((px, px), Image.LANCZOS)


# ---------- Splash ----------

def font(path, size, weight=None):
    f = ImageFont.truetype(path, size)
    if weight is not None:
        try:
            f.set_variation_by_axes([weight])
        except (OSError, AttributeError):
            pass
    return f


def tracked_width(text, f, tracking):
    return sum(f.getlength(ch) for ch in text) + tracking * (len(text) - 1)


def draw_tracked(mask, xy, text, f, tracking):
    d = ImageDraw.Draw(mask)
    x, y = xy
    for ch in text:
        d.text((x, y), ch, font=f, fill=255)
        x += f.getlength(ch) + tracking


def text_layer(size, xy, text, f, tracking, color, top_color=None):
    """RGBA layer with `text`; a vertical gradient from top_color to color when top_color is set."""
    mask = Image.new("L", size, 0)
    draw_tracked(mask, xy, text, f, tracking)
    box = mask.getbbox()
    if top_color is None:
        fill = Image.new("RGB", size, color)
    else:
        fill = Image.new("RGB", size, color)
        if box:
            h = box[3] - box[1]
            grad = vertical((size[0], h), top_color, color, start=0.3)
            fill.paste(grad, (0, box[1]))
    layer = Image.new("RGBA", size, (0, 0, 0, 0))
    layer.paste(fill, (0, 0), mask)
    return layer


def draw_splash():
    w, h = SPLASH_W * SS, SPLASH_H * SS
    base = radial((w, h), (w * 0.5, h * 0.58), (w * 0.62, h * 0.78), DEEP, INK, stop=0.7).convert("RGBA")
    lines = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lines)
    for y in range(0, h, 3 * SS):
        ld.line((0, y, w, y), fill=CYAN + (9,), width=SS)
    base.alpha_composite(lines)

    kicker_f = font(ORBITRON, 30 * SS, 700)
    title_f = font(ORBITRON, 128 * SS, 800)
    tag_f = font(RAJDHANI_SEMIBOLD, 30 * SS)
    kicker_track, title_track, tag_track = 0.35 * 30 * SS, 0.06 * 128 * SS, 0.2 * 30 * SS

    icon_px = 236
    gap = 56 * SS
    title_w = tracked_width(TITLE, title_f, title_track)
    tag_w = tracked_width(TAGLINE, tag_f, tag_track)
    text_w = max(title_w, tag_w)
    block_w = icon_px * SS + gap + text_w
    x0 = (w - block_w) / 2
    tx = x0 + icon_px * SS + gap
    cy = h / 2

    # Text column: kicker, title, rule, tagline.
    title_top = cy - 92 * SS
    layers = []
    layers.append(text_layer((w, h), (tx, title_top - 62 * SS), KICKER, kicker_f, kicker_track, CYAN))
    title = text_layer((w, h), (tx, title_top), TITLE, title_f, title_track, CYAN, top_color=TEXT)
    layers.append(glow(title, 22 * SS, 0.45))
    layers.append(title)
    rule_y = cy + 82 * SS
    rule = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(rule).rectangle((tx, rule_y, tx + text_w, rule_y + 2 * SS), fill=TEXT_2 + (46,))
    ImageDraw.Draw(rule).rectangle((tx, rule_y, tx + text_w * 0.28, rule_y + 2 * SS), fill=CYAN + (255,))
    layers.append(glow(rule, 8 * SS, 0.8))
    layers.append(rule)
    layers.append(text_layer((w, h), (tx, rule_y + 26 * SS), TAGLINE, tag_f, tag_track, TEXT_2))
    for layer in layers:
        base.alpha_composite(layer)

    # Icon beside the name.
    icon = draw_icon(icon_px * SS, ss=1)
    base.alpha_composite(icon, (int(x0), int(cy - icon_px * SS / 2)))

    # Corner brackets around the block, as in the loader.
    pad_x = 88 * SS
    left, right = x0 - pad_x, x0 + block_w + pad_x
    top, bottom = cy - 190 * SS, cy + 190 * SS
    arm, wid = 34 * SS, 3 * SS
    frame = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fd = ImageDraw.Draw(frame)
    for (x, y, dx, dy) in [(left, top, 1, 1), (right, top, -1, 1), (left, bottom, 1, -1), (right, bottom, -1, -1)]:
        fd.line([(x, y + dy * arm), (x, y), (x + dx * arm, y)], fill=CYAN + (255,), width=wid, joint="curve")
    base.alpha_composite(glow(frame, 6 * SS, 0.9))
    base.alpha_composite(frame)
    return base.resize((SPLASH_W, SPLASH_H), Image.LANCZOS).convert("RGB")


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    icon_path = os.path.join(OUT_DIR, "game_icon.png")
    splash_path = os.path.join(OUT_DIR, "splash_screen.png")
    draw_icon(ICON_PX).save(icon_path, optimize=True)
    draw_splash().save(splash_path, optimize=True)
    for path in (icon_path, splash_path):
        print("wrote", os.path.relpath(path, ROOT), os.path.getsize(path) // 1024, "KB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
