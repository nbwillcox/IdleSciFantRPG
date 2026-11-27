extends "res://tests/test_case.gd"
## Permanent upgrades (the gold sink) and the regroup rule after a wipe.


func _plating() -> UpgradeDef:
	return catalog.find_upgrade(&"reinforced_plating")


func test_catalog_has_one_track_per_effect() -> void:
	check_eq(catalog.upgrades.size(), DefEnums.UpgradeEffect.size(), "four tracks")
	for effect: int in DefEnums.UpgradeEffect.values():
		var found: int = 0
		for def: UpgradeDef in catalog.upgrades:
			if def.effect == effect:
				found += 1
		check_eq(found, 1, "one track for effect %d" % effect)


func test_prices_grow_geometrically() -> void:
	var def := _plating()
	check_eq(Upgrades.cost_at(def, 0), def.cost_base, "first level costs the base")
	for n: int in range(1, 40):
		var expected := IntMath.apply_pct(Upgrades.cost_at(def, n - 1), IntMath.PERCENT + def.cost_growth_pct)
		check_eq(Upgrades.cost_at(def, n), expected, "level %d grows by cost_growth_pct" % (n + 1))
		check(Upgrades.cost_at(def, n) > Upgrades.cost_at(def, n - 1), "strictly rising at %d" % n)


func test_buying_spends_gold_and_levels_up() -> void:
	var state := make_state(first_ids(1), 1, 1, 7)
	var def := _plating()
	state.gold = def.cost_base - 1
	check_eq(Upgrades.buy(state, def.id, catalog), Upgrades.Result.NOT_ENOUGH_GOLD, "too poor")
	check_eq(Upgrades.level(state, def.id), 0, "nothing bought")
	check_eq(state.gold, def.cost_base - 1, "gold untouched")
	state.gold = 1_000_000
	check_eq(Upgrades.buy(state, def.id, catalog), Upgrades.Result.OK, "bought")
	check_eq(Upgrades.buy(state, def.id, catalog), Upgrades.Result.OK, "bought again")
	check_eq(Upgrades.level(state, def.id), 2, "level 2")
	check_eq(state.gold, 1_000_000 - Upgrades.cost_at(def, 0) - Upgrades.cost_at(def, 1), "paid both prices")
	check_eq(Upgrades.spent(state, def), Upgrades.cost_at(def, 0) + Upgrades.cost_at(def, 1), "spent matches")
	check_eq(Upgrades.buy(state, &"nope", catalog), Upgrades.Result.UNKNOWN, "unknown id")


func test_max_level_caps_a_track() -> void:
	var defs := catalog.duplicate() as Catalog
	var capped := _plating().duplicate() as UpgradeDef
	capped.max_level = 1
	defs.upgrades = [capped]
	var state := make_state(first_ids(1), 1, 1, 7)
	state.gold = 1_000_000
	check_eq(Upgrades.buy(state, capped.id, defs), Upgrades.Result.OK, "first level")
	check_eq(Upgrades.buy(state, capped.id, defs), Upgrades.Result.MAXED, "capped")


func test_bonuses_reach_combat_gold_and_xp() -> void:
	var state := make_state(first_ids(1), 30, 15, 7)
	var unit := state.roster[0]
	var def := catalog.find_unit(unit.def_id)
	var bare := def.duplicate() as UnitDef
	bare.skills = []
	var plain := CombatantFactory.from_unit(0, unit, bare, 0, balance)
	var boosted := CombatantFactory.from_unit(0, unit, bare, 0, balance, 50, 25)
	check_eq(boosted.max_hp, IntMath.apply_pct(plain.max_hp, 150), "+50% max HP")
	check_eq(boosted.damage_pct, plain.damage_pct + 25, "+25% damage")
	for track: UpgradeDef in catalog.upgrades:
		state.upgrades[track.id] = 10
	for effect: int in DefEnums.UpgradeEffect.values():
		check_eq(Upgrades.bonus_pct(state, catalog, effect), 10, "ten levels give +10%")
	var loop := StageLoop.new(balance, catalog, state)
	var expected := CombatantFactory.from_unit(0, unit, def, 0, balance, 10, 10)
	check_eq(loop.battle.combatants[0].max_hp, expected.max_hp, "battle uses the HP bonus")
	check_eq(loop.battle.combatants[0].damage_pct, expected.damage_pct, "battle uses the damage bonus")
	var gold_seen: bool = false
	var xp_seen: bool = false
	var guard: int = 0
	while not (gold_seen and xp_seen) and guard < 50000:
		loop.tick()
		guard += 1
		for ev: Dictionary in loop.outbox:
			if ev[BattleEvent.KEY_KIND] == BattleEvent.GOLD and not gold_seen:
				var base := Economy.gold_per_kill(loop.battle.stage, 0, BattleEvent.has_flag(ev, BattleEvent.FLAG_BOSS), balance)
				check_eq(ev[BattleEvent.KEY_VALUE], IntMath.apply_pct(base, 110), "kill pays +10% gold")
				gold_seen = true
			if ev[BattleEvent.KEY_KIND] == BattleEvent.XP and not xp_seen:
				var reward := Progression.victory_xp(loop.battle.stage, loop.battle.is_boss, balance)
				check_eq(ev[BattleEvent.KEY_VALUE], IntMath.apply_pct(reward, 110), "victory pays +10% XP")
				xp_seen = true
		loop.outbox.clear()
	check(gold_seen and xp_seen, "saw a kill and a victory")


func test_upgrades_survive_save_and_ascension() -> void:
	var state := make_state(first_ids(1), 60, 30, 7)
	state.upgrades[&"overcharge_cells"] = 4
	state.stage.regroup_left = 3
	var restored := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check_eq(Upgrades.level(restored, &"overcharge_cells"), 4, "levels saved")
	check_eq(restored.stage.regroup_left, 3, "regroup count saved")
	check(AscensionRules.ascend(restored, balance) >= 0, "ascended")
	check_eq(Upgrades.level(restored, &"overcharge_cells"), 4, "levels kept through ascension")


func test_regroup_repeats_the_stage_after_a_wipe() -> void:
	var b := balance_copy()
	b.regroup_victories = 2
	var state := StageState.new(20)
	check_eq(state.on_wipe(b), 17, "knocked back three")
	check(state.is_regrouping(), "regrouping after a wipe")
	check_eq(state.on_victory(b), 17, "first regroup win repeats")
	check_eq(state.on_victory(b), 17, "second regroup win repeats")
	check(not state.is_regrouping(), "regroup done")
	check_eq(state.on_victory(b), 18, "then pushes on")
	b.regroup_victories = 0
	state.on_wipe(b)
	check_eq(state.on_victory(b), 16, "regroup 0 pushes at once")


func test_regroup_never_repeats_a_boss() -> void:
	var b := balance_copy()
	b.regroup_victories = 2
	for boss_stage: int in [10, 20, 30, 100]:
		var state := StageState.new(boss_stage + b.wipe_knockback)
		check_eq(state.on_wipe(b), boss_stage, "knocked back onto the boss at %d" % boss_stage)
		check_eq(state.on_victory(b), boss_stage + 1, "beating the boss at %d pushes on" % boss_stage)
		check_eq(state.regroup_left, 2, "regroup carries past the boss at %d" % boss_stage)
		check_eq(state.on_victory(b), boss_stage + 1, "regroup repeats the stage after the boss")
		check_eq(state.on_victory(b), boss_stage + 1, "second regroup win repeats")
		check_eq(state.on_victory(b), boss_stage + 2, "then pushes on")


## A wipe at 13 knocks back onto the stage 10 boss; the loop must fight it once, not once
## per regroup win.
func test_loop_fights_a_regroup_boss_once() -> void:
	var ids: Array[StringName] = [&"vex_hollowpoint"]
	var state := make_state(ids, 400, 10, 2024)
	state.stage.regroup_left = balance.regroup_victories
	var loop := StageLoop.new(balance, catalog, state)
	var boss_wins: int = 0
	var wins: int = 0
	for _i: int in 20000:
		loop.tick()
		for ev: Dictionary in loop.outbox:
			if ev[BattleEvent.KEY_KIND] == BattleEvent.VICTORY:
				wins += 1
				if loop.battle.is_boss:
					boss_wins += 1
		loop.outbox.clear()
		if wins >= 3:
			break
	check_eq(wins, 3, "a level 400 unit wins three battles")
	check_eq(boss_wins, 1, "the boss is fought once")
	check_eq(state.stage.stage, 11, "regroup carries on past the boss")
	check(state.stage.is_regrouping(), "still regrouping after the boss")


func test_stage_events_flag_regroup() -> void:
	var ids: Array[StringName] = [&"vex_hollowpoint"]
	var loop := StageLoop.new(balance, catalog, make_state(ids, 1, 12, 2024))
	var flagged: bool = false
	for _i: int in 20000:
		loop.tick()
		for ev: Dictionary in loop.outbox:
			if ev[BattleEvent.KEY_KIND] == BattleEvent.STAGE and BattleEvent.has_flag(ev, BattleEvent.FLAG_REGROUP):
				flagged = true
				check(loop.state.stage.regroup_left > 0, "flag only while regrouping")
		loop.outbox.clear()
	check(flagged, "a weak solo unit wipes and regroups")
