class_name SuperPresence
extends Control
## A super boss's weight on the field. While one stands, the field's edges sink into a dark
## crimson that slowly breathes, so the whole screen feels its arrival; each of its blows lands
## with a short crimson-black pulse over the field. Light only, never motion, so it plays under
## reduce motion too (the breathing then holds still). Cosmetic; it reads nothing from the sim.

const FADE_IN_S: float = 1.6
const FADE_OUT_S: float = 0.8
const EDGE_ALPHA: float = 0.55 ## The edges' darkness at full presence.
const EDGE_SHARE: float = 0.34 ## How far in from each side the darkness reaches.
const BREATH_PERIOD_S: float = 3.4
const BREATH_SHARE: float = 0.25 ## The breathing swings the edge darkness by this share.
const IMPACT_S: float = 0.32
const IMPACT_ALPHA: float = 0.38
const DARK: Color = Color(0.05, 0.0, 0.03)
const CRIMSON: Color = Color(0.45, 0.0, 0.08)

var _level: float = 0.0
var _target: float = 0.0
var _impact_left: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


## Fades the presence in (a super boss arrived) or out (it fell, or the battle ended).
func set_active(on: bool) -> void:
	_target = 1.0 if on else 0.0
	_wake()


## Drops at once (a new battle or a cleared field).
func clear() -> void:
	_target = 0.0
	_level = 0.0
	_impact_left = 0.0
	queue_redraw()
	set_process(false)


## One of the super boss's blows landed.
func impact() -> void:
	_impact_left = IMPACT_S
	_wake()


func level() -> float:
	return _level


func impact_level() -> float:
	return IMPACT_ALPHA * _impact_left / IMPACT_S if _impact_left > 0.0 else 0.0


func _wake() -> void:
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	var rate := delta / (FADE_IN_S if _target > _level else FADE_OUT_S)
	_level = move_toward(_level, _target, rate)
	_impact_left = maxf(0.0, _impact_left - delta)
	queue_redraw()
	if _level == _target and _target == 0.0 and _impact_left <= 0.0:
		set_process(false)


func _draw() -> void:
	if _level > 0.0:
		var breath := 1.0
		if not Settings.get_bool(Settings.REDUCE_MOTION):
			breath = 1.0 - BREATH_SHARE * (0.5 + 0.5 * sin(TAU * _time / BREATH_PERIOD_S))
		var edge := Color(DARK.lerp(CRIMSON, 0.35), EDGE_ALPHA * _level * breath)
		var clear := Color(edge, 0.0)
		var w := size.x * EDGE_SHARE
		var h := size.y * EDGE_SHARE
		_band(Vector2.ZERO, Vector2(w, 0.0), Vector2(w, size.y), Vector2(0.0, size.y), edge, clear, clear, edge)
		_band(Vector2(size.x - w, 0.0), Vector2(size.x, 0.0), size, Vector2(size.x - w, size.y), clear, edge, edge, clear)
		_band(Vector2.ZERO, Vector2(size.x, 0.0), Vector2(size.x, h), Vector2(0.0, h), edge, edge, clear, clear)
		_band(Vector2(0.0, size.y - h), Vector2(size.x, size.y - h), size, Vector2(0.0, size.y), clear, clear, edge, edge)
	var hit := impact_level()
	if hit > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(CRIMSON.lerp(DARK, 0.4), hit))


func _band(a: Vector2, b: Vector2, c: Vector2, d: Vector2, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	draw_polygon(PackedVector2Array([a, b, c, d]), PackedColorArray([ca, cb, cc, cd]))
