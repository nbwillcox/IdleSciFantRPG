extends RefCounted
## Base for test suites. Methods named test_* are run by tests/run_all.gd.

var failures: PackedStringArray = PackedStringArray()
var checks: int = 0
var balance: BalanceConfig = load("res://data/balance.tres")
var catalog: Catalog = load("res://data/catalog.tres")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	checks += 1
	if actual != expected:
		failures.append("%s: expected %s, got %s" % [message, str(expected), str(actual)])


## A fresh copy of the shipped balance, safe to edit inside one test.
## The balance with the turn-gauge ceiling off (atb_fill_ceiling), for bare battles that drive
## one fighter at a turn a tick.
func free_gauge(b: BalanceConfig = null) -> BalanceConfig:
	var out: BalanceConfig = (b if b != null else balance).duplicate(true)
	out.atb_fill_ceiling = 0
	return out


func balance_copy() -> BalanceConfig:
	return balance.duplicate(true)


func make_party(def_ids: Array[StringName], level: int) -> Array[Combatant]:
	var out: Array[Combatant] = []
	for slot: int in def_ids.size():
		var unit := Unit.new(def_ids[slot], level)
		out.append(CombatantFactory.from_unit(slot, unit, catalog.find_unit(def_ids[slot]), 0, balance))
	return out


## A run with these units at `level`, the first party_size active, starting at `start_stage`.
func make_state(def_ids: Array[StringName], level: int, start_stage: int, seed_number: int) -> GameState:
	var state := GameState.create(balance, seed_number, def_ids)
	for unit: Unit in state.roster:
		unit.level = level
	state.stage.stage = start_stage
	return state


## The first `count` unit ids in catalog order.
func first_ids(count: int) -> Array[StringName]:
	return all_unit_ids().slice(0, count)


func all_unit_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for def: UnitDef in catalog.units:
		out.append(def.id)
	return out
