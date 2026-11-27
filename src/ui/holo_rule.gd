class_name HoloRule
extends Control
## A hairline divider in the accent color that fades out toward the right. Reads the color
## at draw time, so it follows the scheme.

const THICKNESS: float = 1.0
const START_ALPHA: float = 0.7


func _init() -> void:
	custom_minimum_size = Vector2(0, THICKNESS + 1.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _draw() -> void:
	var accent := Palette.color(Palette.CYAN)
	var bright := Color(accent.r, accent.g, accent.b, START_ALPHA)
	var clear := Color(accent.r, accent.g, accent.b, 0.0)
	var y := size.y * 0.5
	draw_polygon(
		PackedVector2Array([Vector2(0, y - THICKNESS * 0.5), Vector2(size.x, y - THICKNESS * 0.5),
			Vector2(size.x, y + THICKNESS * 0.5), Vector2(0, y + THICKNESS * 0.5)]),
		PackedColorArray([bright, clear, clear, bright]))
