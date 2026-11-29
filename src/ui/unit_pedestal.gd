class_name UnitPedestal
extends Control
## A unit's painted sprite standing on a restrained teal platform (the Gear screen's equipped
## sidebar): two flat rings and a faint fill under the feet, no scanlines, no motion.

const RING_FLAT: float = 0.24
const ART_FILL: float = 0.92
const POINTS: int = 48

var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var teal := RiftStyle.color(Palette.RIFT_TEAL)
	var cx := size.x * 0.5
	var rx := minf(size.x * 0.46, size.y * 0.5)
	var ry := rx * RING_FLAT
	var floor_y := size.y - ry - 2.0
	_ellipse(Vector2(cx, floor_y), rx, ry, Color(teal, 0.1), Color(teal, 0.75), 1.6)
	_ellipse(Vector2(cx, floor_y), rx * 0.68, ry * 0.68, Color(0, 0, 0, 0), Color(teal, 0.35), 1.2)
	if texture == null:
		return
	var tex := texture.get_size()
	var fit := minf(size.x / tex.x, floor_y / tex.y) * ART_FILL
	var drawn := tex * fit
	draw_texture_rect(texture, Rect2(Vector2(cx - drawn.x * 0.5, floor_y - drawn.y + ry * 0.3), drawn), false)


func _ellipse(center: Vector2, rx: float, ry: float, fill: Color, line: Color, width: float) -> void:
	var points := PackedVector2Array()
	for i: int in POINTS + 1:
		var a := TAU * float(i) / POINTS
		points.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	if fill.a > 0.0:
		draw_colored_polygon(points.slice(0, POINTS), fill)
	draw_polyline(points, line, width, true)
