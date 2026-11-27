class_name HitSparkPool
extends Control
## Hit sparks shaped by the attacker (ARCHITECTURE.md section 12): a gun hit flashes a burst of
## streaks, a melee hit draws a slash arc, a spell blooms a ring of motes, a boss slam adds a
## shockwave ring, and a shield soak flashes a hexagon. Color says who struck: the accent for
## the party, magenta for enemies. One control draws a fixed pool of sparks, reused
## round-robin, so nothing is allocated after setup(). Additive blend; purely cosmetic.

enum Kind { SHOT, SLASH, SPELL, SLAM, GUARD }

## Life in seconds and base radius in pixels, by Kind.
const LIFE: Array[float] = [0.18, 0.22, 0.3, 0.34, 0.2]
const RADIUS: Array[float] = [64.0, 96.0, 70.0, 100.0, 60.0]
const SHOT_STREAKS: int = 8
const SLAM_STREAKS: int = 12
const SPELL_MOTES: int = 6
const HEX_SIDES: int = 6
const ARC_POINTS: int = 16
const SLASH_SWEEP: float = 2.1 ## Radians the slash arc covers.
const SLASH_TILT: float = -0.6 ## Radians; the arc runs from upper left to lower right.
const SLASH_TILT_SPREAD: float = 0.35
const SLASH_DRAW_SHARE: float = 0.35 ## Of the life spent drawing the arc; the rest fades it.
const CORE_SHARE: float = 0.22 ## Core flash radius, of the spark radius; it dies twice as fast.
const LINE_WIDTH: float = 3.0
const WIDE_WIDTH: float = 9.0
const STREAK_WIDTH: float = 4.5
const JITTER_PX: float = 14.0

var _kind := PackedInt32Array()
var _pos := PackedVector2Array()
var _age := PackedFloat32Array()
var _angle := PackedFloat32Array()
var _enemy := PackedByteArray()
var _next: int = 0
var _active: int = 0
var _last_kind: int = -1
var _rng := RandomNumberGenerator.new()


func setup(pool_size: int) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive
	_kind.resize(pool_size)
	_pos.resize(pool_size)
	_age.resize(pool_size)
	_angle.resize(pool_size)
	_enemy.resize(pool_size)
	_kind.fill(-1)
	_rng.randomize()
	set_process(false)


func pool_size() -> int:
	return _kind.size()


func active_count() -> int:
	return _active


## The kind of the most recent spark (-1 before the first).
func last_kind() -> int:
	return _last_kind


## A spark of `kind` centered on `at` (this control's coordinates). `enemy` = an enemy struck.
func spawn(kind: Kind, at: Vector2, enemy_attacker: bool) -> void:
	if _kind.is_empty():
		return
	var i := _next
	_next = (_next + 1) % _kind.size()
	if _kind[i] < 0:
		_active += 1
	_kind[i] = kind
	_pos[i] = at + Vector2(_rng.randf_range(-JITTER_PX, JITTER_PX), _rng.randf_range(-JITTER_PX, JITTER_PX))
	_age[i] = 0.0
	_angle[i] = _rng.randf_range(-SLASH_TILT_SPREAD, SLASH_TILT_SPREAD) + (SLASH_TILT if kind == Kind.SLASH else _rng.randf() * TAU)
	_enemy[i] = 1 if enemy_attacker else 0
	_last_kind = kind
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	for i: int in _kind.size():
		if _kind[i] < 0:
			continue
		_age[i] += delta
		if _age[i] >= LIFE[_kind[i]]:
			_kind[i] = -1
			_active -= 1
	if _active <= 0:
		_active = 0
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var white := Palette.color(Palette.TEXT)
	var party := Palette.color(Palette.CYAN)
	var foe := Palette.color(Palette.MAGENTA)
	for i: int in _kind.size():
		var kind := _kind[i]
		if kind < 0:
			continue
		var u := _age[i] / LIFE[kind]
		var side := foe if _enemy[i] == 1 else party
		match kind:
			Kind.SHOT:
				_draw_burst(_pos[i], RADIUS[kind], u, _angle[i], SHOT_STREAKS, side, white)
			Kind.SLASH:
				_draw_slash(_pos[i], RADIUS[kind], u, _angle[i], side, white)
			Kind.SPELL:
				_draw_bloom(_pos[i], RADIUS[kind], u, _angle[i], side, white)
			Kind.SLAM:
				_draw_burst(_pos[i], RADIUS[kind], u, _angle[i], SLAM_STREAKS, side, white)
				_draw_ring(_pos[i], RADIUS[kind] * (0.3 + 0.8 * u), WIDE_WIDTH * (1.0 - u), _fade(side, (1.0 - u) * (1.0 - u)))
			Kind.GUARD:
				_draw_hex(_pos[i], RADIUS[kind] * (0.8 + 0.3 * u), _fade(white, 1.0 - u))


## Gunshot impact: a white core flash and streaks thrown outward.
func _draw_burst(at: Vector2, radius: float, u: float, angle: float, streaks: int, side: Color, white: Color) -> void:
	var fade := 1.0 - u
	draw_circle(at, radius * CORE_SHARE * fade * fade, _fade(white, fade * fade))
	for s: int in streaks:
		var dir := Vector2.from_angle(angle + TAU * s / streaks)
		var reach := radius * (0.35 + 0.65 * sqrt(u)) * (0.7 + 0.3 * float(s % 2))
		draw_line(at + dir * reach * 0.4, at + dir * reach, _fade(side, fade), STREAK_WIDTH * fade + 1.0, true)
		draw_line(at + dir * reach * 0.4, at + dir * reach * 0.75, _fade(white, fade * fade), 1.5, true)


## Melee slash: a crescent drawn quickly across the target, then fading.
func _draw_slash(at: Vector2, radius: float, u: float, angle: float, side: Color, white: Color) -> void:
	var drawn := minf(1.0, u / SLASH_DRAW_SHARE)
	var fade := 1.0 if u < SLASH_DRAW_SHARE else 1.0 - (u - SLASH_DRAW_SHARE) / (1.0 - SLASH_DRAW_SHARE)
	var start := angle - SLASH_SWEEP * 0.5
	var center := at - Vector2.from_angle(angle + PI * 0.5) * radius * 0.6
	draw_arc(center, radius, start, start + SLASH_SWEEP * drawn, ARC_POINTS, _fade(side, fade), WIDE_WIDTH, true)
	draw_arc(center, radius, start, start + SLASH_SWEEP * drawn, ARC_POINTS, _fade(white, fade), LINE_WIDTH * 0.6, true)


## Spell hit: an expanding ring with motes spinning outward.
func _draw_bloom(at: Vector2, radius: float, u: float, angle: float, side: Color, white: Color) -> void:
	var fade := 1.0 - u
	_draw_ring(at, radius * (0.2 + 0.8 * u), WIDE_WIDTH * fade, _fade(side, fade))
	draw_circle(at, radius * CORE_SHARE * 0.6 * fade, _fade(white, fade))
	for m: int in SPELL_MOTES:
		var dir := Vector2.from_angle(angle + TAU * m / SPELL_MOTES + u * PI)
		draw_circle(at + dir * radius * (0.3 + 0.9 * u), LINE_WIDTH * (1.0 + fade), _fade(white, fade))


func _draw_ring(at: Vector2, radius: float, width: float, color: Color) -> void:
	if width > 0.0 and radius > 0.0:
		draw_arc(at, radius, 0.0, TAU, ARC_POINTS * 2, color, width, true)


func _draw_hex(at: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for s: int in HEX_SIDES + 1:
		points.append(at + Vector2.from_angle(TAU * s / HEX_SIDES + PI / HEX_SIDES) * radius)
	draw_polyline(points, color, LINE_WIDTH, true)


static func _fade(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, color.a * clampf(alpha, 0.0, 1.0))
