"""Background plates outside the environment rotation (the endgame pass, E13): the three rift
plates and the Constellation's backdrop. Jobs live under "extras" in art_jobs.json.

  python tools/comfy/gen_extras.py candidates [id ...]   render each job at seed and seed + 1 to
                                                         build/raw_art and write extras_sheet.png
  python tools/comfy/gen_extras.py pick                  write assets/bg/extra/<id>.webp from each
                                                         job's "pick" (0 or 1)

ComfyUI must be running for `candidates` (see the art section of ARCHITECTURE.md).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)

import gen_art  # noqa: E402

RAW = gen_art.RAW
OUT = os.path.join(ROOT, "assets", "bg", "extra")
SIZE = (1600, 900)
BUDGET = 150 * 1024
TAKES = 2


def _raw(job_id, k):
    return os.path.join(RAW, "extra_%s_c%d.png" % (job_id, k))


def candidates(only):
    import comfy_client
    from PIL import Image
    jobs = gen_art.load_jobs()
    os.makedirs(RAW, exist_ok=True)
    open(os.path.join(RAW, ".gdignore"), "a").close()
    w, h = jobs["background_size"]
    for job in jobs["extras"]:
        if only and job["id"] not in only:
            continue
        if job.get("plain"):  # No house style: a quiet texture, not a scene.
            positive = job["desc"]
            negative = "%s, %s" % (jobs["negative"], job.get("negative", ""))
        else:
            positive = "%s, %s, %s" % (jobs["style"], job["desc"], job.get("suffix", jobs["background_suffix"]))
            negative = "%s, %s" % (jobs["negative"], jobs["background_negative"])
        for k in range(TAKES):
            print("painting", job["id"], "seed", job["seed"] + k, flush=True)
            graph = gen_art._base_graph(jobs, positive, negative, w, h, job["seed"] + k, "idle_scifi/extra_" + job["id"])
            files = comfy_client.output_files(comfy_client.wait(comfy_client.queue(graph)), "images")
            comfy_client.download(files[0], _raw(job["id"], k))
    rows = [j for j in jobs["extras"] if os.path.exists(_raw(j["id"], 0))]
    cell = (640, 366)
    sheet = Image.new("RGB", (TAKES * cell[0], len(rows) * cell[1]))
    for r, job in enumerate(rows):
        for k in range(TAKES):
            if os.path.exists(_raw(job["id"], k)):
                sheet.paste(Image.open(_raw(job["id"], k)).convert("RGB").resize(cell), (k * cell[0], r * cell[1]))
    out = os.path.join(RAW, "extras_sheet.png")
    sheet.save(out)
    print("sheet", out)


def pick():
    from PIL import Image
    jobs = gen_art.load_jobs()
    os.makedirs(OUT, exist_ok=True)
    for job in jobs["extras"]:
        src = _raw(job["id"], job.get("pick", 0))
        if not os.path.exists(src):
            print("missing", src)
            continue
        img = Image.open(src).convert("RGB")
        scaled = img.resize((SIZE[0], round(img.height * SIZE[0] / img.width)), Image.LANCZOS)
        top = max(0, (scaled.height - SIZE[1]) // 2)
        plate = scaled.crop((0, top, SIZE[0], top + SIZE[1]))
        dest = os.path.join(OUT, job["id"] + ".webp")
        quality = 82
        while True:
            plate.save(dest, "WEBP", quality=quality, method=4)
            if os.path.getsize(dest) <= BUDGET or quality <= 40:
                break
            quality -= 6
        print("%s  c%d  q=%d  %.0f KB" % (os.path.relpath(dest, ROOT), job.get("pick", 0), quality, os.path.getsize(dest) / 1024))


if __name__ == "__main__":
    command = sys.argv[1] if len(sys.argv) > 1 else ""
    if command == "candidates":
        candidates(sys.argv[2:])
    elif command == "pick":
        pick()
    else:
        print(__doc__)
