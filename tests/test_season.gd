extends "res://tests/test_case.gd"
## Weekly Mutator Seasons (ARCHITECTURE.md section 21, change 77): rules from the week alone, a
## season run with its own state, the score and its thresholds, and a clock that cannot be
## turned back.

const NOW: float = 1_796_000_000.0 # Late November 2026.
const WEEK_S: float = 604_800.0
const FRAME: float = 1.0 / 60.0

var _saved_state: GameState
var _saved_loop: StageLoop
var _saved_running: bool = false


func _main(level: int = 60, stage: int = 40) -> GameState:
	var state := make_state(first_ids(4), level, stage, 5)
	state.gold = 5000
	return state


func _names(week: SeasonRules.Week) -> String:
	var mods := PackedStringArray()
	for def: RiftModifierDef in week.modifiers:
		mods.append(String(def.id))
	return "%s|%s|%s|%s" % [week.starter, week.banned, ",".join(mods), week.theme]


func test_weeks_start_on_monday_and_only_the_week_decides_the_rules() -> void:
	var b := balance
	var week := SeasonRules.week_of(NOW)
	var start := SeasonRules.week_start_unix(week)
	check(float(start) <= NOW and NOW < float(start) + WEEK_S, "a moment lies inside its week")
	check_eq(int(Time.get_datetime_dict_from_unix_time(start)["weekday"]), Time.WEEKDAY_MONDAY, "a week starts on a Monday")
	check_eq(int(Time.get_datetime_dict_from_unix_time(start)["hour"]), 0, "at midnight UTC")
	check_eq(SeasonRules.week_of(float(start) - 1.0), week - 1, "the second before belongs to the week before")
	check_eq(SeasonRules.week_of(float(start) + WEEK_S), week + 1, "seven days later is the next week")
	var rules := SeasonRules.rules(week, catalog, b)
	check_eq(_names(SeasonRules.rules(week, catalog, b)), _names(rules), "the same week gives the same rules")
	check(catalog.find_unit(rules.starter) != null, "the starter is a real unit")
	check_eq(rules.banned.size(), b.season_banned_units, "two units are banned")
	check(not rules.banned.has(rules.starter), "never the starter")
	check(rules.modifiers.size() >= 1 and rules.modifiers.size() <= 2, "one or two modifiers")
	check(SeasonRules.THEMES.has(rules.theme), "and a theme")
	var seen := {}
	var both := {1: 0, 2: 0}
	for offset: int in 60:
		var other := SeasonRules.rules(week + offset, catalog, b)
		seen[_names(other)] = true
		both[other.modifiers.size()] += 1
		for def: RiftModifierDef in other.modifiers:
			check(def.season_ok, "week %d draws only rules a long run can live under (%s)" % [offset, def.id]) if not def.season_ok else null
		if other.modifiers.size() == 2:
			check(other.modifiers[0] != other.modifiers[1], "two different modifiers") if other.modifiers[0] == other.modifiers[1] else null
	check(seen.size() > 50, "sixty weeks are nearly all different (%d)" % seen.size())
	check(both[1] > 5 and both[2] > 5, "some weeks have one modifier, some two")
	check(not catalog.find_rift_modifier(&"gilded_maw").season_ok, "a rule with no XP is kept out of seasons")


func test_a_season_run_is_fresh_fixed_and_fought_under_its_rules() -> void:
	var b := balance
	var week := SeasonRules.week_of(NOW)
	var rules := SeasonRules.rules(week, catalog, b)
	var run := SeasonRules.new_run(week, catalog, b)
	check_eq(run.stage.stage, b.start_stage, "a season run starts at stage 1")
	check_eq(run.roster.size(), 1, "with one unit")
	check_eq(run.roster[0].def_id, rules.starter, "the week's starter")
	check_eq(run.roster[0].level, b.start_level, "at the start level")
	check_eq(run.ascension.count, 0, "with no ascensions, so it plays at 1x")
	check_eq(run.banned, rules.banned, "it carries the week's bans")
	check_eq(run.mutators.size(), rules.modifiers.size(), "and its modifiers")
	check(Guide.due_hints(run, catalog, b).is_empty(), "it is not taught the game again")
	run.gold = 10_000_000
	check_eq(Recruiting.check_hire(run, rules.banned[0], catalog, b), Recruiting.Result.BANNED, "a banned unit cannot be hired, whatever the gold")
	var free: StringName = &""
	for def: UnitDef in catalog.units:
		if def.id != rules.starter and not rules.banned.has(def.id) and free == &"":
			free = def.id
	check_eq(Recruiting.check_hire(run, free, catalog, b), Recruiting.Result.OK, "any other unit can")
	check_eq(Recruiting.check_hire(_main(), rules.banned[0], catalog, b) == Recruiting.Result.BANNED, false, "the main run bans nobody")
	var ruled := make_state(first_ids(3), 30, 21, 4)
	ruled.mutators = [&"mirror_hide", &"glass_trove"]
	var loop := StageLoop.new(b, catalog, ruled)
	check(loop.battle.mods != null and loop.battle.mods.reflect_pct == catalog.find_rift_modifier(&"mirror_hide").reflect_pct, "a run with mutators fights every stage under them")
	var plain := StageLoop.new(b, catalog, make_state(first_ids(3), 30, 21, 4))
	check(plain.battle.mods == null, "a run without them fights as always")
	var foe: Combatant = loop.battle.combatants[3]
	var plain_foe: Combatant = plain.battle.combatants[3]
	check_eq(foe.power, IntMath.apply_pct(plain_foe.power, 140), "Glass Trove's enemies hit for 140%")
	var alone := make_state(first_ids(3), 30, 21, 4)
	alone.mutators = [&"lone_signal"]
	var lone := StageLoop.new(b, catalog, alone)
	var fielded := 0
	for c: Combatant in lone.battle.combatants:
		fielded += int(c.side == DefEnums.Side.PARTY)
	check_eq(fielded, 1, "Lone Signal fields one unit on a stage too")


func test_the_week_moves_forward_only_and_a_new_week_closes_the_old() -> void:
	var b := balance
	var state := _main()
	var week := SeasonRules.week_of(NOW)
	check(SeasonRules.sync_week(state, catalog, b, NOW), "the first look sets the week")
	check_eq(state.season_week, week, "to the week of the clock")
	check(not SeasonRules.sync_week(state, catalog, b, NOW + 3600.0), "the same week changes nothing")
	state.season_run = {"best_stage": 30, "active_seconds": 500}
	state.season_done = true
	check(not SeasonRules.sync_week(state, catalog, b, NOW - 3.0 * WEEK_S), "a clock three weeks behind changes nothing")
	check_eq(state.season_week, week, "the week does not go backward")
	check(state.season_done and not state.season_run.is_empty(), "and the run in the save is left alone")
	check(SeasonRules.sync_week(state, catalog, b, NOW + WEEK_S), "the next week moves it on")
	check_eq(state.season_week, week + 1, "by one")
	check_eq(SeasonRules.score(state, week), 30, "the old week's run is scored")
	check(state.season_run.is_empty() and not state.season_done, "and dropped: the new week starts whole")
	check_eq(SeasonRules.seconds_left(state, b), b.season_active_hours * 3600, "with its three hours")
	for offset: int in 20:
		state.season_best[week + 2 + offset] = 10 + offset
	SeasonRules.sync_week(state, catalog, b, NOW + 30.0 * WEEK_S)
	check(state.season_best.size() <= b.season_board_weeks, "the board keeps twelve weeks at most (%d)" % state.season_best.size())
	var board := SeasonRules.board(state, b)
	check(board.size() >= 1 and board[0].x > board[board.size() - 1].x, "newest first")


func test_thresholds_pay_once_and_the_last_gives_the_scheme_and_a_badge() -> void:
	var b := balance
	var state := _main()
	SeasonRules.sync_week(state, catalog, b, NOW)
	var week := state.season_week
	check_eq(SeasonRules.record(state, catalog, b, b.season_thresholds[0] - 1), 0, "under the first threshold nothing is paid")
	check_eq(state.void_cores, 0, "no cores")
	check_eq(SeasonRules.record(state, catalog, b, b.season_thresholds[1]), 2, "reaching the second pays the first two")
	check_eq(state.void_cores, b.season_threshold_cores * 3, "20 + 40 Void Cores")
	check_eq(SeasonRules.record(state, catalog, b, b.season_thresholds[1]), 0, "the same score pays nothing again")
	check_eq(SeasonRules.record(state, catalog, b, 5), 0, "nor does a lower one")
	check_eq(SeasonRules.score(state, week), b.season_thresholds[1], "and the best score stands")
	check_eq(state.season_badges, 0, "no badge yet")
	var top := b.season_thresholds[b.season_thresholds.size() - 1]
	check_eq(SeasonRules.record(state, catalog, b, top + 50), b.season_thresholds.size() - 2, "the top score pays the rest")
	check_eq(state.season_badges, 1, "with a season badge")
	check(state.cosmetics.has(SeasonRules.rules(week, catalog, b).theme), "and the week's accent scheme")
	check(UiTheme.scheme_ids().has(SeasonRules.rules(week, catalog, b).theme), "which is a real scheme")
	check_eq(state.void_cores_earned, state.void_cores, "the cores count for the rift track too")
	var bad := balance_copy()
	bad.season_thresholds = PackedInt32Array([50, 50])
	check(not bad.validate().is_empty(), "thresholds that do not rise are refused")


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


## The main run as text, without its season block. `with_rng` off also leaves out the RNG
## streams: coming back from a season starts the stage's battle afresh, which draws a new wave.
func _main_text(state: GameState, with_rng: bool = true) -> String:
	var data := state.to_dict()
	data.erase("achievements") # Given by the driver when it next shows the main run's events.
	if not with_rng:
		data.erase("rng_states")
	data.erase("season")
	data.erase("void_cores")
	data.erase("void_cores_earned")
	data.erase("cosmetics")
	return JSON.stringify(data)


func test_playing_a_season_leaves_the_main_run_untouched() -> void:
	_keep()
	var b := balance
	var main := _main()
	Game.state = main
	Game.loop = StageLoop.new(b, catalog, main)
	Game.running = true
	var main_loop := Game.loop
	var before := _main_text(main)
	var before_no_rng := _main_text(main, false)
	ActivePlay.set_focused(false)
	check(not Game.enter_season(NOW), "a season is not entered while away")
	ActivePlay.set_focused(true)
	check(Game.enter_season(NOW), "here, it is entered")
	check(Game.in_season and Game.state != main, "the game now runs the season's own state")
	check_eq(Game.state.stage.stage, b.start_stage, "from stage 1")
	check_eq(Game.state.roster.size(), 1, "with the week's starter alone")
	check_eq(Game.tick_multiplier(), 1, "at 1x")
	check(Game.save_state() == main, "the save is still the main run")
	check(not Game.enter_rift(1) and not Game.start_gauntlet(), "no other mode starts inside it")
	check(not Game.ascend(), "and it cannot ascend")
	for _n: int in 6000:
		Game.loop.tick()
	Game.call("_flush")
	Game.call("_update_rifts")
	var reached := Game.state.best_stage
	check(reached > b.start_stage, "ten minutes of the season run climb (stage %d)" % reached)
	check_eq(_main_text(main), before, "and change nothing in the main run")
	var saved := SaveService.build_save(NOW)
	check_eq(int(saved["stage"]), 40, "the save file holds the main run's stage")
	check_eq(int(saved["roster"].size()), 4, "and its roster")
	check_eq(int((saved["season"] as Dictionary)["run"]["best_stage"]), reached, "with the season run folded in as it stands")
	check_eq(SeasonRules.score(main, main.season_week), reached, "and its score so far")
	Game.leave_season()
	check(not Game.in_season and Game.state == main and Game.loop == main_loop, "leaving brings the main run back, the same objects")
	check_eq(Game.loop.battle.stage, 40, "at its own stage")
	check_eq(_main_text(main, false), before_no_rng, "with nothing gained or lost: only a fresh wave was drawn")
	check(Game.enter_season(NOW + 60.0), "the run can be picked up")
	check_eq(Game.state.best_stage, reached, "where it was put down")
	if not ActivePlay.active_changed.is_connected(Game._on_active_changed):
		ActivePlay.active_changed.connect(Game._on_active_changed)
	ActivePlay.set_focused(false)
	check(Game.in_season and Game.state != main, "a bare focus loss (alt-tab, another tab) does not put it down")
	ActivePlay.active_changed.disconnect(Game._on_active_changed)
	ActivePlay.set_focused(true)
	Game.enter_season(NOW + 120.0)
	Game.state.active_seconds = SeasonRules.limit_seconds(b)
	Game.call("_process", FRAME)
	check(not Game.in_season, "when its three hours are used up the run ends by itself")
	check(main.season_done, "and the week is marked done")
	check(not Game.enter_season(NOW + 180.0), "it cannot be entered again this week")
	check_eq(SeasonRules.seconds_left(main, b), 0, "no time is left")
	check(Game.enter_season(NOW + WEEK_S), "the next week it can")
	check_eq(Game.state.best_stage, b.start_stage, "with a fresh run")
	check(SeasonRules.score(main, SeasonRules.week_of(NOW)) >= reached, "and last week's score on the board")
	Game.begin_catch_up(600.0)
	check(not Game.in_season, "catching up on time away puts the season down first")
	while Game.is_catching_up():
		Game.call("_run_catch_up_chunk", b.offline_chunk_ticks)
	_restore()


func test_season_state_is_saved_and_older_saves_start_clean() -> void:
	var state := _main()
	state.season_week = 2970
	state.season_run = SeasonRules.new_run(2970, catalog, balance).to_dict()
	state.season_done = true
	state.season_best = {2969: 41, 2970: 77}
	state.season_claimed = {2969: 1, 2970: 3}
	state.season_badges = 2
	var again := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check_eq([again.season_week, again.season_done, again.season_badges], [2970, true, 2], "the week, its state, and the badges survive a save")
	check_eq(again.season_best, state.season_best, "and the scores, by week")
	check_eq(again.season_claimed, state.season_claimed, "and what was paid")
	var run := GameState.from_dict(again.season_run)
	check_eq(run.banned.size(), balance.season_banned_units, "the season run comes back with its bans")
	check(not run.mutators.is_empty(), "and its modifiers")
	check(StageLoop.new(balance, catalog, run).battle.mods != null, "and fights under them again")
	var old: Dictionary = _main().to_dict()
	for key: String in ["season", "mutators", "banned"]:
		old.erase(key)
	old["version"] = 11
	var data := SaveMigrations.migrate(old)
	check_eq(int(data["version"]), SaveMigrations.CURRENT, "a version 11 save migrates")
	var loaded := GameState.from_dict(data)
	check(loaded.season_week == 0 and loaded.season_run.is_empty() and loaded.mutators.is_empty() and loaded.banned.is_empty(), "with no season and no rules of its own")
	check(SaveCheck.problems(data).is_empty(), "and passes the save check")
