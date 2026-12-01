class_name Recruiting
extends RefCounted
## Hiring from the 20-unit pool and choosing the active party (ARCHITECTURE.md section 7).
## The starting unit counts toward the 10-unit roster; hires are permanent.

enum Result { OK, UNKNOWN_UNIT, ALREADY_HIRED, ROSTER_FULL, NOT_ENOUGH_GOLD, BANNED }


## The units a new game offers (ARCHITECTURE.md section 7): starter_choices distinct ids,
## shuffled by `seed_number`. The ones not picked stay in the recruit pool.
static func starter_choices(catalog: Catalog, seed_number: int, b: BalanceConfig) -> Array[StringName]:
	var ids: Array[StringName] = []
	for def: UnitDef in catalog.units:
		ids.append(def.id)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_number
	for i: int in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := ids[i]
		ids[i] = ids[j]
		ids[j] = swap
	return ids.slice(0, mini(b.starter_choices, ids.size()))


static func next_cost(state: GameState, b: BalanceConfig) -> int:
	return Economy.recruit_cost(state.hires + 1, b)


static func check_hire(state: GameState, def_id: StringName, catalog: Catalog, b: BalanceConfig) -> Result:
	if catalog.find_unit(def_id) == null:
		return Result.UNKNOWN_UNIT
	if state.banned.has(def_id): # A weekly season keeps some units out.
		return Result.BANNED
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
	if state.party.size() < Constellation.party_cap(state, catalog, b):
		state.party.append(state.roster.size() - 1)
	return Result.OK


## Adds or removes a roster unit from the active party. At least one unit stays active, never
## more than Constellation.party_cap (party_size without a catalog), and never a unit that is
## out on an expedition.
static func set_active(state: GameState, roster_index: int, active: bool, b: BalanceConfig, catalog: Catalog = null) -> bool:
	if roster_index < 0 or roster_index >= state.roster.size():
		return false
	var slot: int = state.party.find(roster_index)
	if active:
		if slot >= 0 or state.party.size() >= Constellation.party_cap(state, catalog, b):
			return false
		if ExpeditionRules.is_out(state, state.roster[roster_index].def_id):
			return false # Out on an expedition: it cannot be fielded until it is claimed or recalled.
		state.party.append(roster_index)
		return true
	if slot < 0 or state.party.size() <= 1:
		return false
	state.party.remove_at(slot)
	return true
