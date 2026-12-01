class_name Rebalance
extends RefCounted
## Where a run from before the enemy power curve stands after it (save version 7). Such a run
## may sit on a stage the curve has put out of its reach. Once, when it loads, its squad is
## tried against that stage's normal wave in the real Battle; if it cannot win within
## rebalance_wall_turns party rounds, the stage moves back to the deepest one it can clear,
## found by bisection in at most rebalance_max_probes battles. Only the stage moves: gear,
## levels, relics, currency, and best_stage stay exactly as they were.
##
## Pure: every probe fights on a generator of its own, so no saved stream moves.

const PROBE_SEED: String = "%d:rebalance:%d:%d"
## A stage counts as cleared when the squad wins this many waves in a row: a wave is one to
## five enemies, and one lucky small wave must not pass for a stage the squad can hold.
const WAVES_PER_STAGE: int = 3


## Settles a run marked rebalance_pending: clears the mark and, when the current stage is out
## of reach, moves the run back. Returns the stage the run stands on afterwards.
static func settle(state: GameState, catalog: Catalog, b: BalanceConfig) -> int:
	state.rebalance_pending = false
	var fitted := fit(state, catalog, b)
	if fitted < state.stage.stage:
		state.stage.stage = fitted
		state.stage.regroup_left = 0
		state.stage.boss_wipes = 0
	return state.stage.stage


## The deepest stage, at or below the run's own, whose normal wave the squad clears.
static func fit(state: GameState, catalog: Catalog, b: BalanceConfig) -> int:
	var current := state.stage.stage
	if current <= b.stage_floor or can_clear(state, catalog, b, current):
		return current
	var low := b.stage_floor # Taken as clearable: there is nowhere further back.
	var high := current # Known to be out of reach.
	var probes := WAVES_PER_STAGE
	while high - low > 1 and probes < b.rebalance_max_probes:
		var mid := low + (high - low) / 2
		probes += WAVES_PER_STAGE
		if can_clear(state, catalog, b, mid):
			low = mid
		else:
			high = mid
	return low


## Whether the run's squad beats WAVES_PER_STAGE normal waves of `stage` (the stage before it
## when that is a boss stage), each within rebalance_wall_turns rounds. Changes nothing in
## `state`.
static func can_clear(state: GameState, catalog: Catalog, b: BalanceConfig, stage: int) -> bool:
	var wave_stage := stage
	if StageState.is_boss_stage(wave_stage, b) and wave_stage > b.stage_floor:
		wave_stage -= 1
	for wave: int in WAVES_PER_STAGE:
		if not _wins_wave(state, catalog, b, wave_stage, wave):
			return false
	return true


static func _wins_wave(state: GameState, catalog: Catalog, b: BalanceConfig, wave_stage: int, wave: int) -> bool:
	var rng := RngStreams.new((PROBE_SEED % [state.rng.base_seed, wave_stage, wave]).hash())
	var fighters := StageLoop.party_fighters(state, catalog, b)
	for slot: int in fighters.size():
		MythicRules.apply_relics(fighters[slot], state.roster[state.party[slot]], catalog, state.relic_tiers)
	var enemies := StageSpawner.spawn(wave_stage, catalog, rng, b, TranscendRules.pressure_ascensions(state, b))
	var battle := Battle.new(wave_stage, fighters, enemies, rng, b, catalog)
	battle.ascensions = TranscendRules.pressure_ascensions(state, b)
	while not battle.is_over():
		battle.step()
		for c: Combatant in fighters:
			if c.turns > b.rebalance_wall_turns:
				return false
	return battle.outcome == Battle.Outcome.VICTORY
