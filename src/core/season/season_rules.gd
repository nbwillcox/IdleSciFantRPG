class_name SeasonRules
extends RefCounted
## Weekly Mutator Seasons (ARCHITECTURE.md section 21, change 77). Every UTC week has one rule
## set, the same for everyone because it comes from the week alone: a fixed starter, banned
## units, and one or two modifiers. A season run is a fresh run from stage 1 with its own
## GameState; its score is the deepest stage it reaches inside season_active_hours of active
## play. The main save keeps the run (so it can be put down), the best score per week, and
## what the week has paid. Pure rules; Game swaps the states.
##
## The clock is not trusted to run backward: the stored week only ever moves forward, and the
## run's time is the season state's own active-play clock, never wall time.

const SECONDS_PER_DAY: int = 86400
const DAYS_PER_WEEK: int = 7
const EPOCH_SHIFT_DAYS: int = 3 ## 1970-01-01 was a Thursday: weeks here start on Monday.
const SECONDS_PER_HOUR: int = 3600
const SEED: String = "season:%d"
## The season's theme by week: the accent scheme its last threshold unlocks.
const THEMES: Array[StringName] = [&"AURORA", &"DUSK", &"TIDE"]


class Week extends RefCounted:
	var week: int = 0
	var seed: int = 0
	var starter: StringName = &""
	var banned: Array[StringName] = []
	var modifiers: Array[RiftModifierDef] = []
	var theme: StringName = &""


## The week a moment falls in: whole weeks since the Monday before the epoch (UTC).
static func week_of(unix_seconds: float) -> int:
	var days := int(floorf(unix_seconds / float(SECONDS_PER_DAY)))
	return (days + EPOCH_SHIFT_DAYS) / DAYS_PER_WEEK


## The first second of a week (its Monday, 00:00 UTC).
static func week_start_unix(week: int) -> int:
	return (week * DAYS_PER_WEEK - EPOCH_SHIFT_DAYS) * SECONDS_PER_DAY


## A week's rules. Depends on the week and the data only, never on a save.
static func rules(week: int, catalog: Catalog, b: BalanceConfig) -> Week:
	var out := Week.new()
	out.week = week
	out.seed = (SEED % week).hash()
	out.theme = THEMES[posmod(week, THEMES.size())]
	var rng := RandomNumberGenerator.new()
	rng.seed = out.seed
	var ids: Array[StringName] = []
	for def: UnitDef in catalog.units:
		ids.append(def.id)
	for i: int in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := ids[i]
		ids[i] = ids[j]
		ids[j] = swap
	out.starter = ids[0]
	out.banned = ids.slice(1, 1 + mini(b.season_banned_units, maxi(0, ids.size() - 1)))
	var pool: Array[RiftModifierDef] = []
	for def: RiftModifierDef in catalog.rift_modifiers:
		if def.season_ok:
			pool.append(def)
	var count := mini(pool.size(), 1 + rng.randi_range(0, 1))
	for _i: int in count:
		var at := rng.randi_range(0, pool.size() - 1)
		out.modifiers.append(pool[at])
		pool.remove_at(at)
	return out


## Brings the save's season to the week of `now_unix`. A new week closes the old one: its run
## is scored and dropped, and its time is whole again. A clock earlier than the stored week
## changes nothing. Returns whether the week moved on.
static func sync_week(state: GameState, catalog: Catalog, b: BalanceConfig, now_unix: float) -> bool:
	var week := week_of(now_unix)
	if week <= state.season_week:
		return false
	if state.season_week > 0 and not state.season_run.is_empty():
		record(state, catalog, b, int(state.season_run.get("best_stage", 0)))
	state.season_week = week
	state.season_run = {}
	state.season_done = false
	var oldest := week - b.season_board_weeks + 1
	for kept: int in state.season_best.keys():
		if kept < oldest:
			state.season_best.erase(kept)
			state.season_claimed.erase(kept)
	return true


## A fresh season run for `week`: its starter alone at stage 1, under the week's modifiers and
## bans. The tutorial hints are taken as seen: this is not a first run.
static func new_run(week: int, catalog: Catalog, b: BalanceConfig) -> GameState:
	var set := rules(week, catalog, b)
	var ids: Array[StringName] = [set.starter]
	var run := GameState.create(b, set.seed, ids)
	run.banned = set.banned.duplicate()
	for def: RiftModifierDef in set.modifiers:
		run.mutators.append(def.id)
	for id: StringName in Guide.HINTS:
		run.hints_seen[id] = true
	return run


## Active seconds a season run may be played for.
static func limit_seconds(b: BalanceConfig) -> int:
	return b.season_active_hours * SECONDS_PER_HOUR


## Active seconds this week's run has left. `live` is the run while it is being played;
## otherwise the copy kept in the save is read.
static func seconds_left(state: GameState, b: BalanceConfig, live: GameState = null) -> int:
	if state.season_done:
		return 0
	var used := live.active_seconds if live != null else int(state.season_run.get("active_seconds", 0))
	return maxi(0, limit_seconds(b) - used)


## The deepest stage the save reached in `week` (0 when it has no score there).
static func score(state: GameState, week: int) -> int:
	return int(state.season_best.get(week, 0))


## Notes a score for the save's current week and pays every threshold it newly reaches: Void
## Cores for each (season_threshold_cores times its number), and for the last the week's accent
## scheme and a season badge. Returns how many thresholds were paid.
static func record(state: GameState, catalog: Catalog, b: BalanceConfig, reached: int) -> int:
	var week := state.season_week
	if week <= 0:
		return 0
	state.season_best[week] = maxi(score(state, week), reached)
	var best := score(state, week)
	var paid := 0
	var claimed := int(state.season_claimed.get(week, 0))
	while claimed < b.season_thresholds.size() and best >= b.season_thresholds[claimed]:
		claimed += 1
		paid += 1
		var cores := IntMath.apply_pct(b.season_threshold_cores * claimed, IntMath.PERCENT + RiftRules.track_bonus(state, catalog, RiftTrackStep.Kind.CORES_PCT) + Constellation.amount(state, catalog, StarNodeDef.Kind.VOID_CORE_PCT))
		state.void_cores += cores
		state.void_cores_earned += cores
		if claimed == b.season_thresholds.size():
			state.season_badges += 1
			var theme := rules(week, catalog, b).theme
			if not state.cosmetics.has(theme):
				state.cosmetics.append(theme)
	state.season_claimed[week] = claimed
	return paid


## The local board: [week, score] for each of the last season_board_weeks weeks that has a
## score, newest first.
static func board(state: GameState, b: BalanceConfig) -> Array[Vector2i]:
	var weeks: Array = state.season_best.keys()
	weeks.sort()
	weeks.reverse()
	var out: Array[Vector2i] = []
	for week: int in weeks:
		if out.size() >= b.season_board_weeks:
			break
		if score(state, week) > 0:
			out.append(Vector2i(week, score(state, week)))
	return out
