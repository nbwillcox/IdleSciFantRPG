class_name HoloPortrait
extends Control
## A unit shown as a hologram on a pad: a soft light column, the painted sprite with faint
## scanlines, and a glowing ground ring. Bobs gently unless motion is reduced.

const COLUMN_ALPHA: float = 0.16
const RING_FLAT: float = 0.22
const RING_WIDTH: float = 0.36
const RING_MAX_OF_HEIGHT: float = 0.42 ## Keeps the pad in proportion in wide panels.
const RING_POINTS: int = 48
const SCAN_STEP: float = 4.0
const SCAN_ALPHA: float = 0.06
const BOB_PX: float = 4.0
const BOB_SECONDS: float = 3.2
const ART_FILL: float = 0.86

var texture: Texture2D
var lit: bool = false ## Brighter ring and column when selected or hovered.
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if Settings.get_bool(Settings.REDUCE_MOTION):
		return
	_time += delta
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _draw() -> void:
	var accent := Palette.color(Palette.CYAN)
	var boost := 1.8 if lit else 1.0
	var rx := minf(size.x * RING_WIDTH, size.y * RING_MAX_OF_HEIGHT)
	var ry := rx * RING_FLAT
	var floor_y := size.y - ry - 4.0
	# Light column rising from the pad.
	var top := Color(accent.r, accent.g, accent.b, 0.0)
	var base := Color(accent.r, accent.g, accent.b, COLUMN_ALPHA * boost)
	var cx := size.x * 0.5
	draw_polygon(PackedVector2Array([Vector2(cx - rx * 0.8, 0), Vector2(cx + rx * 0.8, 0), Vector2(cx + rx, floor_y), Vector2(cx - rx, floor_y)]),
		PackedColorArray([top, top, base, base]))
	# Pad.
	var points := PackedVector2Array()
	for i: int in RING_POINTS + 1:
		var a := TAU * float(i) / RING_POINTS
		points.append(Vector2(cx + cos(a) * rx, floor_y + sin(a) * ry))
	draw_colored_polygon(points.slice(0, RING_POINTS), Color(accent.r, accent.g, accent.b, 0.08 * boost))
	draw_polyline(points, Color(accent.r, accent.g, accent.b, 0.22 * boost), 8.0, true)
	draw_polyline(points, Color(accent.r, accent.g, accent.b, minf(0.9, 0.55 * boost)), 1.6, true)
	if texture == null:
		return
	var tex := texture.get_size()
	var fit := minf(size.x / tex.x, (floor_y + ry * 0.4) / tex.y) * ART_FILL
	var draw_size := tex * fit
	var bob := sin(TAU * _time / BOB_SECONDS) * BOB_PX
	var rect := Rect2(Vector2(cx - draw_size.x * 0.5, floor_y + ry * 0.4 - draw_size.y + bob), draw_size)
	draw_texture_rect(texture, rect, false)
	# Scanlines over the figure.
	var line := Color(accent.r, accent.g, accent.b, SCAN_ALPHA * boost)
	var y := rect.position.y
	while y < rect.end.y:
		draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), line, 1.0)
		y += SCAN_STEP
