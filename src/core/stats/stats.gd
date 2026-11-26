class_name Stats
extends RefCounted
## Ability modifiers and derived values (ARCHITECTURE.md section 4).


## mod = floor((score - mod_base) / mod_divisor). Scores clamp to score_min first.
static func modifier(score: int, b: BalanceConfig) -> int:
	return IntMath.floor_div(maxi(score, b.score_min) - b.mod_base, b.mod_divisor)


## Dodge % = clamp(base + per_mod x AGI mod, min, max).
static func dodge_pct(agi_score: int, b: BalanceConfig) -> int:
	var pct: int = b.dodge_base_pct + b.dodge_pct_per_mod * modifier(agi_score, b)
	return clampi(pct, b.dodge_min_pct, b.dodge_max_pct)


## ATB speed % = base + per_mod x ZEAL mod, never below zeal_min_pct.
static func zeal_pct(zeal_score: int, b: BalanceConfig) -> int:
	return maxi(b.zeal_min_pct, b.zeal_base_pct + b.zeal_pct_per_mod * modifier(zeal_score, b))


## Gauge gain per tick: base_fill x zeal_pct / 100, never below atb_min_fill.
static func atb_fill(zeal_pct_value: int, b: BalanceConfig) -> int:
	return maxi(b.atb_min_fill, IntMath.apply_pct(b.atb_base_fill, zeal_pct_value))


## Flat damage reduction = max(reduction_min, RES mod).
static func reduction(res_score: int, b: BalanceConfig) -> int:
	return maxi(b.reduction_min, modifier(res_score, b))


static func max_hp(str_score: int, b: BalanceConfig) -> int:
	return b.hp_base + b.hp_per_str * maxi(str_score, b.score_min)


static func max_mc(int_score: int, b: BalanceConfig) -> int:
	return b.mc_base + b.mc_per_int * maxi(int_score, b.score_min)


## The score that feeds a channel's damage mod.
static func channel_ability(channel: DefEnums.Channel) -> AbilityBlock.Ability:
	match channel:
		DefEnums.Channel.RANGED:
			return AbilityBlock.Ability.DEX
		DefEnums.Channel.CASTER:
			return AbilityBlock.Ability.INT
	return AbilityBlock.Ability.STR
