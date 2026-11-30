extends "res://tests/test_case.gd"
## Keyboard and gamepad navigation (UiNav and FocusRing, ARCHITECTURE.md section 12): the first
## press wakes focus, every screen and panel starts on a sensible control, back closes and hands
## focus back, settings change from keys, rebuilt rows keep focus, focus tooltips, and pointer
## mode. Input goes through Input.parse_input_event like real keys and buttons.

const TITLE_SCENE: String = "res://src/scenes/title.tscn"
const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const MENU_BAR: String = "TopBar/MenuBar"
const OFF_SCREEN: Vector2 = Vector2(-40, -40)
const PANELS: Array[Array] = [["GearButton", "Gear"], ["UpgradesButton", "Recruit"],
	["AscendButton", "Ascension"], ["RecordsButton", "Records"], ["SettingsButton", "Settings"]]


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _focus() -> Control:
	return _root().gui_get_focus_owner()


func _add(scene_path: String) -> Control:
	UiNav.reset()
	var view: Control = (load(scene_path) as PackedScene).instantiate()
	_root().add_child(view)
	return view


func _remove(view: Control) -> void:
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	UiNav.reset()


## A battle with the welcome panel closed (new runs open it), in pointer mode.
func _battle() -> Control:
	var battle := _add(BATTLE_SCENE)
	Game.stop()
	var intro: OverlayPanel = battle.get_node("Overlays/Intro")
	if intro.visible:
		intro.close()
	return battle


func _key(keycode: Key, shift: bool = false) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.physical_keycode = keycode
		ev.shift_pressed = shift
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


func _stick_down() -> void:
	for value: float in [1.0, 0.0]:
		var ev := InputEventJoypadMotion.new()
		ev.axis = JOY_AXIS_LEFT_Y
		ev.axis_value = value
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _mouse_move() -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = OFF_SCREEN
	ev.relative = Vector2(8, 0)
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _click() -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = OFF_SCREEN
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _menu_button(title: Control, text: String) -> Button:
	var buttons: Array[Control] = title.get("_menu_buttons")
	for button: Control in buttons:
		if (button as Button).text == text:
			return button
	return null


func test_gamepad_a_and_b_join_accept_and_cancel() -> void:
	var a := InputEventJoypadButton.new()
	a.button_index = JOY_BUTTON_A
	a.pressed = true
	check(a.is_action_pressed(&"ui_accept"), "A confirms")
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	b.pressed = true
	check(b.is_action_pressed(&"ui_cancel"), "B goes back")
	var count := InputMap.action_get_events(&"ui_accept").size()
	UiNav.add_pad_button(&"ui_accept", JOY_BUTTON_A)
	check_eq(InputMap.action_get_events(&"ui_accept").size(), count, "A is bound once")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	check(enter.is_action_pressed(&"ui_accept"), "Enter still confirms")


func test_title_first_press_wakes_focus_and_the_menu_wraps() -> void:
	var title := _add(TITLE_SCENE)
	var new_game: Button = title.get("_new")
	check(_focus() == null and not UiNav.keyboard, "pointer mode holds no focus")
	_stick_down()
	check(UiNav.keyboard, "the left stick starts key mode")
	check_eq(_focus(), new_game, "the first push only wakes focus, on New Game (no save, so no Continue)")
	_key(KEY_UP)
	check_eq(_focus(), _menu_button(title, "QUIT"), "up from the top wraps to the bottom")
	_key(KEY_DOWN)
	check_eq(_focus(), new_game, "down wraps back to the top")
	_key(KEY_DOWN)
	check_eq(_focus(), _menu_button(title, "SETTINGS"), "down moves in layout order")
	UiNav.ring.sync(0.0)
	check(UiNav.ring.visible, "the ring shows in key mode")
	check_eq(UiNav.ring.target(), _focus(), "the ring marks the focused control")
	_remove(title)


func test_starter_pick_by_keys_and_back_returns_to_new_game() -> void:
	var title := _add(TITLE_SCENE)
	var new_game: Button = title.get("_new")
	var starters: StarterSelect = title.get("_starters")
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	check(starters.visible, "Enter on New Game opens the starter pick")
	var cards: Array[PanelContainer] = starters.get("_cards")
	var last := cards.size() - 1
	check_eq(_focus(), cards[0], "focus starts on the first card")
	_key(KEY_RIGHT)
	check_eq(_focus(), cards[1], "right moves to the next card")
	_key(KEY_LEFT)
	_key(KEY_LEFT)
	check_eq(_focus(), cards[last], "left from the first card wraps to the last")
	check_eq(starters.selected_id(), &"", "focus alone does not pick")
	UiNav.ring.sync(10.0)
	check_eq(UiNav.ring.tip_text(), cards[last].tooltip_text, "the focused card shows its tooltip")
	_key(KEY_ENTER)
	check_eq(starters.selected_id(), Game.starter_choices(title.get("_seed"))[last], "Enter picks the focused card")
	_key(KEY_DOWN)
	check_eq(_focus(), starters.get("_begin"), "down goes to Begin")
	_key(KEY_UP)
	check_eq(_focus(), cards[last], "up returns to the picked card")
	_pad(JOY_BUTTON_B)
	check(not starters.visible and (title.get("_menu") as Control).visible, "B steps back to the menu")
	check_eq(_focus(), new_game, "focus returns to New Game")
	_remove(title)


func test_confirming_the_picked_card_again_begins() -> void:
	UiNav.reset()
	var starters := StarterSelect.new()
	_root().add_child(starters)
	var picked: Array[StringName] = []
	starters.chosen.connect(func(id: StringName) -> void: picked.append(id))
	var ids := Game.starter_choices(5)
	starters.show_choices(ids)
	_pad(JOY_BUTTON_A)
	check(UiNav.keyboard and picked.is_empty() and starters.selected_id() == &"", "the first A only wakes focus")
	_pad(JOY_BUTTON_A)
	check_eq(starters.selected_id(), ids[0], "A picks the focused card")
	_pad(JOY_BUTTON_A)
	check_eq(picked.size(), 1, "A on the picked card begins")
	check_eq(picked[0] if not picked.is_empty() else &"", ids[0], "with that unit")
	_root().remove_child(starters)
	starters.free()
	UiNav.reset()


func test_battle_panels_take_focus_and_back_hands_it_back() -> void:
	var battle := _add(BATTLE_SCENE)
	Game.stop()
	var bar: Control = battle.get_node(MENU_BAR)
	var gear: Button = bar.get_node("GearButton")
	var intro: OverlayPanel = battle.get_node("Overlays/Intro")
	if intro.visible:
		_key(KEY_DOWN)
		check_eq((_focus() as Button).text if _focus() is Button else "", "START", "the welcome panel starts on Start")
		_key(KEY_ENTER)
		check(not intro.visible, "Enter on Start closes it")
	else:
		_key(KEY_DOWN)
	check_eq(_focus(), gear, "battle focus starts on Gear")
	for _i: int in UiNav.focusables(bar).size():
		_key(KEY_RIGHT)
	check_eq(_focus(), gear, "right walks the whole top bar and wraps")
	for entry: Array in PANELS:
		var button: Button = bar.get_node(String(entry[0]))
		var panel: OverlayPanel = battle.get_node("Overlays/" + String(entry[1]))
		button.grab_focus()
		_key(KEY_ENTER)
		check(panel.visible, "%s opens with Enter" % entry[1])
		check(_focus() != null and _focus() == UiNav.default_focus(panel), "%s focuses its first control" % entry[1])
		check(_focus() != null and panel.is_ancestor_of(_focus()), "%s owns focus" % entry[1])
		check_eq(bar.focus_behavior_recursive, Control.FOCUS_BEHAVIOR_DISABLED, "the top bar cannot take focus behind %s" % entry[1])
		_key(KEY_ESCAPE)
		check(not panel.visible, "Esc closes %s" % entry[1])
		check_eq(_focus(), button, "focus returns to the %s button" % entry[1])
	check_eq(bar.focus_behavior_recursive, Control.FOCUS_BEHAVIOR_INHERITED, "the top bar takes focus again")
	var gear_panel: OverlayPanel = battle.get_node("Overlays/Gear")
	gear.grab_focus()
	_pad(JOY_BUTTON_A)
	check(gear_panel.visible, "A opens Gear")
	_pad(JOY_BUTTON_B)
	check(not gear_panel.visible and _focus() == gear, "B closes it and focus returns to Gear")
	_remove(battle)


func test_settings_change_from_keys() -> void:
	var battle := _battle()
	var bar: Control = battle.get_node(MENU_BAR)
	var panel: OverlayPanel = battle.get_node("Overlays/Settings")
	_key(KEY_DOWN)
	(bar.get_node("SettingsButton") as Button).grab_focus()
	_key(KEY_ENTER)
	var sliders: Dictionary = panel.get("_sliders")
	var checks: Dictionary = panel.get("_checks")
	var swatches: Dictionary = panel.get("_swatches")
	check_eq(_focus(), sliders[Settings.MUSIC_PCT], "Settings start on the music slider")
	var music := Settings.get_int(Settings.MUSIC_PCT)
	_key(KEY_LEFT)
	check(Settings.get_int(Settings.MUSIC_PCT) < music, "left lowers the music volume")
	_key(KEY_RIGHT)
	check_eq(Settings.get_int(Settings.MUSIC_PCT), music, "right raises it again")
	_key(KEY_DOWN)
	check_eq(_focus(), sliders[Settings.SFX_PCT], "down moves to the effects slider")
	_key(KEY_DOWN)
	check_eq(_focus(), checks[Settings.SCREEN_SHAKE], "then to the first toggle")
	var shake := Settings.get_bool(Settings.SCREEN_SHAKE)
	_key(KEY_SPACE)
	check_eq(Settings.get_bool(Settings.SCREEN_SHAKE), not shake, "Space flips the toggle")
	_key(KEY_SPACE)
	check_eq(Settings.get_bool(Settings.SCREEN_SHAKE), shake, "and back")
	(swatches[&"VIOLET"] as Button).grab_focus()
	_key(KEY_ENTER)
	check_eq(StringName(str(Settings.get_value(Settings.SCHEME))), &"VIOLET", "Enter on a swatch picks the accent")
	(swatches[balance.default_scheme] as Button).grab_focus()
	_key(KEY_ENTER)
	check_eq(StringName(str(Settings.get_value(Settings.SCHEME))), balance.default_scheme, "and back to the default")
	var reset: Button = panel.call("reset_button")
	reset.grab_focus()
	_key(KEY_ENTER)
	check(bool(panel.call("is_armed")), "one press arms Reset Save")
	check_eq(_focus(), reset, "focus stays on the armed button")
	_key(KEY_ESCAPE)
	check(not panel.visible and not bool(panel.call("is_armed")), "Esc closes Settings and disarms")
	_remove(battle)


func test_gear_rebuild_keeps_focus_and_lists_follow_focus() -> void:
	var battle := _battle()
	var state := Game.state
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var blade := catalog.find_gear(&"arc_blade")
	for i: int in 6:
		state.inventory.items.append(LootRoller.make_item(blade, catalog.rarity(2), 5 + i, 900 + i, rng, balance))
	var panel: OverlayPanel = battle.get_node("Overlays/Gear")
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	check(panel.visible, "Gear opens")
	var bag: Control = panel.get("_bag_list")
	check((bag.get_parent() as ScrollContainer).follow_focus, "the bag scrolls to the focused piece")
	var recruit: OverlayPanel = battle.get_node("Overlays/Recruit")
	for list_name: String in ["_roster_list", "_recruit_list"]:
		check(((recruit.get(list_name) as Control).get_parent() as ScrollContainer).follow_focus, "%s scrolls to focus" % list_name)
	var third := UiNav.focusables(bag)[2]
	third.grab_focus()
	var key := str(third.get_meta(UiNav.KEY_META))
	var card := third.get_parent().get_parent() as Control
	UiNav.ring.sync(10.0)
	check(not card.tooltip_text.is_empty() and UiNav.ring.tip_text() == card.tooltip_text, "the focused piece shows its card's tooltip")
	state.inventory.items.append(LootRoller.make_item(blade, catalog.rarity(3), 90, 999, rng, balance))
	Events.state_changed.emit()
	check(_focus() != null and third.has_focus(), "a new piece in the bag leaves the focused row alone")
	check_eq(str(_focus().get_meta(UiNav.KEY_META, "")) if _focus() != null else "", key, "focus follows the same piece")
	var uid := key.trim_prefix("bag:").to_int()
	for item: GearItem in state.inventory.items:
		if item.uid == uid:
			state.inventory.items.erase(item)
			break
	Events.state_changed.emit()
	check(_focus() != null and panel.is_ancestor_of(_focus()), "focus stays in the bag when the piece leaves")
	_key(KEY_ESCAPE)
	_remove(battle)


func test_mouse_hides_the_ring_and_keys_resume() -> void:
	var title := _add(TITLE_SCENE)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	var settings_button := _focus()
	UiNav.ring.sync(0.0)
	check(UiNav.ring.visible, "ring on")
	_mouse_move()
	check(not UiNav.keyboard, "a mouse move ends key mode")
	check(_focus() == null, "and drops focus, so nothing looks focused")
	check(not UiNav.ring.visible, "the ring hides")
	_key(KEY_DOWN)
	check_eq(_focus(), settings_button, "the next press resumes where keys left off")
	_click()
	check(not UiNav.keyboard and not UiNav.ring.visible, "a click ends key mode")
	var new_game: Button = title.get("_new")
	new_game.grab_focus(true)
	UiNav.call(&"_drop_focus", null)
	check(_focus() == null, "a clicked button does not keep focus")
	_remove(title)


func test_pointer_panels_hold_no_focus_and_esc_alone_shows_none() -> void:
	var title := _add(TITLE_SCENE)
	var settings: OverlayPanel = title.get("_settings")
	settings.open()
	check(_focus() == null, "a panel opened in pointer mode holds no focus")
	_key(KEY_ESCAPE)
	check(not settings.visible, "Esc still closes it")
	check(not UiNav.keyboard and _focus() == null, "Esc alone does not start key mode")
	_key(KEY_DOWN)
	check_eq(_focus(), title.get("_new"), "a later press wakes on the menu")
	var credits_button := _menu_button(title, "CREDITS")
	credits_button.grab_focus()
	_key(KEY_ENTER)
	var credits: OverlayPanel = title.get("_credits")
	check(credits.visible and _focus() is RichTextLabel, "Credits start on the scrolling text")
	_key(KEY_ESCAPE)
	check_eq(_focus(), credits_button, "focus returns to Credits")
	_remove(title)


func test_backup_paste_box_tabs_out_and_offline_summary_closes() -> void:
	var battle := _battle()
	var gear: Button = battle.get_node(MENU_BAR + "/GearButton")
	_key(KEY_DOWN)
	var backup: OverlayPanel = battle.get_node("Overlays/Backup")
	backup.open()
	var copy := UiNav.focusables(backup.body)[0] as Button
	check(copy != null and copy.text == "COPY TO CLIPBOARD", "keys skip the read-only box and start on Copy")
	check_eq(_focus(), copy, "Backup focuses Copy")
	var paste: TextEdit = backup.get("_import")
	paste.grab_focus()
	_key(KEY_TAB)
	check_eq(_focus(), backup.get("_restore"), "Tab leaves the paste box for Restore")
	paste.grab_focus()
	_key(KEY_TAB, true)
	check_eq(_focus(), copy, "Shift+Tab goes back to Copy")
	check_eq(paste.text, "", "no tab was typed")
	_key(KEY_ESCAPE)
	check(not backup.visible and _focus() == gear, "Esc closes Backup; focus returns to Gear")
	var offline: OverlayPanel = battle.get_node("Overlays/Offline")
	Events.offline_finished.emit({"seconds": 600, "stages_cleared": 3, "start_stage": 1, "end_stage": 4,
		"kills": 12, "gold": 90, "drops": 0, "drops_by_tier": {}, "level_ups": 2, "wipes": 0, "unlocks": 0})
	check(offline.visible, "the offline summary shows")
	check_eq(_focus(), offline.close_button(), "the summary starts on Close")
	_pad(JOY_BUTTON_B)
	check(not offline.visible and _focus() == gear, "B closes the summary")
	_remove(battle)


func test_battle_hotkeys_open_switch_and_toggle_panels() -> void:
	var battle := _battle()
	var overlays := battle.get_node("Overlays")
	var gear: OverlayPanel = overlays.get_node("Gear")
	var recruit: OverlayPanel = overlays.get_node("Recruit")
	var ascension: OverlayPanel = overlays.get_node("Ascension")
	var records: OverlayPanel = overlays.get_node("Records")
	var settings: OverlayPanel = overlays.get_node("Settings")
	_key(KEY_I)
	check(gear.visible, "I opens Gear")
	check(not UiNav.keyboard and _focus() == null, "a hotkey alone keeps pointer mode")
	_key(KEY_I)
	check(not gear.visible, "I again closes Gear")
	_key(KEY_I, true)
	check(not gear.visible, "Shift+I does nothing")
	_key(KEY_U)
	check(recruit.visible, "U opens Upgrades")
	_key(KEY_A)
	check(ascension.visible and not recruit.visible, "A switches to Ascension")
	_key(KEY_R)
	check(records.visible and not ascension.visible, "R switches to Records")
	_key(KEY_ESCAPE)
	check(not records.visible and not settings.visible, "Esc in a panel only closes it")
	_key(KEY_ESCAPE)
	check(settings.visible, "Esc in battle opens Settings")
	_key(KEY_ESCAPE)
	check(not settings.visible, "Esc closes Settings again")
	var intro: OverlayPanel = overlays.get_node("Intro")
	intro.open()
	_key(KEY_I)
	check(intro.visible and not gear.visible, "hotkeys wait while the welcome panel is open")
	intro.close()
	_remove(battle)


func test_hotkeys_in_key_mode_and_gamepad_start() -> void:
	var battle := _battle()
	var bar: Control = battle.get_node(MENU_BAR)
	var gear_button: Button = bar.get_node("GearButton")
	var upgrades_button: Button = bar.get_node("UpgradesButton")
	var settings_button: Button = bar.get_node("SettingsButton")
	var recruit: OverlayPanel = battle.get_node("Overlays/Recruit")
	var settings: OverlayPanel = battle.get_node("Overlays/Settings")
	_key(KEY_DOWN)
	check_eq(_focus(), gear_button, "keys wake on Gear")
	_key(KEY_U)
	check(recruit.visible and _focus() == UiNav.default_focus(recruit), "U opens Upgrades on its first control")
	_key(KEY_ESCAPE)
	check_eq(_focus(), upgrades_button, "closing hands focus to the Upgrades button")
	_pad(JOY_BUTTON_START)
	check(settings.visible and _focus() == UiNav.default_focus(settings), "Start opens Settings on Music")
	_pad(JOY_BUTTON_START)
	check(not settings.visible and _focus() == settings_button, "Start again closes it; focus on Settings")
	check_eq(gear_button.tooltip_text, "Gear (I / D-pad Left)", "the top bar names its hotkeys")
	check_eq(settings_button.tooltip_text, "Settings (Esc / Start)", "Settings names Esc and Start")
	_remove(battle)


func test_page_up_and_down_step_the_speed() -> void:
	var battle := _battle()
	var before := Game.speed_index
	var ascensions := Game.state.ascension.count
	var fastest := Data.balance.speed_options.size() - 1
	Game.state.ascension.count = SpeedRules.unlock_at(fastest, Data.balance)
	Events.state_changed.emit()
	var buttons := battle.get_node(MENU_BAR + "/SpeedBar").get_children()
	Game.set_speed(0)
	_key(KEY_PAGEUP)
	check_eq(Game.speed_index, 1, "Page Up speeds up")
	check((buttons[1] as Button).button_pressed, "the speed bar shows it")
	for _i: int in fastest + 1:
		_key(KEY_PAGEUP)
	check_eq(Game.speed_index, fastest, "and stops at the fastest")
	for _i: int in fastest + 1:
		_key(KEY_PAGEDOWN)
	check_eq(Game.speed_index, 0, "Page Down slows back to the slowest")
	check(not UiNav.keyboard, "speed keys keep pointer mode")
	check_eq((buttons[0] as Button).tooltip_text, "Speed (Pg Up / RT faster, Pg Down / LT slower)", "speed buttons name the keys")
	Game.state.ascension.count = ascensions
	Game.set_speed(before)
	Game.fit_speed()
	_remove(battle)


func _trigger(axis: JoyAxis, values: Array[float]) -> void:
	for value: float in values:
		var ev := InputEventJoypadMotion.new()
		ev.axis = axis
		ev.axis_value = value
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func test_controller_hotkeys_open_panels_and_triggers_step_the_speed() -> void:
	var battle := _battle()
	var bar: Control = battle.get_node(MENU_BAR)
	var entries: Array[Array] = [[JOY_BUTTON_DPAD_UP, "Recruit", "UpgradesButton"],
		[JOY_BUTTON_DPAD_DOWN, "Records", "RecordsButton"], [JOY_BUTTON_DPAD_LEFT, "Gear", "GearButton"],
		[JOY_BUTTON_DPAD_RIGHT, "Ascension", "AscendButton"]]
	for entry: Array in entries:
		var dpad: JoyButton = entry[0]
		var panel: OverlayPanel = battle.get_node("Overlays/" + String(entry[1]))
		_pad(dpad)
		check(panel.visible, "the d-pad opens %s" % entry[1])
		check(UiNav.keyboard and _focus() == UiNav.default_focus(panel), "%s starts on its first control" % entry[1])
		_pad(dpad)
		check(panel.visible and UiNav.top_scope() == panel, "inside %s the d-pad only moves focus" % entry[1])
		_pad(JOY_BUTTON_B)
		check(not panel.visible and _focus() == bar.get_node(String(entry[2])), "B closes %s; focus on its button" % entry[1])
	var before := Game.speed_index
	var ascensions := Game.state.ascension.count
	Game.state.ascension.count = SpeedRules.unlock_at(Data.balance.speed_options.size() - 1, Data.balance)
	Game.set_speed(0)
	_trigger(JOY_AXIS_TRIGGER_RIGHT, [0.3, 0.7, 1.0, 0.8, 0.0])
	check_eq(Game.speed_index, 1, "one right-trigger pull speeds up once")
	_trigger(JOY_AXIS_TRIGGER_RIGHT, [1.0, 0.0])
	check_eq(Game.speed_index, 2, "the next pull speeds up again")
	_trigger(JOY_AXIS_TRIGGER_LEFT, [1.0, 0.0])
	check_eq(Game.speed_index, 1, "the left trigger slows down")
	Game.state.ascension.count = ascensions
	Game.set_speed(before)
	Game.fit_speed()
	_remove(battle)


## Press and release at `button`, as a real click: each event goes through UiNav._input and the
## GUI, and what UiNav defers to the end of the frame runs before the next event, as in a frame.
func _click_on(button: Control) -> void:
	var at := button.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		# Viewport coordinates: the headless window is tiny and stretched.
		_root().push_input(ev, true)
		UiNav.flush_focus_drop()


func test_a_click_presses_focusable_buttons() -> void:
	UiNav.reset()
	check(not UiNav.drops_focus_after(_mouse(true)), "a click's press keeps focus until it is handled")
	check(UiNav.drops_focus_after(_mouse(false)), "its release lets focus go")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	check(not UiNav.drops_focus_after(touch), "a touch's press keeps focus too")
	var button := Button.new()
	button.text = "CLICK ME"
	button.position = Vector2(200, 200)
	button.size = Vector2(240, 60)
	_root().add_child(button)
	check_eq(button.focus_mode, Control.FOCUS_ALL, "menu buttons take focus on click")
	var presses: Array[int] = [0]
	button.pressed.connect(func() -> void: presses[0] += 1)
	_click_on(button)
	check_eq(presses[0], 1, "the click presses the button")
	check(_focus() == null, "and leaves no focus behind")
	_click_on(button)
	check_eq(presses[0], 2, "and so does the next one")
	_root().remove_child(button)
	button.free()
	UiNav.reset()


func _mouse(pressed: bool) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	return ev
