extends "res://tests/test_case.gd"
## Rift Incursions on screen (ARCHITECTURE.md section 21, change 74): MODES, the guide's alert,
## the tear, the rift's own stage label and log lines, the reward track, and earned schemes.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const STAGE: int = 21
const PHONES: Array[Vector2] = [Vector2(360, 640), Vector2(390, 844), Vector2(844, 390)]

var _saved_state: GameState
var _saved_loop: StageLoop


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for _i: int in count:
		await _tree().process_frame


func _open() -> Control:
	_saved_state = Game.state
	_saved_loop = Game.loop
	ActivePlay.reset()
	UiNav.reset()
	Game.state = make_state(first_ids(4), 200, STAGE, 5)
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	Game.stop()
	Game.call("_flush")
	return view


func _close(view: Control) -> void:
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	Game.state = _saved_state
	Game.loop = _saved_loop
	UiNav.reset()
	ActivePlay.reset()
	Layout.reset()
	UiTheme.apply()


## Opens a rift now, as the schedule would.
func _open_rift() -> void:
	Game.state.rift_next_at = maxi(1, Game.state.active_seconds)
	Game.state.active_seconds = Game.state.rift_next_at
	Game.call("_update_rifts")


func _modes(view: Control) -> ModesView:
	return view.get_node("Overlays/Modes")


func _guide(view: Control) -> GuideStrip:
	return view.call("guide")


func _log_text(view: Control) -> String:
	return (view.get_node("LogPanel/BattleLog") as BattleLog).get_parsed_text()


func test_modes_is_a_button_a_hotkey_and_a_pause_entry() -> void:
	var view := _open()
	var button: Button = view.get_node("TopBar/MenuBar/ModesButton")
	check(button != null and button.is_visible_in_tree(), "MODES is in the desktop top bar")
	check(button.tooltip_text.begins_with("Modes"), "named by its tooltip")
	check(Bindings.BATTLE.has(Bindings.MODES), "it is a rebindable battle action")
	check_eq(Bindings.DEFAULT_KEYS[Bindings.MODES], KEY_O, "on O")
	check_eq(Bindings.DEFAULT_BUTTONS[Bindings.MODES], JOY_BUTTON_RIGHT_SHOULDER, "and the right shoulder button")
	check(PauseView.ENTRIES.any(func(entry: Array) -> bool: return entry[0] == PauseView.MODES), "the pause menu lists it")
	button.pressed.emit()
	check(_modes(view).visible, "the button opens the panel")
	_modes(view).close()
	view.call("_on_pause_choice", PauseView.MODES)
	check(_modes(view).visible, "and so does the pause menu's entry")
	check(_modes(view).status_text().contains("No rift is open"), "with no rift open it says so")
	_modes(view).close()
	check(not (view.get_node("TopBar/MenuBar/GearButton") as Button).text.is_empty(), "a 1920 bar keeps its words with nine buttons")
	_close(view)


func test_an_open_rift_is_announced_entered_fought_and_left() -> void:
	var view := _open()
	var tear: RiftTear = view.call("rift_tear")
	var alert := _guide(view).alert_button()
	check(not tear.visible and not alert.visible, "nothing shows while no rift is open")
	_open_rift()
	var rule := RiftRules.offered(Game.state, catalog, balance, 1)[0]
	check(tear.visible, "an open rift tears the air over the field")
	check(alert.visible and alert.text.contains(rule.display_name) and alert.text.contains("12:00"), "the guide's alert names its modifier and its time (%s)" % alert.text)
	check(_log_text(view).contains("RIFT INCURSION: %s" % rule.display_name), "and the log announces it")
	alert.pressed.emit()
	var panel := _modes(view)
	check(panel.visible, "the alert opens MODES")
	check(panel.status_text().contains(rule.display_name), "which names the rift's rule")
	check((panel.get("_rule") as Label).text.contains(rule.text()), "and says what it does")
	check(panel.enter_button().is_visible_in_tree() and not panel.enter_button().disabled, "ENTER is offered")
	check((panel.get("_tier_up") as Button).disabled and (panel.get("_tier_down") as Button).disabled, "only tier 1 is open to a new save")
	ActivePlay.set_focused(false)
	panel.refresh_light()
	check(panel.enter_button().disabled and panel.enter_button().tooltip_text == ModesView.AWAY_TIP, "away: ENTER is greyed with the reason")
	ActivePlay.set_focused(true)
	panel.refresh_light()
	panel.enter_button().pressed.emit()
	check(Game.rift != null, "ENTER enters the rift")
	check(not panel.visible, "and closes the panel")
	check(not tear.visible, "the tear goes: the squad is inside")
	var stage_label: Label = view.get_node("TopBar/StageLabel")
	check_eq(stage_label.text, "RIFT 1/%d" % (Game.rift.waves + 1), "the stage label counts the rift's waves")
	check(alert.visible and alert.text.begins_with("IN THE RIFT"), "the alert says the squad is in the rift")
	var cores := 0
	var guard := 0
	while Game.rift != null and Game.rift.wave < 2 and guard < 20000:
		Game.loop.tick()
		guard += 1
	Game.call("_flush")
	cores = Game.state.void_cores
	check(cores > 0, "a wave won pays Void Cores")
	panel.open()
	check(panel.status_text().begins_with("IN THE RIFT"), "MODES shows the run under way")
	check(panel.leave_button().is_visible_in_tree(), "with LEAVE")
	check(not panel.enter_button().is_visible_in_tree(), "and no ENTER")
	panel.leave_button().pressed.emit()
	check(Game.rift == null, "LEAVE leaves")
	check_eq(Game.state.void_cores, cores, "keeping the cores")
	check_eq(stage_label.text, "STAGE %d" % STAGE, "the stage label is back")
	check(_log_text(view).contains("left the rift"), "and the log says so")
	check(not alert.visible and not tear.visible, "nothing is left on screen")
	check((panel.get("_cores") as Label).text.contains(str(cores)), "MODES shows the Void Cores held")
	panel.close()
	_close(view)


func test_a_cleared_rift_and_an_unused_one_are_both_said() -> void:
	var view := _open()
	_open_rift()
	var ends: Array[int] = []
	var note := func(ev: Dictionary) -> void:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.RIFT_END:
			ends.append(int(ev[BattleEvent.KEY_SRC]))
	Events.show_event.connect(note)
	Game.enter_rift(1)
	var guard := 0
	while Game.rift != null and guard < 60000:
		guard += 1
		Game.loop.tick()
		if Game.rift.done:
			Game.call("_end_rift")
	Events.show_event.disconnect(note)
	check_eq(ends, [RiftRun.Result.CLEARED], "the clear is shown once, as a clear")
	check(String(view.get(&"RIFT_END_LINES")[RiftRun.Result.CLEARED]).contains("Rift cleared."), "and the log line for it says so")
	check_eq(Game.state.rift_tier, 1, "tier 1 is cleared")
	_open_rift()
	var panel := _modes(view)
	panel.open()
	check(not (panel.get("_tier_up") as Button).disabled or int(panel.get("_tier")) == 2, "tier 2 is now offered")
	check_eq(int(panel.get("_tier")), 2, "and picked by default")
	(panel.get("_tier_down") as Button).pressed.emit()
	check_eq(int(panel.get("_tier")), 1, "LOWER steps back to tier 1")
	panel.close()
	Game.state.active_seconds += balance.rift_window_active_s
	Game.call("_update_rifts")
	check(not RiftRules.is_open(Game.state), "its window over, the rift closes")
	check(_log_text(view).contains("The rift closed."), "and the log says so")
	check(not (view.call("rift_tear") as RiftTear).visible, "the tear is gone")
	_close(view)


func test_the_reward_track_is_listed_and_claimed() -> void:
	var view := _open()
	var panel := _modes(view)
	panel.open()
	var track := catalog.rift_track
	var claim := panel.claim_button()
	check(claim.disabled and claim.text.begins_with("NEXT:"), "with no cores the button names the next reward and what it takes (%s)" % claim.text)
	check_eq((panel.get("_step_states") as Array).size(), track.steps.size(), "every step is listed")
	Game.state.void_cores_earned = track.steps[1].cores
	panel.refresh_light()
	check(not claim.disabled and claim.text.begins_with("CLAIM:"), "with cores it offers the claim")
	var states: Array = panel.get("_step_states")
	check_eq((states[0] as Label).text, ModesView.READY_TEXT, "a reached step reads READY")
	check_eq((states[2] as Label).text, "", "one not reached reads nothing")
	claim.pressed.emit()
	check_eq(Game.state.rift_track_claimed, 1, "a press claims one step")
	check_eq((states[0] as Label).text, ModesView.CLAIMED_TEXT, "which then reads CLAIMED")
	check_eq(Supplies.count(Game.state, track.steps[0].id), track.steps[0].amount, "and its supplies are in the stock")
	check(ModesView.step_text(track.steps[4]).contains("gold"), "a bonus step is worded")
	check(ModesView.step_text(track.steps[9]).contains("Accent color"), "and so is a scheme")
	panel.close()
	_close(view)


func test_earned_schemes_stay_locked_until_the_track_pays_them() -> void:
	var view := _open()
	check(UiTheme.scheme_ids().has(&"VOID"), "VOID is a scheme")
	check(not UiTheme.is_scheme_unlocked(&"VOID"), "locked for a save that has not earned it")
	check(UiTheme.is_scheme_unlocked(&"CYAN"), "the built-in ones are always open")
	var settings: OverlayPanel = view.get_node("Overlays/Settings")
	settings.open()
	var swatch: Button = (settings.get("_swatches") as Dictionary)[&"VOID"]
	check(swatch.disabled and swatch.tooltip_text == UiTheme.LOCKED_SCHEME_TIP, "its swatch is greyed and says where it comes from")
	Settings.set_value(Settings.SCHEME, &"VOID")
	UiTheme.apply()
	check(UiTheme.accent.is_equal_approx(UiTheme.scheme_color(balance.default_scheme)), "a locked pick shows the default")
	settings.close()
	Game.state.void_cores_earned = catalog.rift_track.steps[9].cores
	for _n: int in 10:
		Game.claim_rift_step()
	check(Game.state.cosmetics.has(&"VOID"), "the tenth step unlocks VOID")
	check(UiTheme.is_scheme_unlocked(&"VOID"), "now it is open")
	check(UiTheme.accent.is_equal_approx(UiTheme.scheme_color(&"VOID")), "and the pick made earlier shows at once")
	settings.open()
	check(not swatch.disabled, "its swatch is live")
	settings.close()
	Settings.set_value(Settings.SCHEME, balance.default_scheme)
	_close(view)


func test_modes_and_the_alert_fit_phones() -> void:
	var view := _open()
	_open_rift()
	var panel := _modes(view)
	for css: Vector2 in PHONES:
		Layout.simulate(css, true)
		await _frames(4)
		var where := "%dx%d" % [int(css.x), int(css.y)]
		var safe := Layout.safe_rect()
		var alert := _guide(view).alert_button()
		check(alert.is_visible_in_tree(), "%s: the rift alert shows" % where)
		check(safe.grow(1.0).encloses(alert.get_global_rect()), "%s: inside the safe area" % where)
		check(alert.size.y >= Layout.touch_min() - 1.0, "%s: thumb-sized" % where)
		check(not (view.get_node("TopBar/MenuBar/ModesButton") as Button).visible, "%s: MODES is not in the dock (it is in the pause menu)" % where)
		panel.open()
		await _frames(3)
		check(safe.grow(1.0).encloses(panel.frame().get_global_rect()), "%s: the MODES panel is inside the safe area" % where)
		for b: Button in [panel.enter_button(), panel.claim_button(), panel.get("_tier_down"), panel.get("_tier_up")]:
			check(b.size.y >= Layout.touch_min() - 1.0 and b.size.x >= Layout.touch_min() - 1.0, "%s: %s is thumb-sized" % [where, b.text.get_slice(":", 0)])
			check(b.get_global_rect().position.x >= safe.position.x - 1.0 and b.get_global_rect().end.x <= safe.end.x + 1.0, "%s: %s is not off the side" % [where, b.text.get_slice(":", 0)])
		panel.close()
		Layout.reset()
		await _frames(2)
	_close(view)
