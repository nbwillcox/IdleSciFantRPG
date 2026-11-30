class_name Progression
extends RefCounted
## Linear level growth and the linear XP curve. No level cap.


## Score at a level: base + growth x (level - start_level), clamped to score_min.
static func score_at_level(base_score: int, growth: int, level: int, b: BalanceConfig) -> int:
	return maxi(b.score_min, base_score + growth * (level - b.start_level))


static func abilities_at_level(base: AbilityBlock, level: int, b: BalanceConfig) -> AbilityBlock:
	return grown(base, b.growth_per_level, level, b)


## base + growth x (level - start_level) for every score, clamped to score_min.
static func grown(base: AbilityBlock, growth: AbilityBlock, level: int, b: BalanceConfig) -> AbilityBlock:
	var out := AbilityBlock.new()
	for ability: AbilityBlock.Ability in AbilityBlock.ALL:
		out.set_score(ability, score_at_level(base.get_score(ability), growth.get_score(ability), level, b))
	return out


## XP needed to go from `level` to `level + 1`.
static func xp_to_next(level: int, b: BalanceConfig) -> int:
	return b.xp_curve_base + b.xp_curve_per_level * (level - b.start_level)


## XP a victory pays before the active/reserve share.
static func victory_xp(stage: int, is_boss: bool, b: BalanceConfig, is_super: bool = false) -> int:
	var xp: int = b.xp_reward_base + b.xp_reward_per_stage * stage
	if is_boss:
		xp = IntMath.apply_pct(xp, b.boss_xp_pct)
	if is_super:
		xp = IntMath.apply_pct(xp, b.super_xp_pct)
	return xp


static func xp_share(amount: int, is_reserve: bool, b: BalanceConfig) -> int:
	return IntMath.apply_pct(amount, b.reserve_xp_pct if is_reserve else b.active_xp_pct)


## Adds XP and applies every level-up it pays for. Returns the number of levels gained.
static func add_xp(unit: Unit, amount: int, b: BalanceConfig) -> int:
	unit.xp += amount
	var gained: int = 0
	var need: int = xp_to_next(unit.level, b)
	while unit.xp >= need:
		unit.xp -= need
		unit.level += 1
		gained += 1
		need = xp_to_next(unit.level, b)
	return gained
