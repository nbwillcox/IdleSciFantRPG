extends "res://tests/test_case.gd"
## Keyboard and controller bindings (Bindings and the Controls panel, ARCHITECTURE.md section
## 12): every action has both defaults, rebinding swaps within a list and is saved, saved
## changes load (bad entries skipped), and the panel listens for keys, buttons, and triggers
## without letting the captured input do anything else. Each test puts the defaults back.

const TITLE_SCENE: String = "res://src/scenes/title.tscn"
const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const KEY: Bindings.Slot = Bindings.Slot.KEY
const PAD: Bindings.Slot = Bindings.Slot.PAD


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _focus() -> Control:
	return _root().gui_get_focus_owner()


func _add(scene_path: String) -> Control:
	UiNav.reset()
	Bindings.reset_all()
	var view: Control = (load(scene_path) as PackedScene).instantiate()
	_root().add_child(view)
	Game.stop()
	return view


func _remove(view: Control) -> void:
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	UiNav.reset()
	Bindings.reset_all()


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


func _pull(axis: JoyAxis) -> void:
	for value: float in [1.0, 0.0]:
		var ev := InputEventJoypadMotion.new()
		ev.axis = axis
		ev.axis_value = value
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _button_with_text(root: Node, text: String) -> Button:
	for node: Node in root.find_children("*", "Button", true, false):
		if (node as Button).text == text:
			return node
	return null


func _controls_in(root: Node) -> OverlayPanel:
	for node: Node in root.get_children():
		if node.has_method(&"binding_button"):
			return node
	return null


func test_every_action_has_a_keyboard_and_a_controller_default() -> void:
	Bindings.reset_all()
	for action: StringName in Bindings.actions():
		for slot: Bindings.Slot in [KEY, PAD]:
			var event := Bindings.current(action, slot)
			check(event != null and Bindings.fits(slot, event) and event.is_action(action, true),
				"%s has its %s default bound" % [action, "keyboard" if slot == KEY else "controller"])
	var expected: Dictionary[StringName, String] = {Bindings.GEAR: "I / D-pad Left",
		Bindings.UPGRADES: "U / D-pad Up", Bindings.ASCENSION: "A / D-pad Right",
		Bindings.RECORDS: "R / D-pad Down", Bindings.SETTINGS: "Esc / Start",
		Bindings.SPEED_UP: "Pg Up / RT", Bindings.SPEED_DOWN: "Pg Down / LT",
		&"ui_accept": "Enter / A", &"ui_cancel": "Esc / B", &"ui_up": "Up / D-pad Up"}
	for action: StringName in expected:
		check_eq(Bindings.label(action), expected[action], "%s defaults" % action)
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	check(space.is_action(&"ui_accept"), "Space still confirms")
	check(Bindings.axis_event(JOY_AXIS_LEFT_Y, -1.0).is_action(&"ui_up"), "the left stick still moves focus")


func test_rebinding_swaps_within_a_list_and_is_saved() -> void:
	Bindings.reset_all()
	check_eq(Bindings.bind(Bindings.GEAR, KEY, Bindings.key_event(KEY_U)), Bindings.UPGRADES, "taking U from Upgrades swaps")
	var u := Bindings.key_event(KEY_U)
	check(u.is_action(Bindings.GEAR, true) and not u.is_action(Bindings.UPGRADES, true), "U opens Gear only")
	check(Bindings.key_event(KEY_I).is_action(Bindings.UPGRADES, true), "Upgrades takes I")
	var saved: Dictionary = Settings.get_value(Settings.BINDINGS)
	check_eq(saved.get("open_gear/key"), "key:%d" % KEY_U, "the change is saved")
	check_eq(saved.size(), 2, "only changed bindings are saved")
	check_eq(Bindings.bind(&"ui_up", PAD, Bindings.button_event(JOY_BUTTON_Y)), &"", "menus and battle are separate lists")
	check(not Bindings.button_event(JOY_BUTTON_DPAD_UP).is_action(&"ui_up", true), "menus stop using d-pad Up")
	check(Bindings.button_event(JOY_BUTTON_DPAD_UP).is_action(Bindings.UPGRADES, true), "battle d-pad Up is untouched")
	Bindings.reset_all()
	check_eq((Settings.get_value(Settings.BINDINGS) as Dictionary).size(), 0, "reset clears the saved changes")
	check(Bindings.key_event(KEY_I).is_action(Bindings.GEAR, true), "and gives Gear back I")


func test_saved_bindings_load_and_bad_entries_are_skipped() -> void:
	Bindings.reset_all()
	Settings.set_value(Settings.BINDINGS, {"open_gear/key": "key:%d" % KEY_G, "open_gear/pad": "button:x",
		"speed_up/pad": "axis:%d:+" % JOY_AXIS_TRIGGER_LEFT, "open_records/key": "button:3", "nonsense/key": "key:65"})
	Bindings.apply_saved()
	check_eq(Bindings.event_text(Bindings.current(Bindings.GEAR, KEY)), "G", "a saved key loads")
	check(Bindings.is_default(Bindings.GEAR, PAD), "an unreadable entry keeps the default")
	check_eq(Bindings.event_text(Bindings.current(Bindings.SPEED_UP, PAD)), "LT", "a saved trigger loads")
	check(Bindings.is_default(Bindings.RECORDS, KEY), "a controller input never lands on the keyboard side")
	Bindings.reset_all()


func test_controls_panel_rebinds_keys_buttons_and_triggers() -> void:
	var title := _add(TITLE_SCENE)
	var settings: OverlayPanel = title.get("_settings")
	var controls := _controls_in(title)
	_key(KEY_DOWN)
	settings.open()
	var opener := _button_with_text(settings, "KEYBOARD AND CONTROLLER")
	opener.grab_focus()
	_key(KEY_ENTER)
	check(controls.visible and settings.visible, "Controls opens on top of Settings")
	var up_key: Button = controls.call(&"binding_button", &"ui_up", KEY)
	check_eq(_focus(), up_key, "it starts on the first binding")
	var gear_key: Button = controls.call(&"binding_button", Bindings.GEAR, KEY)
	gear_key.grab_focus()
	_key(KEY_ENTER)
	check(controls.call(&"is_listening") and gear_key.text == "PRESS A KEY", "Enter starts listening")
	_key(KEY_G)
	check(not controls.call(&"is_listening") and gear_key.text == "G", "the next key binds")
	check(Bindings.key_event(KEY_G).is_action(Bindings.GEAR, true), "G opens Gear now")
	var records_key: Button = controls.call(&"binding_button", Bindings.RECORDS, KEY)
	records_key.grab_focus()
	_key(KEY_ENTER)
	_key(KEY_ESCAPE)
	check(controls.visible and records_key.text == "Esc", "Esc while listening binds instead of closing")
	check_eq((controls.call(&"binding_button", Bindings.SETTINGS, KEY) as Button).text, "R", "Settings takes R in the swap")
	var speed_pad: Button = controls.call(&"binding_button", Bindings.SPEED_UP, PAD)
	speed_pad.grab_focus()
	_pad(JOY_BUTTON_A)
	check(controls.call(&"is_listening") and speed_pad.text == "PRESS A BUTTON", "A starts listening for the controller")
	_pull(JOY_AXIS_TRIGGER_LEFT)
	check_eq(speed_pad.text, "LT", "a trigger pull binds")
	check_eq((controls.call(&"binding_button", Bindings.SPEED_DOWN, PAD) as Button).text, "RT", "Speed down takes RT")
	_pad(JOY_BUTTON_A)
	_key(KEY_X)
	check(not controls.call(&"is_listening") and speed_pad.text == "LT", "a key press cancels controller listening")
	(controls.call(&"reset_button") as Button).grab_focus()
	_key(KEY_ENTER)
	check(Bindings.is_default(Bindings.GEAR, KEY) and gear_key.text == "I", "Reset restores the defaults")
	_key(KEY_ESCAPE)
	check(not controls.visible and settings.visible, "Esc closes Controls back to Settings")
	check_eq(_focus(), opener, "focus returns to the Controls button")
	_key(KEY_ESCAPE)
	check(not settings.visible, "and Esc again closes Settings")
	_remove(title)


func test_listening_in_battle_holds_back_hotkeys() -> void:
	var battle := _add(BATTLE_SCENE)
	var intro: OverlayPanel = battle.get_node("Overlays/Intro")
	if intro.visible:
		intro.close()
	var settings: OverlayPanel = battle.get_node("Overlays/Settings")
	var controls: OverlayPanel = battle.get_node("Overlays/Controls")
	var gear: OverlayPanel = battle.get_node("Overlays/Gear")
	_key(KEY_ESCAPE)
	check(settings.visible, "Esc in battle opens Settings")
	settings.emit_signal(&"controls_requested")
	check(controls.visible, "Settings opens Controls")
	(controls.call(&"binding_button", Bindings.UPGRADES, KEY) as Button).pressed.emit()
	_key(KEY_I)
	check(not gear.visible, "while listening, I binds instead of opening Gear")
	check_eq(Bindings.event_text(Bindings.current(Bindings.UPGRADES, KEY)), "I", "Upgrades takes I")
	check_eq(Bindings.event_text(Bindings.current(Bindings.GEAR, KEY)), "U", "Gear moves to U")
	_key(KEY_U)
	check(not gear.visible and controls.visible, "hotkeys wait while Controls is open")
	var gear_button: Button = battle.get_node("TopBar/MenuBar/GearButton")
	check_eq(gear_button.tooltip_text, "Gear (U / D-pad Left)", "the top bar shows the new key")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	check(not controls.visible and not settings.visible, "Esc closes Controls, then Settings")
	_key(KEY_U)
	check(gear.visible, "back in battle, U opens Gear")
	gear.close()
	_remove(battle)
