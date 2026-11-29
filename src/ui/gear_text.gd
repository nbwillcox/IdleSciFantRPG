class_name GearText
extends RefCounted
## Names and stat lines for gear pieces. Reads item fields; computes nothing.

const SEPARATOR: String = "  ·  "
const NBSP: String = " "
## Looks like SEPARATOR, but a wrapping label may only break after the dot, so a stat such as
## "POWER +110" never splits across lines (artifacts carry 5 bonus stats and need to wrap).
const WRAP_SEPARATOR: String = NBSP + NBSP + "·" + NBSP + " "


static func item_name(item: GearItem, catalog: Catalog) -> String:
	var def := catalog.find_gear(item.def_id)
	var base := def.display_name if def != null else String(item.def_id)
	return "%s %s" % [catalog.rarity(item.tier).display_name, base]


static func rarity_color(tier: int, catalog: Catalog) -> Color:
	return Palette.rarity(catalog.rarity(tier).color_token)


## One line of stats for a wrapping label, optionally led by the slot name. Lines only break
## between stats.
static func stat_line(item: GearItem, with_slot: bool = false) -> String:
	var parts := PackedStringArray()
	if with_slot:
		parts.append(UiFormat.slot_name(item.slot))
	parts.append("iL %d" % item.item_level)
	match item.main_stat:
		DefEnums.GearStat.POWER:
			parts.append("POWER +%s" % UiFormat.short_text(item.main_value))
		DefEnums.GearStat.HP:
			parts.append("HP +%s" % UiFormat.short_text(item.main_value))
		DefEnums.GearStat.ABILITY:
			parts.append("%s +%s" % [UiFormat.ability_name(item.main_ability), UiFormat.short_text(item.main_value)])
	for i: int in item.affix_abilities.size():
		parts.append("%s +%s" % [UiFormat.ability_name(item.affix_abilities[i]), UiFormat.short_text(item.affix_values[i])])
	if item.is_artifact():
		parts.append("ARTIFACT: +DAMAGE")
	for i: int in parts.size():
		parts[i] = parts[i].replace(" ", NBSP)
	return WRAP_SEPARATOR.join(parts)


## The piece's stats alone, main stat first: ["POWER +40", "STR +11", ...] (short numbers).
static func stat_parts(item: GearItem) -> PackedStringArray:
	var parts := PackedStringArray()
	match item.main_stat:
		DefEnums.GearStat.POWER:
			parts.append("POWER +%s" % UiFormat.short_text(item.main_value))
		DefEnums.GearStat.HP:
			parts.append("HP +%s" % UiFormat.short_text(item.main_value))
		DefEnums.GearStat.ABILITY:
			parts.append("%s +%s" % [UiFormat.ability_name(item.main_ability), UiFormat.short_text(item.main_value)])
	for i: int in item.affix_abilities.size():
		parts.append("%s +%s" % [UiFormat.ability_name(item.affix_abilities[i]), UiFormat.short_text(item.affix_values[i])])
	return parts


## Stats joined for a wrapping label that only breaks between stats.
static func join_wrapping(parts: PackedStringArray) -> String:
	var out := PackedStringArray()
	for part: String in parts:
		out.append(part.replace(" ", NBSP))
	return WRAP_SEPARATOR.join(out)


## The artifact effect in words, from the balance ("ARTIFACT · +15% DAMAGE").
static func artifact_line(b: BalanceConfig) -> String:
	return "ARTIFACT  ·  +%d%% DAMAGE" % b.artifact_damage_pct


## Multi-line tooltip: name, slot and item level, then every stat on its own line.
static func tooltip(item: GearItem, catalog: Catalog, b: BalanceConfig) -> String:
	var lines := PackedStringArray([item_name(item, catalog), "%s%sitem level %d" % [UiFormat.slot_name(item.slot), SEPARATOR, item.item_level]])
	match item.main_stat:
		DefEnums.GearStat.POWER:
			lines.append("Weapon power +%s" % UiFormat.int_text(item.main_value))
		DefEnums.GearStat.HP:
			lines.append("Max HP +%s" % UiFormat.int_text(item.main_value))
		DefEnums.GearStat.ABILITY:
			lines.append("%s +%s" % [UiFormat.ability_name(item.main_ability), UiFormat.int_text(item.main_value)])
	for i: int in item.affix_abilities.size():
		lines.append("%s +%s (bonus)" % [UiFormat.ability_name(item.affix_abilities[i]), UiFormat.int_text(item.affix_values[i])])
	if item.is_artifact():
		lines.append("Artifact: +%d%% damage" % b.artifact_damage_pct)
	return "\n".join(lines)


## "Rare Arc Blade (iL 37)" in its rarity color, for the battle log.
static func log_name(item_def: StringName, tier: int, item_level: int, catalog: Catalog) -> String:
	var def := catalog.find_gear(item_def)
	var text := "%s %s (iL %d)" % [catalog.rarity(tier).display_name, def.display_name if def != null else String(item_def), item_level]
	return UiFormat.colored(text, rarity_color(tier, catalog))
