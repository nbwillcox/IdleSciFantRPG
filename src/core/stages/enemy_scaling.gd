class_name EnemyScaling
extends RefCounted
## Enemy stats by stage (section 4). Through enemy_growth_linear_stages each is the linear
## base + per_stage x stage the game always had. Past it HP and attack compound: every
## enemy_growth_band_stages stages multiply them by their growth percent, a part of a band
## counting in proportion, so the curve has no steps. Defense stays linear. Rift Pressure then
## raises HP and attack by a percent that grows with the ascension count. The def's percents
## shape each archetype; boss multipliers apply to boss defs, and the super multipliers on top
## of them to super bosses. HP and attack stop at enemy_stat_max. Integer math only.

## An enemy always spawns alive.
const MIN_SPAWN_HP: int = 1


static func hp(stage: int, def: EnemyDef, b: BalanceConfig, ascensions: int = 0) -> int:
	var value := grown(linear_hp(stage, b), stage, b.enemy_hp_growth_pct, b)
	value = _capped_pct(value, pressure_pct(ascensions, b), b)
	return maxi(MIN_SPAWN_HP, _shaped(value, def, def.hp_pct, b.boss_hp_pct, b.super_hp_pct, b))


static func attack(stage: int, def: EnemyDef, b: BalanceConfig, ascensions: int = 0) -> int:
	var value := grown(IntMath.linear_x100(b.enemy_atk_base, b.enemy_atk_per_stage_x100, stage), stage, b.enemy_atk_growth_pct, b)
	value = _capped_pct(value, pressure_pct(ascensions, b), b)
	return _shaped(value, def, def.attack_pct, b.boss_atk_pct, b.super_atk_pct, b)


static func defense(stage: int, def: EnemyDef, b: BalanceConfig) -> int:
	var value: int = IntMath.linear_x100(b.enemy_def_base, b.enemy_def_per_stage_x100, stage)
	value = IntMath.apply_pct(value, def.defense_pct)
	if def.is_boss:
		value = IntMath.apply_pct(value, b.boss_def_pct)
	if def.is_super:
		value = IntMath.apply_pct(value, b.super_def_pct)
	return value


## The stage formula alone, as it was before the curve: no growth and no pressure. A mythic's
## HP floor is measured on it (MythicRules sizes mythics against the party, not the stage).
static func linear_hp_of(stage: int, def: EnemyDef, b: BalanceConfig) -> int:
	return maxi(MIN_SPAWN_HP, _shaped(linear_hp(stage, b), def, def.hp_pct, b.boss_hp_pct, b.super_hp_pct, b))


## Stage HP before the def's percents: linear, lightened in the opening.
static func linear_hp(stage: int, b: BalanceConfig) -> int:
	var value: int = IntMath.linear_x100(b.enemy_hp_base, b.enemy_hp_per_stage_x100, stage)
	return IntMath.apply_pct(value, Opening.enemy_hp_pct(stage, b)) # 100 past the opening.


## `value` after the compounding past the linear stages: x (100 + growth_pct)% for every whole
## band, then the part of a band in proportion. Stops at enemy_stat_max.
static func grown(value: int, stage: int, growth_pct: int, b: BalanceConfig) -> int:
	var past := stage - b.enemy_growth_linear_stages
	if past <= 0 or growth_pct <= 0:
		return mini(value, b.enemy_stat_max)
	for _i: int in past / b.enemy_growth_band_stages:
		if value >= b.enemy_stat_max:
			return b.enemy_stat_max
		value = IntMath.apply_pct(value, IntMath.PERCENT + growth_pct)
	var part := past % b.enemy_growth_band_stages
	value += value * growth_pct * part / (IntMath.PERCENT * b.enemy_growth_band_stages)
	return mini(value, b.enemy_stat_max)


## Rift Pressure: what enemy HP and attack are multiplied by at this many ascensions, as a
## percent (100 at none). pressure_pct_per_ascension each up to the soft cap, then the smaller
## step. Always below the party's own ascension bonus, so ascending stays a gain.
static func pressure_pct(ascensions: int, b: BalanceConfig) -> int:
	var early := clampi(ascensions, 0, b.pressure_soft_cap_ascensions)
	var late := maxi(0, ascensions - b.pressure_soft_cap_ascensions)
	return IntMath.PERCENT + b.pressure_pct_per_ascension * early + b.pressure_pct_after_cap * late


## Highest regular-enemy count for a stage: min + one per step_stages, capped at max.
static func count_cap(stage: int, b: BalanceConfig) -> int:
	var extra: int = (stage - b.stage_floor) / b.enemy_count_step_stages
	return clampi(b.enemy_count_min + extra, b.enemy_count_min, b.enemy_count_max)


static func _shaped(value: int, def: EnemyDef, def_pct: int, boss_pct: int, super_pct: int, b: BalanceConfig) -> int:
	value = _capped_pct(value, def_pct, b)
	if def.is_boss:
		value = _capped_pct(value, boss_pct, b)
	if def.is_super:
		value = _capped_pct(value, super_pct, b)
	return value


static func _capped_pct(value: int, pct: int, b: BalanceConfig) -> int:
	return mini(IntMath.apply_pct(value, pct), b.enemy_stat_max)
