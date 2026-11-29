class_name RiftMeter
extends Control
## A thin meter in the Ascension chamber's colors. With `segments` > 0 it draws that many equal
## pips and fills exactly `value` of them (a perk's rank out of its cap); with 0 it is one
## continuous bar filled to value / max_value (the level requirement).

const GAP: float = 3.0

var value: int = 0
var max_value: int = 1
var segments: int = 0
var fill: StringName = Palette.RIFT_TEAL


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_values(current: int, maximum: int, pips: int = 0) -> void:
	if current == value and maximum == max_value and pips == segments:
		return
	value = current
	max_value = maxi(1, maximum)
	segments = maxi(0, pips)
	queue_redraw()


## The filled share, 0 to 1 (what the bar shows).
func fraction() -> float:
	return clampf(float(value) / float(max_value), 0.0, 1.0)


func _draw() -> void:
	var track := RiftStyle.color(Palette.RIFT_BORDER, 0.9)
	var lit := RiftStyle.color(fill)
	if segments <= 0:
		draw_rect(Rect2(Vector2.ZERO, size), track)
		var width := size.x * fraction()
		if width > 0.0:
			draw_rect(Rect2(0, 0, width, size.y), lit)
			draw_rect(Rect2(0, 0, width, maxf(1.0, size.y * 0.35)), RiftStyle.color(Palette.RIFT_TEXT, 0.18))
		return
	var pip := (size.x - GAP * float(segments - 1)) / float(segments)
	for i: int in segments:
		var rect := Rect2(float(i) * (pip + GAP), 0, pip, size.y)
		draw_rect(rect, lit if i < value else track)
