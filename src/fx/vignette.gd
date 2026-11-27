class_name Vignette
extends Control
## Soft darkening along the top and bottom of the battlefield so the glass HUD and the log
## stay readable over bright plates. Static: redraws only on resize.

const TOP_PX: float = 260.0
const BOTTOM_PX: float = 340.0
const TOP_ALPHA: float = 0.55
const BOTTOM_ALPHA: float = 0.6


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var ink := Palette.color(Palette.INK)
	var top := Color(ink.r, ink.g, ink.b, TOP_ALPHA)
	var bottom := Color(ink.r, ink.g, ink.b, BOTTOM_ALPHA)
	var clear := Color(ink.r, ink.g, ink.b, 0.0)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, TOP_PX), Vector2(0, TOP_PX)]),
		PackedColorArray([top, top, clear, clear]))
	var y := size.y - BOTTOM_PX
	draw_polygon(PackedVector2Array([Vector2(0, y), Vector2(size.x, y), size, Vector2(0, size.y)]),
		PackedColorArray([clear, clear, bottom, bottom]))
