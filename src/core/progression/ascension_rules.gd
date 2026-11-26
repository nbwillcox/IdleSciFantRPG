class_name AscensionRules
extends RefCounted
## Ascension (ARCHITECTURE.md section 8). Optional once any unit reaches ascension_min_level.
## Resets levels, XP, gear, and the stage counter. Keeps the roster, environments, gold,
## and the ascension count. The stat bonus stacks additively: 100 + bonus_pct x ascensions.


static func stat_pct(ascensions: int, b: BalanceConfig) -> int:
	return IntMath.PERCENT + b.ascension_bonus_pct * ascensions


static func can_ascend(state: GameState, b: BalanceConfig) -> bool:
	return state.highest_level() >= b.ascension_min_level


## Applies an ascension. Returns false (and changes nothing) if not yet allowed.
static func ascend(state: GameState, b: BalanceConfig) -> bool:
	if not can_ascend(state, b):
		return false
	state.ascension.count += 1
	for unit: Unit in state.roster:
		unit.level = b.start_level
		unit.xp = 0
		for slot: int in unit.gear.size():
			unit.gear[slot] = null
	state.inventory.items.clear()
	state.stage.stage = b.start_stage
	return true
