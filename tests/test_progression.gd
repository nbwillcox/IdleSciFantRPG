extends "res://tests/test_case.gd"
## Linear growth per level and the linear, uncapped XP curve.


func test_growth_is_linear_per_score() -> void:
	var def := catalog.find_unit(balance.starting_unit_id)
	var at_start := Progression.abilities_at_level(def.abilities, balance.start_level, balance)
	for ability: AbilityBlock.Ability in AbilityBlock.ALL:
		check_eq(at_start.get_score(ability), def.abilities.get_score(ability), "start level keeps base")
		var growth: int = balance.growth_per_level.get_score(ability)
		var previous: int = at_start.get_score(ability)
		for level: int in range(balance.start_level + 1, 120):
			var score: int = Progression.abilities_at_level(def.abilities, level, balance).get_score(ability)
			if score - previous != growth:
				check(false, "ability %d grew %d at level %d, expected %d" % [ability, score - previous, level, growth])
				return
			previous = score
	check(true, "growth linear")


func test_growth_uses_balance_increments() -> void:
	var b := balance_copy()
	b.growth_per_level = AbilityBlock.make(2, 0, 1, 3, 1, 1)
	var base := AbilityBlock.make(10, 10, 10, 10, 10, 10)
	var at_11 := Progression.abilities_at_level(base, b.start_level + 10, b)
	check_eq(at_11.strength, 30, "STR +2/level")
	check_eq(at_11.intellect, 10, "INT +0/level")
	check_eq(at_11.agility, 40, "AGI +3/level")


func test_xp_curve_is_linear() -> void:
	check_eq(Progression.xp_to_next(balance.start_level, balance), balance.xp_curve_base, "first level")
	for level: int in range(balance.start_level, 500):
		var step: int = Progression.xp_to_next(level + 1, balance) - Progression.xp_to_next(level, balance)
		if step != balance.xp_curve_per_level:
			check(false, "XP step at level %d is %d" % [level, step])
			return
	check(true, "curve linear")


func test_add_xp_levels_up_and_carries_remainder() -> void:
	var unit := Unit.new(balance.starting_unit_id, balance.start_level)
	var need: int = Progression.xp_to_next(unit.level, balance)
	check_eq(Progression.add_xp(unit, need - 1, balance), 0, "one short of a level")
	check_eq(unit.level, balance.start_level, "level unchanged")
	check_eq(Progression.add_xp(unit, 1, balance), 1, "exact threshold")
	check_eq(unit.xp, 0, "no leftover")
	var two_levels: int = Progression.xp_to_next(unit.level, balance) + Progression.xp_to_next(unit.level + 1, balance)
	check_eq(Progression.add_xp(unit, two_levels + 5, balance), 2, "two levels at once")
	check_eq(unit.xp, 5, "remainder kept")


func test_no_level_cap() -> void:
	var unit := Unit.new(balance.starting_unit_id, balance.start_level)
	var total: int = 0
	for level: int in range(balance.start_level, 150):
		total += Progression.xp_to_next(level, balance)
	Progression.add_xp(unit, total, balance)
	check_eq(unit.level, 150, "levels past 50 with no cap")


func test_victory_xp_and_shares() -> void:
	var stage: int = 7
	var expected: int = balance.xp_reward_base + balance.xp_reward_per_stage * stage
	check_eq(Progression.victory_xp(stage, false, balance), expected, "linear in stage")
	check_eq(Progression.victory_xp(10, true, balance), IntMath.apply_pct(balance.xp_reward_base + balance.xp_reward_per_stage * 10, balance.boss_xp_pct), "boss bonus")
	check_eq(Progression.xp_share(100, false, balance), 100, "active unit gets 100%")
	check_eq(Progression.xp_share(100, true, balance), 50, "reserve gets 50%")
