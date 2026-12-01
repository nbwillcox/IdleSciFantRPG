"""Painted icons for the endgame pass (E13): currencies, materials, consumables, rift
modifiers and constellation themes. Jobs live under "icons" in art_jobs.json (id, seed, desc).

  python tools/comfy/gen_icons.py render [id ...]   one 768 x 768 image a job to build/raw_art
                                                    (skips those already there; --force redoes)
  python tools/comfy/gen_icons.py cut               key each on its plain background, square it,
                                                    and write assets/ui/painted/<id>.webp (128 px),
                                                    plus build/raw_art/icons_sheet.png to review

ComfyUI must be running for `render` (see the art section of ARCHITECTURE.md).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)

import gen_art  # noqa: E402

RAW = gen_art.RAW
OUT = os.path.join(ROOT, "assets", "ui", "painted")
PX = 128
PAD = 0.08
SUFFIX = ("video game inventory icon, single object centered, bold simple shapes, glowing neon rim light, thick dark outline, "
          "high detail digital painting, (isolated on a plain flat dark grey background:1.4), no text")
NEGATIVE = "text, letters, watermark, frame, border, multiple objects, hands, people, scenery, landscape, blurry, photo"


def _raw(job_id):
    return os.path.join(RAW, "icon_%s.png" % job_id)


def render(args):
    import comfy_client
    jobs = gen_art.load_jobs()
    force = "--force" in args
    only = [a for a in args if not a.startswith("--")]
    os.makedirs(RAW, exist_ok=True)
    open(os.path.join(RAW, ".gdignore"), "a").close()
    for job in jobs["icons"]:
        if only and job["id"] not in only:
            continue
        if os.path.exists(_raw(job["id"])) and not force and not only:
            continue
        print("painting", job["id"], "seed", job["seed"], flush=True)
        graph = gen_art._base_graph(jobs, "%s, %s" % (job["desc"], SUFFIX), NEGATIVE, 768, 768, job["seed"], "idle_scifi/icon_" + job["id"])
        files = comfy_client.output_files(comfy_client.wait(comfy_client.queue(graph)), "images")
        comfy_client.download(files[0], _raw(job["id"]))


def cut():
    from PIL import Image
    jobs = gen_art.load_jobs()
    os.makedirs(OUT, exist_ok=True)
    made = []
    for job in jobs["icons"]:
        if not os.path.exists(_raw(job["id"])):
            print("missing", job["id"])
            continue
        keyed, _ = gen_art.key_sprite(Image.open(_raw(job["id"])))
        box = keyed.getbbox()
        if box is None:
            print("empty", job["id"])
            continue
        art = keyed.crop(box)
        side = round(max(art.size) * (1.0 + 2.0 * PAD))
        square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        square.paste(art, ((side - art.width) // 2, (side - art.height) // 2), art)
        icon = square.resize((PX, PX), Image.LANCZOS)
        dest = os.path.join(OUT, job["id"] + ".webp")
        icon.save(dest, "WEBP", quality=90, method=4)
        made.append((job["id"], icon))
        print("%-28s %5.1f KB  kept %d%%" % (job["id"], os.path.getsize(dest) / 1024, round(100.0 * art.width * art.height / (768 * 768))))
    if not made:
        return
    cols = 8
    sheet = Image.new("RGB", (cols * (PX + 8), ((len(made) + cols - 1) // cols) * (PX + 8)), (20, 24, 40))
    for i, (_, icon) in enumerate(made):
        sheet.paste(icon, ((i % cols) * (PX + 8) + 4, (i // cols) * (PX + 8) + 4), icon)
    out = os.path.join(RAW, "icons_sheet.png")
    sheet.save(out)
    print("sheet", out)


if __name__ == "__main__":
    command = sys.argv[1] if len(sys.argv) > 1 else ""
    if command == "render":
        render(sys.argv[2:])
    elif command == "cut":
        cut()
    else:
        print(__doc__)
