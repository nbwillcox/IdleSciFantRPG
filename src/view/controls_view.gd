extends OverlayPanel
## Controls (ARCHITECTURE.md section 12), opened from Settings: every menu action and battle
## hotkey with its keyboard and controller binding (Bindings). Choosing a binding listens for
## the next key (keyboard column) or button, trigger, or stick push (controller column); a
## press on the other device, a click, or LISTEN_SECONDS of nothing cancels. Taking an input
## another action in the same list uses swaps the two. Reset puts every default back.

const FRAME: Vector2 = Vector2(1400, 700)
const COLUMN_GAP: int = 64
const NAME_WIDTH: float = 180.0
const BIND_WIDTH: float = 190.0
## The mobile layout stacks the two lists; when it is narrow their columns shrink to fit.
const NARROW_COLUMN_GAP: int = 20
const NARROW_NAME_WIDTH: float = 140.0
const NARROW_BIND_WIDTH: float = 168.0
const LISTEN_SECONDS: float = 6.0
const LISTEN_KEY_TEXT: String = "PRESS A KEY"
const LISTEN_PAD_TEXT: String = "PRESS A BUTTON"
const RESET_TEXT: String = "RESET TO DEFAULTS"
const NOTE_TEXT: String = "The left stick also moves menu focus, and Space also confirms. In battle, an input that also works menus (a d-pad direction, Esc) opens its panel only when no panel is open."
const MODIFIER_KEYS: Array[Key] = [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]

## Binding buttons by "action/slot".
var _buttons: Dictionary[String, Button] = {}
var _status: Label
var _reset: Button
var _listen_action: StringName = &""
var _listen_slot: Bindings.Slot = Bindings.Slot.KEY
var _listen_serial: int = 0
var _columns: BoxContainer
var _name_cells: Array[Control] = []
var _bind_cells: Array[Control] = []


func title() -> String:
	return "CONTROLS"


func frame_size() -> Vector2:
	return FRAME


func build() -> void:
	var columns := flow_box(Flow.STACK_MOBILE, COLUMN_GAP)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(columns)
	_columns = columns
	_list(columns, "MENUS", Bindings.MENU)
	_list(columns, "BATTLE", Bindings.BATTLE)
	var note := Label.new()
	note.theme_type_variation = &"Small"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = NOTE_TEXT
	body.add_child(note)
	var row := HBoxContainer.new()
	body.add_child(row)
	_reset = Button.new()
	_reset.text = RESET_TEXT
	_reset.pressed.connect(_on_reset)
	row.add_child(_reset)
	_status = wrapped(Label.new())
	_status.theme_type_variation = &"Small"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_status)
	closed.connect(cancel_listening)


func apply_layout() -> void:
	var narrow := Layout.narrow()
	_columns.add_theme_constant_override(&"separation", NARROW_COLUMN_GAP if Layout.mobile else COLUMN_GAP)
	for cell: Control in _name_cells:
		cell.custom_minimum_size = Vector2(NARROW_NAME_WIDTH if narrow else NAME_WIDTH, 0)
	for cell: Control in _bind_cells:
		var width := NARROW_BIND_WIDTH if narrow else BIND_WIDTH
		if cell is Button:
			(cell as Button).clip_text = narrow
			Layout.set_min(cell, Vector2(width, 0))
		else:
			cell.custom_minimum_size = Vector2(width, 0)


func refresh() -> void:
	cancel_listening()
	_status.text = ""
	var columns: Array[Array] = [[], [], [], []]
	var rows := maxi(Bindings.MENU.size(), Bindings.BATTLE.size())
	for i: int in rows:
		var row: Array[Control] = []
		for group: int in 2:
			var actions: Array[StringName] = Bindings.MENU if group == 0 else Bindings.BATTLE
			if i >= actions.size():
				continue
			for slot: Bindings.Slot in [Bindings.Slot.KEY, Bindings.Slot.PAD]:
				var button := binding_button(actions[i], slot)
				row.append(button)
				columns[group * 2 + slot].append(button)
		UiNav.link_row(row, false)
	for column: Array in columns:
		var typed: Array[Control] = []
		typed.assign(column)
		UiNav.link_column(typed, false)


## Gold ticks never rebuild this panel (that would end listening).
func content_key() -> String:
	return "controls"


## The button showing `action`'s binding in `slot`.
func binding_button(action: StringName, slot: Bindings.Slot) -> Button:
	return _buttons[_key(action, slot)]


func reset_button() -> Button:
	return _reset


func is_listening() -> bool:
	return not _listen_action.is_empty()


## Stops listening and shows the bindings as they are.
func cancel_listening() -> void:
	_listen_action = &""
	_listen_serial += 1
	for action: StringName in Bindings.actions():
		for slot: Bindings.Slot in [Bindings.Slot.KEY, Bindings.Slot.PAD]:
			binding_button(action, slot).text = Bindings.event_text(Bindings.current(action, slot))


func _list(parent: Control, header_text: String, actions: Array[StringName]) -> void:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 8)
	parent.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	_name_cells.append(_label(header_text, &"SubHeader", NAME_WIDTH))
	header.add_child(_name_cells[-1])
	for caption: String in ["KEYBOARD", "CONTROLLER"]:
		_bind_cells.append(_label(caption, &"Small", BIND_WIDTH))
		header.add_child(_bind_cells[-1])
	for action: StringName in actions:
		var row := HBoxContainer.new()
		column.add_child(row)
		var name_cell := _label(Bindings.NAMES[action], &"", NAME_WIDTH)
		name_cell.clip_text = true
		_name_cells.append(name_cell)
		row.add_child(name_cell)
		for slot: Bindings.Slot in [Bindings.Slot.KEY, Bindings.Slot.PAD]:
			var button := Button.new()
			button.custom_minimum_size = Vector2(BIND_WIDTH, 0)
			button.set_meta(UiNav.KEY_META, _key(action, slot))
			button.pressed.connect(_listen.bind(action, slot))
			row.add_child(button)
			_bind_cells.append(button)
			_buttons[_key(action, slot)] = button


func _label(text: String, variation: StringName, width: float) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.custom_minimum_size = Vector2(width, 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _listen(action: StringName, slot: Bindings.Slot) -> void:
	Audio.play_sfx(&"click")
	cancel_listening()
	_listen_action = action
	_listen_slot = slot
	_status.text = ""
	binding_button(action, slot).text = LISTEN_KEY_TEXT if slot == Bindings.Slot.KEY else LISTEN_PAD_TEXT
	var serial := _listen_serial
	get_tree().create_timer(LISTEN_SECONDS).timeout.connect(func() -> void:
		if serial == _listen_serial:
			cancel_listening())


## While listening, every input stops here (before menus and hotkeys see it).
func _input(event: InputEvent) -> void:
	if not visible or not is_listening():
		return
	var click := event as InputEventMouseButton
	if click != null:
		if click.pressed:
			cancel_listening()
		return
	if event is InputEventMouse:
		return
	get_viewport().set_input_as_handled()
	var captured := _capture(event)
	if captured != null:
		_finish(captured)
	elif _is_press(event):
		cancel_listening()


## The binding `event` gives the slot being listened to, or null.
func _capture(event: InputEvent) -> InputEvent:
	if _listen_slot == Bindings.Slot.KEY:
		var key := event as InputEventKey
		if key != null and key.pressed and not key.echo and key.keycode != KEY_NONE and not MODIFIER_KEYS.has(key.keycode):
			return Bindings.key_event(key.keycode)
		return null
	var button := event as InputEventJoypadButton
	if button != null and button.pressed:
		return Bindings.button_event(button.button_index)
	var motion := event as InputEventJoypadMotion
	if motion != null and absf(motion.axis_value) >= Bindings.DEADZONE:
		return Bindings.axis_event(motion.axis, motion.axis_value)
	return null


## A key press, button press, or full trigger or stick push (on the other device: cancel).
func _is_press(event: InputEvent) -> bool:
	if event is InputEventKey:
		return (event as InputEventKey).pressed and not (event as InputEventKey).echo
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	if event is InputEventJoypadMotion:
		return absf((event as InputEventJoypadMotion).axis_value) >= Bindings.DEADZONE
	return false


func _finish(event: InputEvent) -> void:
	var action := _listen_action
	var slot := _listen_slot
	var swapped := Bindings.bind(action, slot, event)
	cancel_listening()
	Audio.play_sfx(&"click")
	_status.text = "%s: %s" % [Bindings.NAMES[action], Bindings.event_text(event)]
	if not swapped.is_empty():
		_status.text += "  ·  %s moved to %s" % [Bindings.NAMES[swapped],
			Bindings.event_text(Bindings.current(swapped, slot))]


func _on_reset() -> void:
	Audio.play_sfx(&"click")
	Bindings.reset_all()
	cancel_listening()
	_status.text = "Defaults restored."


func _key(action: StringName, slot: Bindings.Slot) -> String:
	return "%s/%d" % [action, slot]
