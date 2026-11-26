extends "res://tests/test_case.gd"
## Hit resolution: dodge roll from AGI, 90-110% variance, RES reduction, minimum 1.

const ROLLS: int = 4000


func _pair(raw_power: int, reduction: int, dodge: int) -> Array[Combatant]:
	var attacker := Combatant.new()
	attacker.power = raw_power
	var target := Combatant.new()
	target.reduction = reduction
	target.dodge_pct = dodge
	return [attacker, target]


func _roll_all(pair: Array[Combatant]) -> PackedInt32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var out := PackedInt32Array()
	for _i: int in ROLLS:
		out.append(HitResolver.resolve(pair[0], pair[1], rng, balance))
	return out


func test_zero_dodge_never_dodges() -> void:
	var results := _roll_all(_pair(10, 0, 0))
	check(not results.has(HitResolver.DODGED), "no dodges at 0%")


func test_dodge_rate_tracks_agi() -> void:
	var results := _roll_all(_pair(10, 0, balance.dodge_max_pct))
	var dodges: int = results.count(HitResolver.DODGED)
	var pct: int = dodges * IntMath.PERCENT / ROLLS
	check(pct >= 36 and pct <= 44, "40%% dodge gave %d%%" % pct)


func test_variance_stays_in_band() -> void:
	var results := _roll_all(_pair(100, 0, 0))
	var low: int = results[0]
	var high: int = results[0]
	for value: int in results:
		low = mini(low, value)
		high = maxi(high, value)
	check(low >= 90 and high <= 110, "100 raw stays within 90..110, got %d..%d" % [low, high])
	check(low <= 92 and high >= 108, "band is actually used, got %d..%d" % [low, high])


func test_reduction_subtracts_after_variance() -> void:
	var results := _roll_all(_pair(100, 30, 0))
	for value: int in results:
		if value < 60 or value > 80:
			check(false, "100 raw - 30 RES out of 60..80: %d" % value)
			return
	check(true, "reduction applied")


func test_minimum_one_damage() -> void:
	var results := _roll_all(_pair(1, 50, 0))
	for value: int in results:
		if value != balance.min_damage:
			check(false, "expected min damage, got %d" % value)
			return
	check_eq(balance.min_damage, 1, "every hit deals at least 1")
