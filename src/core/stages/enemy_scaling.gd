class_name EnemyScaling
extends RefCounted
## Enemy stats as a linear function of stage: base + per_stage x stage (section 4).
## The def's percents shape each archetype; boss multipliers apply to boss defs, and the
## super multipliers on top of them to super bosses.

## An enemy always spawns alive.
const MIN_SPAWN_HP: int = 1


static func hp(stage: int, def: EnemyDef, b: BalanceConfig) -> int:
	var value: int = IntMath.linear_x100(b.enemy_hp_base, b.enemy_hp_per_stage_x100, stage)
	value = IntMath.apply_pct(value, Opening.enemy_hp_pct(stage, b)) # 100 past the opening.
	value = IntMath.apply_pct(value, def.hp_pct)
	if def.is_boss:
		value = IntMath.apply_pct(value, b.boss_hp_pct)
	if def.is_super:
		value = IntMath.apply_pct(value, b.super_hp_pct)
	return maxi(MIN_SPAWN_HP, value)


static func attack(stage: int, def: EnemyDef, b: BalanceConfig) -> int:
	var value: int = IntMath.linear_x100(b.enemy_atk_base, b.enemy_atk_per_stage_x100, stage)
	value = IntMath.apply_pct(value, def.attack_pct)
	if def.is_boss:
		value = IntMath.apply_pct(value, b.boss_atk_pct)
	if def.is_super:
		value = IntMath.apply_pct(value, b.super_atk_pct)
	return value


static func defense(stage: int, def: EnemyDef, b: BalanceConfig) -> int:
	var value: int = IntMath.linear_x100(b.enemy_def_base, b.enemy_def_per_stage_x100, stage)
	value = IntMath.apply_pct(value, def.defense_pct)
	if def.is_boss:
		value = IntMath.apply_pct(value, b.boss_def_pct)
	if def.is_super:
		value = IntMath.apply_pct(value, b.super_def_pct)
	return value


## Highest regular-enemy count for a stage: min + one per step_stages, capped at max.
static func count_cap(stage: int, b: BalanceConfig) -> int:
	var extra: int = (stage - b.stage_floor) / b.enemy_count_step_stages
	return clampi(b.enemy_count_min + extra, b.enemy_count_min, b.enemy_count_max)
