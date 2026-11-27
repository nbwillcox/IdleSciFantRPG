extends "res://tests/test_case.gd"
## v0.8 ascension depth: Rift Shards from ascending and the Rift Perks they buy.


func _ready_state(stage_reached: int) -> GameState:
	var state := make_state(first_ids(2), balance.ascension_min_level, stage_reached, 9)
	state.run_start_stage = balance.start_stage
	state.run_best_stage = stage_reached
	state.best_stage = stage_reached
	return state


func test_ascending_pays_shards_for_stages_pushed() -> void:
	var state := _ready_state(87)
	check_eq(RiftPerks.shards_for_ascending(state, balance), (87 - 1) / balance.shard_stage_divisor, "preview")
	var paid := AscensionRules.ascend(state, balance, catalog)
	check_eq(paid, 8, "86 stages pushed pay 8 shards")
	check_eq(state.shards, 8, "shards kept")
	check_eq(state.run_best_stage, state.run_start_stage, "the new run starts its own count")
	check_eq(RiftPerks.shards_for_ascending(state, balance), 0, "nothing pushed yet")


func test_shards_only_count_stages_beyond_the_start() -> void:
	var state := _ready_state(60)
	state.run_start_stage = 51
	check_eq(RiftPerks.shards_for_ascending(state, balance), 0, "9 stages past a skip pay nothing yet")
	state.run_best_stage = 75
	check_eq(RiftPerks.shards_for_ascending(state, balance), 2, "24 stages past the skip pay 2")


func test_buying_perks_spends_shards_and_caps() -> void:
	var state := _ready_state(10)
	var tithe := catalog.find_perk(&"rift_tithe")
	check_eq(RiftPerks.buy(state, tithe.id, catalog), RiftPerks.Result.NOT_ENOUGH_SHARDS, "no shards yet")
	state.shards = 1000
	check_eq(RiftPerks.buy(state, tithe.id, catalog), RiftPerks.Result.OK, "bought")
	check_eq(state.shards, 1000 - tithe.cost_base, "paid the base price")
	check_eq(RiftPerks.next_cost(state, tithe), maxi(tithe.cost_base + 1, IntMath.apply_pct(tithe.cost_base, IntMath.PERCENT + tithe.cost_growth_pct)), "price grows")
	var watch := catalog.find_perk(&"long_watch")
	state.shards = 1_000_000
	for _i: int in watch.max_level:
		RiftPerks.buy(state, watch.id, catalog)
	check_eq(RiftPerks.buy(state, watch.id, catalog), RiftPerks.Result.MAXED, "Long Watch caps")


func test_momentum_and_drills_shape_the_next_run() -> void:
	var state := _ready_state(200)
	state.perks[&"rift_momentum"] = 4
	state.perks[&"veteran_drills"] = 5
	AscensionRules.ascend(state, balance, catalog)
	check_eq(state.stage.stage, balance.start_stage + 20, "starts 20 stages deeper")
	check_eq(state.run_start_stage, state.stage.stage, "run counts from the skip")
	check_eq(state.roster[0].level, balance.start_level + 15, "units start 15 levels higher")
	var capped := _ready_state(12)
	capped.perks[&"rift_momentum"] = 20
	capped.perks[&"veteran_drills"] = 15
	AscensionRules.ascend(capped, balance, catalog)
	check_eq(capped.stage.stage, 12 - balance.wipe_knockback, "never past best minus knock-back")
	check(capped.roster[0].level < balance.ascension_min_level, "still has to earn the next ascension")


func test_tithe_treasure_and_watch_apply() -> void:
	var state := make_state(first_ids(1), 50, 20, 4)
	state.perks[&"rift_tithe"] = 4
	check_eq(RiftPerks.bonus(state, catalog, DefEnums.PerkEffect.GOLD_PCT), 20, "+20% gold")
	var loop := StageLoop.new(balance, catalog, state)
	var paid := -1
	var guard: int = 0
	while paid < 0 and guard < 40000:
		loop.tick()
		guard += 1
		for ev: Dictionary in loop.outbox:
			if ev[BattleEvent.KEY_KIND] == BattleEvent.GOLD and paid < 0:
				var base := Economy.gold_per_kill(loop.battle.stage, 0, BattleEvent.has_flag(ev, BattleEvent.FLAG_BOSS), balance)
				check_eq(ev[BattleEvent.KEY_VALUE], IntMath.apply_pct(base, 120), "kill pays +20%")
				paid = ev[BattleEvent.KEY_VALUE]
		loop.outbox.clear()
	check(paid > 0, "saw a kill")
	state.perks[&"treasure_sense"] = 5
	check_eq(RiftPerks.bonus(state, catalog, DefEnums.PerkEffect.RARITY_PCT), 15, "+15% above-common chance")
	Game.state = state
	state.perks[&"long_watch"] = 3
	check_eq(Game.offline_cap_seconds(), balance.offline_cap_s + 3 * 3600, "Long Watch adds hours")
	Game.state = null


func test_shards_and_perks_survive_saves() -> void:
	var state := _ready_state(40)
	state.shards = 17
	state.perks[&"treasure_sense"] = 2
	state.run_start_stage = 6
	var restored := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check_eq(restored.shards, 17, "shards saved")
	check_eq(RiftPerks.level(restored, &"treasure_sense"), 2, "perks saved")
	check_eq(restored.run_start_stage, 6, "run start saved")
	check_eq(restored.run_best_stage, 40, "run best saved")
	check(catalog.validate().is_empty(), "catalog validates: %s" % ", ".join(catalog.validate()))


func test_ascensions_and_insight_speed_up_xp() -> void:
	check_eq(AscensionRules.xp_pct(0, balance), IntMath.PERCENT, "no bonus before ascending")
	check_eq(AscensionRules.xp_pct(4, balance), IntMath.PERCENT + 4 * balance.ascension_xp_pct, "additive per ascension")
	var state := make_state(first_ids(1), 30, 8, 3)
	state.ascension.count = 2
	state.perks[&"rift_insight"] = 3
	var loop := StageLoop.new(balance, catalog, state)
	var seen: bool = false
	var guard: int = 0
	while not seen and guard < 40000:
		loop.tick()
		guard += 1
		for ev: Dictionary in loop.outbox:
			if ev[BattleEvent.KEY_KIND] == BattleEvent.XP and not seen:
				var reward := Progression.victory_xp(loop.battle.stage, loop.battle.is_boss, balance)
				var pct := IntMath.PERCENT + 2 * balance.ascension_xp_pct + 30
				check_eq(ev[BattleEvent.KEY_VALUE], IntMath.apply_pct(reward, pct), "ascensions and Rift Insight stack on XP")
				seen = true
		loop.outbox.clear()
	check(seen, "saw a victory")


func test_perk_prices_always_rise() -> void:
	for def: RiftPerkDef in catalog.perks:
		for n: int in range(1, 30):
			check(RiftPerks.cost_at(def, n) > RiftPerks.cost_at(def, n - 1), "%s level %d costs more" % [def.id, n + 1])
