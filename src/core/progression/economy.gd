class_name Economy
extends RefCounted
## Gold (the only currency) and recruit prices.


## gold = base + per_stage x stage + per_ascension x ascensions; bosses pay boss_gold_pct, super
## bosses super_gold_pct on top.
static func gold_per_kill(stage: int, ascensions: int, is_boss: bool, b: BalanceConfig, is_super: bool = false) -> int:
	var gold: int = IntMath.linear_x100(b.gold_base, b.gold_per_stage_x100, stage) + b.gold_per_ascension * ascensions
	if is_boss:
		gold = IntMath.apply_pct(gold, b.boss_gold_pct)
	if is_super:
		gold = IntMath.apply_pct(gold, b.super_gold_pct)
	return gold


## Price of the nth hire (1-based): one of the intro prices for the first hires (Opening), then
## base x factor^(n - 1) as always, so the hire after the intro costs what it did before.
static func recruit_cost(hire_number: int, b: BalanceConfig) -> int:
	var intro := Opening.recruit_intro_cost(hire_number, b)
	if intro > 0:
		return intro
	var cost: int = b.recruit_base_cost
	for _i: int in range(1, hire_number):
		cost *= b.recruit_cost_factor
	return cost
