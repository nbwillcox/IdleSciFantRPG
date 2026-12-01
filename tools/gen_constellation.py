"""Writes data/constellation.tres: the Constellation's 46 stars, nine in each of five themes
and a tenth in the Oracle.
    python tools/gen_constellation.py [--check]
Every constellation has the same nine places; SPOTS says where each sits on the map and STARS
which place a star takes and which star it hangs from."""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "data" / "constellation.tres"

# StarNodeDef.Kind, in order (append only).
(DAMAGE_PCT, MAX_HP_PCT, SPEED_PCT, DODGE, START_SHIELD_PCT, START_ATB_PCT, CRIT_CHANCE, CRIT_DAMAGE, BLEED_PCT, GOLD_PCT, XP_PCT,
 RARITY_PCT, VOID_CORE_PCT, OFFLINE_HOURS, FIFTH_SLOT, START_STAGE, DOCTRINE_RESPEC, FREE_COMMAND, RIFT_CHOICE, CRIT_CHAIN,
 HIT_BLEED, EXPEDITION_SLOT) = range(22)
KEYSTONES = {FIFTH_SLOT, START_STAGE, DOCTRINE_RESPEC, FREE_COMMAND, RIFT_CHOICE, CRIT_CHAIN, HIT_BLEED}

# Place -> (x, y) on a constellation's map: the first star at the bottom, the crown at the top.
SPOTS = [(0.50, 0.90), (0.30, 0.72), (0.70, 0.72), (0.18, 0.50), (0.50, 0.54), (0.82, 0.50), (0.30, 0.30), (0.72, 0.30), (0.50, 0.10)]

# theme -> [(id, name, kind, amount, cost, place, place it hangs from or None)]
STARS = [
    [  # Vanguard: the squad's size and how much it can take.
        ("v_bulwark_1", "Bulwark I", MAX_HP_PCT, 5, 1, 0, None),
        ("v_bulwark_2", "Bulwark II", MAX_HP_PCT, 5, 2, 1, 0),
        ("v_aegis_1", "Aegis I", START_SHIELD_PCT, 5, 2, 2, 0),
        ("v_bulwark_3", "Bulwark III", MAX_HP_PCT, 10, 3, 3, 1),
        ("v_sidestep", "Sidestep", DODGE, 3, 3, 4, 2),
        ("v_aegis_2", "Aegis II", START_SHIELD_PCT, 5, 3, 5, 2),
        ("v_bulwark_4", "Bulwark IV", MAX_HP_PCT, 10, 5, 6, 3),
        ("v_unbroken", "Unbroken", MAX_HP_PCT, 15, 8, 7, 5),
        ("v_fifth_seat", "Fifth Seat", FIFTH_SLOT, 1, 15, 8, 6),
    ],
    [  # Tempest: turn speed and the turn gauge.
        ("t_quickening_1", "Quickening I", SPEED_PCT, 3, 1, 0, None),
        ("t_quickening_2", "Quickening II", SPEED_PCT, 3, 2, 1, 0),
        ("t_running_start_1", "Running Start I", START_ATB_PCT, 10, 2, 2, 0),
        ("t_quickening_3", "Quickening III", SPEED_PCT, 4, 3, 3, 1),
        ("t_slipstream", "Slipstream", DODGE, 4, 4, 4, 1),
        ("t_running_start_2", "Running Start II", START_ATB_PCT, 10, 3, 5, 2),
        ("t_quickening_4", "Quickening IV", SPEED_PCT, 5, 5, 6, 3),
        ("t_running_start_3", "Running Start III", START_ATB_PCT, 15, 5, 7, 5),
        ("t_free_hand", "Free Hand", FREE_COMMAND, 1, 12, 8, 6),
    ],
    [  # Fracture: critical hits and chains.
        ("f_keen_edge_1", "Keen Edge I", CRIT_CHANCE, 2, 1, 0, None),
        ("f_keen_edge_2", "Keen Edge II", CRIT_CHANCE, 2, 2, 1, 0),
        ("f_deep_cut_1", "Deep Cut I", CRIT_DAMAGE, 10, 2, 2, 0),
        ("f_keen_edge_3", "Keen Edge III", CRIT_CHANCE, 3, 3, 3, 1),
        ("f_fork", "Fork in the Rift", RIFT_CHOICE, 1, 10, 4, 2),
        ("f_deep_cut_2", "Deep Cut II", CRIT_DAMAGE, 15, 3, 5, 2),
        ("f_keen_edge_4", "Keen Edge IV", CRIT_CHANCE, 3, 5, 6, 3),
        ("f_deep_cut_3", "Deep Cut III", CRIT_DAMAGE, 25, 5, 7, 5),
        ("f_shatter", "Shatter", CRIT_CHAIN, 35, 12, 8, 6),
    ],
    [  # Hemorrhage: Bleed, and the damage that feeds it.
        ("h_serrated_1", "Serrated I", BLEED_PCT, 10, 1, 0, None),
        ("h_serrated_2", "Serrated II", BLEED_PCT, 10, 2, 1, 0),
        ("h_bloodletting_1", "Bloodletting I", DAMAGE_PCT, 3, 2, 2, 0),
        ("h_serrated_3", "Serrated III", BLEED_PCT, 15, 3, 3, 1),
        ("h_serrated_5", "Serrated V", BLEED_PCT, 30, 8, 4, 1),
        ("h_bloodletting_2", "Bloodletting II", DAMAGE_PCT, 4, 3, 5, 2),
        ("h_serrated_4", "Serrated IV", BLEED_PCT, 25, 5, 6, 3),
        ("h_bloodletting_3", "Bloodletting III", DAMAGE_PCT, 5, 5, 7, 5),
        ("h_open_veins", "Open Veins", HIT_BLEED, 6, 12, 8, 6),
    ],
    [  # Oracle: loot, Void Cores, and time away.
        ("o_prospector", "Prospector", GOLD_PCT, 5, 1, 0, None),
        ("o_scholar", "Scholar", XP_PCT, 5, 2, 1, 0),
        ("o_fortune", "Fortune", RARITY_PCT, 5, 2, 2, 0),
        ("o_void_tithe_1", "Void Tithe I", VOID_CORE_PCT, 10, 3, 3, 1),
        ("o_second_thought", "Second Thought", DOCTRINE_RESPEC, 1, 8, 4, 2),
        ("o_long_watch_1", "Long Watch I", OFFLINE_HOURS, 2, 3, 5, 2),
        ("o_void_tithe_2", "Void Tithe II", VOID_CORE_PCT, 15, 5, 6, 3),
        ("o_long_watch_2", "Long Watch II", OFFLINE_HOURS, 4, 5, 7, 5),
        ("o_head_start", "Head Start", START_STAGE, 49, 10, 8, 6),
        # A tenth star with a spot of its own (x, y), straight above the first.
        ("o_outriders", "Outriders", EXPEDITION_SLOT, 1, 4, (0.50, 0.72), 0),
    ],
]


def build() -> str:
    lines = ['[gd_resource type="Resource" script_class="ConstellationDef" format=3]', "",
             '[ext_resource type="Script" path="res://src/core/defs/constellation_def.gd" id="1_all"]',
             '[ext_resource type="Script" path="res://src/core/defs/star_node_def.gd" id="2_star"]', ""]
    ids = []
    for theme, stars in enumerate(STARS):
        by_place = {place: ident for ident, _n, _k, _a, _c, place, _p in stars if not isinstance(place, tuple)}
        assert len(by_place) == len(SPOTS), f"theme {theme}: one star per place"
        for ident, name, kind, amount, cost, place, parent in stars:
            x, y = place if isinstance(place, tuple) else SPOTS[place]
            lines += [f'[sub_resource type="Resource" id="{ident}"]', 'script = ExtResource("2_star")', f'id = &"{ident}"',
                      f'display_name = "{name}"', f"realm = {theme}", f"kind = {kind}", f"amount = {amount}", f"cost = {cost}",
                      f'requires = &"{by_place[parent] if parent is not None else ""}"', f"keystone = {'true' if kind in KEYSTONES else 'false'}",
                      f"at = Vector2({x}, {y})", ""]
            ids.append(ident)
    refs = ", ".join(f'SubResource("{ident}")' for ident in ids)
    lines += ["[resource]", 'script = ExtResource("1_all")', f'nodes = Array[ExtResource("2_star")]([{refs}])', ""]
    return "\n".join(lines)


if __name__ == "__main__":
    text = build()
    if "--check" in sys.argv:
        same = OUT.exists() and OUT.read_text(encoding="utf-8") == text
        print("constellation is up to date" if same else "constellation differs: run tools/gen_constellation.py")
        sys.exit(0 if same else 1)
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print("constellation written")
