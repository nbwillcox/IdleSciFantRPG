"""Writes data/rift_track.tres: the 30-step Void Core reward track.
    python tools/gen_rift_track.py [--check]
Step n is reached at 10 x n x (n + 1) / 2 lifetime Void Cores (10, 30, 60, ... 4650)."""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "data" / "rift_track.tres"
SUPPLIES, GOLD_PCT, XP_PCT, CORES_PCT, SCHEME = range(5)
BUNDLES = ["item_medkit", "item_purge", "item_shield_cell", "item_overclock", "item_focus_scope", "item_rift_bomb", "item_nano_revive"]
# step number -> (kind, id, amount); every other step is a supplies bundle.
SPECIAL = {
    5: (GOLD_PCT, "", 2), 8: (CORES_PCT, "", 5), 10: (SCHEME, "VOID", 1), 13: (GOLD_PCT, "", 2), 15: (XP_PCT, "", 2),
    18: (XP_PCT, "", 2), 20: (SCHEME, "EMBER", 1), 23: (GOLD_PCT, "", 2), 25: (CORES_PCT, "", 10), 28: (XP_PCT, "", 2),
    30: (SCHEME, "ABYSS", 1),
}
STEPS = 30


def build() -> str:
    lines = ['[gd_resource type="Resource" script_class="RiftTrackDef" format=3]', "",
             '[ext_resource type="Script" path="res://src/core/rift/rift_track_def.gd" id="1_track"]',
             '[ext_resource type="Script" path="res://src/core/rift/rift_track_step.gd" id="2_step"]', ""]
    bundle = 0
    for n in range(1, STEPS + 1):
        if n in SPECIAL:
            kind, ident, amount = SPECIAL[n]
        else:
            kind, ident, amount = SUPPLIES, BUNDLES[bundle % len(BUNDLES)], 1 + (n // 10)
            bundle += 1
        lines += [f'[sub_resource type="Resource" id="step_{n}"]', 'script = ExtResource("2_step")', f"cores = {10 * n * (n + 1) // 2}",
                  f"kind = {kind}", f'id = &"{ident}"', f"amount = {amount}", ""]
    refs = ", ".join(f'SubResource("step_{n}")' for n in range(1, STEPS + 1))
    lines += ["[resource]", 'script = ExtResource("1_track")', f'steps = Array[ExtResource("2_step")]([{refs}])', ""]
    return "\n".join(lines)


if __name__ == "__main__":
    text = build()
    if "--check" in sys.argv:
        same = OUT.exists() and OUT.read_text(encoding="utf-8") == text
        print("rift track is up to date" if same else "rift track differs: run tools/gen_rift_track.py")
        sys.exit(0 if same else 1)
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print("rift track written")
