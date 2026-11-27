class_name SpeedBar
extends HBoxContainer
## Toggle buttons for the tick-speed multipliers. Emits the chosen index; owns no state.

signal speed_selected(index: int)

const BUTTON_SIZE: Vector2 = Vector2(64, 48)

var _buttons: Array[Button] = []
var _multipliers: PackedInt32Array = PackedInt32Array()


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
	for index: int in _buttons.size():
		_buttons[index].set_pressed_no_signal(_multipliers[index] == multiplier)


## Sets every button's tooltip (the speed hotkeys).
func set_hint(text: String) -> void:
	for button: Button in _buttons:
		button.tooltip_text = text
