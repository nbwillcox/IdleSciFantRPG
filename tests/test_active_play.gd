extends "res://tests/test_case.gd"
## Active play and the away rule (ARCHITECTURE.md section 21, change 68): the endgame's systems
## move only while the player is here. The away-rule tests here grow with every later system.

const NOW: float = 1_800_000_000.0
const AWAY_S: float = 7200.0
const FRAME: float = 1.0 / 60.0
## Save keys that belong to the endgame's systems: none may change while the player is away.
## Later milestones add theirs.
const NEW_SYSTEM_KEYS: Array[String] = ["active_seconds", "supplies", "supply_rolls", "void_cores", "void_cores_earned", "rift", "cosmetics", "gauntlet", "season", "transcend", "awakening", "mastery", "expeditions", "materials"]

var _saved_state: GameState
var _saved_loop: StageLoop
var _saved_running: bool = false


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
	Game.take_clock_note()
	ActivePlay.reset()


## A run's save stamped `stamp`, a few battles in.
func _save(stamp: float) -> Dictionary:
	var state := make_state(first_ids(3), 20, 25, 99)
	state.active_seconds = 1234
	var loop := StageLoop.new(balance, catalog, state)
	for _n: int in 500:
		loop.tick()
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	data["version"] = SaveMigrations.CURRENT
	data["last_seen_unix"] = stamp
	return data


## The endgame's part of a save, as text.
func _new_system_state(state: GameState) -> String:
	var all := state.to_dict()
	var out := {}
	for key: String in NEW_SYSTEM_KEYS:
		out[key] = all.get(key)
	return JSON.stringify(out)


func _key(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	return ev


func test_the_clock_is_pure_and_keeps_the_grace_window() -> void:
	var grace := float(balance.active_idle_grace_s)
	var clock := ActiveClock.new(grace)
	check(clock.is_active(), "a new clock starts with the player here")
	check_eq(clock.advance(0.4, true) + clock.advance(0.4, true) + clock.advance(0.4, true), 1, "1.2 s of active play is one whole second so far")
	check_eq(clock.advance(0.8, true), 1, "and the rest carries over to the next")
	check_eq(clock.advance(5.0, false), 0, "no time counts while the game is not playing")
	clock.note_input()
	check_eq(clock.advance(grace - 1.0, true), int(grace) - 1, "inside the grace window the clock runs")
	check(clock.is_active(), "still here just inside it")
	check_eq(clock.advance(2.0, true), 0, "past the grace window it stops")
	check(not clock.is_active(), "and the player counts as away")
	clock.note_input()
	check(clock.is_active(), "input brings the player back")
	clock.focused = false
	check(not clock.is_active(), "an unfocused window is away")
	check_eq(clock.advance(3.0, true), 0, "and its clock is paused")
	clock.focused = true
	clock.visible = false
	check(not clock.is_active(), "a hidden page is away")
	clock.visible = true
	check(clock.is_active(), "focused and visible again")
	var bad := balance_copy()
	bad.active_idle_grace_s = 0
	check(not bad.validate().is_empty(), "a grace of 0 is refused")


func test_only_real_input_counts() -> void:
	check(ActivePlay.counts_as_input(_key(KEY_A)), "a key press counts")
	var release := _key(KEY_A)
	release.pressed = false
	check(not ActivePlay.counts_as_input(release), "a release does not")
	var echo := _key(KEY_A)
	echo.echo = true
	check(not ActivePlay.counts_as_input(echo), "nor a held key repeating")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	check(ActivePlay.counts_as_input(click), "a click counts")
	check(not ActivePlay.counts_as_input(InputEventMouseMotion.new()), "mouse movement alone does not")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	check(ActivePlay.counts_as_input(touch), "a touch counts")
	check(not ActivePlay.counts_as_input(InputEventScreenDrag.new()), "a drag alone does not")
	var pad := InputEventJoypadButton.new()
	pad.pressed = true
	check(ActivePlay.counts_as_input(pad), "a controller button counts")
	var drift := InputEventJoypadMotion.new()
	drift.axis_value = 0.2
	check(not ActivePlay.counts_as_input(drift), "stick drift does not")
	drift.axis_value = -0.9
	check(ActivePlay.counts_as_input(drift), "a pushed stick does")
	ActivePlay.reset()
	ActivePlay.clock.idle_s = 50.0
	Input.parse_input_event(_key(KEY_F13))
	Input.flush_buffered_events()
	check_eq(ActivePlay.clock.idle_s, 0.0, "a key reaching the window resets the idle time")
	ActivePlay.reset()


func test_the_service_runs_the_clock_only_while_playing_and_here() -> void:
	_keep()
	Game.state = make_state(first_ids(2), 10, 5, 3)
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	Game.running = true
	var changes: Array[bool] = []
	var on_change := func(active: bool) -> void: changes.append(active)
	ActivePlay.active_changed.connect(on_change)
	for _n: int in 150:
		ActivePlay.advance(FRAME)
	check_eq(ActivePlay.active_seconds(), 2, "2.5 s of frames while playing is 2 whole seconds on the save's clock")
	Game.paused = true
	for _n: int in 120:
		ActivePlay.advance(FRAME)
	check_eq(ActivePlay.active_seconds(), 2, "the pause menu freezes it")
	Game.paused = false
	ActivePlay.set_focused(false)
	check(not ActivePlay.is_active(), "losing focus is away")
	for _n: int in 120:
		ActivePlay.advance(FRAME)
	check_eq(ActivePlay.active_seconds(), 2, "focus loss pauses the clock")
	ActivePlay.set_focused(true)
	ActivePlay.set_page_visible(false)
	for _n: int in 120:
		ActivePlay.advance(FRAME)
	check_eq(ActivePlay.active_seconds(), 2, "so does a hidden page")
	ActivePlay.set_page_visible(true)
	ActivePlay.advance(float(balance.catchup_gap_s) + 5.0)
	check_eq(ActivePlay.active_seconds(), 2, "a long frame gap (a tab that slept) adds nothing")
	ActivePlay.note_input()
	for _n: int in 60:
		ActivePlay.advance(FRAME)
	check_eq(ActivePlay.active_seconds(), 3, "back and playing, it runs again")
	check_eq(changes, [false, true, false, true], "each change of state is announced once")
	ActivePlay.active_changed.disconnect(on_change)
	_restore()


func test_two_hours_offline_change_no_new_system_state() -> void:
	_keep()
	var data := _save(NOW - AWAY_S)
	var before := _new_system_state(GameState.from_dict(data))
	var stage_before := int(data["stage"])
	var ticks_before := int((data["records"] as Dictionary).get(Records.TICKS, 0))
	Game.load_run(data, NOW)
	check(Game.is_catching_up(), "two hours away queues the catch-up")
	while Game.is_catching_up():
		ActivePlay.advance(FRAME)
		Game.call("_run_catch_up_chunk", balance.offline_chunk_ticks)
	check_eq(int(Game.state.records.get(Records.TICKS, 0)) - ticks_before, int(AWAY_S) * balance.ticks_per_second, "the squad fought the whole two hours")
	check(Game.state.stage.stage != stage_before or Game.state.gold > int(data["gold"]), "and the main run moved on")
	check_eq(_new_system_state(Game.state), before, "nothing the endgame adds changed while away")
	_restore()


func test_an_open_but_untouched_game_keeps_fighting_and_counts_as_away() -> void:
	_keep()
	Game.state = make_state(first_ids(3), 20, 25, 99)
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	Game.running = true
	ActivePlay.clock.idle_s = float(balance.active_idle_grace_s) + 1.0
	var before := _new_system_state(Game.state)
	var ticks_before := Game.loop.total_ticks
	for _n: int in 600:
		ActivePlay.advance(FRAME)
		Game.loop.tick()
	check(Game.loop.total_ticks > ticks_before, "the squad keeps fighting live")
	check(not ActivePlay.is_active(), "but past the grace the player counts as away")
	check_eq(_new_system_state(Game.state), before, "and nothing the endgame adds moved")
	_restore()


func test_the_clock_is_saved_and_older_saves_start_it_at_zero() -> void:
	var state := make_state(first_ids(1), 1, 1, 1)
	state.active_seconds = 4321
	var again := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check_eq(again.active_seconds, 4321, "active seconds survive a save")
	var old: Dictionary = state.to_dict()
	old.erase("active_seconds")
	old["version"] = 7
	var data := SaveMigrations.migrate(old)
	check_eq(int(data["version"]), SaveMigrations.CURRENT, "a version 7 save migrates")
	check_eq(int(data["active_seconds"]), 0, "and its clock starts at 0")
	var fresh := make_state(first_ids(1), 1, 1, 1)
	check(not Guide.due_hints(fresh, catalog, balance).has(Guide.HINT_ACTIVE), "the hint about the dot waits")
	fresh.active_seconds = balance.active_hint_after_s
	check(Guide.due_hints(fresh, catalog, balance).has(Guide.HINT_ACTIVE), "and comes due after a few minutes of play")
	check(Guide.hint_text(Guide.HINT_ACTIVE, fresh, catalog, balance).contains("while you play"), "saying what it means")
	check(not GameState.from_dict(data).hints_seen.has(Guide.HINT_ACTIVE), "an older run has not seen it")


func test_the_dot_shows_here_and_away() -> void:
	ActivePlay.reset()
	var dot := ActiveDot.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(dot)
	check(dot.active, "the dot starts as here")
	check_eq(dot.tooltip_text, ActiveDot.HERE_TIP, "and says so")
	ActivePlay.set_focused(false)
	check(not dot.active, "it follows the service to away")
	check_eq(dot.tooltip_text, ActiveDot.AWAY_TIP, "in words as well as shape")
	ActivePlay.set_focused(true)
	check(dot.active, "and back")
	dot.queue_free()
	ActivePlay.reset()
