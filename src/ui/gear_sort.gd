class_name GearSort
extends RefCounted
## What the Gear screen lists and in which order (presentation only: the bag itself never
## changes). Filters pick a slot; sorts order by slot, score change, item level, rarity, or name.
## Every tie falls back to the piece's uid, so two identical-looking pieces always keep the same
## order and stay two rows. Score changes come from the same score auto-equip uses
## (GearMath.item_score for the unit's channel), against the piece the unit wears in that slot.

enum Filter { ALL, WEAPONS, ARMOR, ACCESSORIES }
enum Sort { TYPE, SCORE, ITEM_LEVEL, RARITY, NAME }

const FILTER_NAMES: PackedStringArray = ["ALL", "WEAPONS", "ARMOR", "ACCESSORIES"]
## What each filter is called when it finds nothing ("No accessories in the bag.").
const FILTER_NOUNS: PackedStringArray = ["gear", "weapons", "armor", "accessories"]
const SORT_NAMES: PackedStringArray = ["TYPE", "SCORE", "ITEM LEVEL", "RARITY", "NAME"]


## The slot a filter keeps, or -1 for every slot.
static func slot_of(filter: Filter) -> int:
	return -1 if filter == Filter.ALL else int(filter) - 1


static func keeps(filter: Filter, item: GearItem) -> bool:
	return filter == Filter.ALL or item.slot == slot_of(filter)


## Auto-equip score of `item` for roster unit `unit_index`.
static func score(state: GameState, unit_index: int, item: GearItem, catalog: Catalog, b: BalanceConfig) -> int:
	if item == null:
		return 0
	var def := catalog.find_unit(state.roster[unit_index].def_id)
	return GearMath.item_score(item, def.channel, b)


## How much `item` would change the unit's auto-equip score in its slot (0 for an empty slot's
## score, so anything beats an empty slot).
static func change(state: GameState, unit_index: int, item: GearItem, catalog: Catalog, b: BalanceConfig) -> int:
	var worn: GearItem = state.roster[unit_index].gear[item.slot]
	return score(state, unit_index, item, catalog, b) - score(state, unit_index, worn, catalog, b)


## The bag pieces `filter` keeps, in `sort` order, for roster unit `unit_index`.
static func listed(state: GameState, unit_index: int, filter: Filter, sort: Sort, catalog: Catalog, b: BalanceConfig) -> Array[GearItem]:
	var keys: Dictionary[int, Array] = {}
	var out: Array[GearItem] = []
	for item: GearItem in state.inventory.items:
		if not keeps(filter, item):
			continue
		out.append(item)
		keys[item.uid] = _key(state, unit_index, item, sort, catalog, b)
	out.sort_custom(func(x: GearItem, y: GearItem) -> bool: return _before(keys[x.uid], keys[y.uid]))
	return out


## A sort key: a list compared item by item; numbers that should come first high are negated.
static func _key(state: GameState, unit_index: int, item: GearItem, sort: Sort, catalog: Catalog, b: BalanceConfig) -> Array:
	var delta := change(state, unit_index, item, catalog, b)
	match sort:
		Sort.SCORE:
			return [-delta, item.slot, item.uid]
		Sort.ITEM_LEVEL:
			return [-item.item_level, item.slot, -delta, item.uid]
		Sort.RARITY:
			return [-item.tier, item.slot, -delta, item.uid]
		Sort.NAME:
			return [GearText.item_name(item, catalog), -item.item_level, item.uid]
	return [item.slot, -delta, item.uid]


static func _before(a: Array, b: Array) -> bool:
	for i: int in mini(a.size(), b.size()):
		if a[i] != b[i]:
			return a[i] < b[i]
	return false


## Icon file for a piece: its gear base's own icon (gear_<def id>.svg), else its slot's.
static func icon_file(item_def: StringName, slot: int) -> String:
	var file := "gear_%s.svg" % item_def
	if IconSources.SVG.has(file):
		return file
	match slot:
		DefEnums.GearSlot.ARMOR:
			return "gear_brass_cuirass.svg"
		DefEnums.GearSlot.ACCESSORY:
			return "gear_ion_band.svg"
	return "gear_arc_blade.svg"


## A rarity's name for a piece of `tier` ("Glowing").
static func rarity_name(tier: int, catalog: Catalog) -> String:
	return catalog.rarity(tier).display_name
