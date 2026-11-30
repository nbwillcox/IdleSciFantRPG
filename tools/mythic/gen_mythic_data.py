"""Writes the mythic boss data: data/mythic/*.tres (roster, mythics, relics, skills) and
data/enemies/mythic/*.tres. All numbers live in this file; rerun after changing them:
    python tools/mythic/gen_mythic_data.py
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "data/mythic")
ENEMY_OUT = os.path.join(ROOT, "data/enemies/mythic")

# SkillEffect.Kind
DAMAGE_ALL, MULTI_HIT, HEAL_LOWEST, MAX_HP_PCT, ATB_START_PCT, DAMAGE_PCT, SELF_DAMAGE_PCT, SUMMON, SHIELD, ATB_DRAIN, SHRED = range(11)
ACTIVE, PASSIVE = 0, 1
MELEE, RANGED, CASTER = 0, 1, 2

# id: (name, kind, channel, every_turns, hp_below, [(effect kind, pct, hits)], description)
SKILLS = {
    # Powers the relics grant the party.
    "hurricane_quake": ("Hurricane Quake", ACTIVE, MELEE, 4, 0,
        [(DAMAGE_ALL, 170, 1), (DAMAGE_ALL, 130, 1), (ATB_DRAIN, 50, 1)],
        "Every 4th turn: a torrential hurricane tears through every foe (170%), the ground splits "
        "beneath them (130%), and the quake knocks half of every foe's gauge away."),
    "skyfire_cataclysm": ("Skyfire Cataclysm", ACTIVE, CASTER, 4, 0,
        [(MULTI_HIT, 90, 5), (DAMAGE_ALL, 150, 1), (SHRED, 35, 1)],
        "Every 4th turn: five lightning strikes (90% each), a firestorm over every foe (150%), and "
        "the volcano's heat melts 35% of their armor for the rest of the fight."),
    # The mythics' own.
    "tempest_roar": ("Tempest Roar", ACTIVE, MELEE, 3, 0,
        [(DAMAGE_ALL, 75, 1), (ATB_DRAIN, 35, 1)],
        "Every 3rd turn: a howling storm hits the whole party (75%) and blows 35% of every gauge away."),
    "unchained_fury": ("Unchained Fury", ACTIVE, MELEE, 0, 50,
        [(SELF_DAMAGE_PCT, 50, 1), (DAMAGE_ALL, 90, 1)],
        "Once, below 50% HP: the chains break. +50% damage for the rest of the fight, and an earthquake (90%)."),
    "volcanic_wrath": ("Volcanic Wrath", ACTIVE, CASTER, 3, 0,
        [(MULTI_HIT, 70, 3), (DAMAGE_ALL, 55, 1), (SHRED, 15, 1)],
        "Every 3rd turn: three lightning bolts (70%), a rain of fire (55%), and 15% of the party's armor melts."),
    "magma_heart": ("Magma Heart", ACTIVE, CASTER, 0, 40,
        [(SHIELD, 25, 1), (DAMAGE_ALL, 90, 1)],
        "Once, below 40% HP: its ruby heart erupts. A shield of 25% max HP, and lava over the whole party (90%)."),
    "dread_presence": ("Dread Presence", PASSIVE, MELEE, 0, 0,
        [(ATB_START_PCT, 70, 1)],
        "Starts every fight with its gauge 70% full."),
}

# id, name, title, channel, scores (STR INT DEX AGI ZEAL RES), skills, sizing, shards, lore, flavor
MYTHICS = [
    {
        "id": "varkhul", "name": "Varkhul", "title": "The Unchained Tempest", "channel": MELEE,
        "scores": (22, 8, 14, 14, 16, 22),
        "skills": ["dread_presence", "tempest_roar", "unchained_fury"],
        "fight_turns": 16, "hit_hp_pct": 10, "speed_pct": 165, "armor_pct": 32, "dodge_pct": 20, "shards": 25,
        "lore": "It was chained beneath the world to keep the storms asleep. The chain is broken.",
        "flavor": "Where it walks, the sky turns and the ground answers.",
        "relics": [
            ("stormantler_glaive", "Stormantler Glaive", 0, 0, 0, 3, 50,
             {"damage_pct": 120, "speed_pct": 15},
             "Cut from Varkhul's crown. Lightning still runs in the bone."),
            ("tempest_mane_mantle", "Tempest Mane Mantle", 1, 1, 0, 12, 300,
             {"hp_pct": 120, "dodge_pct": 6},
             "The storm sleeps in the fur. Blows slide off it like rain."),
            ("broken_fetter", "Broken Fetter", 2, 2, 0, 1, 25,
             {"speed_pct": 45, "damage_pct": 40, "hp_pct": 40},
             "The shackle that held Varkhul. Whoever wears it cannot be held."),
        ],
        "power": "hurricane_quake",
    },
    {
        "id": "pyrathrax", "name": "Pyrathrax", "title": "The Ruby Cataclysm", "channel": CASTER,
        "scores": (20, 22, 12, 10, 18, 24),
        "skills": ["dread_presence", "volcanic_wrath", "magma_heart"],
        "fight_turns": 14, "hit_hp_pct": 10, "speed_pct": 150, "armor_pct": 30, "dodge_pct": 20, "shards": 25,
        "lore": "A machine built to hold a volcano's heart. The heart won.",
        "flavor": "Six legs, two wings, and a furnace where mercy should be.",
        "relics": [
            ("cataclysm_talon", "Cataclysm Talon", 0, 0, 0, 3, 50,
             {"damage_pct": 140},
             "A claw that remembers every fire it started."),
            ("rubyheart_aegis", "Rubyheart Aegis", 1, 1, 0, 12, 300,
             {"hp_pct": 150},
             "Three rubies, still beating. They burn whatever strikes them."),
            ("emberwing_pinion", "Emberwing Pinion", 2, 2, 1, 1, 25,
             {"speed_pct": 30, "damage_pct": 60, "dodge_pct": 8},
             "One feather of the wing that blotted out the sun."),
        ],
        "power": "skyfire_cataclysm",
    },
]


def write(path: str, text: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def skill_tres(skill_id: str) -> str:
    name, kind, channel, every, below, effects, desc = SKILLS[skill_id]
    out = ['[gd_resource type="Resource" script_class="SkillDef" format=3]', "",
           '[ext_resource type="Script" path="res://src/core/defs/skill_def.gd" id="1_skill"]',
           '[ext_resource type="Script" path="res://src/core/defs/skill_effect.gd" id="2_effect"]', ""]
    for i, (ek, pct, hits) in enumerate(effects):
        out += [f'[sub_resource type="Resource" id="Effect_{i}"]', 'script = ExtResource("2_effect")',
                f"kind = {ek}", f"pct = {pct}", f"hits = {hits}", ""]
    refs = ", ".join(f'SubResource("Effect_{i}")' for i in range(len(effects)))
    out += ["[resource]", 'script = ExtResource("1_skill")', f'id = &"{skill_id}"', f'display_name = "{name}"',
            f"kind = {kind}", f"channel = {channel}", f"every_turns = {every}", f"hp_below_pct = {below}",
            f'effects = Array[ExtResource("2_effect")]([{refs}])', f'description = "{desc}"', ""]
    return "\n".join(out)


def enemy_tres(m: dict) -> str:
    s = m["scores"]
    out = ['[gd_resource type="Resource" script_class="EnemyDef" format=3]', "",
           f'[ext_resource type="Texture2D" path="res://assets/sprites/mythic/{m["id"]}.webp" id="tex_sprite"]',
           '[ext_resource type="Script" path="res://src/core/defs/enemy_def.gd" id="1_enemy"]',
           '[ext_resource type="Script" path="res://src/core/defs/ability_block.gd" id="2_ability"]',
           '[ext_resource type="Script" path="res://src/core/defs/skill_def.gd" id="3_skill"]']
    for sk in m["skills"]:
        out.append(f'[ext_resource type="Resource" path="res://data/mythic/skills/{sk}.tres" id="sk_{sk}"]')
    out += ["", '[sub_resource type="Resource" id="Resource_scores"]', 'script = ExtResource("2_ability")',
            f"strength = {s[0]}", f"intellect = {s[1]}", f"dexterity = {s[2]}", f"agility = {s[3]}",
            f"zeal = {s[4]}", f"resilience = {s[5]}", "", "[resource]", 'script = ExtResource("1_enemy")',
            f'id = &"{m["id"]}"', f'display_name = "{m["name"]}"', f'channel = {m["channel"]}',
            'abilities = SubResource("Resource_scores")', "hp_pct = 100", "attack_pct = 100", "defense_pct = 100",
            "is_boss = true", "is_super = true", "min_stage = 0", f'flavor_text = "{m["flavor"]}"',
            'sprite = ExtResource("tex_sprite")',
            'skills = Array[ExtResource("3_skill")]([' + ", ".join(f'ExtResource("sk_{sk}")' for sk in m["skills"]) + "])", ""]
    return "\n".join(out)


def relic_tres(m: dict, relic: tuple) -> str:
    rid, name, slot, main_stat, main_ability, base, per, bonus, flavor = relic
    out = ['[gd_resource type="Resource" script_class="RelicDef" format=3]', "",
           '[ext_resource type="Script" path="res://src/core/mythic/relic_def.gd" id="1_relic"]',
           f'[ext_resource type="Resource" path="res://data/mythic/skills/{m["power"]}.tres" id="sk_power"]', "",
           "[resource]", 'script = ExtResource("1_relic")', f'id = &"{rid}"', f'display_name = "{name}"',
           f"slot = {slot}", f"main_stat = {main_stat}", f"main_ability = {main_ability}", f"base_stat = {base}",
           f"stat_per_item_level_x100 = {per}", f'mythic_id = &"{m["id"]}"', "main_bonus_pct = 300",
           "affix_bonus_pct = 250"]
    for key in ("hp_pct", "damage_pct", "speed_pct", "dodge_pct"):
        out.append(f"{key} = {bonus.get(key, 0)}")
    out += ['power = ExtResource("sk_power")', f'flavor_text = "{flavor}"', ""]
    return "\n".join(out)


def mythic_tres(m: dict) -> str:
    out = ['[gd_resource type="Resource" script_class="MythicDef" format=3]', "",
           '[ext_resource type="Script" path="res://src/core/mythic/mythic_def.gd" id="1_mythic"]',
           '[ext_resource type="Script" path="res://src/core/mythic/relic_def.gd" id="2_relic"]',
           f'[ext_resource type="Resource" path="res://data/enemies/mythic/{m["id"]}.tres" id="enemy"]']
    for r in m["relics"]:
        out.append(f'[ext_resource type="Resource" path="res://data/mythic/relics/{r[0]}.tres" id="r_{r[0]}"]')
    out += ["", "[resource]", 'script = ExtResource("1_mythic")', f'id = &"{m["id"]}"', 'enemy = ExtResource("enemy")',
            f'title = "{m["title"]}"',
            'relics = Array[ExtResource("2_relic")]([' + ", ".join(f'ExtResource("r_{r[0]}")' for r in m["relics"]) + "])"]
    for key in ("fight_turns", "hit_hp_pct", "speed_pct", "armor_pct", "dodge_pct", "shards"):
        out.append(f"{key} = {m[key]}")
    out += [f'lore = "{m["lore"]}"', ""]
    return "\n".join(out)


def roster_tres() -> str:
    out = ['[gd_resource type="Resource" script_class="MythicRoster" format=3]', "",
           '[ext_resource type="Script" path="res://src/core/mythic/mythic_roster.gd" id="1_roster"]',
           '[ext_resource type="Script" path="res://src/core/mythic/mythic_def.gd" id="2_mythic"]']
    for m in MYTHICS:
        out.append(f'[ext_resource type="Resource" path="res://data/mythic/{m["id"]}.tres" id="m_{m["id"]}"]')
    out += ["", "[resource]", 'script = ExtResource("1_roster")', "min_ascensions = 10", "odds_per_mille = 1", "vengeance_hp_pct = 80", "vengeance_damage_pct = 12",
            'mythics = Array[ExtResource("2_mythic")]([' + ", ".join(f'ExtResource("m_{m["id"]}")' for m in MYTHICS) + "])", ""]
    return "\n".join(out)


def main() -> None:
    for sid in SKILLS:
        write(os.path.join(OUT, "skills", sid + ".tres"), skill_tres(sid))
    for m in MYTHICS:
        write(os.path.join(ENEMY_OUT, m["id"] + ".tres"), enemy_tres(m))
        for r in m["relics"]:
            write(os.path.join(OUT, "relics", r[0] + ".tres"), relic_tres(m, r))
        write(os.path.join(OUT, m["id"] + ".tres"), mythic_tres(m))
    write(os.path.join(OUT, "roster.tres"), roster_tres())
    print("mythic data written")


if __name__ == "__main__":
    main()
