"""Points the data resources at generated assets, wherever the files exist:
  data/audio.tres          music tracks (assets/audio/music/<id>.mp3) and sfx
  data/units/<id>.tres     sprite = assets/sprites/units/<id>.webp
  data/enemies/<id>.tres   sprite = assets/sprites/enemies/<id>.webp
  data/environments/<id>.tres  plate = assets/bg/<id>.webp
Run from the project root: python tools/comfy/register_assets.py
"""
import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))


def res_path(rel):
    return "res://" + rel.replace(os.sep, "/")


def write_audio_catalog():
    jobs = json.load(open(os.path.join(HERE, "music_jobs.json"), encoding="utf-8"))
    sfx_dir = os.path.join(ROOT, "assets", "audio", "sfx")
    sfx = sorted(f[:-4] for f in os.listdir(sfx_dir) if f.endswith(".wav"))
    tracks = [t for t in jobs["tracks"] if os.path.exists(os.path.join(ROOT, "assets", "audio", "music", t["id"] + ".mp3"))]
    lines = ['[gd_resource type="Resource" script_class="AudioCatalog" format=3]', "",
             '[ext_resource type="Script" path="res://src/core/defs/audio_catalog.gd" id="1_audio"]',
             '[ext_resource type="Script" path="res://src/core/defs/music_track_def.gd" id="2_track"]']
    lines += ['[ext_resource type="AudioStream" path="res://assets/audio/sfx/%s.wav" id="s_%s"]' % (n, n) for n in sfx]
    lines += ['[ext_resource type="AudioStream" path="res://assets/audio/music/%s.mp3" id="m_%s"]' % (t["id"], t["id"]) for t in tracks]
    lines.append("")
    for t in tracks:
        lines += ['[sub_resource type="Resource" id="Track_%s"]' % t["id"], 'script = ExtResource("2_track")',
                  'id = &"%s"' % t["id"], 'family = &"%s"' % t["family"], 'stream = ExtResource("m_%s")' % t["id"], ""]
    lines += ["[resource]", 'script = ExtResource("1_audio")',
              'tracks = Array[ExtResource("2_track")]([%s])' % ", ".join('SubResource("Track_%s")' % t["id"] for t in tracks),
              "sfx = Dictionary[StringName, AudioStream]({\n%s\n})" % ",\n".join('&"%s": ExtResource("s_%s")' % (n, n) for n in sfx), ""]
    with open(os.path.join(ROOT, "data", "audio.tres"), "w", newline="\n") as f:
        f.write("\n".join(lines))
    print("audio.tres: %d tracks, %d sfx" % (len(tracks), len(sfx)))


def link_texture(tres_path, field, texture_rel):
    """Adds or replaces `field = ExtResource(...)` pointing at texture_rel in a .tres file."""
    text = open(tres_path, encoding="utf-8").read()
    ext_id = "tex_" + field
    ext_line = '[ext_resource type="Texture2D" path="%s" id="%s"]' % (res_path(texture_rel), ext_id)
    text = re.sub(r'\[ext_resource type="Texture2D"[^\n]*id="%s"\]\n' % ext_id, "", text)
    text = re.sub(r"\n%s = ExtResource\(\"%s\"\)" % (field, ext_id), "", text)
    first_ext = text.index("[ext_resource")
    text = text[:first_ext] + ext_line + "\n" + text[first_ext:]
    text = text.rstrip("\n") + '\n%s = ExtResource("%s")\n' % (field, ext_id)
    with open(tres_path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def link_art():
    groups = (("units", "units", "sprite", os.path.join("assets", "sprites", "units")),
              ("enemies", "enemies", "sprite", os.path.join("assets", "sprites", "enemies")),
              ("environments", "environments", "plate", os.path.join("assets", "bg")))
    for _, data_dir, field, art_dir in groups:
        count = 0
        for name in sorted(os.listdir(os.path.join(ROOT, "data", data_dir))):
            if not name.endswith(".tres"):
                continue
            art_rel = os.path.join(art_dir, name[:-5] + ".webp")
            if os.path.exists(os.path.join(ROOT, art_rel)):
                link_texture(os.path.join(ROOT, "data", data_dir, name), field, art_rel)
                count += 1
        print("%s: linked %d" % (data_dir, count))


if __name__ == "__main__":
    write_audio_catalog()
    link_art()
