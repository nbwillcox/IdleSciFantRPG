extends "res://tests/test_case.gd"
## Environment unlocks, weighted rotation that skips the last three, and cosmetic rolls.


func _ids(defs: Array[EnvironmentDef]) -> Array[StringName]:
	var out: Array[StringName] = []
	for def: EnvironmentDef in defs:
		out.append(def.id)
	return out


func test_unlocks_follow_best_stage() -> void:
	var state := make_state(first_ids(1), 1, 1, 1)
	check_eq(_ids(EnvRules.unlock_new(state, catalog)), [&"neon_harbor", &"crystal_steppe"] as Array[StringName], "stage 1 unlocks")
	state.best_stage = 45
	check_eq(_ids(EnvRules.unlock_new(state, catalog)), [&"orbital_foundry", &"rune_observatory", &"skyrail_district"] as Array[StringName], "stage 45 unlocks")
	check(EnvRules.unlock_new(state, catalog).is_empty(), "no repeats")
	state.best_stage = 100
	EnvRules.unlock_new(state, catalog)
	check_eq(state.unlocked_envs.size(), catalog.environments.size(), "all unlocked by 100")


func test_rotation_skips_last_three() -> void:
	var unlocked: Array[StringName] = []
	for def: EnvironmentDef in catalog.environments:
		unlocked.append(def.id)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var recent: Array[StringName] = []
	for _i: int in 500:
		var next := EnvRules.pick_next(catalog, unlocked, recent, rng, balance)
		check(not recent.slice(maxi(0, recent.size() - balance.env_skip_recent)).has(next), "skips recent")
		recent.append(next)
	var counts := {}
	for id: StringName in recent:
		counts[id] = counts.get(id, 0) + 1
	check_eq(counts.size(), unlocked.size(), "every environment shows up")


func test_rotation_with_few_unlocked() -> void:
	var rng := RandomNumberGenerator.new()
	var one: Array[StringName] = [&"neon_harbor"]
	check_eq(EnvRules.pick_next(catalog, one, [&"neon_harbor"] as Array[StringName], rng, balance), &"neon_harbor", "only one: stays")
	var two: Array[StringName] = [&"neon_harbor", &"crystal_steppe"]
	for _i: int in 20:
		check_eq(EnvRules.pick_next(catalog, two, [&"neon_harbor"] as Array[StringName], rng, balance), &"crystal_steppe", "two: alternates")


func test_hold_time_and_cosmetic_rolls() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var seen_weather := {}
	var seen_time := {}
	for _i: int in 400:
		var hold := EnvRules.roll_hold_seconds(rng, balance)
		if hold < 600 or hold > 1200:
			check(false, "hold %d outside 10-20 min" % hold)
			return
		seen_weather[EnvRules.roll_weather(rng, balance)] = true
		seen_time[EnvRules.roll_time_of_day(rng, balance)] = true
	check_eq(seen_weather.size(), DefEnums.Weather.size(), "all weather types occur")
	check_eq(seen_time.size(), DefEnums.TimeOfDay.size(), "all times of day occur")


func test_director_switches_when_hold_runs_out() -> void:
	Game.start()
	Game.stop()
	Game.state.best_stage = 50
	EnvRules.unlock_new(Game.state, catalog)
	var first := EnvDirector.current
	check(Game.state.unlocked_envs.has(first), "starts on an unlocked environment")
	EnvDirector.pass_time(EnvDirector.hold_left + 1.0)
	check(EnvDirector.current != first, "switches after the hold")
	check(EnvDirector.hold_left >= balance.env_hold_min_s and EnvDirector.hold_left <= balance.env_hold_max_s, "new hold rolled")
