"""Paints the generated mythic bosses (the ones without a painting from the user) with SDXL
through the local ComfyUI, using the jobs under "mythics" in tools/comfy/art_jobs.json and
the same keying as tools/comfy/gen_art.py (plain background -> flood-fill key).

  python tools/mythic/gen_mythic_art.py candidates [id ...]   render "candidates" images per job
                                                              to build/raw_art, key them, and
                                                              write build/raw_art/mythic_sheet.png
  python tools/mythic/gen_mythic_art.py pick                  write art/mythic/<id>.webp from
                                                              each job's "pick" (its source
                                                              painting, transparent background)

Then `python tools/mythic/cut_mythic.py` cuts the battle sprites and relic icons from the
sources. ComfyUI must be running for `candidates` (see the art section of ARCHITECTURE.md);
`pick` and the cutter need only Pillow and numpy. Seeds and picks live in art_jobs.json.
"""
import io
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "tools", "comfy"))

import gen_art  # noqa: E402

RAW = gen_art.RAW
SOURCES = os.path.join(ROOT, "art", "mythic")
CELL = 384


def _raw(job_id: str, k: int) -> str:
    return os.path.join(RAW, "mythic_%s_c%d.png" % (job_id, k))


def _jobs(only):
    jobs = gen_art.load_jobs()
    return jobs, [j for j in jobs["mythics"] if not only or j["id"] in only]


def candidates(only) -> None:
    import comfy_client
    from PIL import Image, ImageDraw
    jobs, wanted = _jobs(only)
    os.makedirs(RAW, exist_ok=True)
    open(os.path.join(RAW, ".gdignore"), "a").close()
    count = jobs["mythic_candidates"]
    for job in wanted:
        positive = "%s, %s, %s" % (jobs["style"], job["desc"], jobs["mythic_suffix"])
        negative = "%s, %s" % (jobs["negative"], jobs["mythic_negative"])
        w, h = job.get("size", jobs["mythic_size"])
        print("painting", job["id"], "seed", job["seed"], flush=True)
        graph = gen_art._base_graph(jobs, positive, negative, w, h, job["seed"], "idle_scifi/mythic_" + job["id"], count)
        files = comfy_client.output_files(comfy_client.wait(comfy_client.queue(graph)), "images")
        for k, info in enumerate(files):
            comfy_client.download(info, _raw(job["id"], k))
    rows = [j for j in jobs["mythics"] if os.path.exists(_raw(j["id"], 0))]
    sheet = Image.new("RGB", (count * CELL, len(rows) * CELL), (11, 15, 30))
    draw = ImageDraw.Draw(sheet)
    for r, job in enumerate(rows):
        for k in range(count):
            if not os.path.exists(_raw(job["id"], k)):
                continue
            keyed, residual = gen_art.key_sprite(Image.open(_raw(job["id"], k)))
            keyed.thumbnail((CELL - 8, CELL - 8))
            sheet.paste(keyed, (k * CELL + (CELL - keyed.width) // 2, r * CELL + (CELL - keyed.height) // 2), keyed)
            draw.text((k * CELL + 6, r * CELL + 4), "%s c%d  %.2f" % (job["id"], k, gen_art.score_cutout(keyed, residual)), fill=(255, 220, 120))
    out = os.path.join(RAW, "mythic_sheet.png")
    sheet.save(out)
    print("sheet", out)


def _erase(img, spec):
    """Clears a flat patch the painter put behind the figure: every pixel inside spec["box"]
    within spec["tolerance"] of spec["color"] turns transparent (edges feathered)."""
    import numpy as np
    from PIL import Image, ImageFilter
    a = np.array(img).astype(np.float32)
    x0, y0, x1, y1 = spec["box"]
    dist = np.sqrt(((a[:, :, :3] - np.array(spec["color"], dtype=np.float32)) ** 2).sum(axis=2))
    hit = np.zeros(dist.shape, dtype=bool)
    hit[y0:y1, x0:x1] = dist[y0:y1, x0:x1] < spec["tolerance"]
    keep = Image.fromarray(np.where(hit, 0, 255).astype(np.uint8), "L").filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    a[:, :, 3] = np.minimum(a[:, :, 3], np.asarray(keep).astype(np.float32))
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def pick(only) -> None:
    from PIL import Image
    _, wanted = _jobs(only)
    for job in wanted:
        if "pick" not in job:
            print("no pick for", job["id"])
            continue
        keyed, _ = gen_art.key_sprite(Image.open(_raw(job["id"], job["pick"])))
        if "erase" in job:
            keyed = _erase(keyed, job["erase"])
        buf = io.BytesIO()
        keyed.save(buf, "WEBP", quality=95, method=4)
        dest = os.path.join(SOURCES, job["id"] + ".webp")
        with open(dest, "wb") as f:
            f.write(buf.getvalue())
        print("%s  c%d  %d x %d  %.0f KB" % (os.path.relpath(dest, ROOT), job["pick"], keyed.width, keyed.height, len(buf.getvalue()) / 1024))


if __name__ == "__main__":
    command = sys.argv[1] if len(sys.argv) > 1 else ""
    if command == "candidates":
        candidates(sys.argv[2:])
    elif command == "pick":
        pick(sys.argv[2:])
    else:
        print(__doc__)
