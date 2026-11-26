class_name StatBar
extends Control
## A flat bar in a palette color. Redraws only when its values change.

@export var fill_token: StringName = Palette.CYAN

var value: int = 0
var max_value: int = 1


func set_values(current: int, maximum: int) -> void:
	if current == value and maximum == max_value:
		return
	value = current
	max_value = maxi(1, maximum)
	queue_redraw()


func set_fill_token(token: StringName) -> void:
	if token != fill_token:
		fill_token = token
		queue_redraw()


func _draw() -> void:
	var full := Rect2(Vector2.ZERO, size)
	draw_rect(full, Palette.color(Palette.INK))
	var ratio := float(clampi(value, 0, max_value)) / float(max_value)
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * ratio, size.y)), Palette.color(fill_token))
	draw_rect(full, Palette.color(Palette.PANEL), false, 1.0)
