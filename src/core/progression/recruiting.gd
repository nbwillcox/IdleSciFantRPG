class_name Recruiting
extends RefCounted
## Hiring from the 20-unit pool and choosing the active party (ARCHITECTURE.md section 7).
## The starting unit counts toward the 10-unit roster; hires are permanent.

enum Result { OK, UNKNOWN_UNIT, ALREADY_HIRED, ROSTER_FULL, NOT_ENOUGH_GOLD }


static func next_cost(state: GameState, b: BalanceConfig) -> int:
	return Economy.recruit_cost(state.hires + 1, b)


static func check_hire(state: GameState, def_id: StringName, catalog: Catalog, b: BalanceConfig) -> Result:
	if catalog.find_unit(def_id) == null:
		return Result.UNKNOWN_UNIT
	if state.has_unit(def_id):
		return Result.ALREADY_HIRED
	if state.roster.size() >= b.roster_max:
		return Result.ROSTER_FULL
	if state.gold < next_cost(state, b):
		return Result.NOT_ENOUGH_GOLD
	return Result.OK


## Pays for and adds a unit. It joins the active party if a slot is open.
static func hire(state: GameState, def_id: StringName, catalog: Catalog, b: BalanceConfig) -> Result:
	var result := check_hire(state, def_id, catalog, b)
	if result != Result.OK:
		return result
	state.gold -= next_cost(state, b)
	state.hires += 1
	state.roster.append(Unit.new(def_id, b.start_level))
	if state.party.size() < b.party_size:
		state.party.append(state.roster.size() - 1)
	return Result.OK


## Adds or removes a roster unit from the active party. At least one unit stays active.
static func set_active(state: GameState, roster_index: int, active: bool, b: BalanceConfig) -> bool:
	if roster_index < 0 or roster_index >= state.roster.size():
		return false
	var slot: int = state.party.find(roster_index)
	if active:
		if slot >= 0 or state.party.size() >= b.party_size:
			return false
		state.party.append(roster_index)
		return true
	if slot < 0 or state.party.size() <= 1:
		return false
	state.party.remove_at(slot)
	return true
