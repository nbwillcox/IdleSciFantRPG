class_name SpeedBar
extends HBoxContainer
## Toggle buttons for the tick-speed multipliers. Emits the chosen index; owns no state.
## A speed the run has not unlocked (set_locks) stays in the bar, greyed, with a lock and a
## tooltip that names its unlock; it cannot be picked.
## Compact (the mobile layout): one button that shows the speed and steps to the next unlocked
## one. While any speed is locked it carries a lock (under the figure in the upright dock,
## beside it in a top bar), its tooltip names the unlock, and a tap that has to pass a locked
## speed says so (locked_pressed).

signal speed_selected(index: int)
## A tap wanted a speed that is still locked; `text` names its unlock.
signal locked_pressed(text: String)

const BUTTON_SIZE: Vector2 = Vector2(64, 48)
const CYCLE_FONT_SIZE: int = 26
const LOCK_ICON: Texture2D = preload("res://assets/ui/icons/lock.svg")
const LOCK_ICON_PX: int = 16
const CYCLE_LOCK_PX: int = 22

var _buttons: Array[Button] = []
var _multipliers: PackedInt32Array = PackedInt32Array()
var _cycle: Button
var _compact: bool = false
var _stacked: bool = false
var _current: int = 1
var _hint: String = ""
## Per speed: why it is locked, or "" when it can be picked.
var _locks: PackedStringArray = PackedStringArray()


func setup(multipliers: PackedInt32Array) -> void:
	_multipliers = multipliers
	_locks.resize(multipliers.size())
	var group := ButtonGroup.new()
	for index: int in multipliers.size():
		var button := Button.new()
		button.text = "%dx" % multipliers[index]
		button.toggle_mode = true
		button.theme_type_variation = &"NavButton"
		button.button_group = group
		button.custom_minimum_size = BUTTON_SIZE
		button.add_theme_constant_override(&"icon_max_width", LOCK_ICON_PX)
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


## Sets every button's tooltip (the speed hotkeys). A locked speed keeps its own.
func set_hint(text: String) -> void:
	_hint = text
	_refresh_tips()


## Which speeds are locked: one entry per speed, the sentence that names its unlock ("2x
## unlocks at Ascension 1.") or "" when it can be picked.
func set_locks(reasons: PackedStringArray) -> void:
	for index: int in _locks.size():
		_locks[index] = reasons[index] if index < reasons.size() else ""
	for index: int in _buttons.size():
		var locked := is_locked(index)
		_buttons[index].disabled = locked
		_buttons[index].icon = LOCK_ICON if locked else null
	_refresh_cycle_lock()
	_refresh_tips()


func is_locked(index: int) -> bool:
	return index >= 0 and index < _locks.size() and not _locks[index].is_empty()


## The sentence naming speed `index`'s unlock ("" when unlocked).
func lock_text(index: int) -> String:
	return _locks[index] if is_locked(index) else ""


## The first locked speed's sentence ("" when every speed is unlocked).
func next_lock_text() -> String:
	for reason: String in _locks:
		if not reason.is_empty():
			return reason
	return ""


func buttons() -> Array[Button]:
	return _buttons


func _refresh_tips() -> void:
	for index: int in _buttons.size():
		_buttons[index].tooltip_text = _locks[index] if is_locked(index) else _hint
	if _cycle != null:
		_cycle.tooltip_text = ("%s %s" % [_hint, " ".join(_locked_reasons())]).strip_edges()


func _locked_reasons() -> PackedStringArray:
	var out := PackedStringArray()
	for reason: String in _locks:
		if not reason.is_empty():
			out.append(reason)
	return out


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
		_cycle.add_theme_constant_override(&"icon_max_width", CYCLE_LOCK_PX)
		_cycle.add_theme_color_override(&"icon_normal_color", Palette.color(Palette.TEXT_2))
		_cycle.text = "%dx" % _current
		_cycle.pressed.connect(_on_cycle)
		add_child(_cycle)
		_place_cycle_lock()
		_refresh_cycle_lock()
		_refresh_tips()
	for button: Button in _buttons:
		button.visible = not on
	if _cycle != null:
		_cycle.visible = on


func is_compact() -> bool:
	return _compact


## Stacked (the upright dock, whose buttons are tall): the step button's lock sits under the
## figure. Otherwise (a one-line top bar) it sits beside it.
func set_stacked(on: bool) -> void:
	_stacked = on
	_place_cycle_lock()


func _place_cycle_lock() -> void:
	if _cycle == null:
		return
	_cycle.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if _stacked else HORIZONTAL_ALIGNMENT_LEFT
	_cycle.vertical_icon_alignment = VERTICAL_ALIGNMENT_BOTTOM if _stacked else VERTICAL_ALIGNMENT_CENTER


func cycle_button() -> Button:
	return _cycle


## The step button shows a lock under the figure while any speed is locked.
func _refresh_cycle_lock() -> void:
	if _cycle != null:
		_cycle.icon = Layout.sharp_icon(LOCK_ICON) if not next_lock_text().is_empty() else null


## The next unlocked speed after the current one (round to the first after the last, or after a
## blitz's speed). Passing a locked speed on the way says which one and when it unlocks.
func _on_cycle() -> void:
	Audio.play_sfx(&"click")
	var count := _multipliers.size()
	var from := maxi(0, _multipliers.find(_current))
	var skipped := ""
	for offset: int in range(1, count + 1):
		var index := (from + offset) % count
		if is_locked(index):
			if skipped.is_empty():
				skipped = _locks[index]
			continue
		if not skipped.is_empty():
			locked_pressed.emit(skipped)
		if index != from:
			speed_selected.emit(index)
		return
