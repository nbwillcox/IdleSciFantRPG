extends "res://tests/test_case.gd"
## Same seed, same event log. Different seed, different log.

const STAGE: int = 25
const LEVEL: int = 20
const MAX_TICKS: int = 20000


func _battle_log(seed_value: int) -> Array[Dictionary]:
	var rng := RngStreams.new(seed_value)
	var party := make_party(first_ids(balance.party_size), LEVEL)
	var enemies := StageSpawner.spawn(STAGE, catalog, rng, balance)
	var battle := Battle.new(STAGE, party, enemies, rng, balance)
	battle.run(MAX_TICKS)
	return battle.events


func _loop_log(seed_value: int, ticks: int) -> Array[Dictionary]:
	var ids: Array[StringName] = [&"orin_coilheart", &"vex_hollowpoint"]
	var loop := StageLoop.new(balance, catalog, make_state(ids, 1, balance.start_stage, seed_value))
	for _i: int in ticks:
		loop.tick()
	return loop.outbox


static func log_hash(events: Array[Dictionary]) -> String:
	return var_to_str(events).md5_text()


func test_same_seed_same_battle_log() -> void:
	var a := _battle_log(424242)
	var b := _battle_log(424242)
	check(a.size() > 10, "battle produced events (%d)" % a.size())
	check(a == b, "logs are identical")
	check_eq(log_hash(a), log_hash(b), "log hashes match")
	print("     battle log: %d events, md5 %s" % [a.size(), log_hash(a)])


func test_different_seed_different_battle_log() -> void:
	check(log_hash(_battle_log(1)) != log_hash(_battle_log(2)), "seeds 1 and 2 differ")


func test_same_seed_same_stage_loop_log() -> void:
	var a := _loop_log(777, 6000)
	var b := _loop_log(777, 6000)
	check(a.size() > 100, "loop produced events (%d)" % a.size())
	check_eq(log_hash(a), log_hash(b), "loop log hashes match")


func test_rng_state_round_trip() -> void:
	var rng := RngStreams.new(99)
	rng.stream(RngStreams.HIT).randi()
	rng.stream(RngStreams.SPAWN).randi()
	var saved := rng.get_states()
	var expected: int = rng.stream(RngStreams.HIT).randi()
	var restored := RngStreams.new(99)
	restored.set_states(saved)
	check_eq(restored.stream(RngStreams.HIT).randi(), expected, "restored stream continues identically")
