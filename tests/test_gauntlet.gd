extends "res://tests/test_case.gd"
## The Gauntlet (ARCHITECTURE.md section 21, change 75): its gate, the seeded boss order, HP
## carried between fights, milestones, and a run that can be put down and picked up.

const STAGE: int = 21

var _saved_state: GameState
var _saved_loop: StageLoop
var _saved_running: bool = false


func _state(level: int = 400, ascensions: int = 3, seed_number: int = 5) -> GameState:
	var state := make_state(first_ids(4), level, STAGE, seed_number)
	state.ascension.count = ascensions
	return state


## Ticks a run until `wave` is being fought (or it ends).
func _to_wave(run: GauntletRun, wave: int, limit: int = 400000) -> void:
	var guard := 0
	while not run.done and run.wave < wave and guard < limit:
		run.tick()
		guard += 1


func _party(run: GauntletRun) -> Array[Combatant]:
	var out: Array[Combatant] = []
	for c: Combatant in run.battle.combatants:
		if c.side == DefEnums.Side.PARTY:
			out.append(c)
	return out


func _foe(run: GauntletRun) -> Combatant:
	for c: Combatant in run.battle.combatants:
		if c.side == DefEnums.Side.ENEMY:
			return c
	return null


func test_the_gate_opens_by_ascensions_or_by_bosses_beaten() -> void:
	var b := balance
	var fresh := make_state(first_ids(1), 5, 3, 1)
	check(not GauntletRules.is_unlocked(fresh, catalog, b), "a new save is locked out")
	check(GauntletRules.begin(fresh, catalog, b) == null, "and cannot start a run")
	fresh.ascension.count = b.gauntlet_unlock_ascensions
	check(GauntletRules.is_unlocked(fresh, catalog, b), "three ascensions open it")
	var hunter := make_state(first_ids(1), 5, 3, 1)
	var bosses := catalog.boss_enemies()
	for index: int in b.gauntlet_unlock_bosses - 1:
		hunter.boss_kills[bosses[index].id] = 2
	check_eq(GauntletRules.distinct_bosses(hunter, catalog, b), b.gauntlet_unlock_bosses - 1, "kills of one boss count once")
	check(not GauntletRules.is_unlocked(hunter, catalog, b), "nineteen different bosses are not enough")
	hunter.boss_kills[bosses[b.gauntlet_unlock_bosses].id] = 1
	check(GauntletRules.is_unlocked(hunter, catalog, b), "twenty open it")
	var old := make_state(first_ids(1), 5, 3, 1)
	old.best_stage = b.gauntlet_unlock_bosses * b.boss_every
	check_eq(GauntletRules.distinct_bosses(old, catalog, b), b.gauntlet_unlock_bosses, "an older save is credited the bosses its best stage passed")
	old.best_stage = 100_000
	check_eq(GauntletRules.distinct_bosses(old, catalog, b), bosses.size() + catalog.super_boss_enemies().size(), "never more than the roster holds")
	var loop := StageLoop.new(b, catalog, make_state(first_ids(4), 200, 19, 3))
	var guard := 0
	while loop.state.stage.stage < 31 and guard < 20000:
		loop.tick()
		guard += 1
	check_eq(loop.state.boss_kills.size(), 2, "the stage run records each boss it beats (stages 20 and 30)")
	check_eq(int(loop.state.records.get(Records.BOSSES, 0)), 2, "as the boss counter does")


func test_the_order_is_seeded_with_a_super_boss_every_tenth_wave() -> void:
	var b := balance
	var seen := {}
	var supers := 0
	for wave: int in range(1, b.gauntlet_waves + 1):
		var def := GauntletRun.boss_of(catalog, b, 77, wave)
		check_eq(def.id, GauntletRun.boss_of(catalog, b, 77, wave).id, "the same seed gives the same boss on wave %d" % wave) if wave % 16 == 0 else null
		if wave % b.gauntlet_super_every == 0:
			check(def.is_super, "wave %d is a super boss" % wave)
			supers += 1
		else:
			check(def.is_boss and not def.is_super, "wave %d is a roster boss" % wave) if def.is_super or not def.is_boss else null
		check(not seen.has(def.id), "no boss is met twice in a run (wave %d)" % wave) if seen.has(def.id) else null
		seen[def.id] = true
	check_eq(seen.size(), b.gauntlet_waves, "64 waves, 64 different bosses")
	check_eq(supers, b.gauntlet_waves / b.gauntlet_super_every, "six of them super bosses")
	var other := 0
	for wave: int in range(1, 20):
		other += int(GauntletRun.boss_of(catalog, b, 78, wave).id != GauntletRun.boss_of(catalog, b, 77, wave).id)
	check(other > 5, "another seed is another order")
	check_eq(GauntletRun.step_pct(b, 1), IntMath.PERCENT, "wave 1 is the stage's own strength")
	check_eq(GauntletRun.step_pct(b, 11), IntMath.PERCENT + 10 * b.gauntlet_step_pct, "each wave after adds its step")


func test_hp_carries_between_fights_with_a_small_heal() -> void:
	var b := balance
	var state := _state()
	var run := GauntletRules.begin(state, catalog, b)
	check(run != null and run.wave == 1, "a run starts on wave 1")
	check_eq(_foe(run).def_id, GauntletRun.boss_of(catalog, b, int(state.gauntlet_run["seed"]), 1).id, "against the first boss of its order")
	check(not _foe(run).is_boss and _foe(run).hit_cap_pct == b.boss_hit_cap_pct, "an ordinary wave's boss falls like any enemy but keeps its hit cap")
	check(not run.battle.can_flee(), "there is no fleeing the Gauntlet")
	var party := _party(run)
	var guard := 0
	while run.wave == 1 and not run.done and guard < 20000:
		if run.battle.tick == 0 and guard == 0:
			party[0].hp = party[0].max_hp / 2 # Hurt early: it must carry.
			party[1].hp = 0 # Fallen: it must stay down.
			run.battle.set(&"_alive", PackedInt32Array([3, 1]))
		run.tick()
		guard += 1
	check_eq(run.wave, 2, "wave 1 won, wave 2 begins")
	var next := _party(run)
	check(next[0].hp < next[0].max_hp, "the hurt unit starts the next fight still hurt (%d of %d)" % [next[0].hp, next[0].max_hp])
	check(next[0].hp >= next[0].max_hp / 2, "but healed a little")
	check_eq(next[1].hp, 0, "the fallen unit stays down")
	check_eq(next[2].hp, next[2].max_hp, "an unhurt unit is at full health")
	var kinds: Array[StringName] = []
	for ev: Dictionary in run.battle.events:
		kinds.append(ev[BattleEvent.KEY_KIND])
	check(kinds.has(BattleEvent.KO) and kinds.has(BattleEvent.CARRIED), "the battle says who starts down and who starts hurt")
	check_eq(int((run.battle.get(&"_alive") as PackedInt32Array)[DefEnums.Side.PARTY]), 3, "and counts three standing")
	check(_foe(run).max_hp > 0 and GauntletRun.step_pct(b, 2) > IntMath.PERCENT, "wave 2 is a step stronger")
	check_eq(int(state.boss_kills.size()), 1, "the boss beaten is on record")
	check_eq(state.gauntlet_best_wave, 1, "and so is the wave")
	check_eq(state.stage.stage, STAGE, "the stage did not move")
	check_eq(int(state.records.get(Records.VICTORIES, 0)), 0, "no stage victory was counted")


func test_milestones_pay_void_cores_and_the_tenth_wave_is_a_super_boss() -> void:
	var b := balance
	var state := _state(3000)
	var run := GauntletRules.begin(state, catalog, b)
	_to_wave(run, 10)
	check_eq(run.wave, 10, "the run reaches wave 10")
	check(run.is_super_wave() and _foe(run).is_super and run.battle.is_boss, "which is a super boss, fought as one")
	check_eq(state.void_cores, 0, "no cores before the milestone is won")
	_to_wave(run, 11)
	check_eq(state.void_cores, b.gauntlet_milestone_cores, "wave 10 pays the first milestone")
	check(GauntletRules.shelf_unlocked(state, b), "and opens the trophy shelf")
	check_eq(state.gauntlet_best_wave, 10, "the best wave is 10")
	check(state.gauntlet_best_ticks > 0, "with the run's time")
	_to_wave(run, 21)
	check_eq(state.void_cores, b.gauntlet_milestone_cores * 3, "wave 20 pays twice the first: 30 + 60")
	run.abandon()
	check(run.done and run.result == GauntletRun.Result.ABANDONED, "a run can be given up")
	check(not GauntletRules.has_run(state), "and then nothing waits in the save")
	check_eq(state.gauntlet_best_wave, 20, "its best wave stays on record")
	var weak := GauntletRules.begin(_state(1, 3), catalog, b)
	_to_wave(weak, 5, 60000)
	check(weak.done and weak.result == GauntletRun.Result.WIPED, "a squad out of its depth is wiped")
	check(not GauntletRules.has_run(weak.state), "and a wiped run does not wait either")
	var bad := balance_copy()
	bad.gauntlet_milestones = PackedInt32Array([10, 5])
	check(not bad.validate().is_empty(), "milestones that do not rise are refused")


func test_a_run_put_down_is_picked_up_at_its_wave() -> void:
	var b := balance
	var state := _state()
	var run := GauntletRules.begin(state, catalog, b)
	_to_wave(run, 4)
	var party := _party(run)
	var hp_at_start: Array[int] = []
	for c: Combatant in party:
		hp_at_start.append(c.hp)
	var boss_id := _foe(run).def_id
	var ticks := run.run_ticks()
	for _n: int in 3:
		run.tick() # Part of wave 4 is fought, then the run is put down.
	check(GauntletRules.has_run(state), "the run waits in the save")
	check_eq(GauntletRules.paused_wave(state), 4, "at wave 4")
	var loaded := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check_eq(GauntletRules.paused_wave(loaded), 4, "and survives a save")
	var again := GauntletRules.resume(loaded, catalog, b)
	check(again != null and again.wave == 4, "picked up, it is on wave 4 again")
	check_eq(_foe(again).def_id, boss_id, "against the same boss")
	var resumed := _party(again)
	for i: int in resumed.size():
		check_eq(resumed[i].hp, hp_at_start[i], "unit %d starts as it started that wave" % i)
	check(again.run_ticks() >= ticks, "and its clock goes on from where it was (%d, then %d)" % [ticks, again.run_ticks()])
	check_eq(loaded.gauntlet_runs, state.gauntlet_runs, "resuming starts no new run")
	check(GauntletRules.resume(_state(), catalog, b) == null, "with nothing put down there is nothing to pick up")
	var fresh := GauntletRules.begin(loaded, catalog, b)
	check_eq(fresh.wave, 1, "starting anew gives the old run up")
	check_eq(loaded.gauntlet_runs, state.gauntlet_runs + 1, "and counts as another run")


func _keep() -> void:
	_saved_state = Game.state
	_saved_loop = Game.loop
	_saved_running = Game.running
	ActivePlay.reset()


func _restore() -> void:
	Game.stop()
	Game.state = _saved_state
	Game.loop = _saved_loop
	Game.running = _saved_running
	ActivePlay.reset()


func test_the_driver_pauses_the_run_when_the_player_leaves() -> void:
	_keep()
	var b := balance
	Game.state = _state()
	Game.loop = StageLoop.new(b, catalog, Game.state)
	Game.running = true
	var main := Game.loop
	var main_ticks := main.total_ticks
	ActivePlay.set_focused(false)
	check(not Game.start_gauntlet(), "the Gauntlet is not entered while away")
	ActivePlay.set_focused(true)
	Game.state.ascension.count = 0
	check(not Game.start_gauntlet(), "nor while it is locked")
	Game.state.ascension.count = 3
	check(Game.start_gauntlet(), "unlocked and here, a run starts")
	check(Game.gauntlet != null and Game.loop == Game.gauntlet, "and stands in for the stage loop")
	check_eq(Game.blitz_check(), Blitz.Result.LOCKED, "no rush inside it")
	check(not Game.enter_rift(1), "and no rift")
	var guard := 0
	while Game.gauntlet.wave < 3 and guard < 60000:
		Game.loop.tick()
		guard += 1
	Game.call("_flush")
	check_eq(main.total_ticks, main_ticks, "the stage loop waits, untouched")
	if not ActivePlay.active_changed.is_connected(Game._on_active_changed):
		ActivePlay.active_changed.connect(Game._on_active_changed)
	ActivePlay.set_focused(false)
	check(Game.gauntlet == null and Game.loop == main, "going away hands the screen back to the stages")
	check_eq(GauntletRules.paused_wave(Game.state), 3, "and the run waits at wave 3")
	var kept := JSON.stringify(Game.state.to_dict()["gauntlet"])
	for _n: int in 3000:
		Game.loop.tick() # The stages go on; the Gauntlet does not.
	check_eq(JSON.stringify(Game.state.to_dict()["gauntlet"]), kept, "nothing of the run moves while away")
	ActivePlay.active_changed.disconnect(Game._on_active_changed)
	ActivePlay.set_focused(true)
	check(Game.start_gauntlet(true), "back at the game, it is picked up")
	check_eq(Game.gauntlet.wave, 3, "on wave 3")
	Game.pause_gauntlet()
	check(Game.gauntlet == null and GauntletRules.has_run(Game.state), "PAUSE puts it down by hand")
	Game.abandon_gauntlet()
	check(not GauntletRules.has_run(Game.state), "and ABANDON gives a put-down run up")
	Game.start_gauntlet()
	Game.begin_catch_up(600.0)
	check(Game.gauntlet == null and GauntletRules.has_run(Game.state), "catching up on time away pauses the run first")
	while Game.is_catching_up():
		Game.call("_run_catch_up_chunk", b.offline_chunk_ticks)
	_restore()


func test_gauntlet_state_is_saved_and_older_saves_start_clean() -> void:
	var state := _state()
	state.boss_kills = {&"null_warden": 3}
	state.gauntlet_run = {"seed": 9, "wave": 12, "hp": [100, 0, 50, -1], "ticks": 4321, "cores": 30}
	state.gauntlet_runs = 4
	state.gauntlet_best_wave = 17
	state.gauntlet_best_ticks = 9000
	var again := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check_eq([again.gauntlet_runs, again.gauntlet_best_wave, again.gauntlet_best_ticks], [4, 17, 9000], "the Gauntlet's records survive a save")
	check_eq(int(again.gauntlet_run["wave"]), 12, "and so does a run put down")
	check_eq(int(again.boss_kills[&"null_warden"]), 3, "and the kills per boss")
	var old: Dictionary = state.to_dict()
	old.erase("boss_kills")
	old.erase("gauntlet")
	old["version"] = 10
	var data := SaveMigrations.migrate(old)
	check_eq(int(data["version"]), SaveMigrations.CURRENT, "a version 10 save migrates")
	var loaded := GameState.from_dict(data)
	check(loaded.boss_kills.is_empty() and loaded.gauntlet_run.is_empty() and loaded.gauntlet_best_wave == 0, "with no kills per boss and no run")
	check(SaveCheck.problems(data).is_empty(), "and passes the save check")
