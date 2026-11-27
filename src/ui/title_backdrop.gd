class_name TitleBackdrop
extends Control
## Title screen background: an environment plate drifting slowly (a long, gentle zoom and pan),
## darkened toward the left so the menu reads, with rising holo dust in the accent color.

const DRIFT_SECONDS: float = 48.0
const DRIFT_ZOOM: float = 0.07
const DRIFT_PAN: float = 0.025
const PLATE_BRIGHTNESS: Color = Color(0.62, 0.62, 0.68, 1.0)
const SHADE_LEFT: float = 0.82
const SHADE_RIGHT: float = 0.12
const SHADE_BOTTOM: float = 0.55
const DUST_AMOUNT: int = 70
const DUST_PX: int = 12

var plate: Texture2D
var _time: float = 0.0
var _dust: CPUParticles2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dust = CPUParticles2D.new()
	_dust.amount = DUST_AMOUNT
	_dust.lifetime = 9.0
	_dust.preprocess = 9.0
	_dust.texture = _dot_texture()
	_dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_dust.direction = Vector2(0.15, -1.0)
	_dust.spread = 18.0
	_dust.gravity = Vector2.ZERO
	_dust.initial_velocity_min = 8.0
	_dust.initial_velocity_max = 30.0
	_dust.scale_amount_min = 0.15
	_dust.scale_amount_max = 0.5
	add_child(_dust)
	resized.connect(_layout)
	UiTheme.applied.connect(_recolor_dust)
	_recolor_dust()
	_layout()


func _process(delta: float) -> void:
	if Settings.get_bool(Settings.REDUCE_MOTION):
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	if plate != null:
		var phase := 0.5 - 0.5 * cos(TAU * _time / DRIFT_SECONDS)
		var zoom := 1.0 + DRIFT_PAN * 2.0 + DRIFT_ZOOM * phase
		var tex := plate.get_size()
		var fit := maxf(size.x / tex.x, size.y / tex.y) * zoom
		var draw_size := tex * fit
		var pan := Vector2(size.x * DRIFT_PAN * (phase - 0.5), 0.0)
		draw_texture_rect(plate, Rect2((size - draw_size) * 0.5 + pan, draw_size), false, PLATE_BRIGHTNESS)
	var ink := Palette.color(Palette.INK)
	var left := Color(ink.r, ink.g, ink.b, SHADE_LEFT)
	var right := Color(ink.r, ink.g, ink.b, SHADE_RIGHT)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
		PackedColorArray([left, right, right, left]))
	var clear := Color(ink.r, ink.g, ink.b, 0.0)
	var bottom := Color(ink.r, ink.g, ink.b, SHADE_BOTTOM)
	var top_y := size.y * 0.55
	draw_polygon(PackedVector2Array([Vector2(0, top_y), Vector2(size.x, top_y), size, Vector2(0, size.y)]),
		PackedColorArray([clear, clear, bottom, bottom]))


func _layout() -> void:
	_dust.position = Vector2(size.x * 0.5, size.y + DUST_PX)
	_dust.emission_rect_extents = Vector2(size.x * 0.5, DUST_PX)
	_dust.lifetime = maxf(size.y / 20.0, 1.0)


func _recolor_dust() -> void:
	var accent := Palette.color(Palette.CYAN)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(accent.r, accent.g, accent.b, 0.0))
	ramp.set_color(1, Color(accent.r, accent.g, accent.b, 0.0))
	ramp.add_point(0.2, Color(accent.r, accent.g, accent.b, 0.55))
	ramp.add_point(0.8, Color(accent.r, accent.g, accent.b, 0.35))
	_dust.color_ramp = ramp


func _dot_texture() -> ImageTexture:
	var img := Image.create_empty(DUST_PX, DUST_PX, false, Image.FORMAT_RGBA8)
	var c := DUST_PX * 0.5
	for y: int in DUST_PX:
		for x: int in DUST_PX:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(c, c)) / c
			img.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - d, 0.0, 1.0), 2.0)))
	return ImageTexture.create_from_image(img)
