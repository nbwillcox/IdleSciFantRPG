extends "res://tests/test_case.gd"
## Save round-trip, offline determinism, catch-up with the 8-hour cap, and the save file.

const TWO_HOURS: int = 7200
const TEST_SAVE: String = "user://test_save.json"


func _played_state(ticks: int) -> GameState:
	var state := make_state(first_ids(3), 20, 25, 99)
	state.gold = 4321
	var loop := StageLoop.new(balance, catalog, state)
	for _i: int in ticks:
		loop.tick()
	return state


func _json_copy(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))


func test_round_trip_through_json() -> void:
	var state := _played_state(5000)
	check(not state.inventory.items.is_empty() or state.roster[0].gear[0] != null, "state has gear to save")
	var saved := state.to_dict()
	var restored := GameState.from_dict(_json_copy(saved))
	check_eq(JSON.stringify(restored.to_dict()), JSON.stringify(saved), "identical after JSON round trip")
	check_eq(restored.rng.to_dict(), state.rng.to_dict(), "64-bit RNG states survive")


func test_offline_is_deterministic() -> void:
	var saved := _json_copy(_played_state(3000).to_dict())
	var results: Array[String] = []
	for _run: int in 2:
		var state := GameState.from_dict(saved)
		var loop := StageLoop.new(balance, catalog, state)
		for _i: int in 20000:
			loop.tick()
		results.append(JSON.stringify(state.to_dict()))
	check_eq(results[0], results[1], "same save, same ticks, same result")


func test_two_hours_offline_summary() -> void:
	var saved := _json_copy(_played_state(1000).to_dict())
	saved["last_seen_unix"] = 1000000.0
	var before_stage: int = int(saved["stage"])
	var before_gold: int = int(saved["gold"])
	Game.load_run(saved, 1000000.0 + TWO_HOURS)
	check(Game.is_catching_up(), "catch-up queued")
	var summary := Game.finish_catch_up_now()
	check_eq(int(summary["seconds"]), TWO_HOURS, "two hours simulated")
	check(int(summary["kills"]) > 0 and int(summary["stages_cleared"]) > 0, "fights happened")
	check_eq(int(summary["start_stage"]), before_stage, "summary start stage")
	check_eq(int(summary["end_stage"]), Game.state.stage.stage, "summary end stage")
	check_eq(Game.state.gold - before_gold, int(summary["gold"]), "summary gold matches the wallet")
	check(not Game.is_catching_up(), "done")


func test_offline_time_is_capped() -> void:
	var saved := _json_copy(_played_state(10).to_dict())
	saved["last_seen_unix"] = 0.0
	Game.load_run(saved, 20.0 * 3600.0)
	var summary := Game.finish_catch_up_now()
	check_eq(int(summary["seconds"]), balance.offline_cap_s, "capped at 8 hours")


func test_save_file_round_trip() -> void:
	var saved_path := SaveService.save_path
	SaveService.save_path = TEST_SAVE
	SaveService.enabled = true
	Game.state = _played_state(500)
	check(SaveService.save_now(), "wrote save")
	check(not FileAccess.file_exists(TEST_SAVE + SaveService.TEMP_SUFFIX), "temp file renamed away")
	var data := SaveService.load_save()
	check_eq(int(data["version"]), SaveService.SAVE_VERSION, "version stamped")
	check(data.has("last_seen_unix") and data.has("env") and data.has("settings") and data.has("rng_states"), "section 14 fields")
	check_eq(int(data["gold"]), Game.state.gold, "gold saved")
	check(SaveService.save_now(), "overwrites an existing save")
	SaveService.delete_save()
	check(not FileAccess.file_exists(TEST_SAVE), "deleted")
	SaveService.enabled = false
	SaveService.save_path = saved_path
