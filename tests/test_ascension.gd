extends "res://tests/test_case.gd"
## Ascension: level requirement, what resets, what stays, and the stacking bonus.


func _geared_state(level: int) -> GameState:
	var state := make_state(first_ids(2), level, 77, 4)
	state.gold = 123456
	state.hires = 1
	state.best_stage = 80
	state.unlocked_envs.append(&"neon_harbor")
	var rng := RandomNumberGenerator.new()
	state.roster[0].gear[0] = LootRoller.make_item(catalog.find_gear(&"arc_blade"), catalog.rarity(3), 70, 1, rng, balance)
	state.inventory.items.append(LootRoller.make_item(catalog.find_gear(&"ward_ring"), catalog.rarity(2), 70, 2, rng, balance))
	state.roster[0].xp = 999
	return state


func test_requires_level_fifty() -> void:
	var state := _geared_state(balance.ascension_min_level - 1)
	check(not AscensionRules.can_ascend(state, balance), "level 49 cannot ascend")
	check_eq(AscensionRules.ascend(state, balance), -1, "refused")
	check_eq(state.ascension.count, 0, "nothing changed")
	state.roster[1].level = balance.ascension_min_level
	check(AscensionRules.can_ascend(state, balance), "any unit at 50 unlocks it")


func test_resets_levels_xp_gear_and_stage() -> void:
	var state := _geared_state(60)
	check(AscensionRules.ascend(state, balance) >= 0, "ascended")
	for unit: Unit in state.roster:
		check_eq(unit.level, balance.start_level, "level reset")
		check_eq(unit.xp, 0, "xp reset")
		for item: GearItem in unit.gear:
			check(item == null, "gear removed")
	check(state.inventory.items.is_empty(), "bag emptied")
	check_eq(state.stage.stage, 1, "stage back to 1")
	check_eq(LootRoller.upgrade_chance_pct(state.stage.stage, false, balance), 0, "drop ramp resets with the stage")


func test_keeps_roster_gold_environments_and_count() -> void:
	var state := _geared_state(60)
	AscensionRules.ascend(state, balance)
	check_eq(state.roster.size(), 2, "roster kept")
	check_eq(state.party.size(), 2, "party kept")
	check_eq(state.gold, 123456, "gold kept")
	check_eq(state.hires, 1, "hire count kept")
	check(state.unlocked_envs.has(&"neon_harbor"), "environments kept")
	check_eq(state.best_stage, 80, "best stage kept for unlocks")
	check_eq(state.ascension.count, 1, "count kept and raised")


func test_bonus_stacks_additively() -> void:
	check_eq(AscensionRules.stat_pct(0, balance), 100, "no bonus")
	check_eq(AscensionRules.stat_pct(1, balance), 100 + balance.ascension_bonus_pct, "one")
	check_eq(AscensionRules.stat_pct(3, balance), 100 + 3 * balance.ascension_bonus_pct, "three stack additively")
	var def := catalog.find_unit(&"orin_coilheart")
	var unit := Unit.new(def.id, 30)
	var base := CombatantFactory.from_unit(0, unit, def, 0, balance)
	var boosted := CombatantFactory.from_unit(0, unit, def, 5, balance)
	check(boosted.max_hp > base.max_hp, "HP scales")
	check(boosted.power > base.power, "power scales")
	check(boosted.channel_mod > base.channel_mod, "scores scale")


func test_stage_loop_ascension_restarts_at_stage_one() -> void:
	var state := _geared_state(60)
	var loop := StageLoop.new(balance, catalog, state)
	AscensionRules.ascend(state, balance)
	loop.restart_battle()
	check_eq(loop.battle.stage, 1, "fresh battle at stage 1")
