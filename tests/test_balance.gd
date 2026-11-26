extends "res://tests/test_case.gd"
## Guards the tuned pace (level 250 in about 8 hours at 1x; see tools/balance_report.gd)
## against runaway or stalled progression. One simulated hour, solo start.

const ONE_HOUR_TICKS: int = 36000


func test_first_hour_pace() -> void:
	var ids: Array[StringName] = [balance.starting_unit_id]
	var state := GameState.create(balance, 1, ids)
	var loop := StageLoop.new(balance, catalog, state)
	for _i: int in ONE_HOUR_TICKS:
		loop.tick()
		loop.outbox.clear()
	var level: int = state.roster[0].level
	check(level >= 8 and level <= 30, "level after 1 h is %d (expected 8-30)" % level)
	check(state.best_stage >= 5 and state.best_stage <= 40, "best stage after 1 h is %d (expected 5-40)" % state.best_stage)


func test_xp_to_250_matches_tuning() -> void:
	var total: int = 0
	for level: int in range(balance.start_level, 250):
		total += Progression.xp_to_next(level, balance)
	check(total > 1000000 and total < 3000000, "XP to level 250 is %d" % total)
