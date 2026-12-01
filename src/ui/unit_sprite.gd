class_name UnitSprite
extends Control
## A unit or enemy on the field. Draws its painted sprite (enemies mirrored to face left), or
## a labeled palette shape when no art exists. Hit feedback is an 80 ms white flash (shader)
## and a 2 px jiggle (ARCHITECTURE.md section 12). An attacker steps toward its target and back
## as it strikes (lunge), so a turn shows who took it. A fallen unit flashes and fades to a
## ghost over KO_FADE_S. Enemies warp in (materialize): drawn up from the ground behind a scanline
## band in their side's color.
##
## Bosses loom: drawn BOSS_SCALE times larger over a wide shadow, with a pulsing red aura and
## a slow breath (under reduce motion the aura holds still and the breath stops). A defeated
## boss trembles, burns red, and dissolves top-down through the same shader (set_death),
## driven by BossDefeatFx.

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
const BOSS_SCALE: float = 2.5
const SUPER_SCALE: float = 3.2 ## A super boss towers over even the bosses.
const SUPER_UPRIGHT_SCALE: float = 2.8 ## On an upright phone, where the field is short.
## Boss aura: a radial glow behind the art, pulsing between these alphas over AURA_PERIOD_S.
const AURA_ALPHA_MIN: float = 0.32
const AURA_ALPHA_MAX: float = 0.6
const AURA_PERIOD_S: float = 2.4
const AURA_SIZE: Vector2 = Vector2(1.5, 1.15) ## Of the art's size.
## Boss breath: the art swells by BREATH_SHARE from its feet over BREATH_PERIOD_S.
const BREATH_SHARE: float = 0.018
const BREATH_PERIOD_S: float = 2.9
const DEATH_CUT_BELOW_PX: float = 10.0 ## The dissolve ends this far below the control (ring included).
const DEATH_BAND_PX: float = 36.0 ## The shader's scanline band under the cut (flash.gdshader BAND_PX).
const DEATH_EDGE: Color = Color(1.0, 0.78, 0.45) ## The band's color as a boss burns away.
const REVEAL_EDGE_WHITE: float = 0.45 ## A warp-in band mixes the side color this far to white.
const KO_ALPHA: float = 0.25
const AWAKENED_AURA_ALPHA: float = 0.34
const AWAKENED_AURA_SIZE: Vector2 = Vector2(1.7, 1.25) ## Of the art's size.
const AWAKENED_COLOR: Color = Color(1.0, 0.82, 0.38)
const MOTES: int = 7
const MOTE_PERIOD_S: float = 2.6 ## One mote's rise from the feet to the head.
const MOTE_PX: float = 2.5
const KO_FADE_S: float = 0.45 ## A fallen unit fades to KO_ALPHA over this long...
const KO_FLASH_S: float = 0.12 ## ...after a white flash this long.
const LUNGE_OUT_SHARE: float = 0.3 ## Of a lunge spent stepping out; the rest steps back.
const BOSS_LUNGE_SCALE: float = 1.6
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
const BOSS_RING_SCALE: float = 2.0

var fill_token: StringName = Palette.CYAN
var tag: String = ""
var texture: Texture2D
var is_enemy: bool = false
var is_boss: bool = false
var is_super: bool = false ## Set by BattleView: drawn at super_scale with a darker, wider aura.
var super_scale: float = SUPER_SCALE ## BattleView lowers it on an upright phone.
var knocked_out: bool = false
var awakened: bool = false ## A party unit at the top mastery level: a gold aura, a gold ring, rising motes.
## A defeated boss mid-sequence: drawn at full alpha (not the KO fade) until dissolved.
var dying: bool = false

var _flash_total: float = 0.0
var _flash_left: float = 0.0
var _shake_px: float = 0.0
var _material: ShaderMaterial
var _time: float = 0.0
var _burn: float = 0.0
var _dissolve: float = 0.0
var _ko_left: float = 0.0
var _reveal_total: float = 1.0
var _reveal_left: float = 0.0
var _tremble_px: float = 0.0
var _lunge_dir: Vector2 = Vector2.ZERO
var _lunge_total: float = 0.0
var _lunge_left: float = 0.0
var _lunge_px: float = 0.0
static var _aura_texture: GradientTexture2D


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
	awakened = false
	knocked_out = false
	dying = false
	_flash_left = 0.0
	_ko_left = 0.0
	_reveal_left = 0.0
	_tremble_px = 0.0
	_lunge_left = 0.0
	_time = 0.0
	_set_flash(0.0)
	set_death(0.0, 0.0)
	_update_processing()
	queue_redraw()


## Marks a party unit as awakened (or not): BattleView sets it from the spawn's flag.
func set_awakened(value: bool) -> void:
	if awakened == value:
		return
	awakened = value
	_update_processing()
	queue_redraw()


## A fall: the unit flashes white, then fades to a ghost over KO_FADE_S.
func set_knocked_out(value: bool) -> void:
	if value and not knocked_out:
		_ko_left = KO_FADE_S + KO_FLASH_S
	knocked_out = value
	if not value:
		_ko_left = 0.0
	_update_processing()
	queue_redraw()


## True while a fall's flash and fade still run.
func is_fading_out() -> bool:
	return _ko_left > 0.0


## Warps the unit in over `seconds`: drawn up from the ground behind a scanline band in
## `edge` (mixed toward white).
func materialize(seconds: float, edge: Color) -> void:
	if seconds <= 0.0 or _material == null:
		return
	_reveal_total = seconds
	_reveal_left = seconds
	_material.set_shader_parameter(&"cut_top", _art_rect().position.y)
	_material.set_shader_parameter(&"cut_bottom", size.y + DEATH_CUT_BELOW_PX)
	_material.set_shader_parameter(&"edge_color", edge.lerp(Color.WHITE, REVEAL_EDGE_WHITE))
	_apply_cut()
	_update_processing()
	queue_redraw()


func is_materializing() -> bool:
	return _reveal_left > 0.0


## A dying boss trembles up to `px` (0 = still).
func set_tremble(px: float) -> void:
	_tremble_px = maxf(0.0, px)


## The strike step: the art moves `px` toward `direction` and back over `seconds` (a boss
## steps further). A fallen or dying unit does not lunge.
func lunge(direction: Vector2, px: float, seconds: float) -> void:
	if knocked_out or dying or seconds <= 0.0 or direction == Vector2.ZERO:
		return
	_lunge_dir = direction.normalized()
	_lunge_px = px * (BOSS_LUNGE_SCALE if is_boss else 1.0)
	_lunge_total = seconds
	_lunge_left = seconds
	set_process(true)
	queue_redraw()


func is_lunging() -> bool:
	return _lunge_left > 0.0


## Where the strike step has the art now (zero at rest).
func lunge_offset() -> Vector2:
	if _lunge_left <= 0.0:
		return Vector2.ZERO
	var t := 1.0 - _lunge_left / _lunge_total
	var k := t / LUNGE_OUT_SHARE if t < LUNGE_OUT_SHARE else 1.0 - (t - LUNGE_OUT_SHARE) / (1.0 - LUNGE_OUT_SHARE)
	return _lunge_dir * _lunge_px * k * (2.0 - k)


func flash(seconds: float, shake_px: float) -> void:
	_flash_total = maxf(seconds, 0.001)
	_flash_left = seconds
	_shake_px = shake_px
	set_process(true)
	queue_redraw()


## Starts the boss defeat look: full alpha until dissolved, the cut spanning the drawn art.
func begin_death() -> void:
	dying = true
	_reveal_left = 0.0
	_ko_left = 0.0
	if _material != null:
		_material.set_shader_parameter(&"cut_top", _art_rect().position.y)
		_material.set_shader_parameter(&"cut_bottom", size.y + DEATH_CUT_BELOW_PX)
		_material.set_shader_parameter(&"edge_color", DEATH_EDGE)
	_update_processing()
	queue_redraw()


## Boss defeat progress: `burn` 0..1 tints red, `dissolve` 0..1 erases top-down.
func set_death(burn: float, dissolve: float) -> void:
	_burn = clampf(burn, 0.0, 1.0)
	_dissolve = clampf(dissolve, 0.0, 1.0)
	if _material != null:
		_material.set_shader_parameter(&"burn", _burn)
	_apply_cut()
	queue_redraw()


## The shader's cut: the death dissolve, or a warp-in running backward (bottom up).
func _apply_cut() -> void:
	if _material == null:
		return
	var reveal := 0.0
	if _reveal_left > 0.0 and not dying:
		var t := 1.0 - _reveal_left / _reveal_total
		reveal = 1.0 - t * t * (3.0 - 2.0 * t)
	_material.set_shader_parameter(&"dissolve", _dissolve if dying else reveal)


## The global y of the death cut (the hot scanline band's top edge).
func cut_line_global_y() -> float:
	var top := _art_rect().position.y - DEATH_BAND_PX
	var local_y := lerpf(top, size.y + DEATH_CUT_BELOW_PX, _dissolve)
	return (get_global_transform() * Vector2(0.0, local_y)).y


## Holds the white flash at `amount` (0..1); the boss crashes use it.
func set_white(amount: float) -> void:
	_set_flash(clampf(amount, 0.0, 1.0))


func burn_amount() -> float:
	return _burn


func dissolve_amount() -> float:
	return _dissolve


## True once a dying boss is fully erased.
func is_dissolved() -> bool:
	return dying and _dissolve >= 1.0


## The drawn art's rectangle in this control's coordinates (bosses overflow upward).
func art_rect() -> Rect2:
	return _art_rect()


## The drawn art's top edge in global coordinates (for floating numbers).
func art_top_global() -> Vector2:
	var rect := _art_rect()
	return get_global_transform() * Vector2(rect.get_center().x, rect.position.y)


## The drawn art's center in global coordinates (for hit sparks).
func art_center_global() -> Vector2:
	return get_global_transform() * _art_rect().get_center()


## Where the drawn art stands (bottom center) in global coordinates (for ground effects).
func art_bottom_global() -> Vector2:
	var rect := _art_rect()
	return get_global_transform() * Vector2(rect.get_center().x, rect.end.y)


func _process(delta: float) -> void:
	_time += delta
	if _flash_left > 0.0 or _ko_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - delta)
		_ko_left = maxf(0.0, _ko_left - delta)
		_set_flash(maxf(_flash_left / _flash_total, clampf((_ko_left - KO_FADE_S) / KO_FLASH_S, 0.0, 1.0)))
	if _reveal_left > 0.0:
		_reveal_left = maxf(0.0, _reveal_left - delta)
		_apply_cut()
	_lunge_left = maxf(0.0, _lunge_left - delta)
	_update_processing()
	queue_redraw()


## Bosses keep processing for the aura and breath, and awakened units for their motes (not
## under reduce motion, where the aura stands still); others only while a flash, fall, or
## warp-in runs.
func _update_processing() -> void:
	var glowing := awakened and not knocked_out and not Settings.get_bool(Settings.REDUCE_MOTION)
	set_process(_flash_left > 0.0 or _ko_left > 0.0 or _reveal_left > 0.0 or _lunge_left > 0.0 or glowing or (is_boss and (not knocked_out or dying)))


func _draw() -> void:
	if is_dissolved():
		return
	var offset := Vector2.ZERO
	if _flash_left > 0.0:
		offset = Vector2(randf_range(-_shake_px, _shake_px), randf_range(-_shake_px, _shake_px))
	if dying and _tremble_px > 0.0:
		offset = Vector2(randf_range(-_tremble_px, _tremble_px), randf_range(-_tremble_px, _tremble_px) * 0.5)
	offset += lunge_offset()
	var alpha := 1.0
	if knocked_out and not dying:
		alpha = lerpf(KO_ALPHA, 1.0, clampf(_ko_left / KO_FADE_S, 0.0, 1.0))
	var tint := Color(1, 1, 1, alpha)
	_draw_ring(tint.a)
	if texture == null and tag.is_empty():
		return
	if is_boss and texture != null:
		_draw_aura(tint.a)
	if awakened and not knocked_out:
		_draw_awakened_aura(tint.a)
	if texture != null:
		var rect := _breathe(_art_rect())
		rect.position += offset
		if is_enemy:
			draw_set_transform(Vector2(rect.position.x * 2.0 + rect.size.x, 0.0), 0.0, Vector2(-1, 1))
		draw_texture_rect(texture, rect, false, tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		_draw_placeholder(offset, tint.a)
	if awakened and not knocked_out:
		_draw_motes(tint.a)


## An awakened unit's glow: soft gold behind the art, breathing slowly (steady under reduce motion).
func _draw_awakened_aura(alpha: float) -> void:
	var art := _art_rect()
	var pulse := 0.5 if Settings.get_bool(Settings.REDUCE_MOTION) else 0.5 + 0.5 * sin(TAU * _time / AURA_PERIOD_S)
	var color := AWAKENED_COLOR
	color.a = AWAKENED_AURA_ALPHA * lerpf(0.7, 1.0, pulse) * alpha
	var aura_size := art.size * AWAKENED_AURA_SIZE
	draw_texture_rect(_aura(), Rect2(art.get_center() - aura_size * 0.5, aura_size), false, color)


## Gold motes rising past an awakened unit. Where each one is depends only on the clock and
## its index, so nothing is stored and nothing is random. None under reduce motion.
func _draw_motes(alpha: float) -> void:
	if Settings.get_bool(Settings.REDUCE_MOTION):
		return
	var art := _art_rect()
	for i: int in MOTES:
		var phase := fposmod(_time / MOTE_PERIOD_S + float(i) / float(MOTES) * 1.618, 1.0)
		var x := art.position.x + art.size.x * (0.12 + 0.76 * fposmod(float(i) * 0.381966, 1.0)) + sin(TAU * (phase + float(i) * 0.25)) * art.size.x * 0.04
		var y := art.end.y - art.size.y * phase
		var color := AWAKENED_COLOR
		color.a = alpha * sin(PI * phase) * 0.9
		draw_circle(Vector2(x, y), MOTE_PX * (1.0 + 0.5 * sin(PI * phase)), color)


## Fits the texture inside the control, bottom-centered; bosses overflow upward.
func _art_rect() -> Rect2:
	if texture == null:
		return Rect2(Vector2.ZERO, size)
	var scale_factor := (super_scale if is_super else BOSS_SCALE) if is_boss else 1.0
	var tex_size := texture.get_size()
	var fit := minf(size.x / tex_size.x, size.y / tex_size.y) * scale_factor
	var draw_size := tex_size * fit
	return Rect2(Vector2((size.x - draw_size.x) * 0.5, size.y - draw_size.y), draw_size)


## A boss's art swells slightly from its feet (never under reduce motion or once it falls).
func _breathe(rect: Rect2) -> Rect2:
	if not is_boss or knocked_out or Settings.get_bool(Settings.REDUCE_MOTION):
		return rect
	var grow := 1.0 + BREATH_SHARE * (0.5 + 0.5 * sin(TAU * _time / BREATH_PERIOD_S))
	var bottom := Vector2(rect.get_center().x, rect.end.y)
	var grown := rect.size * grow
	return Rect2(bottom - Vector2(grown.x * 0.5, grown.y), grown)


## The boss aura: a soft red glow behind the art that pulses (steady under reduce motion) and
## burns away as the boss falls.
func _draw_aura(alpha: float) -> void:
	var art := _art_rect()
	var pulse := 0.5 if Settings.get_bool(Settings.REDUCE_MOTION) else 0.5 + 0.5 * sin(TAU * _time / AURA_PERIOD_S)
	var color := Palette.color(Palette.MAGENTA).lerp(Color(1.0, 0.1, 0.08), 0.5)
	if is_super:
		color = Palette.color(Palette.MAGENTA).lerp(Color(0.5, 0.0, 0.9), 0.45)
	color.a = lerpf(AURA_ALPHA_MIN, AURA_ALPHA_MAX, pulse) * alpha * (1.0 - _burn)
	if color.a <= 0.0:
		return
	var aura_size := art.size * AURA_SIZE * (1.25 if is_super else 1.0)
	var center := art.get_center() + Vector2(0.0, art.size.y * 0.08)
	draw_texture_rect(_aura(), Rect2(center - aura_size * 0.5, aura_size), false, color)


static func _aura() -> GradientTexture2D:
	if _aura_texture == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.set_color(1, Color(1, 1, 1, 0))
		gradient.add_point(0.45, Color(1, 1, 1, 0.45))
		_aura_texture = GradientTexture2D.new()
		_aura_texture.gradient = gradient
		_aura_texture.fill = GradientTexture2D.FILL_RADIAL
		_aura_texture.fill_from = Vector2(0.5, 0.5)
		_aura_texture.fill_to = Vector2(0.5, 0.0)
		_aura_texture.width = 128
		_aura_texture.height = 128
	return _aura_texture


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
	if awakened and not is_enemy:
		ring = AWAKENED_COLOR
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
