extends "res://tests/test_case.gd"
## Blitz (ARCHITECTURE.md section 5): unlocked by the first ascension, a rush to the next boss
## that changes no result, ends in front of the boss, on a wipe, when stopped, or by ascending;
## the tick driver's blitz speed and its waits; the BLITZ button, hotkey, callouts, streaks,
## and the sound mix.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const MAX_TICKS: int = 20000
const FRAME_S: float = 0.1 ## One tick at 1x.

var _saved_state: GameState
var _saved_loop: StageLoop
var _saved_speed: int = 0


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## An ascended squad of four at level 80, at `stage`.
func _strong_state(stage: int, seed_number: int = 11) -> GameState:
	var state := make_state(first_ids(4), 80, stage, seed_number)
	state.ascension.count = 1
	return state


func _loop_for(state: GameState) -> StageLoop:
	var loop := StageLoop.new(balance, catalog, state)
	loop.outbox.clear()
	return loop


## Ticks until the rush ends (at most MAX_TICKS) and returns every event seen.
func _run_rush(loop: StageLoop) -> Array[Dictionary]:
	var seen: Array[Dictionary] = []
	for _i: int in MAX_TICKS:
		loop.tick()
		seen.append_array(loop.outbox)
		loop.outbox.clear()
		if loop.blitz == null:
			break
	return seen


func _of_kind(events: Array[Dictionary], kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev: Dictionary in events:
		if ev[BattleEvent.KEY_KIND] == kind:
			out.append(ev)
	return out


## Puts `state` in Game for one test (restored by _restore_game).
func _use_game(state: GameState) -> void:
	_saved_state = Game.state
	_saved_loop = Game.loop
	_saved_speed = Game.speed_index
	Game.state = state
	Game.loop = StageLoop.new(balance, catalog, state)
	Game.release_hold()
	Game.set_speed(0)


func _restore_game() -> void:
	Game.auto_blitz = false
	Game.stop_blitz()
	Game.running = false
	Game.release_hold()
	Game.state = _saved_state
	Game.loop = _saved_loop
	Game.set_speed(_saved_speed)


## The battle scene on `state`, welcome panel closed, nothing ticking.
func _open(state: GameState) -> Control:
	_use_game(state)
	UiNav.reset()
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_root().add_child(view)
	Game.stop()
	var intro: OverlayPanel = view.get_node("Overlays/Intro")
	if intro.visible:
		intro.close()
	return view


func _close(view: Control) -> void:
	_restore_game()
	view.get_parent().remove_child(view)
	view.free()
	UiNav.reset()


func _key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.physical_keycode = keycode
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


# --- Rules ---------------------------------------------------------------------------------

func test_blitz_unlocks_with_the_first_ascension() -> void:
	var state := make_state(first_ids(1), 10, 5, 3)
	var loop := _loop_for(state)
	check(not Blitz.is_unlocked(state, balance), "locked before ascending")
	check_eq(loop.start_blitz(), Blitz.Result.LOCKED, "a locked rush does not start")
	check(loop.blitz == null and loop.outbox.is_empty(), "and changes nothing")
	check_eq(balance.blitz_unlock_ascensions, 1, "one ascension unlocks it")
	state.ascension.count = 1
	check(Blitz.is_unlocked(state, balance), "unlocked after the first ascension")
	check_eq(loop.start_blitz(), Blitz.Result.OK, "a rush starts")
	check_eq(loop.start_blitz(), Blitz.Result.RUNNING, "one rush at a time")
	var starts := _of_kind(loop.outbox, BattleEvent.BLITZ)
	check_eq(starts.size(), 1, "one blitz event")
	check_eq(int(starts[0][BattleEvent.KEY_VALUE]), 10, "aimed at the stage 10 boss")


func test_a_rush_aims_at_the_next_boss() -> void:
	for pair: Array in [[1, 10], [9, 10], [10, 10], [11, 20], [23, 30], [99, 100], [101, 110]]:
		check_eq(Blitz.boss_ahead(int(pair[0]), balance), int(pair[1]), "boss ahead of stage %d" % int(pair[0]))
	var state := _strong_state(30)
	check_eq(Blitz.check(state, balance, null), Blitz.Result.BOSS_NEXT, "a boss stage is fought first")
	state.stage.stage = 29
	check_eq(Blitz.check(state, balance, null), Blitz.Result.OK, "the stage before a boss can still rush")
	check(balance.blitz_speed > balance.speed_options[balance.speed_options.size() - 1], "faster than the fastest speed")


func test_a_rush_runs_to_the_boss_and_stops_in_front_of_it() -> void:
	var state := _strong_state(21)
	var loop := _loop_for(state)
	check_eq(loop.start_blitz(), Blitz.Result.OK, "a rush starts at stage 21")
	var events := _run_rush(loop)
	check(loop.blitz == null, "the rush ended")
	var ends := _of_kind(events, BattleEvent.BLITZ_END)
	check_eq(ends.size(), 1, "one blitz_end")
	if ends.is_empty():
		return
	var end := ends[0]
	check_eq(int(end[BattleEvent.KEY_SRC]), Blitz.End.BOSS, "it ended at the boss")
	check(BattleEvent.has_flag(end, BattleEvent.FLAG_BOSS), "marked BOSS")
	check_eq(int(end[BattleEvent.KEY_DST]), 29, "after its last fight, stage 29")
	check_eq(state.stage.stage, 30, "the next battle is the stage 30 boss")
	check_eq(_of_kind(events, BattleEvent.VICTORY).size(), 9, "stages 21 to 29 were fought and won")
	check_eq(int(end[BattleEvent.KEY_VALUE]), 9, "it counts its wins")
	var summary: Dictionary = end[BattleEvent.KEY_SUMMARY]
	check_eq(int(summary["start_stage"]), 21, "tally start")
	check_eq(int(summary["end_stage"]), 30, "tally end")
	var gold: int = 0
	for ev: Dictionary in _of_kind(events, BattleEvent.GOLD):
		gold += int(ev[BattleEvent.KEY_VALUE])
	check_eq(int(summary["gold"]), gold, "the tally counts the gold paid")
	check_eq(int(summary["level_ups"]), _of_kind(events, BattleEvent.LEVEL_UP).size(), "and the level-ups")
	check_eq(loop.phase, StageLoop.Phase.INTERMISSION, "the boss waits behind the usual intermission")
	var boss_start: Dictionary = {}
	for _i: int in balance.intermission_ticks + 1:
		loop.tick()
		for ev: Dictionary in loop.outbox:
			if ev[BattleEvent.KEY_KIND] == BattleEvent.BATTLE_START:
				boss_start = ev
		loop.outbox.clear()
	check(not boss_start.is_empty() and BattleEvent.has_flag(boss_start, BattleEvent.FLAG_BOSS), "the boss battle follows")
	check(loop.blitz == null, "outside the rush")


func test_a_rush_changes_no_result() -> void:
	var plain := _strong_state(21, 5)
	var rushed := _strong_state(21, 5)
	var plain_loop := _loop_for(plain)
	var rushed_loop := _loop_for(rushed)
	rushed_loop.start_blitz()
	rushed_loop.outbox.clear()
	var plain_events: Array[String] = []
	var rushed_events: Array[String] = []
	for _i: int in 3000:
		plain_loop.tick()
		rushed_loop.tick()
		for ev: Dictionary in plain_loop.outbox:
			plain_events.append(var_to_str(ev))
		for ev: Dictionary in rushed_loop.outbox:
			if ev[BattleEvent.KEY_KIND] != BattleEvent.BLITZ_END:
				rushed_events.append(var_to_str(ev))
		plain_loop.outbox.clear()
		rushed_loop.outbox.clear()
	check(rushed_loop.blitz == null, "the rush ended inside the window")
	check(plain.stage.stage > 30, "both runs got past the boss")
	check_eq(rushed_events.size(), plain_events.size(), "the same number of events")
	check(rushed_events == plain_events, "the same events, tick for tick")
	check_eq(JSON.stringify(rushed.to_dict()), JSON.stringify(plain.to_dict()), "the same run")


func test_a_wipe_breaks_the_rush() -> void:
	var state := make_state(first_ids(1), 1, 47, 9)
	state.ascension.count = 1
	var loop := _loop_for(state)
	check_eq(loop.start_blitz(), Blitz.Result.OK, "a rush can start where the squad cannot win")
	var events := _run_rush(loop)
	var ends := _of_kind(events, BattleEvent.BLITZ_END)
	check_eq(ends.size(), 1, "the rush ended")
	if ends.is_empty():
		return
	check_eq(int(ends[0][BattleEvent.KEY_SRC]), Blitz.End.WIPE, "on the wipe")
	check_eq(int(ends[0][BattleEvent.KEY_DST]), 47, "at the stage where the squad fell")
	check(not BattleEvent.has_flag(ends[0], BattleEvent.FLAG_BOSS), "short of the boss")
	check_eq(_of_kind(events, BattleEvent.WIPE).size(), 1, "one wipe")
	check_eq(state.stage.stage, 47 - balance.wipe_knockback, "the usual knock-back")
	check(state.stage.is_regrouping(), "and the usual regroup")


func test_stopping_or_ascending_ends_the_rush() -> void:
	var loop := _loop_for(_strong_state(21))
	loop.start_blitz()
	loop.outbox.clear()
	loop.stop_blitz()
	check(loop.blitz == null, "stopped")
	var ends := _of_kind(loop.outbox, BattleEvent.BLITZ_END)
	check_eq(ends.size(), 1, "with a blitz_end")
	if not ends.is_empty():
		check_eq(int(ends[0][BattleEvent.KEY_SRC]), Blitz.End.STOPPED, "saying it was stopped")
	loop.outbox.clear()
	loop.stop_blitz()
	check(loop.outbox.is_empty(), "stopping twice does nothing")
	_use_game(_strong_state(21))
	check_eq(Game.start_blitz(), Blitz.Result.OK, "Game starts a rush")
	check(Game.is_blitzing(), "rushing")
	Game.ascend()
	check_eq(Game.state.ascension.count, 2, "ascended")
	check(not Game.is_blitzing(), "ascending ends the rush")
	_restore_game()


# --- Tick driver ---------------------------------------------------------------------------

func test_the_tick_driver_runs_a_rush_at_blitz_speed() -> void:
	_use_game(_strong_state(21))
	Game.running = true
	var ticks := Game.loop.total_ticks
	Game._process(FRAME_S)
	check_eq(Game.loop.total_ticks - ticks, 1, "1x runs one tick a tenth of a second")
	Game.start_blitz()
	check_eq(Game.tick_multiplier(), balance.blitz_speed, "a rush runs at blitz_speed")
	check_eq(Game.speed_multiplier(), balance.speed_options[0], "the chosen speed is kept")
	ticks = Game.loop.total_ticks
	Game._process(FRAME_S)
	check_eq(Game.loop.total_ticks - ticks, mini(balance.blitz_speed, balance.max_ticks_per_frame), "16x in the same tenth")
	Game.stop_blitz()
	check_eq(Game.tick_multiplier(), balance.speed_options[0], "back to the chosen speed")
	ticks = Game.loop.total_ticks
	Game._process(FRAME_S)
	check_eq(Game.loop.total_ticks - ticks, 1, "one tick again")
	_restore_game()


func test_a_rush_ending_stops_the_frame() -> void:
	_use_game(_strong_state(29))
	Game.running = true
	Game.start_blitz()
	var ended := false
	for _i: int in 2000:
		Game._process(FRAME_S)
		if not Game.is_blitzing():
			ended = true
			check_eq(Game.loop.phase, StageLoop.Phase.INTERMISSION, "the rush ended on the winning tick")
			check_eq(Game.loop.get(&"_intermission_left"), balance.intermission_ticks, "no tick ran at blitz speed after it")
			break
	check(ended, "the stage 29 fight was won")
	check_eq(Game.state.stage.stage, 30, "the boss is next")
	_restore_game()


func test_a_rush_waits_for_the_boss_fanfare() -> void:
	_use_game(_strong_state(21))
	Game.hold(1.0)
	check_eq(Game.blitz_check(), Blitz.Result.WAIT, "no rush while a boss's fall holds the stage")
	check_eq(Game.start_blitz(), Blitz.Result.WAIT, "start does nothing")
	check(not Game.is_blitzing(), "not rushing")
	Game.release_hold()
	check_eq(Game.blitz_check(), Blitz.Result.OK, "ready after it")
	_restore_game()


func test_effects_replay_less_often_during_a_rush() -> void:
	Events.blitz_changed.emit(true)
	check_eq(Audio.min_gap_ms(), IntMath.apply_pct(balance.sfx_min_gap_ms, balance.blitz_sfx_gap_pct), "a longer gap while rushing")
	check(Audio.min_gap_ms() > balance.sfx_min_gap_ms, "longer than normal")
	Events.blitz_changed.emit(false)
	check_eq(Audio.min_gap_ms(), balance.sfx_min_gap_ms, "back to normal")
	check(Audio.catalog.sfx.has(BlitzCallout.START_SFX), "the rush's start cue is a catalog sound")


# --- View ----------------------------------------------------------------------------------

func test_the_blitz_button_unlocks_with_the_first_ascension() -> void:
	var state := _strong_state(21)
	state.ascension.count = 0
	var view := _open(state)
	var button: Button = view.get_node("TopBar/MenuBar/BlitzButton")
	check(button.visible and button.disabled, "greyed, never hidden, before the first ascension")
	check(button.tooltip_text.begins_with("Blitz unlocks at Ascension %d." % balance.blitz_unlock_ascensions), "its tooltip names the unlock")
	_key(KEY_B)
	check(not Game.is_blitzing(), "the hotkey starts nothing while locked")
	check((view.get_node("LogPanel/BattleLog") as BattleLog).get_parsed_text().contains("Blitz unlocks at Ascension %d." % balance.blitz_unlock_ascensions), "and the log says when it unlocks")
	state.ascension.count = 1
	Events.state_changed.emit()
	check(button.visible, "still shown once ascended")
	check(UiNav.focusables(view.get_node("TopBar/MenuBar")).has(button), "and in the top bar's key row")
	check(not button.disabled, "ready on a regular stage")
	check(button.tooltip_text.contains("stage 30 boss") and button.tooltip_text.contains("B / Y"), "the tooltip names the boss ahead and the keys")
	button.pressed.emit()
	check(Game.is_blitzing(), "pressing it starts a rush")
	check(button.button_pressed, "and it shows pressed")
	var streaks: BlitzStreaks = view.get_node("BlitzStreaks")
	check(streaks.is_active() and streaks.visible, "streaks run")
	check(streaks.get_index() < view.get_node("Field").get_index(), "behind the units")
	var callout: BlitzCallout = view.get_node("BlitzCallout")
	check_eq(callout.title_text(), "BLITZ", "the callout opens")
	check_eq(callout.chip_text(), "RUSH TO THE STAGE 30 BOSS", "with the goal")
	check(callout.get_index() < view.get_node("Overlays").get_index(), "under the menus")
	button.pressed.emit()
	check(not Game.is_blitzing(), "pressing again stops it")
	check(not button.button_pressed, "and it pops back up")
	check(not streaks.is_active(), "the streaks ease out")
	check(not callout.is_running(), "the callout lets go")
	state.stage.stage = 30
	Events.state_changed.emit()
	check(button.disabled, "disabled on a boss stage")
	check(button.tooltip_text.contains("beat the stage 30 boss"), "saying why")
	_close(view)


func test_b_and_y_start_and_stop_a_rush() -> void:
	Bindings.reset_all()
	check_eq(Bindings.label(Bindings.BLITZ), "B / Y", "the blitz keys")
	var view := _open(_strong_state(21))
	_key(KEY_B)
	check(Game.is_blitzing(), "B starts a rush")
	_pad(JOY_BUTTON_Y)
	check(not Game.is_blitzing(), "Y stops it")
	(view.get_node("Overlays/Gear") as OverlayPanel).open()
	_key(KEY_B)
	check(Game.is_blitzing(), "B works from a top-bar panel")
	Game.stop_blitz()
	(view.get_node("Overlays/Gear") as OverlayPanel).close()
	(view.get_node("Overlays/Intro") as OverlayPanel).open()
	_key(KEY_B)
	check(not Game.is_blitzing(), "the welcome panel ignores it")
	_close(view)


func test_the_callouts_count_down_and_report() -> void:
	var view := _open(_strong_state(21))
	var callout: BlitzCallout = view.get_node("BlitzCallout")
	Events.sim_event.emit(BattleEvent.make(BattleEvent.BLITZ, 0, BattleEvent.NONE, BattleEvent.NONE, 30, 0))
	check(callout.is_running() and callout.is_showing(), "a rush shows")
	callout.call(&"_settle_to_chip")
	check_eq(callout.title_text(), "", "the title gives way to the chip")
	Events.sim_event.emit(BattleEvent.make(BattleEvent.BATTLE_START, 0, BattleEvent.NONE, BattleEvent.NONE, 27, 0))
	check_eq(callout.chip_text(), "BLITZ  »  STAGE 30 BOSS  ·  3 TO GO", "it counts the stages to go")
	var done := BattleEvent.make(BattleEvent.BLITZ_END, 0, Blitz.End.BOSS, BattleEvent.NONE, 9, BattleEvent.FLAG_BOSS)
	done[BattleEvent.KEY_SUMMARY] = {"stages_cleared": 9, "level_ups": 12, "gold": 4321, "end_stage": 30}
	Events.sim_event.emit(done)
	check(not callout.is_running(), "the rush is over")
	check_eq(callout.title_text(), "BLITZ COMPLETE", "it reports")
	check(callout.chip_text().begins_with("9 WINS  ·  12 LEVEL-UPS"), "what it won")
	Events.sim_event.emit(BattleEvent.make(BattleEvent.BLITZ, 0, BattleEvent.NONE, BattleEvent.NONE, 40, 0))
	Events.sim_event.emit(BattleEvent.make(BattleEvent.BATTLE_START, 0, BattleEvent.NONE, BattleEvent.NONE, 37, 0))
	var broken := BattleEvent.make(BattleEvent.BLITZ_END, 0, Blitz.End.WIPE, 37, 2, 0)
	broken[BattleEvent.KEY_SUMMARY] = {"stages_cleared": 2}
	Events.sim_event.emit(broken)
	check_eq(callout.title_text(), "BLITZ BROKEN", "a wipe breaks it")
	check_eq(callout.chip_text(), "WIPED AT STAGE 37", "and says where")
	_close(view)


func test_reduce_motion_runs_no_streaks() -> void:
	Settings.set_value(Settings.REDUCE_MOTION, true)
	var view := _open(_strong_state(21))
	(view.get_node("TopBar/MenuBar/BlitzButton") as Button).pressed.emit()
	check(Game.is_blitzing(), "the rush runs")
	var streaks: BlitzStreaks = view.get_node("BlitzStreaks")
	check(not streaks.is_active() and not streaks.visible, "with no streaks")
	check_eq((view.get_node("BlitzCallout") as BlitzCallout).title_text(), "BLITZ", "the callout still says so")
	Settings.set_value(Settings.REDUCE_MOTION, false)
	_close(view)


func test_a_narrow_window_keeps_the_top_bar_clear() -> void:
	var view := _open(_strong_state(21))
	var bar: Control = view.get_node("TopBar")
	var menu: Control = view.get_node("TopBar/MenuBar")
	var gold: Label = view.get_node("TopBar/GoldLabel")
	var blitz: Button = view.get_node("TopBar/MenuBar/BlitzButton")
	var home := bar.offset_right
	var full := view.size.x
	bar.offset_right = home + 1920.0 - full # The top bar stretches across the window: as wide as 16:9.
	check(blitz.visible, "the BLITZ button shows")
	check(not view.call(&"is_top_bar_compact"), "a 16:9 window keeps the words")
	check_eq(blitz.text, "BLITZ", "BLITZ is spelled out")
	check_eq((view.get_node("TopBar/MenuBar/GearButton") as Button).text, "GEAR", "so is GEAR")
	bar.offset_right = home + 1440.0 - full # As wide as 4:3.
	check_eq(bar.size.x, 1440.0, "a 4:3 top bar")
	check(view.call(&"is_top_bar_compact"), "a 4:3 window keeps only the icons")
	var menu_left := 1440.0 + menu.offset_right - menu.get_combined_minimum_size().x
	check(menu_left > gold.position.x + gold.get_minimum_size().x, "and the menu clears the gold readout")
	check(blitz.tooltip_text.begins_with("Blitz"), "the tooltip still names it")
	bar.offset_right = home + 1920.0 - full
	check(not view.call(&"is_top_bar_compact"), "the words come back")
	bar.offset_right = home
	_close(view)


func test_a_rush_that_ends_unseen_clears_the_screen() -> void:
	var view := _open(_strong_state(21))
	var button: Button = view.get_node("TopBar/MenuBar/BlitzButton")
	button.pressed.emit()
	check(Game.is_blitzing(), "rushing")
	Game.begin_catch_up(600.0)
	Game.finish_catch_up_now()
	check(not Game.is_blitzing(), "the rush ended inside the catch-up")
	check(not (view.get_node("BlitzCallout") as BlitzCallout).is_running(), "the callout let go")
	check(not (view.get_node("BlitzStreaks") as BlitzStreaks).is_active(), "the streaks ease out")
	check(not button.button_pressed, "the button popped up")
	_close(view)


# --- Auto blitz ----------------------------------------------------------------------------

## _strong_state after two ascensions (auto blitz unlocked).
func _auto_state(stage: int) -> GameState:
	var state := _strong_state(stage)
	state.ascension.count = 2
	return state


func test_auto_blitz_unlocks_with_the_second_ascension() -> void:
	check_eq(balance.blitz_auto_ascensions, 2, "two ascensions unlock auto blitz")
	check_eq(Bindings.label(Bindings.AUTO_BLITZ), "N / X", "its keys")
	var state := _strong_state(21)
	check(not Blitz.is_auto_unlocked(state, balance), "locked after one ascension")
	_use_game(state)
	Game.set_auto_blitz(true)
	check(not Game.auto_blitz, "it cannot be turned on yet")
	check(not Game.is_blitzing(), "and starts nothing")
	state.ascension.count = 2
	check(Blitz.is_auto_unlocked(state, balance), "unlocked after the second")
	Game.set_auto_blitz(true)
	check(Game.auto_blitz, "now it turns on")
	check(Game.is_blitzing(), "and starts a rush at once")
	_restore_game()


func test_auto_blitz_races_from_boss_to_boss() -> void:
	_use_game(_auto_state(21))
	Game.running = true
	var starts: Array[Vector2i] = [] # (battle stage, boss aimed at) as each rush starts
	var on_change := func(active: bool) -> void:
		if active:
			starts.append(Vector2i(Game.loop.battle.stage, Game.loop.blitz.target))
	Events.blitz_changed.connect(on_change)
	Game.set_auto_blitz(true)
	var boss_seen := false
	var boss_rushed := false
	for _i: int in 6000:
		Game._process(FRAME_S)
		if Game.loop.battle.is_boss and Game.loop.phase == StageLoop.Phase.BATTLE:
			boss_seen = true
			boss_rushed = boss_rushed or Game.is_blitzing()
		if starts.size() >= 2:
			break
	Events.blitz_changed.disconnect(on_change)
	check(boss_seen and not boss_rushed, "the stage 30 boss is fought at the chosen speed")
	check_eq(starts.size(), 2, "two rushes")
	if starts.size() >= 2:
		check_eq(starts[0], Vector2i(21, 30), "the first from stage 21 to the stage 30 boss")
		check_eq(starts[1], Vector2i(31, 40), "the next by itself from stage 31, after the boss")
	_restore_game()


func test_auto_blitz_waits_out_a_broken_rush() -> void:
	var state := make_state(first_ids(1), 1, 47, 9)
	state.ascension.count = 2
	_use_game(state)
	Game.running = true
	var starts: Array[int] = [] # the loop's phase as each rush starts
	var on_change := func(active: bool) -> void:
		if active:
			starts.append(Game.loop.phase)
	Events.blitz_changed.connect(on_change)
	Game.set_auto_blitz(true)
	check_eq(starts.size(), 1, "auto blitz starts a rush at once")
	var broke := false
	for _i: int in 500:
		Game._process(FRAME_S)
		if not Game.is_blitzing():
			broke = true
			break
	check(broke and Game.loop.phase == StageLoop.Phase.INTERMISSION, "the rush broke on a wipe")
	Game._process(FRAME_S)
	check_eq(starts.size(), 1, "no new rush during the intermission")
	for _i: int in 200:
		Game._process(FRAME_S)
		if starts.size() > 1:
			break
	Events.blitz_changed.disconnect(on_change)
	check_eq(starts.size(), 2, "a new rush starts by itself")
	if starts.size() > 1:
		check_eq(starts[1], StageLoop.Phase.BATTLE, "once the next battle is under way")
	_restore_game()


func test_stopping_a_rush_turns_auto_blitz_off() -> void:
	_use_game(_auto_state(21))
	Game.running = true
	Game.set_auto_blitz(true)
	Game.toggle_blitz()
	check(not Game.is_blitzing(), "BLITZ stops the rush")
	check(not Game.auto_blitz, "and turns auto blitz off")
	Game._process(FRAME_S)
	check(not Game.is_blitzing(), "so no rush starts by itself")
	Game.set_auto_blitz(true)
	Game.set_auto_blitz(false)
	check(Game.is_blitzing(), "turning AUTO off lets the rush run on to its boss")
	_restore_game()


func test_ascending_keeps_auto_blitz_on() -> void:
	_use_game(_auto_state(21))
	Game.running = true
	Game.set_auto_blitz(true)
	Game.ascend()
	check_eq(Game.state.ascension.count, 3, "ascended")
	check(not Game.is_blitzing(), "the rush ends with the run")
	check(Game.auto_blitz, "auto blitz stays on")
	Game._process(FRAME_S)
	check(Game.is_blitzing(), "and the new run starts rushing at once")
	if Game.is_blitzing():
		check_eq(Game.loop.blitz.target, balance.boss_every, "to its first boss")
	_restore_game()


func test_auto_blitz_is_saved_with_the_run() -> void:
	var saved := Game.settings_to_dict()
	Game.auto_blitz = true
	check(bool(Game.settings_to_dict().get("auto_blitz", false)), "saved with the run's settings")
	Game.settings_from_dict({"speed_index": 0, "intro_seen": true})
	check(not Game.auto_blitz, "older saves load with it off")
	Game.settings_from_dict({"speed_index": 0, "intro_seen": true, "auto_blitz": true})
	check(Game.auto_blitz, "and a saved setting loads back on")
	Game.settings_from_dict(saved)


func test_the_auto_button_unlocks_with_the_second_ascension() -> void:
	var state := _strong_state(21)
	var view := _open(state)
	var auto: Button = view.get_node("TopBar/MenuBar/AutoBlitzButton")
	var blitz: Button = view.get_node("TopBar/MenuBar/BlitzButton")
	check(blitz.visible and not blitz.disabled, "BLITZ is ready after one ascension")
	check(auto.visible and auto.disabled, "AUTO shows greyed, never hidden")
	check(auto.tooltip_text.begins_with("Auto blitz unlocks at Ascension %d." % balance.blitz_auto_ascensions), "its tooltip names the unlock")
	auto.pressed.emit()
	check(not Game.auto_blitz, "a locked AUTO turns nothing on")
	state.ascension.count = 2
	Events.state_changed.emit()
	check(auto.visible and not auto.disabled, "and unlocks after the second")
	check(UiNav.focusables(view.get_node("TopBar/MenuBar")).has(auto), "in the top bar's key row")
	check(auto.tooltip_text.contains("N / X"), "its tooltip names the keys")
	auto.pressed.emit()
	check(Game.auto_blitz and auto.button_pressed, "pressing it turns auto blitz on")
	check(Game.is_blitzing() and blitz.button_pressed, "and starts a rush")
	var callout: BlitzCallout = view.get_node("BlitzCallout")
	callout.call(&"_settle_to_chip")
	check(callout.chip_text().begins_with("AUTO BLITZ  »  STAGE 30 BOSS"), "the chip says the rush is automatic")
	blitz.pressed.emit()
	check(not Game.is_blitzing() and not Game.auto_blitz, "BLITZ stops the rush and auto blitz")
	check(not auto.button_pressed and not blitz.button_pressed, "both buttons pop up")
	_key(KEY_N)
	check(Game.auto_blitz and Game.is_blitzing(), "N turns it back on")
	_pad(JOY_BUTTON_X)
	check(not Game.auto_blitz, "X turns it off")
	var bar: Control = view.get_node("TopBar")
	var home := bar.offset_right
	bar.offset_right = home + 1440.0 - view.size.x
	check(view.call(&"is_top_bar_compact") and auto.text.is_empty(), "a 4:3 window shows AUTO as its icon")
	bar.offset_right = home + 1920.0 - view.size.x
	check_eq(auto.text, "AUTO", "16:9 spells it out")
	bar.offset_right = home
	_close(view)
