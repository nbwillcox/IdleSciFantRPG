class_name UnitSprite
extends Control
## A unit or enemy on the field. Draws its painted sprite (enemies mirrored to face left,
## bosses larger), or a labeled palette shape when no art exists. Hit feedback is an 80 ms
## white flash (shader) and a 2 px jiggle (ARCHITECTURE.md section 12).

const FLASH_SHADER: Shader = preload("res://src/fx/flash.gdshader")
const PARTY_SHAPE: PackedVector2Array = [
	Vector2(0.5, 0.0), Vector2(0.82, 0.12), Vector2(0.92, 0.55), Vector2(0.72, 1.0),
	Vector2(0.28, 1.0), Vector2(0.08, 0.55), Vector2(0.18, 0.12),
]
const ENEMY_SHAPE: PackedVector2Array = [
	Vector2(0.0, 0.5), Vector2(0.3, 0.06), Vector2(1.0, 0.16), Vector2(0.84, 0.5),
	Vector2(1.0, 0.84), Vector2(0.3, 0.94),
]
const OUTLINE_WIDTH: float = 3.0
const BOSS_OUTLINE_WIDTH: float = 6.0
const BOSS_SCALE: float = 1.3
const KO_ALPHA: float = 0.25
const LABEL_FONT_SIZE: int = 20
const LABEL_BASELINE: float = 0.35
## Holographic ground ring under each unit: a soft shadow, a glow band, and a hairline.
const RING_WIDTH: float = 0.4 ## Of the control width.
const RING_FLAT: float = 0.2 ## Ellipse height over width.
const RING_POINTS: int = 48
const SHADOW_ALPHA: float = 0.45
const RING_ALPHA: float = 0.75
const GLOW_ALPHA: float = 0.18
const EMPTY_RING_ALPHA: float = 0.35
const BOSS_RING_SCALE: float = 1.35

var fill_token: StringName = Palette.CYAN
var tag: String = ""
var texture: Texture2D
var is_enemy: bool = false
var is_boss: bool = false
var knocked_out: bool = false

var _flash_total: float = 0.0
var _flash_left: float = 0.0
var _shake_px: float = 0.0
var _material: ShaderMaterial


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = FLASH_SHADER
	material = _material
	set_process(false)


func setup(token: StringName, tag_text: String, enemy: bool, boss: bool, art: Texture2D = null) -> void:
	fill_token = token
	tag = tag_text
	texture = art
	is_enemy = enemy
	is_boss = boss
	knocked_out = false
	_flash_left = 0.0
	_set_flash(0.0)
	queue_redraw()


func set_knocked_out(value: bool) -> void:
	knocked_out = value
	queue_redraw()


func flash(seconds: float, shake_px: float) -> void:
	_flash_total = maxf(seconds, 0.001)
	_flash_left = seconds
	_shake_px = shake_px
	set_process(true)
	queue_redraw()


## The drawn art's top edge in global coordinates (for floating numbers).
func art_top_global() -> Vector2:
	var rect := _art_rect()
	return get_global_transform() * Vector2(rect.get_center().x, rect.position.y)


## The drawn art's center in global coordinates (for hit sparks).
func art_center_global() -> Vector2:
	return get_global_transform() * _art_rect().get_center()


func _process(delta: float) -> void:
	_flash_left -= delta
	if _flash_left <= 0.0:
		_flash_left = 0.0
		set_process(false)
	_set_flash(_flash_left / _flash_total)
	queue_redraw()


func _draw() -> void:
	var offset := Vector2.ZERO
	if _flash_left > 0.0:
		offset = Vector2(randf_range(-_shake_px, _shake_px), randf_range(-_shake_px, _shake_px))
	var tint := Color(1, 1, 1, KO_ALPHA if knocked_out else 1.0)
	_draw_ring(tint.a)
	if texture == null and tag.is_empty():
		return
	if texture != null:
		var rect := _art_rect()
		rect.position += offset
		if is_enemy:
			draw_set_transform(Vector2(rect.position.x * 2.0 + rect.size.x, 0.0), 0.0, Vector2(-1, 1))
		draw_texture_rect(texture, rect, false, tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	_draw_placeholder(offset, tint.a)


## Fits the texture inside the control, bottom-centered; bosses overflow upward.
func _art_rect() -> Rect2:
	if texture == null:
		return Rect2(Vector2.ZERO, size)
	var scale_factor := BOSS_SCALE if is_boss else 1.0
	var tex_size := texture.get_size()
	var fit := minf(size.x / tex_size.x, size.y / tex_size.y) * scale_factor
	var draw_size := tex_size * fit
	return Rect2(Vector2((size.x - draw_size.x) * 0.5, size.y - draw_size.y), draw_size)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _draw_ring(alpha: float) -> void:
	var empty := texture == null and tag.is_empty()
	var rx := size.x * RING_WIDTH * (BOSS_RING_SCALE if is_boss else 1.0)
	var ry := rx * RING_FLAT
	var center := Vector2(size.x * 0.5, size.y - ry * 0.6)
	var points := PackedVector2Array()
	for i: int in RING_POINTS:
		var a := TAU * float(i) / RING_POINTS
		points.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	var shadow := Palette.color(Palette.INK)
	shadow.a = SHADOW_ALPHA * alpha * (0.0 if empty else 1.0)
	if shadow.a > 0.0:
		draw_colored_polygon(points, shadow)
	var ring := Palette.color(Palette.MAGENTA if is_enemy else Palette.CYAN)
	var glow := ring
	glow.a = GLOW_ALPHA * alpha
	ring.a = (EMPTY_RING_ALPHA if empty else RING_ALPHA) * alpha
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, glow, 7.0, true)
	draw_polyline(closed, ring, 1.6, true)


func _draw_placeholder(offset: Vector2, alpha: float) -> void:
	var points := PackedVector2Array()
	for p: Vector2 in (ENEMY_SHAPE if is_enemy else PARTY_SHAPE):
		points.append(p * size + offset)
	var body := Palette.color(fill_token)
	var rim := Palette.color(Palette.AMBER if is_boss else Palette.TEXT_2)
	body.a = alpha
	rim.a = alpha
	draw_colored_polygon(points, body)
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, rim, BOSS_OUTLINE_WIDTH if is_boss else OUTLINE_WIDTH)
	var baseline := Vector2(0.0, size.y * 0.5 + LABEL_FONT_SIZE * LABEL_BASELINE) + offset
	draw_string(get_theme_default_font(), baseline, tag, HORIZONTAL_ALIGNMENT_CENTER, size.x, LABEL_FONT_SIZE, Palette.color(Palette.INK))


func _set_flash(amount: float) -> void:
	if _material != null:
		_material.set_shader_parameter(&"flash", amount)
