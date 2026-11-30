extends "res://tests/test_case.gd"
## Boss every tenth stage, wipe knock-back, enemy scaling, and spawning.


func test_boss_on_every_tenth_stage() -> void:
	for stage: int in [10, 20, 30, 100, 1000]:
		check(StageState.is_boss_stage(stage, balance), "stage %d is a boss" % stage)
	for stage: int in [1, 5, 9, 11, 19, 21, 99, 101]:
		check(not StageState.is_boss_stage(stage, balance), "stage %d is not a boss" % stage)


func test_wipe_knocks_back_three_with_floor_one() -> void:
	var cases: Dictionary[int, int] = {10: 7, 25: 22, 5: 2, 4: 1, 3: 1, 2: 1, 1: 1}
	for start: int in cases:
		var state := StageState.new(start)
		check_eq(state.on_wipe(balance), cases[start], "wipe at stage %d" % start)


func test_victory_advances_one() -> void:
	var state := StageState.new(balance.start_stage)
	for expected: int in range(balance.start_stage + 1, 60):
		check_eq(state.on_victory(balance), expected, "victory")


func test_enemy_stats_linear_in_stage() -> void:
	var hound := catalog.find_enemy(&"rift_hound")
	check_eq(hound.hp_pct, 100, "test def is the 100% archetype")
	for stage: int in [1, 2, 6, 10, 55, balance.enemy_growth_linear_stages]: # Past these the curve compounds (test_enemy_power).
		var expected_hp: int = balance.enemy_hp_base + balance.enemy_hp_per_stage_x100 * stage / IntMath.PERCENT
		if stage <= balance.opening_stages: # The opening lightens enemies; later stages are the formula alone.
			expected_hp = IntMath.apply_pct(expected_hp, Opening.enemy_hp_pct(stage, balance))
			check(Opening.enemy_hp_pct(stage, balance) < IntMath.PERCENT, "stage %d is in the opening" % stage)
		else:
			check_eq(Opening.enemy_hp_pct(stage, balance), IntMath.PERCENT, "stage %d is past the opening" % stage)
		check_eq(EnemyScaling.hp(stage, hound, balance), expected_hp, "hp at stage %d" % stage)
		var expected_atk: int = balance.enemy_atk_base + balance.enemy_atk_per_stage_x100 * stage / IntMath.PERCENT
		check_eq(EnemyScaling.attack(stage, hound, balance), expected_atk, "attack at stage %d" % stage)
	check(EnemyScaling.defense(100, hound, balance) > EnemyScaling.defense(1, hound, balance), "defense grows")


func test_boss_multiplier() -> void:
	var warden := catalog.find_enemy(&"null_warden")
	var base: int = IntMath.linear_x100(balance.enemy_hp_base, balance.enemy_hp_per_stage_x100, 10)
	check_eq(EnemyScaling.hp(10, warden, balance), IntMath.apply_pct(base, balance.boss_hp_pct), "boss hp")


func test_spawns_follow_stage_rules() -> void:
	var rng := RngStreams.new(5)
	for stage: int in range(1, 121):
		var enemies := StageSpawner.spawn(stage, catalog, rng, balance)
		var bosses: int = 0
		for c: Combatant in enemies:
			if c.is_boss:
				bosses += 1
			if c.level != stage:
				check(false, "enemy level %d at stage %d" % [c.level, stage])
		check(enemies.size() >= balance.enemy_count_min and enemies.size() <= balance.enemy_count_max, "count in 1..5 at stage %d" % stage)
		if StageState.is_boss_stage(stage, balance):
			check_eq(bosses, 1, "one boss at stage %d" % stage)
		else:
			check_eq(bosses, 0, "no boss at stage %d" % stage)
			check(enemies.size() <= EnemyScaling.count_cap(stage, balance), "count under cap at stage %d" % stage)


func test_enemy_ids_follow_party_slots() -> void:
	var enemies := StageSpawner.spawn(50, catalog, RngStreams.new(3), balance)
	for i: int in enemies.size():
		check_eq(enemies[i].slot, i, "slot order")
		check_eq(enemies[i].id, balance.party_size + i, "id after party slots")
