class_name UnitText
extends RefCounted
## Tooltip text for units and enemies. Reads definitions and core rules; changes nothing.

const SEPARATOR: String = "  ·  "
const MASTERY_TITLE: String = "MASTERY %d"
const AWAKENED_TITLE: String = "AWAKENED"
const NEXT_SKILL: String = "Next: %s at mastery %d"
const NEXT_AWAKEN: String = "Next: awakens at mastery %d (%s)"
const AWAKENED_WITH: String = "Awakened: %s"
const SEASON_REST: String = "Mastery rests during a season run; the squad still earns it."
const MASTERY_HOW: String = "Earned in the active squad while you play; kept through ascension and transcendence."


## "MASTERY 4", or "AWAKENED" at the top level.
static func mastery_title(mastery: int, b: BalanceConfig) -> String:
	return AWAKENED_TITLE if MasteryRules.is_awakened(mastery, b) else MASTERY_TITLE % mastery


## What the unit's mastery unlocks next, by name; at the top, what it awakened with.
static func mastery_next(def: UnitDef, mastery: int, b: BalanceConfig) -> String:
	if def.mastery_skill != null and not MasteryRules.has_skill(mastery, b):
		return NEXT_SKILL % [def.mastery_skill.display_name, b.mastery_skill_level]
	var passive := def.awakened_passive.display_name if def.awakened_passive != null else ""
	if not MasteryRules.is_awakened(mastery, b):
		return NEXT_AWAKEN % [MasteryRules.max_level(b), passive]
	return AWAKENED_WITH % passive


## "Mastery 4 of 10: +8% max HP, +8% damage."
static func mastery_bonus(mastery: int, b: BalanceConfig) -> String:
	return "Mastery %d of %d: +%d%% max HP, +%d%% damage." % [mastery, MasteryRules.max_level(b), b.mastery_hp_pct * mastery, b.mastery_damage_pct * mastery]


## The unit's mastery in full: its bonus now, its second skill and its awakened passive (each
## with the level that unlocks it while it is still locked), and how mastery is earned.
static func mastery_lines(def: UnitDef, mastery: int, b: BalanceConfig) -> PackedStringArray:
	var lines := PackedStringArray([mastery_bonus(mastery, b)])
	if def.mastery_skill != null:
		var lock := "" if MasteryRules.has_skill(mastery, b) else " (mastery %d)" % b.mastery_skill_level
		lines.append("%s%s: %s" % [def.mastery_skill.display_name, lock, def.mastery_skill.description])
	if def.awakened_passive != null:
		var lock := "" if MasteryRules.is_awakened(mastery, b) else " (mastery %d)" % MasteryRules.max_level(b)
		lines.append("%s%s: %s" % [def.awakened_passive.display_name, lock, def.awakened_passive.description])
	lines.append(MASTERY_HOW)
	return lines


## A roster or recruit unit at `level` (start level for recruits): look, scores, and skills;
## with `mastery` >= 0, its mastery too.
static func unit_tooltip(def: UnitDef, level: int, b: BalanceConfig, mastery: int = -1) -> String:
	var lines := PackedStringArray()
	lines.append(SEPARATOR.join(PackedStringArray([def.display_name, "Lv %d" % level, UiFormat.channel_name(def.channel), UiFormat.flavor_name(def.flavor)])))
	if not def.flavor_text.is_empty():
		lines.append(def.flavor_text)
	lines.append("Base scores (before gear): " + scores_line(Progression.abilities_at_level(def.abilities, level, b)))
	for skill: SkillDef in def.skills:
		lines.append("%s: %s" % [skill.display_name, skill.description])
	if mastery >= 0:
		lines.append_array(mastery_lines(def, mastery, b))
	return "\n".join(lines)


static func enemy_tooltip(def: EnemyDef, stage: int, boss: bool) -> String:
	var lines := PackedStringArray()
	var head := PackedStringArray([def.display_name, "Lv %d" % stage, UiFormat.channel_name(def.channel)])
	if boss:
		head.append("BOSS")
	lines.append(SEPARATOR.join(head))
	if not def.flavor_text.is_empty():
		lines.append(def.flavor_text)
	for skill: SkillDef in def.skills:
		lines.append("%s: %s" % [skill.display_name, skill.description])
	return "\n".join(lines)


## "STR 15  INT 8  DEX 10  AGI 9  ZEAL 10  RES 14"
static func scores_line(scores: AbilityBlock) -> String:
	var parts := PackedStringArray()
	for ability: AbilityBlock.Ability in AbilityBlock.ALL:
		parts.append("%s %s" % [UiFormat.ability_name(ability), UiFormat.int_text(scores.get_score(ability))])
	return "  ".join(parts)
