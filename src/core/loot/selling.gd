class_name Selling
extends RefCounted
## Selling from the bag (ARCHITECTURE.md section 3). A bag piece is junk when it would not
## improve any roster unit, by the same score auto-equip uses. Artifacts are never junk; they
## sell on their own button, and their rarity's sell_pct makes them worth about 10x anything else.
## Price: (sell_base + sell_per_item_level x item level) x the rarity's sell_pct.


static func value(item: GearItem, catalog: Catalog, b: BalanceConfig) -> int:
	var gold: int = IntMath.linear_x100(b.sell_base, b.sell_per_item_level_x100, item.item_level)
	return IntMath.apply_pct(gold, catalog.rarity(item.tier).sell_pct)


static func is_junk(state: GameState, item: GearItem, catalog: Catalog, b: BalanceConfig) -> bool:
	if item.special:
		return false
	for unit: Unit in state.roster:
		var worn: GearItem = unit.gear[item.slot]
		if worn == null:
			return false
		var channel := catalog.find_unit(unit.def_id).channel
		if GearMath.item_score(item, channel, b) > GearMath.item_score(worn, channel, b):
			return false
	return true


static func junk(state: GameState, catalog: Catalog, b: BalanceConfig) -> Array[GearItem]:
	var out: Array[GearItem] = []
	for item: GearItem in state.inventory.items:
		if is_junk(state, item, catalog, b):
			out.append(item)
	return out


static func junk_value(state: GameState, catalog: Catalog, b: BalanceConfig) -> int:
	return total_value(junk(state, catalog, b), catalog, b)


## Every artifact in the bag. Worn artifacts are not in the bag, so they are never sold.
static func artifacts(state: GameState) -> Array[GearItem]:
	var out: Array[GearItem] = []
	for item: GearItem in state.inventory.items:
		if item.special:
			out.append(item)
	return out


static func total_value(items: Array[GearItem], catalog: Catalog, b: BalanceConfig) -> int:
	var total: int = 0
	for item: GearItem in items:
		total += value(item, catalog, b)
	return total


## Sells every junk piece for gold. Returns [pieces sold, gold earned].
static func sell_junk(state: GameState, catalog: Catalog, b: BalanceConfig) -> PackedInt32Array:
	return _sell(state, junk(state, catalog, b), catalog, b)


## Sells every artifact in the bag for gold. Returns [pieces sold, gold earned].
static func sell_artifacts(state: GameState, catalog: Catalog, b: BalanceConfig) -> PackedInt32Array:
	return _sell(state, artifacts(state), catalog, b)


static func _sell(state: GameState, items: Array[GearItem], catalog: Catalog, b: BalanceConfig) -> PackedInt32Array:
	var gold := total_value(items, catalog, b)
	for item: GearItem in items:
		state.inventory.remove(item.uid)
	state.gold += gold
	return PackedInt32Array([items.size(), gold])
