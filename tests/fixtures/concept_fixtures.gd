extends RefCounted
## The states shown in the approved Gear and Upgrades concepts, built from real game data, for
## tests and screenshots (tools/capture_menus.gd). Not a test file (no test_ prefix).
##
## Gear: Vex Hollowpoint, Kael Voltguard, Tamsin Gearwright, and Hester Boilerheart at level 22,
## all active, ascension 3; Vex wears a Glowing Rivet Maul (iL 40), a Rare Rune Harness (iL 30),
## and a Glowing Ion Band (iL 20); the bag holds the concept's five listed pieces, then 26 more
## rolled by LootRoller from the real gear bases, all junk; 64,342 gold. Upgrades: the same squad,
## 3 hires, upgrade levels 23 / 30 / 36 / 35, and 64,056 gold.

const SQUAD: Array[StringName] = [&"vex_hollowpoint", &"kael_voltguard", &"tamsin_gearwright", &"hester_boilerheart"]
const LEVEL: int = 22
const ASCENSIONS: int = 3
const GEAR_GOLD: int = 64342
const UPGRADES_GOLD: int = 64056
const UPGRADE_LEVELS: Dictionary[StringName, int] = {&"reinforced_plating": 23, &"overcharge_cells": 30,
	&"bounty_contracts": 36, &"tactical_archive": 35}
const BAG_SIZE: int = 31
const JUNK_GOLD: int = 775
const SEED: int = 20261129

const STR := AbilityBlock.Ability.STR
const INT := AbilityBlock.Ability.INT
const DEX := AbilityBlock.Ability.DEX
const AGI := AbilityBlock.Ability.AGI
const ZEAL := AbilityBlock.Ability.ZEAL
const RES := AbilityBlock.Ability.RES


## A piece with exactly these numbers (the concept's fixtures).
static func piece(uid: int, def_id: StringName, tier: int, item_level: int, main_value: int, affixes: Array = [],
		catalog: Catalog = null) -> GearItem:
	var cat: Catalog = catalog if catalog != null else load("res://data/catalog.tres")
	var def := cat.find_gear(def_id)
	var item := GearItem.new()
	item.uid = uid
	item.def_id = def_id
	item.slot = def.slot
	item.main_stat = def.main_stat
	item.main_ability = def.main_ability
	item.tier = tier
	item.item_level = item_level
	item.main_value = main_value
	item.special = cat.rarity(tier).has_special_effect
	for pair: Array in affixes:
		item.affix_abilities.append(pair[0])
		item.affix_values.append(pair[1])
	return item


## The Gear concept's state.
static func gear_state(catalog: Catalog, b: BalanceConfig) -> GameState:
	var state := _squad(catalog, b)
	state.gold = GEAR_GOLD
	var vex := state.roster[0]
	vex.gear[DefEnums.GearSlot.WEAPON] = piece(1, &"rivet_maul", 6, 40, 40, [[STR, 11], [INT, 11], [AGI, 11], [DEX, 11], [RES, 11]], catalog)
	vex.gear[DefEnums.GearSlot.ARMOR] = piece(2, &"rune_harness", 3, 30, 122, [[AGI, 8], [DEX, 8]], catalog)
	vex.gear[DefEnums.GearSlot.ACCESSORY] = piece(3, &"ion_band", 6, 20, 10, [[INT, 6], [RES, 6], [ZEAL, 6], [DEX, 6], [STR, 6]], catalog)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var uid := 10
	# The other three wear real rolls (Rare to Legendary, iL 26-34), so the bag below is junk for
	# every unit, as in the concept.
	for unit_index: int in range(1, state.roster.size()):
		for slot: int in DefEnums.GearSlot.size():
			var def := _base_for(catalog, slot, rng)
			var tier := 3 + rng.randi_range(0, 2)
			state.roster[unit_index].gear[slot] = LootRoller.make_item(def, catalog.rarity(tier), 26 + rng.randi_range(0, 8), uid, rng, b)
			uid += 1
	var listed: Array[GearItem] = [
		piece(101, &"arc_blade", 1, 37, 21, [], catalog),
		piece(102, &"sigil_revolver", 2, 25, 16, [[ZEAL, 7]], catalog),
		piece(103, &"sigil_revolver", 2, 22, 15, [[INT, 6]], catalog),
		piece(104, &"rivet_maul", 1, 18, 12, [], catalog),
		piece(105, &"brass_cuirass", 2, 21, 82, [[DEX, 6]], catalog),
	]
	# The rest of the bag: real armor and accessory rolls, junk for every unit and weaker for Vex
	# than the Good Brass Cuirass, so the concept's five pieces list first under SORT: TYPE; the
	# whole bag sells for JUNK_GOLD, as in the concept.
	uid = 200
	for _attempt: int in 200:
		state.inventory.items.assign(listed)
		while state.inventory.items.size() < BAG_SIZE - 1:
			var def := _base_for(catalog, 1 + rng.randi_range(0, 1), rng)
			var item := LootRoller.make_item(def, catalog.rarity(1 + rng.randi_range(0, 1)), 6 + rng.randi_range(0, 18), uid, rng, b)
			uid += 1
			if _fits(state, item, catalog, b):
				state.inventory.items.append(item)
		# The last piece: a Common accessory whose price lands the total on JUNK_GOLD exactly.
		var left := JUNK_GOLD - Selling.total_value(state.inventory.items, catalog, b)
		var last := LootRoller.make_item(catalog.find_gear(&"ward_ring"), catalog.rarity(1), left - b.sell_base, uid, rng, b)
		uid += 1
		if last.item_level >= 1 and Selling.value(last, catalog, b) == left and _fits(state, last, catalog, b):
			state.inventory.items.append(last)
			break
	state.next_item_uid = uid
	return state


## The Upgrades concept's state (the Gear state's squad, 64,056 gold, the concept's levels).
static func upgrades_state(catalog: Catalog, b: BalanceConfig) -> GameState:
	var state := gear_state(catalog, b)
	state.gold = UPGRADES_GOLD
	return state


static func _squad(catalog: Catalog, b: BalanceConfig) -> GameState:
	var state := GameState.create(b, SEED, SQUAD)
	for unit: Unit in state.roster:
		unit.level = LEVEL
	state.hires = SQUAD.size() - 1
	state.ascension.count = ASCENSIONS
	state.stage.stage = 41
	state.best_stage = 60
	state.run_start_stage = 1
	state.run_best_stage = 41
	state.auto_equip = true
	state.auto_sell_junk = false
	state.auto_sell_artifacts = false
	for id: StringName in UPGRADE_LEVELS:
		state.upgrades[id] = UPGRADE_LEVELS[id]
	return state


## Junk for every unit, and below the concept's listed pieces of its slot for Vex (weapons under
## the Common Rivet Maul's -200, armor under the Good Brass Cuirass's -22).
static func _fits(state: GameState, item: GearItem, catalog: Catalog, b: BalanceConfig) -> bool:
	if not Selling.is_junk(state, item, catalog, b):
		return false
	var delta := GearSort.change(state, 0, item, catalog, b)
	match item.slot:
		DefEnums.GearSlot.WEAPON:
			return delta < -200
		DefEnums.GearSlot.ARMOR:
			return delta < -22
	return true


static func _base_for(catalog: Catalog, slot: int, rng: RandomNumberGenerator) -> GearDef:
	var bases: Array[GearDef] = []
	for def: GearDef in catalog.gear:
		if def.slot == slot:
			bases.append(def)
	return bases[rng.randi_range(0, bases.size() - 1)]
