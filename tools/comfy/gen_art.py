"""Generates unit/enemy sprites and environment plates with SDXL 1.0 base through the local
ComfyUI, then post-processes them with Pillow (ARCHITECTURE.md section 15):
  sprites: 1024x1024 on a plain dark background -> border flood-fill key -> crop -> 512 px tall WebP (alpha)
  plates:  1344x768 -> RealESRGAN x4 (in ComfyUI) -> 1920 wide -> center crop 1920x1080 WebP
Usage, from the project root (system Python with Pillow and numpy):
  python tools/comfy/gen_art.py generate [units|enemies|environments] [id ...]
  python tools/comfy/gen_art.py process [id ...]
  python tools/comfy/gen_art.py sheet
  python tools/comfy/gen_art.py plates <env id> [...] --seeds=1,2,3   (candidate plates + review sheet)
Raw PNGs go to build/raw_art (not committed). Seeds live in art_jobs.json.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
RAW = os.path.join(ROOT, "build", "raw_art")
OUT = {"units": os.path.join(ROOT, "assets", "sprites", "units"),
       "enemies": os.path.join(ROOT, "assets", "sprites", "enemies"),
       "environments": os.path.join(ROOT, "assets", "bg")}

SPRITE_HEIGHT = 512
SPRITE_BUDGET = 80 * 1024
PLATE_SIZE = (1920, 1080)
PLATE_BUDGET = 350 * 1024
KEY_SOFT = 18      # color distance from the background: fully transparent below this
KEY_HARD = 46      # flood fill stops at this distance; alpha ramps between the two
EDGE_BLUR = 1.0
BORDER = 6          # border width sampled for the background fit
HOLE_MIN_PIXELS = 300   # enclosed background pockets at least this big (half-size pixels)
HOLE_MAX_MEAN = 14.0    # and this close to the background color on average
ALPHA_CUT = 16
CROP_PAD = 12


def load_jobs():
    with open(os.path.join(HERE, "art_jobs.json"), encoding="utf-8") as f:
        return json.load(f)


def _base_graph(jobs, positive, negative, width, height, seed, prefix, batch=1):
    return {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": jobs["checkpoint"]}},
        "2": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["1", 1], "text": positive}},
        "3": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["1", 1], "text": negative}},
        "4": {"class_type": "EmptyLatentImage", "inputs": {"width": width, "height": height, "batch_size": batch}},
        "5": {"class_type": "KSampler", "inputs": {
            "model": ["1", 0], "positive": ["2", 0], "negative": ["3", 0], "latent_image": ["4", 0],
            "seed": seed, "steps": jobs["steps"], "cfg": jobs["cfg"], "sampler_name": jobs["sampler"],
            "scheduler": jobs["scheduler"], "denoise": 1.0}},
        "6": {"class_type": "VAEDecode", "inputs": {"samples": ["5", 0], "vae": ["1", 2]}},
        "9": {"class_type": "SaveImage", "inputs": {"images": ["6", 0], "filename_prefix": prefix}},
    }


def graph_for(jobs, group, job):
    if group == "environments":
        positive = "%s, %s, %s" % (jobs["style"], job["desc"], jobs["background_suffix"])
        negative = "%s, %s" % (jobs["negative"], jobs["background_negative"])
        w, h = jobs["background_size"]
        g = _base_graph(jobs, positive, negative, w, h, job["seed"], "idle_scifi/bg_" + job["id"])
        g["7"] = {"class_type": "UpscaleModelLoader", "inputs": {"model_name": jobs["upscaler"]}}
        g["8"] = {"class_type": "ImageUpscaleWithModel", "inputs": {"upscale_model": ["7", 0], "image": ["6", 0]}}
        g["10"] = {"class_type": "ImageScale", "inputs": {"image": ["8", 0], "upscale_method": "lanczos",
                                                          "width": PLATE_SIZE[0], "height": round(PLATE_SIZE[0] * h / w), "crop": "disabled"}}
        g["9"]["inputs"]["images"] = ["10", 0]
        return g
    suffix = jobs["sprite_suffix"] if group == "units" else jobs["enemy_suffix"]
    positive = "%s, %s, %s" % (jobs["style"], job["desc"], suffix)
    negative = "%s, %s" % (jobs["negative"], jobs["sprite_negative"])
    w, h = jobs["sprite_size"]
    return _base_graph(jobs, positive, negative, w, h, job["seed"], "idle_scifi/%s_%s" % (group, job["id"]), jobs["candidates"])


def generate(groups, only):
    sys.path.insert(0, HERE)
    import comfy_client
    jobs = load_jobs()
    os.makedirs(RAW, exist_ok=True)
    open(os.path.join(RAW, ".gdignore"), "a").close()  # keep Godot from importing raw files
    for group in groups:
        for job in jobs[group]:
            if only and job["id"] not in only:
                continue
            print("generating", group, job["id"], "seed", job["seed"], flush=True)
            outputs = comfy_client.wait(comfy_client.queue(graph_for(jobs, group, job)))
            files = comfy_client.output_files(outputs, "images")
            if group == "environments":
                comfy_client.download(files[0], os.path.join(RAW, "%s_%s.png" % (group, job["id"])))
                continue
            for k, info in enumerate(files):
                comfy_client.download(info, os.path.join(RAW, "%s_%s_c%d.png" % (group, job["id"], k)))


def plates(ids, seeds):
    """Renders candidate plates for review: build/raw_art/cand_<id>_<seed>.png, plus a sheet
    per id (cand_<id>_sheet.png). Pin the chosen seed in art_jobs.json, copy the candidate to
    environments_<id>.png, then run process."""
    sys.path.insert(0, HERE)
    import comfy_client
    from PIL import Image
    jobs = load_jobs()
    os.makedirs(RAW, exist_ok=True)
    open(os.path.join(RAW, ".gdignore"), "a").close()  # keep Godot from importing raw files
    for job in jobs["environments"]:
        if job["id"] not in ids:
            continue
        paths = []
        for seed in seeds:
            path = os.path.join(RAW, "cand_%s_%d.png" % (job["id"], seed))
            if not os.path.exists(path):
                print("generating plate", job["id"], "seed", seed, flush=True)
                outputs = comfy_client.wait(comfy_client.queue(graph_for(jobs, "environments", dict(job, seed=seed))))
                comfy_client.download(comfy_client.output_files(outputs, "images")[0], path)
            paths.append(path)
        cell = (640, 360)
        cols = 2
        canvas = Image.new("RGB", (cols * cell[0], ((len(paths) + cols - 1) // cols) * cell[1]))
        for i, p in enumerate(paths):
            im = Image.open(p).convert("RGB").resize(cell)
            canvas.paste(im, ((i % cols) * cell[0], (i // cols) * cell[1]))
        out = os.path.join(RAW, "cand_%s_sheet.png" % job["id"])
        canvas.save(out)
        print("sheet", out, "seeds", seeds, flush=True)


def _background_holes(np, mask, dist):
    """Background pockets the border flood cannot reach (between legs, under arms): large,
    uniform regions whose color sits very close to the background. Labeled at half size."""
    from collections import deque
    small = mask[::2, ::2]
    small_dist = dist[::2, ::2]
    h, w = small.shape
    seen = np.zeros_like(small)
    holes = np.zeros_like(small)
    for y0 in range(h):
        for x0 in range(w):
            if not small[y0, x0] or seen[y0, x0]:
                continue
            region = [(y0, x0)]
            queue = deque(region)
            seen[y0, x0] = True
            while queue:
                y, x = queue.popleft()
                for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                    if 0 <= ny < h and 0 <= nx < w and small[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        queue.append((ny, nx))
                        region.append((ny, nx))
            if len(region) >= HOLE_MIN_PIXELS:
                ys, xs = zip(*region)
                if small_dist[ys, xs].mean() < HOLE_MAX_MEAN:
                    holes[ys, xs] = True
    full = np.repeat(np.repeat(holes, 2, axis=0), 2, axis=1)[:mask.shape[0], :mask.shape[1]]
    return full & mask


def _border_mask(np, h, w):
    edge = np.zeros((h, w), dtype=bool)
    edge[:BORDER, :] = edge[-BORDER:, :] = edge[:, :BORDER] = edge[:, -BORDER:] = True
    return edge


def score_cutout(keyed, residual):
    """Higher is better: plain background, one figure, nothing touching the edges, sensible size."""
    import numpy as np
    from collections import deque
    small = keyed.getchannel("A").resize((keyed.width // 8, keyed.height // 8))
    fg = np.asarray(small) > 128
    h, w = fg.shape
    coverage = fg.mean()
    edge_touch = np.concatenate([fg[0], fg[-1], fg[:, 0], fg[:, -1]]).mean()
    seen = np.zeros_like(fg)
    largest = 0
    for y0 in range(h):
        for x0 in range(w):
            if fg[y0, x0] and not seen[y0, x0]:
                size = 0
                queue = deque([(y0, x0)])
                seen[y0, x0] = True
                while queue:
                    y, x = queue.popleft()
                    size += 1
                    for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                        if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True
                            queue.append((ny, nx))
                largest = max(largest, size)
    single = largest / max(1, fg.sum())
    penalty = residual / 20.0 + edge_touch * 10.0 + (1.0 - single) * 4.0
    if coverage < 0.08 or coverage > 0.6:
        penalty += 2.0
    return round(1.0 - penalty, 3)


def _fit_background(np, rgb):
    """Fits a smooth quadratic color surface to the border pixels, so plain and gradient
    backgrounds both key cleanly. Returns an (h, w, 3) background estimate."""
    h, w, _ = rgb.shape
    ys, xs = np.mgrid[0:h, 0:w]
    xn, yn = xs / (w - 1.0), ys / (h - 1.0)
    edge = _border_mask(np, h, w)
    def terms(x, y):
        return np.stack([np.ones_like(x), x, y, x * x, y * y, x * y], axis=-1)
    a = terms(xn[edge], yn[edge])
    coef, _, _, _ = np.linalg.lstsq(a, rgb[edge], rcond=None)
    return terms(xn, yn) @ coef


def key_sprite(img):
    """Returns (keyed full-size RGBA, mean border residual). Removes a plain background: estimates its color from the border, flood-fills from the
    border through similar colors, softens the edge, and removes background bleed."""
    import numpy as np
    from collections import deque
    from PIL import Image, ImageFilter
    rgb = np.asarray(img.convert("RGB")).astype(np.float32)
    h, w, _ = rgb.shape
    bg = _fit_background(np, rgb)
    dist = np.sqrt(((rgb - bg) ** 2).sum(axis=2))
    candidate = dist < KEY_HARD
    flooded = np.zeros((h, w), dtype=bool)
    queue = deque()
    for x in range(w):
        for y in (0, h - 1):
            if candidate[y, x] and not flooded[y, x]:
                flooded[y, x] = True
                queue.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if candidate[y, x] and not flooded[y, x]:
                flooded[y, x] = True
                queue.append((y, x))
    while queue:
        y, x = queue.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < h and 0 <= nx < w and candidate[ny, nx] and not flooded[ny, nx]:
                flooded[ny, nx] = True
                queue.append((ny, nx))
    flooded |= _background_holes(np, candidate & ~flooded, dist)
    soft = np.clip((dist - KEY_SOFT) / float(KEY_HARD - KEY_SOFT), 0.0, 1.0)
    alpha = np.where(flooded, soft, 1.0)
    alpha_img = Image.fromarray((alpha * 255).astype(np.uint8), "L").filter(ImageFilter.GaussianBlur(EDGE_BLUR))
    alpha = np.asarray(alpha_img).astype(np.float32) / 255.0
    safe = np.maximum(alpha, 0.05)[..., None]
    color = np.clip((rgb - (1.0 - alpha[..., None]) * bg) / safe, 0, 255)
    out = np.dstack([color, alpha * 255]).astype(np.uint8)
    return Image.fromarray(out, "RGBA"), float(dist[_border_mask(np, h, w)].mean())


def finish_sprite(keyed):
    """Crops a keyed sprite to its figure and scales it to SPRITE_HEIGHT."""
    from PIL import Image
    box = keyed.getchannel("A").point(lambda a: 255 if a > ALPHA_CUT else 0).getbbox()
    if box is None:
        raise RuntimeError("sprite keyed away completely")
    left, top, right, bottom = box
    keyed = keyed.crop((max(0, left - CROP_PAD), max(0, top - CROP_PAD),
                        min(keyed.width, right + CROP_PAD), min(keyed.height, bottom + CROP_PAD)))
    scale = SPRITE_HEIGHT / keyed.height
    return keyed.resize((max(1, round(keyed.width * scale)), SPRITE_HEIGHT), Image.LANCZOS)


def save_webp(img, path, budget, quality=88):
    while True:
        img.save(path, "WEBP", quality=quality, method=6)
        if os.path.getsize(path) <= budget or quality <= 40:
            return quality, os.path.getsize(path)
        quality -= 6


def process(only=None):
    from PIL import Image
    jobs = load_jobs()
    for group in ("units", "enemies", "environments"):
        os.makedirs(OUT[group], exist_ok=True)
        for job in jobs[group]:
            if only and job["id"] not in only:
                continue
            dest = os.path.join(OUT[group], job["id"] + ".webp")
            if group != "environments":
                cands = sorted(f for f in os.listdir(RAW) if f.startswith("%s_%s_c" % (group, job["id"])) and f.endswith(".png"))
                if not cands:
                    print("missing", group, job["id"])
                    continue
                scored = []
                for name in cands:
                    keyed, residual = key_sprite(Image.open(os.path.join(RAW, name)))
                    scored.append((score_cutout(keyed, residual), name, keyed))
                if "pick" in job:
                    best = next(c for c in scored if c[1].endswith("_c%d.png" % job["pick"]))
                else:
                    best = max(scored, key=lambda c: c[0])
                q, size = save_webp(finish_sprite(best[2]), dest, SPRITE_BUDGET)
                print("%-40s %s  q=%d %5.1f KB  scores %s" % (os.path.relpath(dest, ROOT), best[1][-6:-4], q, size / 1024,
                                                           " ".join("%s:%.2f" % (c[1][-6:-4], c[0]) for c in scored)))
                continue
            src = os.path.join(RAW, "%s_%s.png" % (group, job["id"]))
            if not os.path.exists(src):
                print("missing", src)
                continue
            img = Image.open(src)
            if group == "environments":
                top = max(0, (img.height - PLATE_SIZE[1]) // 2)
                plate = img.convert("RGB").resize((PLATE_SIZE[0], round(img.height * PLATE_SIZE[0] / img.width)), Image.LANCZOS)
                plate = plate.crop((0, top, PLATE_SIZE[0], top + PLATE_SIZE[1]))
                q, size = save_webp(plate, dest, PLATE_BUDGET, quality=82)
            print("%-40s q=%d %6.1f KB" % (os.path.relpath(dest, ROOT), q, size / 1024))


def sheet():
    """Contact sheets of processed art for review: build/raw_art/sheet_*.png."""
    from PIL import Image
    jobs = load_jobs()
    for group, cell in (("units", (260, 300)), ("enemies", (260, 300)), ("environments", (480, 270))):
        items = [os.path.join(OUT[group], j["id"] + ".webp") for j in jobs[group]]
        items = [p for p in items if os.path.exists(p)]
        if not items:
            continue
        cols = 5 if group != "environments" else 4
        rows = (len(items) + cols - 1) // cols
        canvas = Image.new("RGB", (cols * cell[0], rows * cell[1]), (11, 15, 30))
        for i, p in enumerate(items):
            im = Image.open(p).convert("RGBA")
            im.thumbnail(cell)
            x = (i % cols) * cell[0] + (cell[0] - im.width) // 2
            y = (i // cols) * cell[1] + (cell[1] - im.height) // 2
            canvas.paste(im, (x, y), im)
        out = os.path.join(RAW, "sheet_%s.png" % group)
        canvas.save(out)
        print("sheet", out)


if __name__ == "__main__":
    command = sys.argv[1] if len(sys.argv) > 1 else ""
    if command == "generate":
        args = sys.argv[2:]
        groups = [a for a in args if a in OUT] or list(OUT)
        generate(groups, [a for a in args if a not in OUT])
    elif command == "process":
        process(sys.argv[2:])
    elif command == "sheet":
        sheet()
    elif command == "plates":
        seed_args = [a for a in sys.argv[2:] if a.startswith("--seeds=")]
        seeds = [int(x) for x in seed_args[0].split("=", 1)[1].split(",")] if seed_args else [1, 2, 3, 4]
        plates([a for a in sys.argv[2:] if not a.startswith("--")], seeds)
    else:
        print(__doc__)
