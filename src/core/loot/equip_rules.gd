class_name EquipRules
extends RefCounted
## Equipping from the bag, and auto-equip of upgrades.


## Moves a bag item onto a unit; the piece it replaces returns to the bag.
static func equip(state: GameState, unit_index: int, uid: int) -> bool:
	if unit_index < 0 or unit_index >= state.roster.size():
		return false
	var item := state.inventory.remove(uid)
	if item == null:
		return false
	var unit := state.roster[unit_index]
	var old: GearItem = unit.gear[item.slot]
	unit.gear[item.slot] = item
	if old != null:
		state.inventory.items.append(old)
	return true


## Party members first, then reserves: equips any bag item that outscores the worn piece.
## Returns one [unit_index, slot, uid] entry per change.
static func auto_equip(state: GameState, catalog: Catalog, b: BalanceConfig) -> Array[PackedInt32Array]:
	var changes: Array[PackedInt32Array] = []
	for unit_index: int in _priority_order(state):
		var unit := state.roster[unit_index]
		var channel := catalog.find_unit(unit.def_id).channel
		for slot: int in DefEnums.GearSlot.size():
			var worn: GearItem = unit.gear[slot]
			var best: GearItem = null
			var best_score: int = GearMath.item_score(worn, channel, b) if worn != null else -1
			for item: GearItem in state.inventory.items:
				if item.slot == slot:
					var score := GearMath.item_score(item, channel, b)
					if score > best_score:
						best = item
						best_score = score
			if best != null and equip(state, unit_index, best.uid):
				changes.append(PackedInt32Array([unit_index, slot, best.uid]))
	return changes


static func _priority_order(state: GameState) -> PackedInt32Array:
	var order := state.party.duplicate()
	for index: int in state.roster.size():
		if not order.has(index):
			order.append(index)
	return order


## The roster unit a new piece is measured against (loot notices compare it with what this unit
## wears). With auto-equip on: the first unit, party first, whose score it raises in its slot,
## which is the unit auto-equip hands it to. With auto-equip off: the unit whose score it raises
## most (party first on a tie). When it raises nobody's: the first active unit.
static func best_user(state: GameState, item: GearItem, catalog: Catalog, b: BalanceConfig) -> int:
	var order := _priority_order(state)
	var best: int = order[0] if not order.is_empty() else 0
	var best_gain: int = 0
	for unit_index: int in order:
		var unit := state.roster[unit_index]
		var channel := catalog.find_unit(unit.def_id).channel
		var worn: GearItem = unit.gear[item.slot]
		var gain := GearMath.item_score(item, channel, b) - (GearMath.item_score(worn, channel, b) if worn != null else -1)
		if gain > best_gain:
			if state.auto_equip:
				return unit_index
			best = unit_index
			best_gain = gain
	return best
