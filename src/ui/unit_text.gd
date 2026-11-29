class_name UnitText
extends RefCounted
## Tooltip text for units and enemies. Reads definitions and core rules; changes nothing.

const SEPARATOR: String = "  ·  "


## A roster or recruit unit at `level` (start level for recruits): look, scores, and skills.
static func unit_tooltip(def: UnitDef, level: int, b: BalanceConfig) -> String:
	var lines := PackedStringArray()
	lines.append(SEPARATOR.join(PackedStringArray([def.display_name, "Lv %d" % level, UiFormat.channel_name(def.channel), UiFormat.flavor_name(def.flavor)])))
	if not def.flavor_text.is_empty():
		lines.append(def.flavor_text)
	lines.append("Base scores (before gear): " + scores_line(Progression.abilities_at_level(def.abilities, level, b)))
	for skill: SkillDef in def.skills:
		lines.append("%s: %s" % [skill.display_name, skill.description])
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
