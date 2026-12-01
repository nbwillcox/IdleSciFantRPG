"""Unit mastery data (E9): every unit's second skill (unlocked at mastery 5) and the passive
it gains when it awakens (mastery 10). This file is where they are designed; never edit the
generated files by hand.

  python tools/gen_mastery.py           write data/skills/<id>.tres (40 files), point each
                                        data/units/<unit>.tres at its pair, and list the
                                        skills in data/catalog.tres
  python tools/gen_mastery.py --check   exit 1 if any of those files would change

The mastery curve itself (seconds of active play per level, the stat bonus per level, the
level the second skill unlocks at) lives in data/balance.tres.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# SkillEffect.Kind
DAMAGE_ALL, MULTI_HIT, HEAL_LOWEST, MAX_HP_PCT, ATB_START_PCT, DAMAGE_PCT = 0, 1, 2, 3, 4, 5
SELF_DAMAGE_PCT, SUMMON, SHIELD, ATB_DRAIN, SHRED, HEAL_ALL, ATB_GAIN = 6, 7, 8, 9, 10, 11, 12
CRIT_PCT, SPEED_PCT, START_SHIELD_PCT = 13, 14, 15
ACTIVE, PASSIVE = 0, 1
MELEE, RANGED, CASTER = 0, 1, 2

ORDINALS = {2: "2nd", 3: "3rd", 4: "4th", 5: "5th", 6: "6th"}

# unit id: (channel,
#           (skill id, name, every_turns, [(kind, pct, hits)], text after "Every Nth turn, "),
#           (passive id, name, [(kind, pct)], text))
UNITS = {
    # The eight who hold the line.
    "barnaby_pistonfist": (MELEE,
        ("double_piston", "Double Piston", 4, [(MULTI_HIT, 130, 2)],
         "both gauntlets fire: two blows at random foes for 130% each."),
        ("pressure_valves", "Pressure Valves", [(DAMAGE_PCT, 12), (CRIT_PCT, 10)],
         "+12% damage and +10% critical chance.")),
    "brask_ironvane": (MELEE,
        ("steam_lance", "Steam Lance", 5, [(MULTI_HIT, 260, 1), (SHRED, 15, 1)],
         "one thrust for 260%, and the steam strips 15% of every foe's armor for the rest of the fight."),
        ("old_iron", "Old Iron", [(MAX_HP_PCT, 20), (START_SHIELD_PCT, 10)],
         "+20% max HP, and starts each battle behind a shield worth 10% of max HP.")),
    "hester_boilerheart": (MELEE,
        ("boiler_vent", "Boiler Vent", 5, [(DAMAGE_ALL, 90, 1), (SELF_DAMAGE_PCT, 5, 1)],
         "scalds every foe for 90% and runs hotter: +5% damage for the rest of the fight."),
        ("redline", "Redline", [(DAMAGE_PCT, 18), (SPEED_PCT, 5)],
         "+18% damage and 5% faster turns.")),
    "iso_nullframe": (MELEE,
        ("null_field", "Null Field", 5, [(SHIELD, 20, 1), (ATB_DRAIN, 20, 1)],
         "raises a shield worth 20% of max HP, and every foe loses 20% of its gauge."),
        ("waking_frame", "Waking Frame", [(MAX_HP_PCT, 15), (SPEED_PCT, 10)],
         "+15% max HP and 10% faster turns.")),
    "kael_voltguard": (MELEE,
        ("volt_wall", "Volt Wall", 5, [(SHIELD, 25, 1), (DAMAGE_ALL, 50, 1)],
         "raises a shield worth 25% of max HP, and the wall shocks every foe for 50%."),
        ("standing_wave", "Standing Wave", [(START_SHIELD_PCT, 25), (MAX_HP_PCT, 10)],
         "Starts each battle behind a shield worth 25% of max HP, and +10% max HP.")),
    "mara_ninegauge": (MELEE,
        ("nine_gauge", "Nine Gauge", 4, [(MULTI_HIT, 70, 4)],
         "four point-blank blasts at random foes for 70% each."),
        ("point_blank", "Point Blank", [(CRIT_PCT, 15), (DAMAGE_PCT, 10)],
         "+15% critical chance and +10% damage.")),
    "orin_coilheart": (MELEE,
        ("coil_discharge", "Coil Discharge", 5, [(DAMAGE_ALL, 80, 1), (ATB_DRAIN, 15, 1)],
         "lightning arcs through every foe for 80%, and each loses 15% of its gauge."),
        ("bottled_lightning", "Bottled Lightning", [(ATB_START_PCT, 50), (DAMAGE_PCT, 10)],
         "Starts each battle with the gauge half full, and +10% damage.")),
    "pell_wardsmith": (MELEE,
        ("ward_anvil", "Ward Anvil", 5, [(SHIELD, 15, 1), (SHRED, 20, 1)],
         "hammers out a shield worth 15% of max HP and breaks 20% of every foe's armor for the rest of the fight."),
        ("hammered_wards", "Hammered Wards", [(START_SHIELD_PCT, 20), (DAMAGE_PCT, 10)],
         "Starts each battle behind a shield worth 20% of max HP, and +10% damage.")),
    # The six who shoot.
    "juno_starshot": (RANGED,
        ("starfall", "Starfall", 5, [(MULTI_HIT, 90, 4)],
         "four shots of captured starlight at random foes for 90% each."),
        ("starlit_chamber", "Starlit Chamber", [(CRIT_PCT, 15), (DAMAGE_PCT, 10)],
         "+15% critical chance and +10% damage.")),
    "ryn_arcjet": (RANGED,
        ("strafing_run", "Strafing Run", 5, [(DAMAGE_ALL, 85, 1), (ATB_GAIN, 10, 1)],
         "strafes every foe for 85%, and every other ally's gauge fills by 10%."),
        ("afterburner", "Afterburner", [(SPEED_PCT, 15), (DAMAGE_PCT, 8)],
         "15% faster turns and +8% damage.")),
    "sable_quickhex": (RANGED,
        ("quick_hex", "Quick Hex", 4, [(MULTI_HIT, 120, 2), (SHRED, 15, 1)],
         "two hexed shots at random foes for 120% each, and every foe loses 15% of its armor for the rest of the fight."),
        ("before_the_echo", "Before the Echo", [(ATB_START_PCT, 40), (CRIT_PCT, 10)],
         "Starts each battle with 40% more of the gauge full, and +10% critical chance.")),
    "temperance_gauss": (RANGED,
        ("gauss_lance", "Gauss Lance", 5, [(MULTI_HIT, 320, 1)],
         "one calibrated shot for 320%."),
        ("true_calibration", "True Calibration", [(CRIT_PCT, 20), (DAMAGE_PCT, 10)],
         "+20% critical chance and +10% damage.")),
    "vex_hollowpoint": (RANGED,
        ("sigil_round", "Sigil Round", 5, [(MULTI_HIT, 220, 1), (SHRED, 20, 1)],
         "one carved round for 220%, and its sigil strips 20% of every foe's armor for the rest of the fight."),
        ("carved_rounds", "Carved Rounds", [(DAMAGE_PCT, 20)],
         "+20% damage.")),
    "wick_cogspark": (RANGED,
        ("forty_bolts", "Forty Bolts", 5, [(MULTI_HIT, 45, 8)],
         "eight bolts at random foes for 45% each."),
        ("zero_patience", "Zero Patience", [(SPEED_PCT, 20)],
         "20% faster turns.")),
    # The six who cast.
    "dace_runeslinger": (CASTER,
        ("runeshot_volley", "Runeshot Volley", 5, [(MULTI_HIT, 110, 3)],
         "three spell-slugs at random foes for 110% each."),
        ("spell_recoil", "Spell Recoil", [(DAMAGE_PCT, 18), (CRIT_PCT, 8)],
         "+18% damage and +8% critical chance.")),
    "imogen_aether": (CASTER,
        ("uncorked_storm", "Uncorked Storm", 5, [(DAMAGE_ALL, 120, 1)],
         "pours a bottled storm over every foe for 120%."),
        ("storm_cellar", "Storm Cellar", [(DAMAGE_PCT, 15), (ATB_START_PCT, 40)],
         "+15% damage, and starts each battle with the gauge 40% full.")),
    "lyra_prismcore": (CASTER,
        ("prism_chorus", "Prism Chorus", 5, [(HEAL_ALL, 60, 1), (ATB_GAIN, 10, 1)],
         "mends every ally for 60% of attack, and every other ally's gauge fills by 10%."),
        ("seventh_color", "Seventh Color", [(DAMAGE_PCT, 12), (SPEED_PCT, 12)],
         "+12% damage and 12% faster turns.")),
    "ozric_formula": (CASTER,
        ("proof_by_fire", "Proof by Fire", 5, [(DAMAGE_ALL, 100, 1), (SHRED, 15, 1)],
         "burns every foe for 100%, and the proof strips 15% of their armor for the rest of the fight."),
        ("proof_complete", "Proof Complete", [(DAMAGE_PCT, 20)],
         "+20% damage.")),
    "quill_lattice": (CASTER,
        ("lattice_snare", "Lattice Snare", 5, [(ATB_DRAIN, 30, 1), (DAMAGE_ALL, 70, 1)],
         "every foe loses 30% of its gauge, and the lattice closes on them for 70%."),
        ("force_lattice", "Force Lattice", [(START_SHIELD_PCT, 20), (DAMAGE_PCT, 10)],
         "Starts each battle behind a shield worth 20% of max HP, and +10% damage.")),
    "tamsin_gearwright": (CASTER,
        ("rewrite", "Rewrite", 5, [(HEAL_ALL, 50, 1), (SHRED, 15, 1)],
         "mends every ally for 50% of attack and rewrites every foe's wards: 15% of their armor is gone for the rest of the fight."),
        ("rewritten_wards", "Rewritten Wards", [(MAX_HP_PCT, 15), (DAMAGE_PCT, 12)],
         "+15% max HP and +12% damage.")),
}


def skill_tres(skill_id, name, kind, channel, every, effects, text):
    out = ['[gd_resource type="Resource" script_class="SkillDef" format=3]', "",
           '[ext_resource type="Script" path="res://src/core/defs/skill_def.gd" id="1_skill"]',
           '[ext_resource type="Script" path="res://src/core/defs/skill_effect.gd" id="2_effect"]', ""]
    for i, effect in enumerate(effects):
        out += ['[sub_resource type="Resource" id="Effect_%d"]' % i, 'script = ExtResource("2_effect")',
                "kind = %d" % effect[0], "pct = %d" % effect[1], "hits = %d" % (effect[2] if len(effect) > 2 else 1), ""]
    refs = ", ".join('SubResource("Effect_%d")' % i for i in range(len(effects)))
    out += ["[resource]", 'script = ExtResource("1_skill")', 'id = &"%s"' % skill_id, 'display_name = "%s"' % name,
            "kind = %d" % kind, "channel = %d" % channel, "every_turns = %d" % every, "hp_below_pct = 0",
            'effects = Array[ExtResource("2_effect")]([%s])' % refs, 'description = "%s"' % text, ""]
    return "\n".join(out)


def unit_tres(text, skill_id, passive_id):
    lines = [l for l in text.split("\n") if 'id="sk_mastery"' not in l and 'id="sk_awakened"' not in l
             and not l.startswith("mastery_skill = ") and not l.startswith("awakened_passive = ")]
    at = next(i for i, l in enumerate(lines) if 'id="3_skill"' in l)
    lines[at + 1:at + 1] = [
        '[ext_resource type="Resource" path="res://data/skills/%s.tres" id="sk_mastery"]' % skill_id,
        '[ext_resource type="Resource" path="res://data/skills/%s.tres" id="sk_awakened"]' % passive_id]
    while lines and lines[-1] == "":
        lines.pop()
    lines += ['mastery_skill = ExtResource("sk_mastery")', 'awakened_passive = ExtResource("sk_awakened")', ""]
    return "\n".join(lines)


def catalog_tres(text, ids):
    lines = [l for l in text.split("\n") if 'id="msk_' not in l]
    # After the last resource that is not a later generator's (tools/gen_expeditions.py: xp_).
    last = max(i for i, l in enumerate(lines) if l.startswith("[ext_resource") and 'id="xp_' not in l and 'id="lr_' not in l)
    lines[last + 1:last + 1] = ['[ext_resource type="Resource" path="res://data/skills/%s.tres" id="msk_%s"]' % (i, i) for i in ids]
    at = next(i for i, l in enumerate(lines) if l.startswith("skills = "))
    head, body = re.match(r'(skills = Array\[ExtResource\("[^"]+"\)\]\(\[)(.*)\]\)$', lines[at]).groups()
    kept = [r for r in body.split(", ") if '"msk_' not in r]
    lines[at] = head + ", ".join(kept + ['ExtResource("msk_%s")' % i for i in ids]) + "])"
    return "\n".join(lines)


def build():
    files = {}
    ids = []
    for unit_id, (channel, skill, passive) in UNITS.items():
        sid, sname, every, effects, text = skill
        files["data/skills/%s.tres" % sid] = skill_tres(sid, sname, ACTIVE, channel, every, effects, "Every %s turn, %s" % (ORDINALS[every], text))
        pid, pname, peffects, ptext = passive
        files["data/skills/%s.tres" % pid] = skill_tres(pid, pname, PASSIVE, channel, 0, peffects, ptext)
        ids += [sid, pid]
        path = "data/units/%s.tres" % unit_id
        files[path] = unit_tres(open(os.path.join(ROOT, path), encoding="utf-8").read(), sid, pid)
    assert len(ids) == len(set(ids)) == 2 * len(UNITS), "skill ids must be unique"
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
            with open(full, "w", encoding="utf-8", newline="\n") as f:
                f.write(text)
    if check and stale:
        print("stale (run tools/gen_mastery.py):", ", ".join(stale))
        sys.exit(1)
    print("%d files, %d %s" % (len(files), len(stale), "stale" if check else "written"))


if __name__ == "__main__":
    main()
