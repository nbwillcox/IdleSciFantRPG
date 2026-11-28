class_name SpeedBar
extends HBoxContainer
## Toggle buttons for the tick-speed multipliers. Emits the chosen index; owns no state.
## Compact (the mobile layout's dock): one button that shows the speed and steps to the next.

signal speed_selected(index: int)

const BUTTON_SIZE: Vector2 = Vector2(64, 48)
const CYCLE_FONT_SIZE: int = 26

var _buttons: Array[Button] = []
var _multipliers: PackedInt32Array = PackedInt32Array()
var _cycle: Button
var _compact: bool = false
var _current: int = 1
var _hint: String = ""


func setup(multipliers: PackedInt32Array) -> void:
	_multipliers = multipliers
	var group := ButtonGroup.new()
	for index: int in multipliers.size():
		var button := Button.new()
		button.text = "%dx" % multipliers[index]
		button.toggle_mode = true
		button.theme_type_variation = &"NavButton"
		button.button_group = group
		button.custom_minimum_size = BUTTON_SIZE
		button.pressed.connect(speed_selected.emit.bind(index))
		add_child(button)
		_buttons.append(button)


## Reflects the current multiplier without emitting speed_selected.
func show_multiplier(multiplier: int) -> void:
	_current = multiplier
	for index: int in _buttons.size():
		_buttons[index].set_pressed_no_signal(_multipliers[index] == multiplier)
	if _cycle != null:
		_cycle.text = "%dx" % multiplier


## Sets every button's tooltip (the speed hotkeys).
func set_hint(text: String) -> void:
	_hint = text
	for button: Button in _buttons:
		button.tooltip_text = text
	if _cycle != null:
		_cycle.tooltip_text = text


## Compact: the speed buttons give way to one button that steps through the speeds.
func set_compact(on: bool) -> void:
	if on == _compact:
		return
	_compact = on
	if on and _cycle == null:
		_cycle = Button.new()
		_cycle.theme_type_variation = &"NavButton"
		_cycle.custom_minimum_size = BUTTON_SIZE
		_cycle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cycle.add_theme_font_size_override(&"font_size", CYCLE_FONT_SIZE)
		_cycle.text = "%dx" % _current
		_cycle.tooltip_text = _hint
		_cycle.pressed.connect(_on_cycle)
		add_child(_cycle)
	for button: Button in _buttons:
		button.visible = not on
	if _cycle != null:
		_cycle.visible = on


func is_compact() -> bool:
	return _compact


func cycle_button() -> Button:
	return _cycle


## The next speed after the current one (the first after the last, or after a blitz's speed).
func _on_cycle() -> void:
	Audio.play_sfx(&"click")
	speed_selected.emit((_multipliers.find(_current) + 1) % _multipliers.size())
