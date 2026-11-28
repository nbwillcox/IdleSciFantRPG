class_name DamageNumberPool
extends Control
## A fixed pool of floating labels, reused round-robin. Nothing is allocated after setup().
## Each label pops in (from POP_SCALE down to full size) before it rises and fades; reduce
## motion drops the pop.

const LABEL_VARIATION: StringName = &"DamageLabel"
const FONT_COLOR: StringName = &"font_color"
const JITTER_PX: Vector2 = Vector2(36, 14) ## Spread so simultaneous numbers do not stack.
const STACK_RADIUS_PX: float = 70.0 ## Labels this close and this young push the new one upward.
const STACK_WINDOW: float = 0.6 ## Of a label's life.
const STACK_STEP_PX: float = 44.0
const FONT_SIZE: StringName = &"font_size"
const POP_SCALE: float = 1.45
const POP_SHARE: float = 0.16 ## Of a label's life spent settling from the pop.

var _labels: Array[Label] = []
var _ages: PackedFloat32Array = PackedFloat32Array()
var _origins: PackedVector2Array = PackedVector2Array()
var _pops: PackedFloat32Array = PackedFloat32Array()
var _next: int = 0
var _life: float = 1.0
var _rise: float = 0.0
var _active: int = 0
## Labels never rise above this y (local coordinates), so they stay clear of the top bar.
var min_y: float = 0.0
## The mobile layout draws the field smaller: numbers shrink by this much (their spread and
## stacking too), but never below `font_floor` pixels. 1 and 0 on desktop.
var size_scale: float = 1.0
var font_floor: int = 0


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
	_pops.resize(pool_size)
	set_process(false)


func pool_size() -> int:
	return _labels.size()


func active_count() -> int:
	return _active


## Shows text centered on `at` (in this control's coordinates), then rises and fades.
## `font_size` > 0 overrides the theme size (smaller skill callouts).
func spawn(text: String, at: Vector2, token: StringName, font_size: int = 0) -> void:
	if _labels.is_empty():
		return
	var index := _next
	_next = (_next + 1) % _labels.size()
	var label := _labels[index]
	if not label.visible:
		_active += 1
	label.text = text
	label.add_theme_color_override(FONT_COLOR, Palette.color(token))
	if size_scale != 1.0:
		var px := font_size if font_size > 0 else Palette.THEME.get_font_size(FONT_SIZE, LABEL_VARIATION)
		font_size = maxi(font_floor, roundi(px * size_scale))
	if font_size > 0:
		label.add_theme_font_size_override(FONT_SIZE, font_size)
	else:
		label.remove_theme_font_size_override(FONT_SIZE)
	label.reset_size()
	label.modulate.a = 1.0
	label.visible = true
	_ages[index] = 0.0
	var jitter := Vector2(randf_range(-JITTER_PX.x, JITTER_PX.x), randf_range(-JITTER_PX.y, JITTER_PX.y)) * size_scale
	var origin := at - label.size * 0.5 + jitter
	origin.y -= STACK_STEP_PX * size_scale * _crowd(index, at)
	origin.y = maxf(origin.y, min_y + _rise)
	_origins[index] = origin
	label.position = _origins[index]
	label.pivot_offset = label.size * 0.5
	_pops[index] = 1.0 if Settings.get_bool(Settings.REDUCE_MOTION) else POP_SCALE
	label.scale = Vector2.ONE * _pops[index]
	set_process(true)


## How many young labels sit near `at` (so a new one can step above them).
func _crowd(skip: int, at: Vector2) -> int:
	var count: int = 0
	for i: int in _labels.size():
		if i == skip or not _labels[i].visible or _ages[i] / _life > STACK_WINDOW:
			continue
		var center := _origins[i] + _labels[i].size * 0.5
		if absf(center.x - at.x) < STACK_RADIUS_PX * size_scale:
			count += 1
	return count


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
		var settle := 1.0 - minf(1.0, t / POP_SHARE)
		label.scale = Vector2.ONE * lerpf(1.0, _pops[index], settle * settle * settle)
	if _active <= 0:
		_active = 0
		set_process(false)
