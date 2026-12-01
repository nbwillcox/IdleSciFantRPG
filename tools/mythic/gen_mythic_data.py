"""Writes the mythic boss data: data/mythic/*.tres (roster, mythics, relics, skills) and
data/enemies/mythic/*.tres. All numbers live in this file; rerun after changing them:
    python tools/mythic/gen_mythic_data.py
    python tools/mythic/gen_mythic_data.py --check   (writes nothing; exit 1 if a file differs)

Relic powers and their awakening tiers are POWERS: tier 0 is the power as it drops, every
tier adds AWAKEN_STEP_PCT % to each number in SCALED, and the tiers listed under "awaken"
change how it works (an added effect, another cadence, more hits).
"""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "data/mythic")
ENEMY_OUT = os.path.join(ROOT, "data/enemies/mythic")

# SkillEffect.Kind
DAMAGE_ALL, MULTI_HIT, HEAL_LOWEST, MAX_HP_PCT, ATB_START_PCT, DAMAGE_PCT, SELF_DAMAGE_PCT, SUMMON, SHIELD, ATB_DRAIN, SHRED, HEAL_ALL, ATB_GAIN = range(13)
ACTIVE, PASSIVE = 0, 1
MELEE, RANGED, CASTER = 0, 1, 2

# Awakening (MythicRules.awaken). Costs are per tier, tier 1 first.
AWAKEN_STEP_PCT = 6          # each tier: + this % of the base number, on every SCALED effect
AWAKEN_STAT_PCT = 10         # each tier: + this % of the relic's own HP, damage, and speed bonuses
AWAKEN_CORES = [20, 40, 70, 110, 160]
AWAKEN_ECHOES = [1, 1, 1, 2, 2]
ECHOES_PER_KILL = 1          # a repeat kill, in active play
ECHOES_FULL_SET = 2          # the same, once every relic of that mythic is owned
VENGEANCE_RELICS_MAX = 7     # relics past this many anger the mythics no further (every awakening tier still does)
VENGEANCE_TIER_HP_PCT = 8    # every awakening tier among those relics: + this % HP
VENGEANCE_TIER_DAMAGE_PCT = 1  # and + this % damage
MASTERY_SKILL_HP_PCT = 16    # every squad member fighting with a second skill (unit mastery): + this % HP
SCALED = (DAMAGE_ALL, MULTI_HIT, HEAL_LOWEST, HEAL_ALL)

# The powers the relics grant the party. "text" is the description: {every} is the cadence,
# {0} {1} ... the pct of each base effect, {h0} ... its hits. "awaken" maps a tier to
# (change, sentence): ("add", effect) appends an effect ({pct} in its sentence is its number at
# that tier), ("every", n) sets the cadence, ("hits", index, n) sets an effect's hits.
POWERS = {
    "hurricane_quake": {
        "name": "Hurricane Quake", "channel": MELEE, "every": 4,
        "effects": [(DAMAGE_ALL, 170, 1), (DAMAGE_ALL, 130, 1), (ATB_DRAIN, 50, 1)],
        "text": "{every}: a torrential hurricane tears through every foe ({0}%), the ground splits "
                "beneath them ({1}%), and the quake knocks half of every foe's gauge away.",
        "awaken": {
            3: (("add", (SHRED, 15, 1)), "The ground stays broken: every foe loses 15% of its armor for the rest of the fight."),
            5: (("add", (ATB_GAIN, 15, 1)), "The squad rides the wind: every other ally's gauge fills by 15%."),
        },
    },
    "skyfire_cataclysm": {
        "name": "Skyfire Cataclysm", "channel": CASTER, "every": 4,
        "effects": [(MULTI_HIT, 90, 5), (DAMAGE_ALL, 150, 1), (SHRED, 35, 1)],
        "text": "{every}: {h0} lightning strikes ({0}% each), a firestorm over every foe ({1}%), and "
                "the volcano's heat melts 35% of their armor for the rest of the fight.",
        "awaken": {
            3: (("add", (SELF_DAMAGE_PCT, 10, 1)), "The wielder burns hotter with every casting: +10% damage for the rest of the fight."),
            5: (("add", (ATB_DRAIN, 20, 1)), "Thunder staggers every foe: each loses 20% of its gauge."),
        },
    },
    "ghost_fleet_barrage": {
        "name": "Ghost Fleet Barrage", "channel": RANGED, "every": 4,
        "effects": [(MULTI_HIT, 70, 6), (DAMAGE_ALL, 110, 1)],
        "text": "{every}: {h0} shells from a fleet that is not there ({0}% each), then the whole line fires "
                "on every foe ({1}%).",
        "awaken": {
            3: (("add", (SHRED, 20, 1)), "Hull-breakers: every foe loses 20% of its armor for the rest of the fight."),
            5: (("hits", 0, 8), "Two more hulls join the line: eight shells, not six."),
        },
    },
    "sevenfold_orbit": {
        "name": "Sevenfold Orbit", "channel": MELEE, "every": 3,
        "effects": [(MULTI_HIT, 55, 7), (ATB_GAIN, 20, 1)],
        "text": "{every}: {h0} orbiting blades strike ({0}% each), and every other ally's gauge fills by 20%.",
        "awaken": {
            3: (("add", (ATB_DRAIN, 25, 1)), "Time slows for the enemy: every foe loses 25% of its gauge."),
            5: (("add", (DAMAGE_ALL, 80, 1)), "The orbit widens: the blades also sweep every foe ({pct}%)."),
        },
    },
    "lantern_bloom": {
        "name": "Lantern Bloom", "channel": CASTER, "every": 4,
        "effects": [(DAMAGE_ALL, 180, 1), (HEAL_LOWEST, 20, 1)],
        "text": "{every}: glowing spores burst over every foe ({0}%), and the most hurt ally is mended for "
                "{1}% of the wielder's attack.",
        "awaken": {
            3: (("add", (HEAL_ALL, 6, 1)), "The bloom spreads: every ally is also mended, for {pct}% of the wielder's attack."),
            5: (("add", (SHRED, 20, 1)), "The spores take root: every foe loses 20% of its armor for the rest of the fight."),
        },
    },
    "total_eclipse": {
        "name": "Total Eclipse", "channel": MELEE, "every": 4,
        "effects": [(DAMAGE_ALL, 135, 1), (DAMAGE_ALL, 135, 1), (SHRED, 25, 1)],
        "text": "{every}: the sun hand burns every foe ({0}%), the moon hand follows ({1}%), and the dark "
                "strips 25% of their armor for the rest of the fight.",
        "awaken": {
            3: (("add", (ATB_GAIN, 20, 1)), "In the dark the squad moves first: every other ally's gauge fills by 20%."),
            5: (("every", 3), "Sun and moon align sooner: it comes every 3rd turn."),
        },
    },
}

# id: (name, kind, channel, every_turns, hp_below, [(effect kind, pct, hits)], description)
SKILLS = {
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
    "dead_fleet_broadside": ("Dead Fleet Broadside", ACTIVE, RANGED, 3, 0,
        [(MULTI_HIT, 68, 4), (SHRED, 10, 1)],
        "Every 3rd turn: four broadsides from the wrecks in its hide (68% each), and the shells strip 10% of the party's armor."),
    "hull_breach": ("Hull Breach", ACTIVE, RANGED, 0, 50,
        [(SHIELD, 20, 1), (SELF_DAMAGE_PCT, 35, 1)],
        "Once, below 50% HP: the bulkheads slam shut. A shield of 20% max HP, and +35% damage for the rest of the fight."),
    "orbiting_blades": ("Orbiting Blades", ACTIVE, MELEE, 2, 0,
        [(MULTI_HIT, 62, 3)],
        "Every 2nd turn: three orbiting blades sweep through the party (62% each)."),
    "stopped_clock": ("Stopped Clock", ACTIVE, MELEE, 0, 40,
        [(ATB_DRAIN, 100, 1), (SELF_DAMAGE_PCT, 30, 1)],
        "Once, below 40% HP: it stops the clock. Every gauge is emptied, and it deals +30% damage for the rest of the fight."),
    "spore_burst": ("Spore Burst", ACTIVE, CASTER, 3, 0,
        [(DAMAGE_ALL, 80, 1), (HEAL_LOWEST, 150, 1)],
        "Every 3rd turn: a cloud of glowing spores bursts over the party (80%), and the rot knits its own wounds."),
    "brood_bloom": ("Brood Bloom", ACTIVE, CASTER, 0, 50,
        [(SHIELD, 30, 1), (DAMAGE_ALL, 95, 1)],
        "Once, below 50% HP: the hive blooms. A shield of 30% max HP, and spores over the whole party (95%)."),
    "twin_strike": ("Twin Strike", ACTIVE, MELEE, 2, 0,
        [(MULTI_HIT, 95, 2)],
        "Every 2nd turn: both hands strike at once (95% each)."),
    "totality": ("Totality", ACTIVE, MELEE, 0, 35,
        [(SELF_DAMAGE_PCT, 60, 1), (ATB_DRAIN, 40, 1)],
        "Once, below 35% HP: totality. The light goes out: +60% damage for the rest of the fight, and 40% of every gauge is lost."),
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
    {
        "id": "thalassor", "name": "Thalassor", "title": "The Drowned Armada", "channel": RANGED,
        "scores": (20, 14, 20, 10, 16, 24),
        "skills": ["dread_presence", "dead_fleet_broadside", "hull_breach"],
        "fight_turns": 18, "hit_hp_pct": 11, "speed_pct": 138, "armor_pct": 36, "dodge_pct": 8, "shards": 25,
        "lore": "A fleet went into the void and did not come back as ships. It came back as one thing.",
        "flavor": "A hundred hulls, one hunger. Its engines still answer distress calls.",
        "relics": [
            ("armada_keel", "Keel of the Drowned Armada", 0, 0, 0, 3, 50,
             {"damage_pct": 100, "hp_pct": 60},
             "The spine of the first ship it swallowed. It still points toward the fleet."),
        ],
        "power": "ghost_fleet_barrage",
    },
    {
        "id": "horolyth", "name": "Horolyth", "title": "The Clockwork Seraph", "channel": MELEE,
        "scores": (18, 16, 22, 22, 18, 16),
        "skills": ["dread_presence", "orbiting_blades", "stopped_clock"],
        "fight_turns": 16, "hit_hp_pct": 14, "speed_pct": 160, "armor_pct": 24, "dodge_pct": 28, "shards": 25,
        "lore": "Built to keep the hours of a dead world. It decided the hours were wrong.",
        "flavor": "Wings of a thousand blades, and a mainspring that has never run down.",
        "relics": [
            ("mainspring_halo", "Mainspring Halo", 2, 2, 0, 1, 25,
             {"speed_pct": 60, "damage_pct": 50, "dodge_pct": 8},
             "It still ticks. Wear it and the world seems to wait for you."),
        ],
        "power": "sevenfold_orbit",
    },
    {
        "id": "myxara", "name": "Myxara", "title": "The Lantern Rot", "channel": CASTER,
        "scores": (14, 24, 12, 10, 20, 22),
        "skills": ["dread_presence", "spore_burst", "brood_bloom"],
        "fight_turns": 19, "hit_hp_pct": 10, "speed_pct": 150, "armor_pct": 28, "dodge_pct": 10, "shards": 25,
        "lore": "The hive grew through a station's walls until the station was the hive. She is what it crowned.",
        "flavor": "Her lanterns light the dark so that you will walk toward them.",
        "relics": [
            ("lantern_shroud", "Lantern Shroud", 1, 1, 0, 12, 300,
             {"hp_pct": 160, "dodge_pct": 4},
             "A cloak of living light. It grows back whatever is cut from it."),
        ],
        "power": "lantern_bloom",
    },
    {
        "id": "syzygy", "name": "Syzygy", "title": "The Eclipse Warden", "channel": MELEE,
        "scores": (22, 20, 16, 16, 20, 20),
        "skills": ["dread_presence", "twin_strike", "totality"],
        "fight_turns": 16, "hit_hp_pct": 12, "speed_pct": 165, "armor_pct": 30, "dodge_pct": 16, "shards": 25,
        "lore": "A warden was set to guard the door between a sun and its moon. It has let nothing through, not even the light.",
        "flavor": "Noon burns in its hands and midnight in its horns.",
        "relics": [
            ("eclipse_gauntlet", "Eclipse Gauntlet", 0, 0, 0, 3, 50,
             {"damage_pct": 130, "speed_pct": 20},
             "The warden's burning hand. It is still noon wherever it points."),
        ],
        "power": "total_eclipse",
    },
]


FILES: dict = {}  # path -> text, filled by write() and flushed (or compared) by main()

NUMBER_WORDS = {1: "one", 2: "two", 3: "three", 4: "four", 5: "five", 6: "six", 7: "seven", 8: "eight", 9: "nine", 10: "ten", 12: "twelve"}
ORDINALS = {2: "2nd", 3: "3rd"}


def write(path: str, text: str) -> None:
    FILES[path] = text


def max_tier() -> int:
    return len(AWAKEN_CORES)


def power_at(power_id: str, tier: int) -> tuple:
    """The SKILLS-shaped row of a relic power at an awakening tier."""
    p = POWERS[power_id]
    scale = 100 + AWAKEN_STEP_PCT * tier
    effects = [(k, (pct * scale + 50) // 100 if k in SCALED else pct, hits) for (k, pct, hits) in p["effects"]]
    every = p["every"]
    notes = []
    for at in sorted(p["awaken"]):
        if at > tier:
            continue
        change, sentence = p["awaken"][at]
        if change[0] == "add":
            k, pct, hits = change[1]
            effects.append((k, (pct * scale + 50) // 100 if k in SCALED else pct, hits))
            sentence = sentence.replace("{pct}", str(effects[-1][1]))
        elif change[0] == "every":
            every = change[1]
        elif change[0] == "hits":
            k, pct, _ = effects[change[1]]
            effects[change[1]] = (k, pct, change[2])
        notes.append(sentence)
    fields = {"every": "Every %s turn" % ORDINALS.get(every, "%dth" % every)}
    for i, (_, pct, hits) in enumerate(effects):
        fields[str(i)] = pct
        fields["h%d" % i] = NUMBER_WORDS.get(hits, str(hits))
    text = p["text"]
    for key, value in fields.items():
        text = text.replace("{%s}" % key, str(value))
    return (p["name"], ACTIVE, p["channel"], every, 0, effects, " ".join([text] + notes))


def power_file(power_id: str, tier: int) -> str:
    return power_id if tier == 0 else "%s_t%d" % (power_id, tier)


def awaken_texts(power_id: str) -> list:
    out = []
    for t in range(1, max_tier() + 1):
        change, sentence = POWERS[power_id]["awaken"].get(t, ((None,), ""))
        if change[0] == "add" and change[1][0] in SCALED:
            sentence = sentence.replace("{pct}", str((change[1][1] * (100 + AWAKEN_STEP_PCT * t) + 50) // 100))
        out.append(sentence)
    return out


def skill_tres(skill_id: str, row: tuple = None) -> str:
    name, kind, channel, every, below, effects, desc = row if row else SKILLS[skill_id]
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
    out.append('[ext_resource type="Script" path="res://src/core/defs/skill_def.gd" id="3_skill"]')
    for t in range(max_tier() + 1):
        out.append(f'[ext_resource type="Resource" path="res://data/mythic/skills/{power_file(m["power"], t)}.tres" id="p_{t}"]')
    out += ["", "[resource]", 'script = ExtResource("1_mythic")', f'id = &"{m["id"]}"', 'enemy = ExtResource("enemy")',
            f'title = "{m["title"]}"',
            'relics = Array[ExtResource("2_relic")]([' + ", ".join(f'ExtResource("r_{r[0]}")' for r in m["relics"]) + "])"]
    for key in ("fight_turns", "hit_hp_pct", "speed_pct", "armor_pct", "dodge_pct", "shards"):
        out.append(f"{key} = {m[key]}")
    out += [f'lore = "{m["lore"]}"',
            'powers = Array[ExtResource("3_skill")]([' + ", ".join(f'ExtResource("p_{t}")' for t in range(max_tier() + 1)) + "])",
            "awaken_text = PackedStringArray(" + ", ".join('"%s"' % t for t in awaken_texts(m["power"])) + ")", ""]
    return "\n".join(out)


def roster_tres() -> str:
    out = ['[gd_resource type="Resource" script_class="MythicRoster" format=3]', "",
           '[ext_resource type="Script" path="res://src/core/mythic/mythic_roster.gd" id="1_roster"]',
           '[ext_resource type="Script" path="res://src/core/mythic/mythic_def.gd" id="2_mythic"]']
    for m in MYTHICS:
        out.append(f'[ext_resource type="Resource" path="res://data/mythic/{m["id"]}.tres" id="m_{m["id"]}"]')
    out += ["", "[resource]", 'script = ExtResource("1_roster")', "min_ascensions = 10", "odds_per_mille = 1", "vengeance_hp_pct = 80", "vengeance_damage_pct = 12",
            f"vengeance_relics_max = {VENGEANCE_RELICS_MAX}",
            f"vengeance_tier_hp_pct = {VENGEANCE_TIER_HP_PCT}", f"vengeance_tier_damage_pct = {VENGEANCE_TIER_DAMAGE_PCT}",
            f"mastery_skill_hp_pct = {MASTERY_SKILL_HP_PCT}",
            "awaken_cores = PackedInt32Array(" + ", ".join(str(n) for n in AWAKEN_CORES) + ")",
            "awaken_echoes = PackedInt32Array(" + ", ".join(str(n) for n in AWAKEN_ECHOES) + ")",
            f"awaken_stat_pct = {AWAKEN_STAT_PCT}", f"echoes_per_kill = {ECHOES_PER_KILL}", f"echoes_full_set = {ECHOES_FULL_SET}",
            'mythics = Array[ExtResource("2_mythic")]([' + ", ".join(f'ExtResource("m_{m["id"]}")' for m in MYTHICS) + "])", ""]
    return "\n".join(out)


def main() -> int:
    assert len(AWAKEN_CORES) == len(AWAKEN_ECHOES)
    for sid in SKILLS:
        write(os.path.join(OUT, "skills", sid + ".tres"), skill_tres(sid))
    for pid in POWERS:
        assert all(1 <= t <= max_tier() for t in POWERS[pid]["awaken"]), pid
        for t in range(max_tier() + 1):
            write(os.path.join(OUT, "skills", power_file(pid, t) + ".tres"), skill_tres(pid, power_at(pid, t)))
    for m in MYTHICS:
        write(os.path.join(ENEMY_OUT, m["id"] + ".tres"), enemy_tres(m))
        for r in m["relics"]:
            write(os.path.join(OUT, "relics", r[0] + ".tres"), relic_tres(m, r))
        write(os.path.join(OUT, m["id"] + ".tres"), mythic_tres(m))
    write(os.path.join(OUT, "roster.tres"), roster_tres())
    if "--check" in sys.argv:
        stale = []
        for path, text in FILES.items():
            try:
                with open(path, encoding="utf-8", newline="") as f:
                    same = f.read() == text
            except OSError:
                same = False
            if not same:
                stale.append(os.path.relpath(path, ROOT))
        for path in stale:
            print("differs: " + path.replace(os.sep, "/"))
        print("mythic data: %d files checked, %d differ" % (len(FILES), len(stale)))
        return 1 if stale else 0
    for path, text in FILES.items():
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
    print("mythic data written: %d files" % len(FILES))
    return 0


if __name__ == "__main__":
    sys.exit(main())
