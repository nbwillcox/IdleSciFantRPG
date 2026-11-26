class_name DamageNumberPool
extends Control
## A fixed pool of floating labels, reused round-robin. Nothing is allocated after setup().

const LABEL_VARIATION: StringName = &"DamageLabel"
const FONT_COLOR: StringName = &"font_color"
const JITTER_PX: Vector2 = Vector2(36, 14) ## Spread so simultaneous numbers do not stack.

var _labels: Array[Label] = []
var _ages: PackedFloat32Array = PackedFloat32Array()
var _origins: PackedVector2Array = PackedVector2Array()
var _next: int = 0
var _life: float = 1.0
var _rise: float = 0.0
var _active: int = 0
## Labels never rise above this y (local coordinates), so they stay clear of the top bar.
var min_y: float = 0.0


func setup(pool_size: int, life_seconds: float, rise_px: float) -> void:
	_life = life_seconds
	_rise = rise_px
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for _i: int in pool_size:
		var label := Label.new()
		label.theme_type_variation = LABEL_VARIATION
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.visible = false
		add_child(label)
		_labels.append(label)
	_ages.resize(pool_size)
	_origins.resize(pool_size)
	set_process(false)


func pool_size() -> int:
	return _labels.size()


func active_count() -> int:
	return _active


## Shows text centered on `at` (in this control's coordinates), then rises and fades.
func spawn(text: String, at: Vector2, token: StringName) -> void:
	if _labels.is_empty():
		return
	var index := _next
	_next = (_next + 1) % _labels.size()
	var label := _labels[index]
	if not label.visible:
		_active += 1
	label.text = text
	label.add_theme_color_override(FONT_COLOR, Palette.color(token))
	label.reset_size()
	label.modulate.a = 1.0
	label.visible = true
	_ages[index] = 0.0
	var jitter := Vector2(randf_range(-JITTER_PX.x, JITTER_PX.x), randf_range(-JITTER_PX.y, JITTER_PX.y))
	var origin := at - label.size * 0.5 + jitter
	origin.y = maxf(origin.y, min_y + _rise)
	_origins[index] = origin
	label.position = _origins[index]
	set_process(true)


func _process(delta: float) -> void:
	for index: int in _labels.size():
		var label := _labels[index]
		if not label.visible:
			continue
		_ages[index] += delta
		var t := _ages[index] / _life
		if t >= 1.0:
			label.visible = false
			_active -= 1
			continue
		label.position = _origins[index] + Vector2(0.0, -_rise * t)
		label.modulate.a = 1.0 - t * t
	if _active <= 0:
		_active = 0
		set_process(false)
