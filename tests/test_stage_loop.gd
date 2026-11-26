extends "res://tests/test_case.gd"
## The stage loop: victory +1, wipe -3 (floor 1), XP shares, intermission, gold, loot.


func _events_of(events: Array[Dictionary], kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev: Dictionary in events:
		if ev[BattleEvent.KEY_KIND] == kind:
			out.append(ev)
	return out


func _strong_loop() -> StageLoop:
	return StageLoop.new(balance, catalog, make_state(first_ids(balance.party_size), 80, 1, 2024))


func test_victories_climb_one_stage_each() -> void:
	var loop := _strong_loop()
	for _i: int in 4000:
		loop.tick()
	var stages := _events_of(loop.outbox, BattleEvent.STAGE)
	check(stages.size() >= 5, "several stages resolved (%d)" % stages.size())
	var expected: int = 2
	for ev: Dictionary in stages:
		check_eq(ev[BattleEvent.KEY_VALUE], expected, "stage after victory")
		expected += 1
	check_eq(_events_of(loop.outbox, BattleEvent.WIPE).size(), 0, "strong party never wipes")
	check_eq(loop.state.best_stage, loop.state.stage.stage, "best stage tracks the climb")


func test_wipe_drops_three_and_never_below_one() -> void:
	var ids: Array[StringName] = [&"vex_hollowpoint"]
	var loop := StageLoop.new(balance, catalog, make_state(ids, 1, 40, 2024))
	var seen: Array[int] = []
	var guard: int = 0
	while seen.size() < 20 and guard < 400000:
		loop.tick()
		guard += 1
		for ev: Dictionary in loop.outbox:
			if ev[BattleEvent.KEY_KIND] == BattleEvent.STAGE:
				seen.append(ev[BattleEvent.KEY_VALUE])
		loop.outbox.clear()
	check_eq(seen[0], 37, "first wipe from 40 lands on 37")
	for value: int in seen:
		check(value >= balance.stage_floor, "stage %d stays >= 1" % value)
	check(seen.has(1), "eventually pinned at stage 1")


func test_reserves_earn_half_xp() -> void:
	var ids: Array[StringName] = [&"brask_ironvane", &"tamsin_gearwright"]
	var state := make_state(ids, 60, 1, 2024)
	state.roster[1].level = 1
	state.party = PackedInt32Array([0])
	var loop := StageLoop.new(balance, catalog, state)
	while _events_of(loop.outbox, BattleEvent.XP).is_empty():
		loop.tick()
	var xp := _events_of(loop.outbox, BattleEvent.XP)
	check_eq(xp.size(), 2, "both roster units get XP")
	var full: int = Progression.victory_xp(1, false, balance)
	check_eq(xp[0][BattleEvent.KEY_VALUE], full, "active unit gets 100%")
	check_eq(xp[0][BattleEvent.KEY_DST], 0, "active unit in slot 0")
	check_eq(xp[1][BattleEvent.KEY_VALUE], full / 2, "reserve gets 50%")
	check(BattleEvent.has_flag(xp[1], BattleEvent.FLAG_RESERVE), "reserve flagged")
	check(full / 2 < Progression.xp_to_next(1, balance), "test assumes no reserve level-up")
	check_eq(state.roster[1].xp, full / 2, "reserve XP stored")


func test_intermission_then_next_battle() -> void:
	var loop := _strong_loop()
	while _events_of(loop.outbox, BattleEvent.INTERMISSION).is_empty():
		loop.tick()
	var paused_at: int = loop.total_ticks
	loop.outbox.clear()
	while _events_of(loop.outbox, BattleEvent.BATTLE_START).is_empty():
		loop.tick()
	check_eq(loop.total_ticks - paused_at, balance.intermission_ticks, "intermission length")
	check_eq(loop.battle.stage, 2, "next battle is stage 2")


func test_level_ups_reach_the_unit() -> void:
	var ids: Array[StringName] = [&"orin_coilheart"]
	var loop := StageLoop.new(balance, catalog, make_state(ids, 1, 1, 2024))
	for _i: int in 3000:
		loop.tick()
	var ups := _events_of(loop.outbox, BattleEvent.LEVEL_UP)
	check(not ups.is_empty(), "levels gained")
	if not ups.is_empty():
		check_eq(ups[ups.size() - 1][BattleEvent.KEY_VALUE], loop.state.roster[0].level, "event matches unit level")


func test_every_enemy_kill_pays_gold() -> void:
	var loop := StageLoop.new(balance, catalog, make_state(first_ids(balance.party_size), 80, 7, 9))
	for _i: int in 3000:
		loop.tick()
	var kills: int = 0
	for ev: Dictionary in _events_of(loop.outbox, BattleEvent.KO):
		if BattleEvent.has_flag(ev, BattleEvent.FLAG_ENEMY):
			kills += 1
	var paid: int = 0
	for ev: Dictionary in _events_of(loop.outbox, BattleEvent.GOLD):
		paid += int(ev[BattleEvent.KEY_VALUE])
	check(kills > 0, "enemies died")
	check_eq(_events_of(loop.outbox, BattleEvent.GOLD).size(), kills, "one payout per kill")
	check_eq(loop.state.gold, paid, "wallet matches payouts")


func test_victories_drop_and_auto_equip_gear() -> void:
	var loop := StageLoop.new(balance, catalog, make_state(first_ids(balance.party_size), 80, 30, 9))
	for _i: int in 6000:
		loop.tick()
	var drops := _events_of(loop.outbox, BattleEvent.DROP)
	check(drops.size() > 5, "gear dropped (%d)" % drops.size())
	check(not _events_of(loop.outbox, BattleEvent.EQUIP).is_empty(), "auto-equip used drops")
	var worn: int = 0
	for unit: Unit in loop.state.roster:
		for item: GearItem in unit.gear:
			if item != null:
				worn += 1
				check(item.item_level >= 30, "item level equals a stage played")
	check(worn > 0, "units wear gear")
