class_name Hotkeys
extends RefCounted
## Battle hotkeys (ARCHITECTURE.md section 12) as InputMap actions, so views and tests match
## them like any other action. UiNav installs them at start-up; an action that already exists
## (from project settings) keeps its own bindings.

const SPEED_UP: StringName = &"speed_up"
const SPEED_DOWN: StringName = &"speed_down"
const GEAR: StringName = &"open_gear"
const UPGRADES: StringName = &"open_upgrades"
const ASCENSION: StringName = &"open_ascension"
const RECORDS: StringName = &"open_records"
const SETTINGS: StringName = &"open_settings"
## Keys by layout (keycode), so the letters match what is printed on the key.
const KEYS: Dictionary[StringName, Key] = {SPEED_UP: KEY_PAGEUP, SPEED_DOWN: KEY_PAGEDOWN,
	GEAR: KEY_I, UPGRADES: KEY_U, ASCENSION: KEY_A, RECORDS: KEY_R, SETTINGS: KEY_ESCAPE}
## Gamepad Start opens Settings, as Esc does.
const PADS: Dictionary[StringName, JoyButton] = {SETTINGS: JOY_BUTTON_START}
const ALL_DEVICES: int = -1


static func install() -> void:
	for action: StringName in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var key := InputEventKey.new()
		key.keycode = KEYS[action]
		key.device = ALL_DEVICES
		InputMap.action_add_event(action, key)
		if PADS.has(action):
			var pad := InputEventJoypadButton.new()
			pad.button_index = PADS[action]
			pad.device = ALL_DEVICES
			InputMap.action_add_event(action, pad)


## The key and gamepad names bound to `action`, for tooltips ("I", "Esc / Start").
static func label(action: StringName) -> String:
	var names: PackedStringArray = []
	for ev: InputEvent in InputMap.action_get_events(action):
		var key := ev as InputEventKey
		if key != null:
			names.append(OS.get_keycode_string(key.keycode).replace("Escape", "Esc").replace("Page", "Pg "))
		elif ev is InputEventJoypadButton:
			names.append("Start" if (ev as InputEventJoypadButton).button_index == JOY_BUTTON_START else "Pad")
	return " / ".join(names)
