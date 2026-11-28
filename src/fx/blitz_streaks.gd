class_name BlitzStreaks
extends Control
## Speed streaks behind the units while a blitz rush runs (ARCHITECTURE.md section 12): thin
## accent lines with fading tails race right to left across the field, as if the squad were
## charging through it. They ease in when a rush starts and out when it ends. A fixed set of
## streaks is reused, so nothing is allocated after _ready. Additive; purely cosmetic. Reduce
## motion shows none.

const COUNT: int = 32
const TOP_SHARE: float = 0.1 ## Streaks run between these shares of the height.
const BOTTOM_SHARE: float = 0.9
const LENGTH_MIN: float = 200.0
const LENGTH_MAX: float = 720.0
const SPEED_MIN: float = 1800.0 ## Pixels per second.
const SPEED_MAX: float = 3600.0
const WIDTH_MIN: float = 2.0
const WIDTH_MAX: float = 5.0
const ALPHA_MIN: float = 0.3
const ALPHA_MAX: float = 0.65
const IN_SECONDS: float = 0.3
const OUT_SECONDS: float = 0.6

var _x := PackedFloat32Array()
var _y := PackedFloat32Array()
var _length := PackedFloat32Array()
var _speed := PackedFloat32Array()
var _width := PackedFloat32Array()
var _alpha := PackedFloat32Array()
var _level: float = 0.0 ## 0 hidden .. 1 full strength.
var _on: bool = false
var _rng := RandomNumberGenerator.new() ## Cosmetic only; never the sim's RNG.
var _points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.TRANSPARENT])


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive
	_rng.randomize()
	_x.resize(COUNT)
	_y.resize(COUNT)
	_length.resize(COUNT)
	_speed.resize(COUNT)
	_width.resize(COUNT)
	_alpha.resize(COUNT)
	for i: int in COUNT:
		_reroll(i, _rng.randf_range(0.0, maxf(size.x, 1.0) + LENGTH_MAX))
	visible = false
	set_process(false)


## Starts (true) or stops (false) the streaks; they ease in or out.
func set_active(active: bool) -> void:
	active = active and not Settings.get_bool(Settings.REDUCE_EFFECTS)
	_on = active and not Settings.get_bool(Settings.REDUCE_MOTION)
	if _on and not visible:
		visible = true
		for i: int in COUNT:
			_reroll(i, _rng.randf_range(0.0, size.x + LENGTH_MAX))
	set_process(visible)


func is_active() -> bool:
	return _on


## 0 when hidden, 1 at full strength.
func level() -> float:
	return _level


func _process(delta: float) -> void:
	var step := delta / (IN_SECONDS if _on else OUT_SECONDS)
	_level = clampf(_level + (step if _on else -step), 0.0, 1.0)
	if not _on and _level <= 0.0:
		visible = false
		set_process(false)
		return
	for i: int in COUNT:
		_x[i] -= _speed[i] * delta
		if _x[i] + _length[i] < 0.0:
			_reroll(i, size.x + _rng.randf_range(0.0, LENGTH_MAX))
	queue_redraw()


func _draw() -> void:
	var color := Palette.color(Palette.CYAN)
	for i: int in COUNT:
		var head := Vector2(_x[i], _y[i])
		var half := _width[i] * 0.5
		_points[0] = head + Vector2(0.0, -half)
		_points[1] = head + Vector2(0.0, half)
		_points[2] = head + Vector2(_length[i], 0.0)
		var tint := Color(color, _alpha[i] * _level)
		_colors[0] = tint
		_colors[1] = tint
		draw_polygon(_points, _colors)


## A fresh streak entering at `x`, on a new line with a new length, pace, and weight.
func _reroll(i: int, x: float) -> void:
	_x[i] = x
	_y[i] = _rng.randf_range(TOP_SHARE, BOTTOM_SHARE) * maxf(size.y, 1.0)
	_length[i] = _rng.randf_range(LENGTH_MIN, LENGTH_MAX)
	_speed[i] = _rng.randf_range(SPEED_MIN, SPEED_MAX)
	_width[i] = _rng.randf_range(WIDTH_MIN, WIDTH_MAX)
	_alpha[i] = _rng.randf_range(ALPHA_MIN, ALPHA_MAX)
