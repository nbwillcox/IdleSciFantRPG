#!/usr/bin/env python3
"""Gear icon extraction (ARCHITECTURE.md section 18, "Gear art").

Cuts every 8 x 3 gear sheet in art/gear_sheets into one 256 x 256 transparent PNG per cell,
writes art/gear_icons/manifest.json and contact_sheet.png, and copies the icons that
tools/gear_icons/mapping.json assigns to a gear base into assets/gear/<def id>.png (the only
files the game ships and loads).

Deterministic: the same sources and settings give byte-identical icons, the same names and the
same mapping. Sources are only read, never written. Settings live in sheets.json; run

    python tools/gear_icons/extract_gear_icons.py            # extract, write everything
    python tools/gear_icons/extract_gear_icons.py --check    # extract in memory, compare with disk

Steps per cell:
  1. Region: column edges round(c x width / 8), row edges round(r x height / 3) (half rounds up),
     from the image's real size, so consecutive cells share edges and every pixel belongs to
     exactly one cell. The search region adds search_margin of a cell on each side (plus any
     per-cell 'grow') so a blade crossing the cut is still found whole.
  2. Alpha: the source alpha is kept. Faint haze at or under alpha_floor becomes 0. Sheets with a
     'haze' block (a semi-transparent coloured background) are keyed: pixels connected to the
     region border that are either faint or close to the border's median colour are background;
     the rest keep their alpha, raised so the object's typical alpha reads as opaque. Edge
     pixels take the colour of the nearest solid pixel, so no background colour rims the art.
     RGB under zero alpha is never treated as art (it is zeroed in the output).
  3. Components: the cleaned alpha is split into connected pieces. Pieces mostly inside the cell
     are this cell's object; pieces mostly outside belong to a neighbour and are dropped; small
     detached pieces near the object (chain links, string ends, sparks) are kept; far specks are
     dropped. A kept piece touching the search border is reported (grow that cell).
  4. Fit: trim to the kept pixels, scale (premultiplied Lanczos, at most max_upscale) into the
     canvas minus padding on every side, centre, and save as lossless RGBA PNG.
"""
from __future__ import annotations

import argparse
import io
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
TOOL_DIR = ROOT / "tools" / "gear_icons"
SHEETS_DIR = ROOT / "art" / "gear_sheets"
OUT_DIR = ROOT / "art" / "gear_icons"
GAME_DIR = ROOT / "assets" / "gear"
SOURCE_EXTENSIONS = (".png", ".webp")
FONT = ROOT / "src" / "ui" / "fonts" / "rajdhani" / "Rajdhani-SemiBold.ttf"
GEAR_DEFS = ROOT / "data" / "gear"

# Godot import settings for the shipped icons: mipmaps keep the 256 px art clean at 42-80 px.
IMPORT_TEMPLATE = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=1
compress/lossy_quality=0.9
mipmaps/generate=true
process/fix_alpha_border=true
process/size_limit=0
detect_3d/compress_to=1
"""


def half_up(value: float) -> int:
    return int(math.floor(value + 0.5))


def edges(size: int, count: int) -> list[int]:
    return [half_up(i * size / count) for i in range(count + 1)]


def find_source(sheet_id: str) -> Path | None:
    for ext in SOURCE_EXTENSIONS:
        path = SHEETS_DIR / f"{sheet_id}{ext}"
        if path.exists():
            return path
    return None


def icon_id(sheet_id: str, row: int, col: int) -> str:
    return f"{sheet_id}_r{row + 1:02d}_c{col + 1:02d}"


# --- alpha cleanup ---------------------------------------------------------------------------

def border_ring(h: int, w: int, px: int = 4) -> np.ndarray:
    ring = np.zeros((h, w), bool)
    ring[:px, :] = ring[-px:, :] = True
    ring[:, :px] = ring[:, -px:] = True
    return ring


def touching_border(labels: np.ndarray) -> np.ndarray:
    ids = np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))
    return np.isin(labels, ids[ids != 0])


def clean_alpha(rgb: np.ndarray, alpha: np.ndarray, settings: dict) -> tuple[np.ndarray, np.ndarray]:
    """Returns (alpha 0..1, rgb) for one search region."""
    a = alpha.astype(np.float64)
    a[alpha <= settings["alpha_floor"]] = 0.0
    haze = settings.get("haze")
    if not haze:
        return a / 255.0, rgb
    h, w = alpha.shape
    ring = border_ring(h, w)
    bg = np.median(rgb[ring].reshape(-1, 3), axis=0)
    dist = np.sqrt(((rgb.astype(np.float64) - bg) ** 2).sum(axis=2))
    # Background: faint pixels of any colour (the cloud), and haze-coloured pixels up to
    # halo_alpha (the soft matte halo around each object). Near-white art is nearly opaque
    # (a glow between tines sits at alpha 230-245), so it blocks the flood.
    passable = (alpha < haze["faint_alpha"]) | ((dist < haze["tolerance"]) & (alpha < haze["halo_alpha"]))
    # Light, unsaturated cloud a little darker than the median haze, still translucent: the
    # shadowy rim the matte leaves around round objects. Steel and glows are near opaque.
    cloud = haze.get("cloud")
    if cloud:
        sat = rgb.max(axis=2).astype(np.int32) - rgb.min(axis=2)
        luma = rgb.astype(np.float64) @ np.array([0.299, 0.587, 0.114])
        passable |= (alpha < cloud["alpha"]) & (sat < cloud["saturation"]) & (luma > cloud["luma"])
    labels, _ = ndimage.label(passable)
    background = touching_border(labels)
    # Openings the flood cannot reach (a ring's centre, gaps between chain links) hold the same
    # haze: with enclosed_min_px, enclosed background of at least that many px goes too.
    if haze.get("enclosed_min_px"):
        enclosed = passable & ~background
        pockets, count = ndimage.label(enclosed)
        if count:
            sizes = ndimage.sum(enclosed, pockets, range(1, count + 1))
            background |= np.isin(pockets, np.nonzero(sizes >= haze["enclosed_min_px"])[0] + 1)
    solid = ~background
    lifted = np.clip(a / float(haze["object_alpha"]), 0.0, 1.0)
    soft = ndimage.gaussian_filter(solid.astype(np.float64), 0.75)
    out_alpha = np.clip(lifted * soft, 0.0, 1.0)
    out_alpha[out_alpha < 2.0 / 255.0] = 0.0
    # Edge pixels keep the colour of the nearest solid interior pixel, not the haze colour.
    interior = ndimage.binary_erosion(solid, iterations=2)
    if interior.any():
        _, (iy, ix) = ndimage.distance_transform_edt(~interior, return_indices=True)
        edge = solid & ~interior | (out_alpha > 0) & ~solid
        rgb = rgb.copy()
        rgb[edge] = rgb[iy[edge], ix[edge]]
    return out_alpha, rgb


# --- components ------------------------------------------------------------------------------

def keep_mask(alpha: np.ndarray, cell: tuple[int, int, int, int], settings: dict, adjust: dict,
              origin: tuple[int, int]) -> tuple[np.ndarray, list[str]]:
    """Which pixels of the search region belong to this cell's object."""
    notes: list[str] = []
    h, w = alpha.shape
    cx0, cy0, cx1, cy1 = cell
    solid = alpha > settings["component_alpha"] / 255.0
    labels, count = ndimage.label(solid, structure=np.ones((3, 3), bool))
    if count == 0:
        return np.zeros_like(solid), ["empty cell"]
    ids = np.arange(1, count + 1)
    area = ndimage.sum(solid, labels, ids)
    inside = np.zeros((h, w), bool)
    inside[cy0:cy1, cx0:cx1] = True
    area_in = ndimage.sum(solid & inside, labels, ids)
    ox, oy = origin

    def label_at(point: list[int]) -> int:
        x, y = point[0] - ox, point[1] - oy
        if 0 <= x < w and 0 <= y < h:
            return int(labels[y, x])
        return 0

    forced_keep = {label_at(p) for p in adjust.get("keep", [])} - {0}
    forced_drop = {label_at(p) for p in adjust.get("drop", [])} - {0}
    core = [int(i) for i, a, ai in zip(ids, area, area_in)
            if (ai / a >= 0.5 and a >= settings["min_component_px"] or i in forced_keep) and i not in forced_drop]
    if not core:
        core = [int(ids[np.argmax(area_in)])]
        notes.append("no large piece inside the cell: kept the piece with the most pixels inside")
    kept = np.isin(labels, core)
    # Small detached pieces close to the object (chain links, string ends) belong to it.
    near = ndimage.distance_transform_edt(~kept) <= settings["near_px"]
    for i, a, ai in zip(ids, area, area_in):
        i = int(i)
        if i in core or i in forced_drop:
            continue
        piece = labels == i
        if ai / a >= 0.5 and (piece & near).any():
            kept |= piece
    # The soft fringe under the component threshold follows the kept pieces.
    grown = ndimage.binary_dilation(kept, iterations=settings["soft_edge_px"])
    mask = grown & (alpha > 0)
    # Faint haze is meant to go; report only visible pixels (over 25% alpha) left out.
    dropped_in = int(((alpha > 0.25) & ~mask & inside).sum())
    if dropped_in > 40:
        notes.append(f"left out {dropped_in} visible px inside the cell (check for a cut-off part)")
    touch = kept[0].any() or kept[-1].any() or kept[:, 0].any() or kept[:, -1].any()
    if touch:
        notes.append("object touches the search border: grow this cell")
    return mask, notes


# --- one sheet -------------------------------------------------------------------------------

def extract_sheet(sheet: dict, path: Path, config: dict) -> list[dict]:
    defaults = config["defaults"]
    cols, rows = config["grid"]["columns"], config["grid"]["rows"]
    size = config["output"]["size"]
    pad = config["output"]["padding"]
    max_up = config["output"]["max_upscale"]
    image = Image.open(path)
    image.load()
    rgba = np.array(image.convert("RGBA"))
    height, width = rgba.shape[:2]
    xs, ys = edges(width, cols), edges(height, rows)
    settings = dict(defaults)
    if sheet.get("haze"):
        settings["haze"] = sheet["haze"]
    cells = sheet.get("cells", [])
    results = []
    for r in range(rows):
        for c in range(cols):
            iid = icon_id(sheet["id"], r, c)
            key = f"r{r + 1:02d}_c{c + 1:02d}"
            adjust = sheet.get("adjust", {}).get(key, {})
            x0, x1, y0, y1 = xs[c], xs[c + 1], ys[r], ys[r + 1]
            mx = half_up((x1 - x0) * settings["search_margin"])
            my = half_up((y1 - y0) * settings["search_margin"])
            grow = adjust.get("grow", [0, 0, 0, 0])
            sx0, sy0 = max(0, x0 - mx - grow[0]), max(0, y0 - my - grow[1])
            sx1, sy1 = min(width, x1 + mx + grow[2]), min(height, y1 + my + grow[3])
            region = rgba[sy0:sy1, sx0:sx1]
            cell_settings = settings
            if adjust.get("haze") and settings.get("haze"):
                cell_settings = dict(settings, haze=dict(settings["haze"], **adjust["haze"]))
            alpha, rgb = clean_alpha(region[..., :3], region[..., 3], cell_settings)
            cell = (x0 - sx0, y0 - sy0, x1 - sx0, y1 - sy0)
            mask, notes = keep_mask(alpha, cell, settings, adjust, (sx0, sy0))
            alpha = np.where(mask, alpha, 0.0)
            ys_, xs_ = np.nonzero(alpha > 0)
            if len(xs_) == 0:
                raise SystemExit(f"{iid}: nothing left after cleanup")
            bx0, bx1, by0, by1 = xs_.min(), xs_.max() + 1, ys_.min(), ys_.max() + 1
            a8 = np.round(alpha * 255.0).astype(np.uint8)
            crop = np.dstack([rgb, a8])[by0:by1, bx0:bx1].copy()
            crop[crop[..., 3] == 0, :3] = 0
            piece = Image.fromarray(crop, "RGBA")
            content = size * (1.0 - 2.0 * pad)
            scale = min(content / piece.width, content / piece.height, max_up)
            nw, nh = max(1, half_up(piece.width * scale)), max(1, half_up(piece.height * scale))
            fitted = piece.convert("RGBa").resize((nw, nh), Image.Resampling.LANCZOS).convert("RGBA")
            canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
            canvas.paste(fitted, ((size - nw) // 2, (size - nh) // 2))
            out = np.array(canvas)
            out[out[..., 3] == 0, :3] = 0
            canvas = Image.fromarray(out, "RGBA")
            if adjust.get("note"):
                notes.append(adjust["note"])
            if scale >= max_up - 1e-9 and max(nw, nh) < content - 1:
                notes.append(f"upscale capped at {max_up}x")
            kind, text = cells[r * cols + c] if r * cols + c < len(cells) else ("", "")
            results.append({
                "id": iid,
                "sheet": sheet["id"],
                "category": sheet["category"],
                "family": sheet["family"],
                "type": kind,
                "description": text,
                "source": f"art/gear_sheets/{path.name}",
                "source_size": [width, height],
                "row": r + 1,
                "column": c + 1,
                "cell": [x0, y0, x1, y1],
                "search": [sx0, sy0, sx1, sy1],
                "bounds": [int(sx0 + bx0), int(sy0 + by0), int(sx0 + bx1), int(sy0 + by1)],
                "scale": round(scale, 4),
                "fitted_size": [nw, nh],
                "output": f"art/gear_icons/{iid}.png",
                "adjusted": bool(adjust),
                "notes": notes,
                "_image": canvas,
            })
    return results


# --- outputs ---------------------------------------------------------------------------------

def png_bytes(image: Image.Image) -> bytes:
    buffer = io.BytesIO()
    image.save(buffer, "PNG", compress_level=9)
    return buffer.getvalue()


def gear_names() -> dict[str, str]:
    names = {}
    for path in sorted(GEAR_DEFS.glob("*.tres")):
        def_id, name = path.stem, path.stem
        for line in path.read_text(encoding="utf-8").splitlines():
            if line.startswith("id = &"):
                def_id = line.split('"')[1]
            elif line.startswith("display_name = "):
                name = line.split('"')[1]
        names[def_id] = name
    return names


def font(px: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONT), px)


def contact_sheet(icons: list[dict], sheets: list[dict], found: dict[str, Path | None],
                  used_by: dict[str, list[str]], names: dict[str, str]) -> Image.Image:
    tile, art, label_h, gap = 150, 132, 34, 6
    cols = 8
    head_h = 46
    by_sheet: dict[str, list[dict]] = {}
    for icon in icons:
        by_sheet.setdefault(icon["sheet"], []).append(icon)
    blocks = []
    for sheet in sheets:
        blocks.append((sheet, by_sheet.get(sheet["id"], [])))
    width = cols * (tile + gap) + gap
    height = 70
    for _, items in blocks:
        height += head_h + (3 * (tile + label_h + gap) if items else 10)
    mapped = [(d, icon) for icon in icons for d in used_by.get(icon["id"], [])]
    strip_h = 40 + (100 if mapped else 0)
    height += strip_h
    sheet_img = Image.new("RGB", (width, height), (16, 19, 28))
    draw = ImageDraw.Draw(sheet_img)
    draw.text((gap, 14), "Gear icon contact sheet: each tile is split dark / light to show transparency. "
              "Teal frame = shipped in assets/gear.", fill=(230, 236, 245), font=font(22))
    y = 70
    dark, light = (11, 15, 30), (236, 236, 236)
    for sheet, items in blocks:
        status = f"{sheet['family']}  ({sheet['id']})"
        if not items:
            status += "  -  source missing: add art/gear_sheets/%s.png" % sheet["id"]
        else:
            src = found[sheet["id"]]
            w, h = items[0]["source_size"]
            status += f"  -  {src.name}  {w} x {h}"
        draw.text((gap, y + 10), status, fill=(243, 246, 255) if items else (255, 140, 140), font=font(24))
        y += head_h
        if not items:
            y += 10
            continue
        for icon in items:
            r, c = icon["row"] - 1, icon["column"] - 1
            x0 = gap + c * (tile + gap)
            y0 = y + r * (tile + label_h + gap)
            draw.rectangle([x0, y0, x0 + tile // 2 - 1, y0 + tile - 1], fill=dark)
            draw.rectangle([x0 + tile // 2, y0, x0 + tile - 1, y0 + tile - 1], fill=light)
            small = icon["_image"].resize((art, art), Image.Resampling.LANCZOS)
            off = (tile - art) // 2
            sheet_img.paste(small, (x0 + off, y0 + off), small)
            users = used_by.get(icon["id"], [])
            if users:
                draw.rectangle([x0, y0, x0 + tile - 1, y0 + tile - 1], outline=(53, 231, 192), width=3)
            if icon["notes"]:
                draw.rectangle([x0 + tile - 14, y0 + 4, x0 + tile - 5, y0 + 13], fill=(255, 170, 60))
            caption = f"r{r + 1}c{c + 1}  {icon['type']}"
            draw.text((x0 + 2, y0 + tile + 1), caption, fill=(180, 194, 214), font=font(17))
            if users:
                draw.text((x0 + 2, y0 + tile + 16), ", ".join(names.get(u, u) for u in users),
                          fill=(53, 231, 192), font=font(16))
        y += 3 * (tile + label_h + gap)
    # In-game sizes: shipped icons at the bag row (42) and worn card (54) sizes on the panel colour.
    draw.text((gap, y + 8), "Shipped icons at 42 and 54 px on the Gear panel colour:", fill=(230, 236, 245), font=font(20))
    y += 40
    x = gap
    panel = (16, 24, 39)
    for def_id, icon in sorted(mapped):
        for px in (42, 54):
            draw.rectangle([x, y, x + px + 7, y + px + 7], fill=panel, outline=(40, 67, 81))
            small = icon["_image"].resize((px, px), Image.Resampling.LANCZOS)
            sheet_img.paste(small, (x + 4, y + 4), small)
            x += px + 14
        x += 10
    return sheet_img


def build(config: dict, mapping: dict) -> tuple[dict[str, bytes], dict, list[str]]:
    """Everything the run would write, as {relative path: bytes}, plus the manifest and problems."""
    files: dict[str, bytes] = {}
    problems: list[str] = []
    icons: list[dict] = []
    found: dict[str, Path | None] = {}
    for sheet in config["sheets"]:
        path = find_source(sheet["id"])
        found[sheet["id"]] = path
        if path is None:
            continue
        icons.extend(extract_sheet(sheet, path, config))
    by_id = {icon["id"]: icon for icon in icons}
    names = gear_names()
    used_by: dict[str, list[str]] = {}
    shipped = {}
    for def_id, entry in sorted(mapping["gear"].items()):
        if def_id not in names:
            problems.append(f"mapping names unknown gear base {def_id}")
        icon = entry.get("icon")
        if icon is None:
            continue
        if icon not in by_id:
            problems.append(f"{def_id} maps to {icon}, which was not extracted")
            continue
        used_by.setdefault(icon, []).append(def_id)
        shipped[def_id] = icon
    for def_id in sorted(names):
        if def_id not in mapping["gear"]:
            problems.append(f"gear base {def_id} has no mapping entry")
    for icon in icons:
        files[icon["output"]] = png_bytes(icon["_image"])
        for note in icon["notes"]:
            problems.append(f"{icon['id']}: {note}")
    for def_id, icon in shipped.items():
        files[f"assets/gear/{def_id}.png"] = files[by_id[icon]["output"]]
    manifest = {
        "about": "Generated by tools/gear_icons/extract_gear_icons.py from art/gear_sheets with tools/gear_icons/sheets.json and mapping.json. Do not edit by hand.",
        "canvas": [config["output"]["size"], config["output"]["size"]],
        "padding": config["output"]["padding"],
        "sheets": [{
            "id": s["id"], "category": s["category"], "family": s["family"],
            "source": f"art/gear_sheets/{found[s['id']].name}" if found[s["id"]] else None,
            "icons": sum(1 for i in icons if i["sheet"] == s["id"]),
        } for s in config["sheets"]],
        "icon_count": len(icons),
        "expected_icon_count": len(config["sheets"]) * config["grid"]["columns"] * config["grid"]["rows"],
        "gear": {def_id: {
            "name": names.get(def_id, def_id),
            "icon": shipped.get(def_id),
            "game_path": f"res://assets/gear/{def_id}.png" if def_id in shipped else None,
            "pending": mapping["gear"][def_id].get("pending"),
        } for def_id in sorted(mapping["gear"])},
        "icons": [{k: v for k, v in icon.items() if not k.startswith("_")} | {"used_by": used_by.get(icon["id"], [])}
                  for icon in icons],
    }
    files["art/gear_icons/manifest.json"] = (json.dumps(manifest, indent=1) + "\n").encode("utf-8")
    files["art/gear_icons/contact_sheet.png"] = png_bytes(contact_sheet(icons, config["sheets"], found, used_by, names))
    return files, manifest, problems


def generated_paths() -> set[str]:
    out = {f"art/gear_icons/{p.name}" for p in OUT_DIR.glob("*.png")}
    out |= {f"art/gear_icons/{p.name}" for p in OUT_DIR.glob("*.json")}
    out |= {f"assets/gear/{p.name}" for p in GAME_DIR.glob("*.png")}
    return out


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--check", action="store_true", help="compare a fresh extraction with the files on disk")
    args = parser.parse_args()
    config = json.loads((TOOL_DIR / "sheets.json").read_text(encoding="utf-8"))
    mapping = json.loads((TOOL_DIR / "mapping.json").read_text(encoding="utf-8"))
    files, manifest, problems = build(config, mapping)
    missing = [s["id"] for s in manifest["sheets"] if s["source"] is None]
    if args.check:
        stale = sorted(p for p in files if not (ROOT / p).exists() or (ROOT / p).read_bytes() != files[p])
        extra = sorted(generated_paths() - set(files))
        for p in stale:
            print("differs:", p)
        for p in extra:
            print("not generated:", p)
        print(f"{manifest['icon_count']} icons; {'up to date' if not stale and not extra else 'OUT OF DATE'}")
        return 1 if stale or extra else 0
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    GAME_DIR.mkdir(parents=True, exist_ok=True)
    for stale in sorted(generated_paths() - set(files)):
        (ROOT / stale).unlink()
        imp = ROOT / (stale + ".import")
        if imp.exists():
            imp.unlink()
        print("removed", stale)
    for rel, data in sorted(files.items()):
        path = ROOT / rel
        if not path.exists() or path.read_bytes() != data:
            path.write_bytes(data)
        if rel.startswith("assets/gear/"):
            imp = Path(str(path) + ".import")
            if not imp.exists():
                imp.write_bytes(IMPORT_TEMPLATE.encode("utf-8"))
    print(f"{manifest['icon_count']} of {manifest['expected_icon_count']} icons from "
          f"{len(config['sheets']) - len(missing)} of {len(config['sheets'])} sheets")
    if missing:
        print("missing sheets (add art/gear_sheets/<id>.png):", ", ".join(missing))
    shipped = [d for d, g in manifest["gear"].items() if g["icon"]]
    print(f"{len(shipped)} gear bases have art: {', '.join(shipped)}")
    for line in problems:
        print("note:", line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
