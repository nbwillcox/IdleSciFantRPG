class_name GearText
extends RefCounted
## Names and stat lines for gear pieces. Reads item fields; computes nothing.

const SEPARATOR: String = "  ·  "


static func item_name(item: GearItem, catalog: Catalog) -> String:
	var def := catalog.find_gear(item.def_id)
	var base := def.display_name if def != null else String(item.def_id)
	return "%s %s" % [catalog.rarity(item.tier).display_name, base]


static func rarity_color(tier: int, catalog: Catalog) -> Color:
	return Palette.rarity(catalog.rarity(tier).color_token)


static func stat_line(item: GearItem) -> String:
	var parts := PackedStringArray(["iL %d" % item.item_level])
	match item.main_stat:
		DefEnums.GearStat.POWER:
			parts.append("POWER +%d" % item.main_value)
		DefEnums.GearStat.HP:
			parts.append("HP +%d" % item.main_value)
		DefEnums.GearStat.ABILITY:
			parts.append("%s +%d" % [UiFormat.ability_name(item.main_ability), item.main_value])
	for i: int in item.affix_abilities.size():
		parts.append("%s +%d" % [UiFormat.ability_name(item.affix_abilities[i]), item.affix_values[i]])
	if item.special:
		parts.append("ARTIFACT: +DAMAGE")
	return SEPARATOR.join(parts)


## Multi-line tooltip: name, slot and item level, then every stat on its own line.
static func tooltip(item: GearItem, catalog: Catalog, b: BalanceConfig) -> String:
	var lines := PackedStringArray([item_name(item, catalog), "%s%sitem level %d" % [UiFormat.slot_name(item.slot), SEPARATOR, item.item_level]])
	match item.main_stat:
		DefEnums.GearStat.POWER:
			lines.append("Weapon power +%d" % item.main_value)
		DefEnums.GearStat.HP:
			lines.append("Max HP +%d" % item.main_value)
		DefEnums.GearStat.ABILITY:
			lines.append("%s +%d" % [UiFormat.ability_name(item.main_ability), item.main_value])
	for i: int in item.affix_abilities.size():
		lines.append("%s +%d (bonus)" % [UiFormat.ability_name(item.affix_abilities[i]), item.affix_values[i]])
	if item.special:
		lines.append("Artifact: +%d%% damage" % b.artifact_damage_pct)
	return "\n".join(lines)


## "Rare Arc Blade (iL 37)" in its rarity color, for the battle log.
static func log_name(item_def: StringName, tier: int, item_level: int, catalog: Catalog) -> String:
	var def := catalog.find_gear(item_def)
	var text := "%s %s (iL %d)" % [catalog.rarity(tier).display_name, def.display_name if def != null else String(item_def), item_level]
	return UiFormat.colored(text, rarity_color(tier, catalog))
