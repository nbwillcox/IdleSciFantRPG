extends "res://tests/test_case.gd"
## Expeditions in the sim (ARCHITECTURE.md section 21, change 84): reserve units go out for
## minutes of active play and come back with materials, supplies, gold and XP; nothing moves
## while the player is away; the slot cap holds; rewards come from a seeded roll; a unit that
## is out can be neither fielded nor swapped in.

const FRAME: float = 1.0 / 60.0
const NOW: float = 1_800_000_000.0
const AWAY_S: float = 7200.0
const HARBOR: StringName = &"harbor_salvage"
const STEPPE: StringName = &"steppe_survey"
const DIVE: StringName = &"riftglass_dive"

var _saved_state: GameState
var _saved_loop: StageLoop
var _saved_running: bool = false


func _keep() -> void:
	_saved_state = Game.state
	_saved_loop = Game.loop
	_saved_running = Game.running
	ActivePlay.reset()


func _restore() -> void:
	Game.stop()
	Game.state = _saved_state
	Game.loop = _saved_loop
	Game.running = _saved_running
	Game.take_clock_note()
	ActivePlay.reset()


## Eight units at level 60, the first four active, every environment unlocked.
func _state(seed_number: int = 31) -> GameState:
	var state := make_state(first_ids(8), 60, 40, seed_number)
	state.run_best_stage = 40
	for env: EnvironmentDef in catalog.environments:
		if not state.unlocked_envs.has(env.id):
			state.unlocked_envs.append(env.id)
	return state


## The roster index of the `n`-th reserve unit that is at home.
func _reserve(state: GameState, n: int = 0) -> int:
	var seen := 0
	for index: int in state.roster.size():
		if not state.party.has(index) and not ExpeditionRules.is_out(state, state.roster[index].def_id):
			if seen == n:
				return index
			seen += 1
	return -1


func _send(state: GameState, dest: StringName, n: int = 0) -> ExpeditionRules.Result:
	return ExpeditionRules.send(state, dest, _reserve(state, n), catalog, balance)


func test_six_destinations_one_in_each_of_six_places() -> void:
	check_eq(catalog.expeditions.size(), 6, "six destinations")
	var places: Dictionary[StringName, bool] = {}
	var minutes: Dictionary[int, bool] = {}
	for def: ExpeditionDef in catalog.expeditions:
		check(def.is_valid(), "%s is sound" % def.id)
		check(catalog.find_environment(def.environment) != null, "%s is set in a real environment" % def.id)
		check([15, 30, 60, 120].has(def.minutes), "%s takes 15, 30, 60 or 120 minutes (%d)" % [def.id, def.minutes])
		check(not def.flavor_text.is_empty(), "%s is described" % def.id)
		places[def.environment] = true
		minutes[def.minutes] = true
	check_eq(places.size(), 6, "no two share a place")
	check_eq(minutes.size(), 4, "all four lengths are on offer")
	check(catalog.validate().is_empty(), "the catalog is sound: %s" % ", ".join(catalog.validate()))
	check(balance.validate().is_empty(), "the balance is sound: %s" % ", ".join(balance.validate()))
	check_eq(balance.expedition_slots, 2, "two slots to start with")


func test_only_reserve_units_leave_and_only_for_open_places() -> void:
	var state := _state()
	check_eq(ExpeditionRules.check_send(state, &"nowhere", _reserve(state), catalog, balance), ExpeditionRules.Result.UNKNOWN, "an unknown destination is refused")
	check_eq(ExpeditionRules.check_send(state, HARBOR, 99, catalog, balance), ExpeditionRules.Result.UNKNOWN, "so is an unknown unit")
	check_eq(ExpeditionRules.check_send(state, HARBOR, state.party[0], catalog, balance), ExpeditionRules.Result.IN_SQUAD, "a unit in the active squad stays")
	var fresh := make_state(first_ids(6), 10, 1, 4)
	check(ExpeditionRules.is_open(fresh, catalog.find_expedition(HARBOR), catalog), "a new run can reach the harbor")
	check_eq(ExpeditionRules.check_send(fresh, DIVE, _reserve(fresh), catalog, balance), ExpeditionRules.Result.LOCKED, "but not a place it has not unlocked")
	check_eq(_send(state, HARBOR), ExpeditionRules.Result.OK, "a reserve unit leaves")
	var trip := state.expeditions[0]
	check_eq(int(trip[ExpeditionRules.KEY_LEFT]), 15 * 60, "for the destination's minutes, in seconds")
	check_eq(state.expedition_count, 1, "and the count of departures moves")
	check(ExpeditionRules.is_out(state, state.roster[_reserve_out(state)].def_id), "the unit is out")
	check_eq(ExpeditionRules.check_send(state, STEPPE, _reserve_out(state), catalog, balance), ExpeditionRules.Result.OUT, "and cannot leave twice")


## The roster index of the unit on expedition 0.
func _reserve_out(state: GameState) -> int:
	var id := StringName(str(state.expeditions[0][ExpeditionRules.KEY_UNIT]))
	for index: int in state.roster.size():
		if state.roster[index].def_id == id:
			return index
	return -1


func test_the_slot_cap_holds_and_a_star_raises_it() -> void:
	var state := _state()
	check_eq(ExpeditionRules.slots(state, catalog, balance), balance.expedition_slots, "the balance's slots")
	check_eq(_send(state, HARBOR, 0), ExpeditionRules.Result.OK, "one out")
	check_eq(_send(state, STEPPE, 0), ExpeditionRules.Result.OK, "two out")
	check_eq(_send(state, DIVE, 0), ExpeditionRules.Result.NO_SLOT, "the third is refused")
	check_eq(state.expeditions.size(), 2, "and nothing changed")
	check_eq(state.expedition_count, 2, "nor did the count")
	var star := catalog.constellation.find(&"o_outriders")
	check(star != null and star.kind == StarNodeDef.Kind.EXPEDITION_SLOT, "the Constellation has a star for it")
	state.constellation.append(&"o_outriders")
	check_eq(ExpeditionRules.slots(state, catalog, balance), balance.expedition_slots + 1, "which adds a slot")
	check_eq(_send(state, DIVE, 0), ExpeditionRules.Result.OK, "so a third may leave")
	check(Constellation.effect_text(star, balance).contains("1 more expedition may be out"), "the star says so")
	# A returned expedition holds its slot until it is claimed.
	ExpeditionRules.advance(state, 1 << 30)
	check_eq(_send(state, HARBOR, 0), ExpeditionRules.Result.NO_SLOT, "a returned, unclaimed expedition still holds its slot")


func test_time_moves_them_only_as_it_is_handed_out() -> void:
	var state := _state()
	_send(state, HARBOR, 0)
	_send(state, STEPPE, 0)
	check(ExpeditionRules.advance(state, 0).is_empty() and ExpeditionRules.advance(state, -9).is_empty(), "no time moves nothing")
	check_eq(int(state.expeditions[0][ExpeditionRules.KEY_LEFT]), 900, "untouched")
	check(ExpeditionRules.advance(state, 899).is_empty(), "one second short, nobody is back")
	check(not ExpeditionRules.is_back(state.expeditions[0]), "not yet")
	check_eq(ExpeditionRules.advance(state, 1), PackedInt32Array([0]), "at its time the first comes back")
	check(ExpeditionRules.is_back(state.expeditions[0]) and not ExpeditionRules.is_back(state.expeditions[1]), "the longer one is still out")
	check(ExpeditionRules.claim(state, 1, catalog, balance) == null, "an expedition that is still out cannot be claimed")
	check(ExpeditionRules.advance(state, 10).is_empty(), "a returned one is not announced again")
	check_eq(ExpeditionRules.advance(state, 5000), PackedInt32Array([1]), "then the second")
	check_eq(int(state.expeditions[1][ExpeditionRules.KEY_LEFT]), 0, "and time never runs below zero")


func test_level_and_mastery_raise_the_odds_and_the_haul() -> void:
	var state := _state()
	var def := catalog.find_expedition(DIVE)
	var unit := state.roster[_reserve(state)]
	unit.level = 1
	check_eq(ExpeditionRules.success_pct(state, def, unit, balance), def.success_pct, "a level 1 unit has the destination's odds")
	check_eq(ExpeditionRules.reward_pct(state, unit, balance), 100, "and its haul")
	unit.level = 100
	check_eq(ExpeditionRules.success_pct(state, def, unit, balance), def.success_pct + 10, "100 levels: +10%")
	check_eq(ExpeditionRules.reward_pct(state, unit, balance), 110, "and +10% haul")
	unit.level = 5000
	check_eq(ExpeditionRules.success_pct(state, def, unit, balance), def.success_pct + balance.expedition_success_level_max, "the level bonus is capped")
	check_eq(ExpeditionRules.reward_pct(state, unit, balance), 100 + balance.expedition_reward_level_max, "for the haul too")
	state.mastery[unit.def_id] = MasteryRules.xp_for(10, balance)
	check_eq(ExpeditionRules.success_pct(state, def, unit, balance), def.success_pct + 20 + 20, "mastery 10 adds 20% more")
	check_eq(ExpeditionRules.reward_pct(state, unit, balance), 100 + 50 + 50, "and half again to the haul")
	check_eq(ExpeditionRules.success_pct(state, catalog.find_expedition(HARBOR), unit, balance), 100, "the chance never passes 100")
	# Both are fixed when the unit leaves.
	ExpeditionRules.send(state, DIVE, _reserve(state), catalog, balance)
	unit.level = 1
	state.mastery.clear()
	check_eq(int(state.expeditions[0][ExpeditionRules.KEY_CHANCE]), def.success_pct + 40, "the odds it left with stay")
	check_eq(int(state.expeditions[0][ExpeditionRules.KEY_REWARD]), 200, "and so does the haul")


func test_rewards_come_from_a_seeded_roll() -> void:
	var first := _state(77)
	var second := _state(77)
	var other := _state(78)
	for state: GameState in [first, second, other]:
		_send(state, DIVE, 0)
		ExpeditionRules.advance(state, 1 << 30)
	var a := ExpeditionRules.outcome(first, 0, catalog, balance)
	var b := ExpeditionRules.outcome(second, 0, catalog, balance)
	check_eq([a.success, a.materials, a.gold, a.xp, a.supplies], [b.success, b.materials, b.gold, b.xp, b.supplies], "the same save rolls the same expedition the same way")
	var again := ExpeditionRules.outcome(first, 0, catalog, balance)
	check_eq([a.success, a.materials, a.supplies], [again.success, again.materials, again.supplies], "looking twice changes nothing")
	# Over many seeds: both outcomes happen, and neither the chance nor the swing leaves its band.
	var def := catalog.find_expedition(DIVE)
	var wins := 0
	var seen: Dictionary[int, bool] = {}
	for seed_number: int in 300:
		var state := _state(seed_number)
		_send(state, DIVE, 0)
		ExpeditionRules.advance(state, 1 << 30)
		var out := ExpeditionRules.outcome(state, 0, catalog, balance)
		var share := int(state.expeditions[0][ExpeditionRules.KEY_REWARD])
		if out.success:
			wins += 1
			check_eq(out.supplies.size(), def.supplies, "seed %d: a success brings its supplies" % seed_number)
		else:
			share = IntMath.apply_pct(share, balance.expedition_fail_pct)
			check(out.supplies.is_empty(), "seed %d: a failure brings none" % seed_number)
		for grade: int in Materials.GRADES:
			var full := IntMath.apply_pct(def.materials[grade], share)
			check(out.materials[grade] >= IntMath.apply_pct(full, balance.expedition_swing_min_pct) and out.materials[grade] <= IntMath.apply_pct(full, balance.expedition_swing_max_pct),
				"seed %d: grade %d within the swing (%d of %d)" % [seed_number, grade, out.materials[grade], full])
		seen[out.materials[0]] = true
	var chance := int(_chance_of(DIVE))
	check(absi(wins * 100 / 300 - chance) <= 8, "about %d%% succeed (%d of 300)" % [chance, wins])
	check(seen.size() > 3, "and the amounts vary")
	# The second expedition of a save is its own roll.
	var twice := _state(77)
	_send(twice, DIVE, 0)
	_send(twice, DIVE, 0)
	check(int(twice.expeditions[0][ExpeditionRules.KEY_N]) != int(twice.expeditions[1][ExpeditionRules.KEY_N]), "each departure has its own number")


func _chance_of(dest: StringName) -> int:
	var state := _state(1)
	return ExpeditionRules.success_pct(state, catalog.find_expedition(dest), state.roster[_reserve(state)], balance)


func test_a_claim_pays_once_and_frees_the_unit() -> void:
	var state := _state(5)
	var index := _reserve(state)
	var unit := state.roster[index]
	ExpeditionRules.send(state, DIVE, index, catalog, balance)
	check(ExpeditionRules.claim(state, 0, catalog, balance) == null, "nothing to claim while it is out")
	ExpeditionRules.advance(state, 120 * 60)
	var expected := ExpeditionRules.outcome(state, 0, catalog, balance)
	var gold := state.gold
	var level := unit.level
	var xp := unit.xp
	var stock := state.materials.duplicate()
	var supplies_before := 0
	for def: ConsumableDef in catalog.consumables:
		supplies_before += Supplies.count(state, def.id)
	var out := ExpeditionRules.claim(state, 0, catalog, balance)
	check(out != null and out.dest == DIVE and out.unit == unit.def_id, "the claim names the place and the unit")
	check_eq([out.success, out.materials, out.gold, out.xp], [expected.success, expected.materials, expected.gold, expected.xp], "and pays what the roll said")
	for grade: int in Materials.GRADES:
		check_eq(Materials.count(state, grade), stock[grade] + out.materials[grade], "%s arrives" % Materials.name_of(grade))
	check_eq(state.gold, gold + out.gold, "the gold arrives")
	check(out.gold > 0 and out.xp > 0, "the dive pays both gold and XP (%d, %d)" % [out.gold, out.xp])
	check(unit.level > level or unit.xp == xp + out.xp, "the XP goes to the unit that went")
	check_eq(out.levels, unit.level - level, "and its levels are counted")
	var supplies_after := 0
	for def: ConsumableDef in catalog.consumables:
		supplies_after += Supplies.count(state, def.id)
	check_eq(supplies_after - supplies_before, out.supplies.size(), "the supplies it kept are in the bag")
	check(state.expeditions.is_empty() and not ExpeditionRules.is_out(state, unit.def_id), "the slot and the unit are free")
	check(ExpeditionRules.claim(state, 0, catalog, balance) == null, "a second claim pays nothing")
	check_eq(state.gold, gold + out.gold, "truly nothing")
	# A recall brings the unit home with empty hands.
	ExpeditionRules.send(state, HARBOR, index, catalog, balance)
	var before := state.materials.duplicate()
	check_eq(ExpeditionRules.recall(state, 0), ExpeditionRules.Result.OK, "a unit can be called home early")
	check(state.expeditions.is_empty() and state.materials == before, "it brings nothing")
	check_eq(ExpeditionRules.recall(state, 0), ExpeditionRules.Result.UNKNOWN, "and there is nothing left to recall")


func test_materials_are_counted_by_grade() -> void:
	var state := _state()
	check_eq(Materials.GRADES, 3, "three grades")
	check_eq([Materials.count(state, 0), Materials.count(state, 1), Materials.count(state, 2)], [0, 0, 0], "a run starts with none")
	Materials.add(state, 1, 5)
	Materials.add(state, 9, 5)
	Materials.add(state, 0, -3)
	check_eq(Array(state.materials), [0, 5, 0], "only a real grade and a real amount count")
	check(not Materials.spend(state, 1, 6), "more than is held cannot be spent")
	check(Materials.spend(state, 1, 2) and Materials.count(state, 1) == 3, "what is held can")
	check(not Materials.spend(state, 1, -1) and Materials.count(state, 7) == 0, "no negative amounts, no fourth grade")
	check_eq(Materials.name_of(0), "Scrap Plating", "each grade has a name")


func test_a_unit_that_is_out_can_be_neither_fielded_nor_swapped_in() -> void:
	var state := _state()
	var index := _reserve(state)
	ExpeditionRules.send(state, HARBOR, index, catalog, balance)
	check(Recruiting.set_active(state, state.party[3], false, balance, catalog), "a squad member steps down")
	check(not Recruiting.set_active(state, index, true, balance, catalog), "but the unit that is out cannot take the place")
	check(not state.party.has(index), "it stays out of the squad")
	var loop := StageLoop.new(balance, catalog, state)
	loop.set_manual(true)
	var guard := 0
	while not loop.battle.is_waiting() and guard < 2000:
		loop.tick()
		guard += 1
	check(loop.battle.is_waiting(), "a unit waits for its command")
	var ready := loop.battle.ready[0]
	check_eq(loop.command(ready.id, Battle.Command.SWAP, index), Battle.Refusal.BAD_TARGET, "nor can it be swapped in by command")
	var free := _reserve(state, 1)
	check_eq(loop.command(ready.id, Battle.Command.SWAP, free), Battle.Refusal.OK, "a reserve unit that is home can")
	# Back but unclaimed is still out; claimed is home.
	ExpeditionRules.advance(state, 1 << 30)
	check(not Recruiting.set_active(state, index, true, balance, catalog), "returned and unclaimed, it still cannot be fielded")
	ExpeditionRules.claim(state, 0, catalog, balance)
	check(Recruiting.set_active(state, index, true, balance, catalog), "claimed, it can")


func test_expeditions_move_on_the_active_clock_only() -> void:
	_keep()
	Game.state = _state()
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	Game.running = true
	var state := Game.state
	check_eq(Game.send_expedition(HARBOR, _reserve(state)), ExpeditionRules.Result.OK, "the game sends a unit")
	for _n: int in 150:
		ActivePlay.advance(FRAME)
	check_eq(int(state.expeditions[0][ExpeditionRules.KEY_LEFT]), 900 - 2, "2.5 s of play is two seconds of travel")
	Game.paused = true
	for _n: int in 120:
		ActivePlay.advance(FRAME)
	Game.paused = false
	ActivePlay.set_focused(false)
	for _n: int in 120:
		ActivePlay.advance(FRAME)
		Game.loop.tick()
	ActivePlay.set_focused(true)
	ActivePlay.clock.idle_s = float(balance.active_idle_grace_s) + 1.0
	for _n: int in 600:
		ActivePlay.advance(FRAME)
		Game.loop.tick()
	check_eq(int(state.expeditions[0][ExpeditionRules.KEY_LEFT]), 900 - 2, "paused, unfocused, or idle past the grace, it stands still")
	ActivePlay.note_input()
	var back: Array = []
	var listen := func(dest: StringName, unit: StringName) -> void: back.append([dest, unit])
	Events.expedition_returned.connect(listen)
	state.expeditions[0][ExpeditionRules.KEY_LEFT] = 1
	for _n: int in 70:
		ActivePlay.advance(FRAME)
	check_eq(back, [[HARBOR, StringName(str(state.expeditions[0][ExpeditionRules.KEY_UNIT]))]], "its return is announced once")
	Events.expedition_returned.disconnect(listen)
	var claimed: Array = []
	var on_claim := func(dest: StringName, _unit: StringName, _success: bool) -> void: claimed.append(dest)
	Events.expedition_claimed.connect(on_claim)
	check(Game.claim_expedition(0) != null, "the game pays it out")
	check(Game.claim_expedition(0) == null, "once")
	check_eq(claimed, [HARBOR], "and says so once")
	Events.expedition_claimed.disconnect(on_claim)
	check_eq(Game.send_expedition(HARBOR, _reserve(state)), ExpeditionRules.Result.OK, "the unit can go again")
	check_eq(Game.recall_expedition(0), ExpeditionRules.Result.OK, "and be called home")
	_restore()


func test_time_away_moves_no_expedition() -> void:
	_keep()
	var state := _state()
	_send(state, HARBOR, 0)
	_send(state, DIVE, 0)
	var loop := StageLoop.new(balance, catalog, state)
	for _n: int in 500:
		loop.tick()
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	data["version"] = SaveMigrations.CURRENT
	data["last_seen_unix"] = NOW - AWAY_S
	var back: Array = []
	var listen := func(dest: StringName, _unit: StringName) -> void: back.append(dest)
	Events.expedition_returned.connect(listen)
	Game.load_run(data, NOW)
	check(Game.is_catching_up(), "two hours away queues the catch-up")
	while Game.is_catching_up():
		ActivePlay.advance(FRAME)
		Game.call("_run_catch_up_chunk", balance.offline_chunk_ticks)
	check_eq(Game.state.expeditions.size(), 2, "both are still out")
	check_eq(int(Game.state.expeditions[0][ExpeditionRules.KEY_LEFT]), 900, "the fifteen-minute run has not moved in two hours away")
	check_eq(int(Game.state.expeditions[1][ExpeditionRules.KEY_LEFT]), 7200, "nor the long one")
	check_eq(Array(Game.state.materials), [0, 0, 0], "and no materials arrived")
	check(back.is_empty(), "nothing was announced")
	Events.expedition_returned.disconnect(listen)
	_restore()


func test_expeditions_are_saved_and_an_older_save_has_none() -> void:
	var state := _state(9)
	_send(state, HARBOR, 0)
	_send(state, DIVE, 0)
	ExpeditionRules.advance(state, 400)
	Materials.add(state, 0, 12)
	Materials.add(state, 2, 3)
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	var loaded := GameState.from_dict(data)
	check_eq(loaded.expeditions, state.expeditions, "expeditions round-trip through a save")
	check_eq([loaded.expedition_count, Array(loaded.materials)], [2, [12, 0, 3]], "with the count and the materials")
	check(ExpeditionRules.is_out(loaded, StringName(str(state.expeditions[0][ExpeditionRules.KEY_UNIT]))), "the unit is still out after loading")
	var before := ExpeditionRules.outcome(state, 1, catalog, balance)
	var after := ExpeditionRules.outcome(loaded, 1, catalog, balance)
	check_eq([before.success, before.materials], [after.success, after.materials], "and its roll is the same roll")
	check(SaveMigrations.CURRENT >= 16, "expeditions arrived with save version 16")
	var old: Dictionary = data.duplicate(true)
	old.erase("expeditions")
	old.erase("materials")
	old["version"] = 15
	var moved := SaveMigrations.migrate(old)
	check_eq(int(moved["version"]), SaveMigrations.CURRENT, "a version 15 save is brought up to date")
	var fresh := GameState.from_dict(moved)
	check(fresh.expeditions.is_empty() and fresh.expedition_count == 0 and Array(fresh.materials) == [0, 0, 0], "with nobody out and nothing held")
	check_eq(fresh.gold, state.gold, "the rest of the save is as it was")
	var odd: Dictionary = data.duplicate(true)
	odd["expeditions"] = {"out": ["nonsense", {"dest": "harbor_salvage"}, 7], "count": -4}
	odd["materials"] = "many"
	var read := GameState.from_dict(odd)
	check(read.expeditions.is_empty() and read.expedition_count == 0 and Array(read.materials) == [0, 0, 0], "a mangled block reads as none")
	# An expedition whose destination a later build dropped pays nothing and can be recalled.
	var gone := GameState.from_dict(data)
	gone.expeditions[0][ExpeditionRules.KEY_DEST] = "a_place_no_more"
	ExpeditionRules.advance(gone, 1 << 30)
	var out := ExpeditionRules.claim(gone, 0, catalog, balance)
	check(out != null and not out.success and out.gold == 0, "an expedition to nowhere comes home with nothing")
	check_eq(gone.expeditions.size(), 1, "and frees its slot")


func test_they_survive_ascension_and_transcendence() -> void:
	var state := make_state(first_ids(balance.party_size + 2), balance.ascension_min_level + 20, 640, 4242)
	state.ascension.count = balance.transcend_min_ascensions
	state.best_stage = 900
	state.run_start_stage = 1
	state.run_best_stage = 700
	state.transcend_best_stage = 850
	_send(state, HARBOR, 0)
	Materials.add(state, 1, 7)
	var trips := state.expeditions.duplicate(true)
	check(AscensionRules.ascend(state, balance, catalog) >= 0, "the run ascends")
	check_eq(state.expeditions, trips, "the expedition is still out")
	check_eq(Materials.count(state, 1), 7, "and the materials are kept")
	state.ascension.count = maxi(state.ascension.count, balance.transcend_min_ascensions)
	TranscendRules.transcend(state, balance, catalog)
	check_eq(state.expeditions, trips, "after a transcendence too")
	check_eq(Materials.count(state, 1), 7, "with the materials")
	ExpeditionRules.advance(state, 1 << 30)
	check(ExpeditionRules.claim(state, 0, catalog, balance) != null, "and it can still be claimed")
