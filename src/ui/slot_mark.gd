class_name SlotMark
extends Control
## Corner brackets around a unit on the field: the unit whose command is being chosen (teal)
## or the target under the cursor (amber, pulsing). The command window names both in words, so
## the mark is never the only signal.

enum Kind { NONE, ACTIVE, TARGET }

const CORNER: float = 26.0
const WIDTH: float = 4.0
const PULSE_S: float = 0.5
const PULSE_LOW: float = 0.35

var kind: Kind = Kind.NONE:
	set(value):
		kind = value
		visible = kind != Kind.NONE
		_pulse(kind == Kind.TARGET)
		queue_redraw()

var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = kind != Kind.NONE


func _pulse(on: bool) -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	modulate.a = 1.0
	if not on or not is_inside_tree() or Settings.get_bool(Settings.REDUCE_MOTION):
		return
	_tween = create_tween().set_loops()
	_tween.tween_property(self, "modulate:a", PULSE_LOW, PULSE_S)
	_tween.tween_property(self, "modulate:a", 1.0, PULSE_S)


func _draw() -> void:
	if kind == Kind.NONE:
		return
	var color := Palette.color(Palette.AMBER if kind == Kind.TARGET else Palette.CYAN)
	var w := size.x
	var h := size.y
	for corner: Array in [[Vector2.ZERO, 1.0, 1.0], [Vector2(w, 0.0), -1.0, 1.0], [Vector2(0.0, h), 1.0, -1.0], [Vector2(w, h), -1.0, -1.0]]:
		var at: Vector2 = corner[0]
		draw_line(at, at + Vector2(CORNER * float(corner[1]), 0.0), color, WIDTH)
		draw_line(at, at + Vector2(0.0, CORNER * float(corner[2])), color, WIDTH)
