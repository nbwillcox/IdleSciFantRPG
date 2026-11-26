extends "res://tests/test_case.gd"
## Ability modifiers, clamps, and derived values (ARCHITECTURE.md section 4).


func test_floor_div_rounds_down() -> void:
	check_eq(IntMath.floor_div(3, 2), 1, "3/2")
	check_eq(IntMath.floor_div(4, 2), 2, "4/2")
	check_eq(IntMath.floor_div(-1, 2), -1, "-1/2")
	check_eq(IntMath.floor_div(-3, 2), -2, "-3/2")
	check_eq(IntMath.floor_div(-4, 2), -2, "-4/2")
	check_eq(IntMath.floor_div(3, -2), -2, "3/-2")
	check_eq(IntMath.apply_pct(43, 110), 47, "43 x 110%")


func test_modifier_is_floor_of_half_offset() -> void:
	# mod = floor((score - 10) / 2)
	var cases: Dictionary[int, int] = {
		10: 0, 11: 0, 12: 1, 13: 1, 20: 5, 30: 10, 9: -1, 8: -1, 7: -2, 2: -4, 1: -5,
	}
	for score: int in cases:
		check_eq(Stats.modifier(score, balance), cases[score], "mod(%d)" % score)


func test_scores_clamp_to_minimum() -> void:
	check_eq(Stats.modifier(0, balance), Stats.modifier(balance.score_min, balance), "score 0 clamps")
	check_eq(Stats.modifier(-50, balance), Stats.modifier(balance.score_min, balance), "negative score clamps")
	check_eq(Stats.max_hp(-5, balance), Stats.max_hp(balance.score_min, balance), "hp uses clamped STR")


func test_dodge_formula_and_clamp() -> void:
	# Dodge % = clamp(5 + 3 x mod, 0, 40)
	check_eq(Stats.dodge_pct(10, balance), 5, "AGI 10")
	check_eq(Stats.dodge_pct(12, balance), 8, "AGI 12")
	check_eq(Stats.dodge_pct(8, balance), 2, "AGI 8")
	check_eq(Stats.dodge_pct(6, balance), 0, "AGI 6 clamps at 0")
	check_eq(Stats.dodge_pct(1, balance), 0, "AGI 1 clamps at 0")
	check_eq(Stats.dodge_pct(32, balance), 38, "AGI 32")
	check_eq(Stats.dodge_pct(34, balance), 40, "AGI 34 clamps at 40")
	check_eq(Stats.dodge_pct(200, balance), 40, "AGI 200 clamps at 40")


func test_zeal_speed_formula() -> void:
	# ATB speed % = 100 + 8 x mod
	check_eq(Stats.zeal_pct(10, balance), 100, "ZEAL 10")
	check_eq(Stats.zeal_pct(12, balance), 108, "ZEAL 12")
	check_eq(Stats.zeal_pct(8, balance), 92, "ZEAL 8")
	check_eq(Stats.zeal_pct(30, balance), 180, "ZEAL 30")
	var b := balance_copy()
	b.zeal_min_pct = 70
	check_eq(Stats.zeal_pct(1, b), 70, "ZEAL floor")
	check_eq(Stats.atb_fill(100, balance), 40, "fill at 100%")
	check_eq(Stats.atb_fill(108, balance), 43, "fill at 108%")


func test_reduction_never_negative() -> void:
	check_eq(Stats.reduction(10, balance), 0, "RES 10")
	check_eq(Stats.reduction(5, balance), 0, "RES 5 clamps at 0")
	check_eq(Stats.reduction(14, balance), 2, "RES 14")
	check_eq(Stats.reduction(31, balance), 10, "RES 31")


func test_hp_and_mc_scale_with_scores() -> void:
	check_eq(Stats.max_hp(15, balance), balance.hp_base + balance.hp_per_str * 15, "HP from STR")
	check_eq(Stats.max_mc(16, balance), balance.mc_base + balance.mc_per_int * 16, "MC from INT")
	check(Stats.max_hp(16, balance) > Stats.max_hp(15, balance), "more STR, more HP")


func test_channel_scores() -> void:
	check_eq(Stats.channel_ability(DefEnums.Channel.MELEE), AbilityBlock.Ability.STR, "melee uses STR")
	check_eq(Stats.channel_ability(DefEnums.Channel.RANGED), AbilityBlock.Ability.DEX, "ranged uses DEX")
	check_eq(Stats.channel_ability(DefEnums.Channel.CASTER), AbilityBlock.Ability.INT, "caster uses INT")
