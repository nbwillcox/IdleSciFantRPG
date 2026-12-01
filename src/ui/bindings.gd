class_name Bindings
extends RefCounted
## Every rebindable input (ARCHITECTURE.md section 12): the menu actions (Godot's ui_* actions)
## and the battle hotkeys, each with one keyboard and one controller binding the player can
## change on the Controls panel. Defaults live here; changes are kept in Settings (BINDINGS)
## and applied at start-up by install(). Binding an input another action in the same group
## already uses swaps the two. The menu and battle groups share inputs on purpose: d-pad Up
## moves focus in menus and opens Upgrades in battle, and Esc backs out of a panel or opens
## Settings (battle_view.gd decides which).
##
## Fixed extras stay bound and are not listed: the left stick moves menu focus, and Space and
## keypad Enter also confirm.

enum Slot { KEY, PAD }

const SPEED_UP: StringName = &"speed_up"
const SPEED_DOWN: StringName = &"speed_down"
const GEAR: StringName = &"open_gear"
const UPGRADES: StringName = &"open_upgrades"
const ASCENSION: StringName = &"open_ascension"
const RECORDS: StringName = &"open_records"
const SETTINGS: StringName = &"open_settings"
const BLITZ: StringName = &"toggle_blitz"
const AUTO_BLITZ: StringName = &"toggle_auto_blitz"
const MANUAL: StringName = &"toggle_manual"
const MODES: StringName = &"open_modes"
const CONSTELLATION: StringName = &"open_constellation"
const EXPEDITIONS: StringName = &"open_expeditions"
const FORGE: StringName = &"open_forge"

const MENU: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"ui_cancel"]
const BATTLE: Array[StringName] = [GEAR, UPGRADES, ASCENSION, RECORDS, SETTINGS, SPEED_UP, SPEED_DOWN, BLITZ, AUTO_BLITZ, MANUAL, MODES, CONSTELLATION, EXPEDITIONS, FORGE]
const NAMES: Dictionary[StringName, String] = {&"ui_up": "Up", &"ui_down": "Down",
	&"ui_left": "Left", &"ui_right": "Right", &"ui_accept": "Confirm", &"ui_cancel": "Back / close",
	GEAR: "Gear", UPGRADES: "Upgrades", ASCENSION: "Ascension", RECORDS: "Records",
	SETTINGS: "Settings", SPEED_UP: "Speed up", SPEED_DOWN: "Speed down", BLITZ: "Blitz",
	AUTO_BLITZ: "Auto blitz", MANUAL: "Manual command", MODES: "Modes", CONSTELLATION: "Constellation",
	EXPEDITIONS: "Expeditions", FORGE: "Forge"}
## Keys by layout (keycode), so letters match what is printed on the key.
const DEFAULT_KEYS: Dictionary[StringName, Key] = {&"ui_up": KEY_UP, &"ui_down": KEY_DOWN,
	&"ui_left": KEY_LEFT, &"ui_right": KEY_RIGHT, &"ui_accept": KEY_ENTER, &"ui_cancel": KEY_ESCAPE,
	GEAR: KEY_I, UPGRADES: KEY_U, ASCENSION: KEY_A, RECORDS: KEY_R, SETTINGS: KEY_ESCAPE,
	SPEED_UP: KEY_PAGEUP, SPEED_DOWN: KEY_PAGEDOWN, BLITZ: KEY_B, AUTO_BLITZ: KEY_N, MANUAL: KEY_M, MODES: KEY_O, CONSTELLATION: KEY_T,
	EXPEDITIONS: KEY_X, FORGE: KEY_F}
const DEFAULT_BUTTONS: Dictionary[StringName, JoyButton] = {&"ui_up": JOY_BUTTON_DPAD_UP,
	&"ui_down": JOY_BUTTON_DPAD_DOWN, &"ui_left": JOY_BUTTON_DPAD_LEFT,
	&"ui_right": JOY_BUTTON_DPAD_RIGHT, &"ui_accept": JOY_BUTTON_A, &"ui_cancel": JOY_BUTTON_B,
	GEAR: JOY_BUTTON_DPAD_LEFT, UPGRADES: JOY_BUTTON_DPAD_UP, ASCENSION: JOY_BUTTON_DPAD_RIGHT,
	RECORDS: JOY_BUTTON_DPAD_DOWN, SETTINGS: JOY_BUTTON_START, BLITZ: JOY_BUTTON_Y,
	AUTO_BLITZ: JOY_BUTTON_X, MANUAL: JOY_BUTTON_LEFT_SHOULDER, MODES: JOY_BUTTON_RIGHT_SHOULDER, CONSTELLATION: JOY_BUTTON_BACK,
	EXPEDITIONS: JOY_BUTTON_LEFT_STICK, FORGE: JOY_BUTTON_RIGHT_STICK}
## Controller axes pushed in the positive direction (the triggers).
const DEFAULT_AXES: Dictionary[StringName, JoyAxis] = {SPEED_UP: JOY_AXIS_TRIGGER_RIGHT,
	SPEED_DOWN: JOY_AXIS_TRIGGER_LEFT}
## How far a trigger or stick must move to count as a press (and to be captured as a binding).
const DEADZONE: float = 0.5
const ALL_DEVICES: int = -1
const BUTTON_NAMES: PackedStringArray = ["A", "B", "X", "Y", "Back", "Guide", "Start", "LS", "RS",
	"LB", "RB", "D-pad Up", "D-pad Down", "D-pad Left", "D-pad Right", "Share", "Paddle 1",
	"Paddle 2", "Paddle 3", "Paddle 4", "Touchpad"]
## Axis names by JoyAxis, negative direction then positive.
const AXIS_NAMES: PackedStringArray = ["Left Stick Left", "Left Stick Right", "Left Stick Up",
	"Left Stick Down", "Right Stick Left", "Right Stick Right", "Right Stick Up",
	"Right Stick Down", "LT", "LT", "RT", "RT"]
const KEY_RENAMES: Dictionary[String, String] = {"Escape": "Esc", "PageUp": "Pg Up",
	"PageDown": "Pg Down"}

## The bound event per action, as [keyboard, controller].
static var _slots: Dictionary[StringName, Array] = {}


## Adds the battle actions, finds or adds every default, then applies the saved changes.
static func install() -> void:
	for action: StringName in BATTLE:
		if not InputMap.has_action(action):
			InputMap.add_action(action, DEADZONE)
	for action: StringName in actions():
		var pair: Array = [null, null]
		for slot: Slot in [Slot.KEY, Slot.PAD]:
			var wanted := default_event(action, slot)
			var found := _find(action, wanted)
			if found == null:
				InputMap.action_add_event(action, wanted)
				found = wanted
			pair[slot] = found
		_slots[action] = pair
	apply_saved()


static func actions() -> Array[StringName]:
	var out: Array[StringName] = MENU.duplicate()
	out.append_array(BATTLE)
	return out


static func group_of(action: StringName) -> Array[StringName]:
	return MENU if MENU.has(action) else BATTLE


static func default_event(action: StringName, slot: Slot) -> InputEvent:
	if slot == Slot.KEY:
		return key_event(DEFAULT_KEYS[action])
	if DEFAULT_AXES.has(action):
		return axis_event(DEFAULT_AXES[action], 1.0)
	return button_event(DEFAULT_BUTTONS[action])


## The event bound to `action` in `slot`.
static func current(action: StringName, slot: Slot) -> InputEvent:
	return _slots[action][slot]


## Binds `event` to `action`. Another action in the same group that used `event` takes this
## action's old binding; returns that action, or &"".
static func bind(action: StringName, slot: Slot, event: InputEvent) -> StringName:
	var old := current(action, slot)
	if same(old, event):
		return &""
	var swapped: StringName = &""
	for other: StringName in group_of(action):
		if other != action and same(current(other, slot), event):
			_put(other, slot, old)
			swapped = other
	_put(action, slot, event)
	save()
	return swapped


static func reset_all() -> void:
	for action: StringName in actions():
		for slot: Slot in [Slot.KEY, Slot.PAD]:
			_put(action, slot, default_event(action, slot))
	save()


static func is_default(action: StringName, slot: Slot) -> bool:
	return same(current(action, slot), default_event(action, slot))


## Writes the bindings that differ from the defaults to Settings.
static func save() -> void:
	var changed: Dictionary = {}
	for action: StringName in actions():
		for slot: Slot in [Slot.KEY, Slot.PAD]:
			if not is_default(action, slot):
				changed[_save_key(action, slot)] = encode(current(action, slot))
	Settings.set_value(Settings.BINDINGS, changed)
	Events.bindings_changed.emit()


## Applies the saved bindings; unknown actions and unreadable entries are skipped.
static func apply_saved() -> void:
	var saved: Variant = Settings.get_value(Settings.BINDINGS)
	if not saved is Dictionary:
		return
	for action: StringName in actions():
		for slot: Slot in [Slot.KEY, Slot.PAD]:
			var text: Variant = (saved as Dictionary).get(_save_key(action, slot))
			if text is String:
				var event := decode(text)
				if event != null and fits(slot, event):
					_put(action, slot, event)
	Events.bindings_changed.emit()


## True when `event` can go in `slot` (keys on the keyboard side, buttons and axes on the
## controller side).
static func fits(slot: Slot, event: InputEvent) -> bool:
	if slot == Slot.KEY:
		return event is InputEventKey
	return event is InputEventJoypadButton or event is InputEventJoypadMotion


static func same(a: InputEvent, b: InputEvent) -> bool:
	return a != null and b != null and encode(a) == encode(b)


## "key:73", "button:11", or "axis:5:+".
static func encode(event: InputEvent) -> String:
	var key := event as InputEventKey
	if key != null:
		return "key:%d" % key.keycode
	var button := event as InputEventJoypadButton
	if button != null:
		return "button:%d" % button.button_index
	var motion := event as InputEventJoypadMotion
	if motion != null:
		return "axis:%d:%s" % [motion.axis, "-" if motion.axis_value < 0.0 else "+"]
	return ""


## The event `encode` wrote, or null.
static func decode(text: String) -> InputEvent:
	var parts := text.split(":")
	if parts.size() < 2 or not parts[1].is_valid_int():
		return null
	var code := parts[1].to_int()
	match parts[0]:
		"key":
			return key_event(code as Key) if code > 0 else null
		"button":
			return button_event(code as JoyButton) if code >= 0 and code < JOY_BUTTON_MAX else null
		"axis":
			if parts.size() != 3 or code < 0 or code >= JOY_AXIS_MAX or not parts[2] in ["+", "-"]:
				return null
			return axis_event(code as JoyAxis, -1.0 if parts[2] == "-" else 1.0)
	return null


static func key_event(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.device = ALL_DEVICES
	return event


static func button_event(button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.device = ALL_DEVICES
	return event


static func axis_event(axis: JoyAxis, direction: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = signf(direction)
	event.device = ALL_DEVICES
	return event


## A short name for a binding: "I", "Esc", "D-pad Left", "RT".
static func event_text(event: InputEvent) -> String:
	var key := event as InputEventKey
	if key != null:
		var text := OS.get_keycode_string(key.keycode)
		return KEY_RENAMES[text] if KEY_RENAMES.has(text) else text
	var button := event as InputEventJoypadButton
	if button != null:
		var index := int(button.button_index)
		return BUTTON_NAMES[index] if index >= 0 and index < BUTTON_NAMES.size() else "Button %d" % index
	var motion := event as InputEventJoypadMotion
	if motion != null:
		var index := int(motion.axis) * 2 + (0 if motion.axis_value < 0.0 else 1)
		return AXIS_NAMES[index] if index >= 0 and index < AXIS_NAMES.size() else "Axis %d" % int(motion.axis)
	return "?"


## Both bindings of `action` for tooltips: "I / D-pad Left".
static func label(action: StringName) -> String:
	return "%s / %s" % [event_text(current(action, Slot.KEY)), event_text(current(action, Slot.PAD))]


## True when `event` also moves focus, confirms, or backs out in menus.
static func is_menu_input(event: InputEvent) -> bool:
	for action: StringName in MENU:
		if event.is_action(action, true):
			return true
	return event.is_action(&"ui_focus_next", true) or event.is_action(&"ui_focus_prev", true)


static func _put(action: StringName, slot: Slot, event: InputEvent) -> void:
	var old: InputEvent = _slots[action][slot]
	if old != null:
		InputMap.action_erase_event(action, old)
	if event != null:
		InputMap.action_add_event(action, event)
	_slots[action][slot] = event


## The InputMap event of `action` that is the same input as `wanted`, or null.
static func _find(action: StringName, wanted: InputEvent) -> InputEvent:
	for event: InputEvent in InputMap.action_get_events(action):
		if same(event, wanted):
			return event
	return null


static func _save_key(action: StringName, slot: Slot) -> String:
	return "%s/%s" % [action, "key" if slot == Slot.KEY else "pad"]
