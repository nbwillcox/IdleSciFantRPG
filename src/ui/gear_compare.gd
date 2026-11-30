class_name GearCompare
extends RefCounted
## The stat-by-stat difference between a piece and the piece it would replace, in words. The
## Gear screen's row tooltips and the battle log's loot notices both read it, so a piece is
## compared the same way wherever it shows. Reads item fields only; rules stay in core (the
## SCORE figure is still GearMath's auto-equip score, and an artifact's effect is Artifacts').

const POWER: String = "POWER"
const HP: String = "HP"
const NO_CHANGE: String = "No stat changes."
const VERSUS_TEXT: String = "Against %s's equipped %s:"
const VERSUS_EMPTY: String = "Against %s's empty %s slot:"


## One entry per stat either piece has, main stats first: [label, worn value, new value].
static func stats(item: GearItem, worn: GearItem) -> Array[Array]:
	var out: Array[Array] = []
	for stat: int in [DefEnums.GearStat.POWER, DefEnums.GearStat.HP]:
		var old := _main(worn, stat)
		var new := _main(item, stat)
		if old != 0 or new != 0:
			out.append([POWER if stat == DefEnums.GearStat.POWER else HP, old, new])
	for ability: AbilityBlock.Ability in AbilityBlock.ALL:
		var old := worn.ability_bonus(ability) if worn != null else 0
		var new := item.ability_bonus(ability) if item != null else 0
		if old != 0 or new != 0:
			out.append([UiFormat.ability_name(ability), old, new])
	return out


## The difference, one line per stat that changes ("POWER +12 (40 to 52)"), then the effect that
## is gained, lost, or swapped. Stats that stay the same are left out; with none at all it says so.
static func lines(item: GearItem, worn: GearItem, catalog: Catalog, b: BalanceConfig) -> PackedStringArray:
	var out := PackedStringArray()
	for entry: Array in stats(item, worn):
		var delta := int(entry[2]) - int(entry[1])
		if delta != 0:
			out.append("%s %s (%s to %s)" % [entry[0], _signed(delta), UiFormat.int_text(int(entry[1])), UiFormat.int_text(int(entry[2]))])
	var effect := effect_line(item, worn, catalog, b)
	if not effect.is_empty():
		out.append(effect)
	if out.is_empty():
		out.append(NO_CHANGE)
	return out


## What happens to the artifact effect in the swap ("" when nothing does).
static func effect_line(item: GearItem, worn: GearItem, catalog: Catalog, b: BalanceConfig) -> String:
	var new := Artifacts.line_for(item, catalog, b)
	var old := Artifacts.line_for(worn, catalog, b)
	if new == old:
		return ""
	if old.is_empty():
		return "Gains %s" % new
	if new.is_empty():
		return "Loses %s" % old
	return "%s (replaces %s)" % [new, old]


## The heading over a comparison: whose piece, and which.
static func heading(unit_name: String, slot: int, worn: GearItem, catalog: Catalog) -> String:
	if worn == null:
		return VERSUS_EMPTY % [unit_name, UiFormat.slot_name(slot).to_lower()]
	return VERSUS_TEXT % [unit_name, GearText.item_name(worn, catalog)]


## The whole comparison as tooltip text: the heading, then the lines.
static func block(item: GearItem, worn: GearItem, unit_name: String, catalog: Catalog, b: BalanceConfig) -> String:
	return "%s\n%s" % [heading(unit_name, item.slot, worn, catalog), "\n".join(lines(item, worn, catalog, b))]


## The one change worth a loot notice's few words: the biggest stat change by auto-equip weight
## ("+12 POWER"), or the effect when no stat moves; "" when the two are the same.
static func headline(item: GearItem, worn: GearItem, catalog: Catalog, b: BalanceConfig) -> String:
	var best := ""
	var best_weight: int = 0
	for entry: Array in stats(item, worn):
		var delta := int(entry[2]) - int(entry[1])
		var weight := absi(delta) * _weight(str(entry[0]), b)
		if delta != 0 and weight > best_weight:
			best_weight = weight
			best = "%s %s" % [_signed(delta), entry[0]]
	return best if not best.is_empty() else effect_line(item, worn, catalog, b)


static func _main(item: GearItem, stat: int) -> int:
	return item.main_value if item != null and item.main_stat == stat else 0


static func _signed(value: int) -> String:
	return ("+" if value > 0 else "") + UiFormat.int_text(value)


static func _weight(label: String, b: BalanceConfig) -> int:
	if label == POWER:
		return b.score_power_pct
	if label == HP:
		return b.score_hp_pct
	return b.score_ability_pct
