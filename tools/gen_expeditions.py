"""Expedition destinations (E10). This file is where they are designed; never edit the
generated files by hand.

  python tools/gen_expeditions.py           write data/expeditions/<id>.tres (6 files) and list
                                            them in data/catalog.tres
  python tools/gen_expeditions.py --check   exit 1 if any of those files would change

How a unit's level and mastery change the odds and the haul, the slot count, and what a
failure keeps live in data/balance.tres (the expedition_* fields).
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# (id, name, environment, minutes of active play, success %, materials per grade
#  [Scrap Plating, Aether Coil, Riftglass Shard], supplies, gold in kills, XP in victories, text)
DESTINATIONS = [
    ("harbor_salvage", "Harbor Salvage Run", "neon_harbor", 15, 80, (6, 0, 0), 0, 40, 0,
     "Pick the wrecks along the neon docks before the tide of drones comes back."),
    ("steppe_survey", "Steppe Survey", "crystal_steppe", 30, 75, (8, 1, 0), 1, 0, 30,
     "Walk the crystal fields and chart what sings. Good practice, and the rations keep."),
    ("foundry_requisition", "Foundry Requisition", "orbital_foundry", 30, 70, (14, 2, 0), 0, 60, 0,
     "The orbital lines still run. Nobody is counting what comes off them."),
    ("observatory_vigil", "Observatory Vigil", "rune_observatory", 60, 65, (10, 5, 0), 1, 0, 80,
     "A night among the rune lenses teaches more than a month of drills."),
    ("canyon_deep_dig", "Canyon Deep Dig", "clockwork_canyon", 60, 60, (24, 6, 1), 1, 150, 0,
     "Below the last gantry the old machines are still wound. Bring back what stops ticking."),
    ("riftglass_dive", "Riftglass Dive", "riftglass_sea", 120, 50, (20, 12, 3), 2, 300, 150,
     "Under the glass sea lie shards that remember the other side. Few come back with full hands."),
]


def dest_tres(ident, name, env, minutes, success, materials, supplies, gold, xp, text):
    return "\n".join([
        '[gd_resource type="Resource" script_class="ExpeditionDef" format=3]', "",
        '[ext_resource type="Script" path="res://src/core/defs/expedition_def.gd" id="1_expedition"]', "",
        "[resource]", 'script = ExtResource("1_expedition")', 'id = &"%s"' % ident, 'display_name = "%s"' % name,
        'environment = &"%s"' % env, "minutes = %d" % minutes, "success_pct = %d" % success,
        "materials = PackedInt32Array(%s)" % ", ".join(str(n) for n in materials), "supplies = %d" % supplies,
        "gold_kills = %d" % gold, "xp_victories = %d" % xp, 'flavor_text = "%s"' % text, ""])


def catalog_tres(text, ids):
    lines = [l for l in text.split("\n") if 'id="xp_' not in l]
    # After the last resource that is not a later generator's (tools/gen_lore.py: lr_).
    last = max(i for i, l in enumerate(lines) if l.startswith("[ext_resource") and 'id="lr_' not in l)
    lines[last + 1:last + 1] = ['[ext_resource type="Script" path="res://src/core/defs/expedition_def.gd" id="xp_script"]'] + [
        '[ext_resource type="Resource" path="res://data/expeditions/%s.tres" id="xp_%s"]' % (i, i) for i in ids]
    line = 'expeditions = Array[ExtResource("xp_script")]([%s])' % ", ".join('ExtResource("xp_%s")' % i for i in ids)
    for i, old in enumerate(lines):  # In place where it already is, so generators never trade places.
        if old.startswith("expeditions = "):
            lines[i] = line
            return "\n".join(lines)
    while lines and lines[-1] == "":
        lines.pop()
    return "\n".join(lines + [line, ""])


def build():
    files = {}
    ids = []
    for row in DESTINATIONS:
        assert row[3] in (15, 30, 60, 120), "minutes are 15, 30, 60 or 120"
        assert re.fullmatch(r"[a-z_]+", row[0]) and len(row[5]) == 3
        files["data/expeditions/%s.tres" % row[0]] = dest_tres(*row)
        ids.append(row[0])
    assert len(set(ids)) == len(ids) == 6
    files["data/catalog.tres"] = catalog_tres(open(os.path.join(ROOT, "data/catalog.tres"), encoding="utf-8").read(), ids)
    return files


def main():
    check = "--check" in sys.argv
    stale = []
    files = build()
    for path, text in files.items():
        full = os.path.join(ROOT, path)
        old = open(full, encoding="utf-8").read() if os.path.exists(full) else None
        if old == text:
            continue
        stale.append(path)
        if not check:
            os.makedirs(os.path.dirname(full), exist_ok=True)
            with open(full, "w", encoding="utf-8", newline="\n") as f:
                f.write(text)
    if check and stale:
        print("stale (run tools/gen_expeditions.py):", ", ".join(stale))
        sys.exit(1)
    print("%d files, %d %s" % (len(files), len(stale), "stale" if check else "written"))


if __name__ == "__main__":
    main()
