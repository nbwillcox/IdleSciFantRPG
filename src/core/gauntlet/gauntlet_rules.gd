class_name GauntletRules
extends RefCounted
## The Gauntlet's gate and its runs (ARCHITECTURE.md section 21, change 75). Pure rules over
## GameState; GauntletRun is the run itself.

## How many different bosses the save has beaten. Kills are counted per boss from save version
## 11; an older save is credited the bosses its deepest stage must have passed (a run meets
## each boss once before any repeats), never more than the roster holds.
static func distinct_bosses(state: GameState, catalog: Catalog, b: BalanceConfig) -> int:
	var roster := catalog.boss_enemies().size() + catalog.super_boss_enemies().size()
	return maxi(state.boss_kills.size(), mini(roster, state.best_stage / maxi(1, b.boss_every)))


## Open from gauntlet_unlock_ascensions ascensions, or gauntlet_unlock_bosses different bosses.
static func is_unlocked(state: GameState, catalog: Catalog, b: BalanceConfig) -> bool:
	return state.lifetime_ascensions() >= b.gauntlet_unlock_ascensions or distinct_bosses(state, catalog, b) >= b.gauntlet_unlock_bosses


## Whether a run was put down and waits to be picked up.
static func has_run(state: GameState) -> bool:
	return not state.gauntlet_run.is_empty()


## The wave a put-down run would resume on (0 when there is none).
static func paused_wave(state: GameState) -> int:
	return int(state.gauntlet_run.get("wave", 0))


## Starts a new run (any run put down before is given up), or null while the mode is locked.
static func begin(state: GameState, catalog: Catalog, b: BalanceConfig) -> GauntletRun:
	if not is_unlocked(state, catalog, b):
		return null
	state.gauntlet_run = {}
	state.gauntlet_runs += 1
	return GauntletRun.new(b, catalog, state, (GauntletRun.SEED % [state.rng.base_seed, state.gauntlet_runs]).hash())


## Picks up the run that was put down, at the start of the wave it stood on. Null when none.
static func resume(state: GameState, catalog: Catalog, b: BalanceConfig) -> GauntletRun:
	if not has_run(state) or not is_unlocked(state, catalog, b):
		return null
	return GauntletRun.new(b, catalog, state, 0, state.gauntlet_run.duplicate(true))


## The trophy shelf opens with the first milestone wave.
static func shelf_unlocked(state: GameState, b: BalanceConfig) -> bool:
	return not b.gauntlet_milestones.is_empty() and state.gauntlet_best_wave >= b.gauntlet_milestones[0]
