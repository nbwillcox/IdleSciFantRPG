extends "res://tests/test_case.gd"
## Twenty units, doubling recruit costs, the 10-unit cap, and the active party.


func _fresh() -> GameState:
	var ids: Array[StringName] = [balance.starting_unit_id]
	return make_state(ids, 1, 1, 1)


func _unhired(state: GameState) -> Array[StringName]:
	var out: Array[StringName] = []
	for def: UnitDef in catalog.units:
		if not state.has_unit(def.id):
			out.append(def.id)
	return out


func test_pool_has_twenty_unique_units() -> void:
	check_eq(catalog.units.size(), 20, "20 units")
	var ids := {}
	for def: UnitDef in catalog.units:
		ids[def.id] = true
		check(def.abilities != null and not def.flavor_text.is_empty(), "%s is complete" % def.id)
	check_eq(ids.size(), 20, "ids unique")


func test_recruit_costs_double() -> void:
	# nth hire costs 1000 x 2^(n - 1)
	var expected: Array[int] = [1000, 2000, 4000, 8000, 16000, 32000, 64000, 128000, 256000]
	var total: int = 0
	for n: int in expected.size():
		check_eq(Economy.recruit_cost(n + 1, balance), expected[n], "hire %d" % (n + 1))
		total += expected[n]
	check_eq(total, 511000, "nine hires fill the roster for 511,000")


func test_hiring_spends_gold_and_fills_party() -> void:
	var state := _fresh()
	var target := _unhired(state)[0]
	check_eq(Recruiting.hire(state, target, catalog, balance), Recruiting.Result.NOT_ENOUGH_GOLD, "broke")
	state.gold = 1500
	check_eq(Recruiting.hire(state, target, catalog, balance), Recruiting.Result.OK, "first hire")
	check_eq(state.gold, 500, "paid 1000")
	check_eq(state.roster.size(), 2, "roster grew")
	check_eq(state.party.size(), 2, "joined the party")
	check_eq(Recruiting.next_cost(state, balance), 2000, "next hire doubles")
	state.gold = 100000
	check_eq(Recruiting.hire(state, target, catalog, balance), Recruiting.Result.ALREADY_HIRED, "no duplicates")
	check_eq(Recruiting.hire(state, &"nobody", catalog, balance), Recruiting.Result.UNKNOWN_UNIT, "unknown id")


func test_roster_caps_at_ten_including_starter() -> void:
	var state := _fresh()
	state.gold = 10000000
	var hired: int = 0
	for id: StringName in _unhired(state):
		if Recruiting.hire(state, id, catalog, balance) == Recruiting.Result.OK:
			hired += 1
	check_eq(hired, 9, "nine hires")
	check_eq(state.roster.size(), 10, "roster of 10")
	check_eq(state.party.size(), balance.party_size, "4 active")
	check_eq(10000000 - state.gold, 511000, "spent 511,000")
	check_eq(Recruiting.check_hire(state, _unhired(state)[0], catalog, balance), Recruiting.Result.ROSTER_FULL, "full")


func test_party_changes() -> void:
	var state := _fresh()
	state.gold = 10000000
	for id: StringName in _unhired(state).slice(0, 5):
		Recruiting.hire(state, id, catalog, balance)
	check_eq(state.party, PackedInt32Array([0, 1, 2, 3]), "first four active")
	check(not Recruiting.set_active(state, 5, true, balance), "party full")
	check(Recruiting.set_active(state, 1, false, balance), "bench one")
	check(Recruiting.set_active(state, 5, true, balance), "swap in a reserve")
	check_eq(state.party, PackedInt32Array([0, 2, 3, 5]), "new lineup")
	for index: int in [0, 2, 3]:
		Recruiting.set_active(state, index, false, balance)
	check_eq(state.party.size(), 1, "one left")
	check(not Recruiting.set_active(state, 5, false, balance), "last active unit stays")


func test_hires_fight_in_the_next_battle() -> void:
	var state := _fresh()
	state.gold = 5000
	Recruiting.hire(state, _unhired(state)[0], catalog, balance)
	var loop := StageLoop.new(balance, catalog, state)
	var spawns: int = 0
	for ev: Dictionary in loop.outbox:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.SPAWN and not BattleEvent.has_flag(ev, BattleEvent.FLAG_ENEMY):
			spawns += 1
	check_eq(spawns, 2, "both units fight")
