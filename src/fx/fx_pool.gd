class_name FxPool
extends Control
## Pooled, additive battle effects (ARCHITECTURE.md section 12). One control draws a fixed pool
## of effects, reused round-robin, so nothing is allocated after setup(). An effect has a kind,
## a place and a second point (such as a unit's feet), an age, a size, a tint, an angle, and a
## spray of sparks whose flight follows from its age alone. Drawing goes through FxDraw.
## Subclasses say how long each kind lives and how it draws. Cosmetic only: reads nothing from
## the sim, and its random numbers never touch the sim's.

const SPARKS: int = 16 ## Spark slots per effect; a kind uses as many as it needs.

var _kind := PackedInt32Array()
var _pos := PackedVector2Array()
var _aux := PackedVector2Array()
var _age := PackedFloat32Array()
var _size := PackedFloat32Array()
var _angle := PackedFloat32Array()
var _tint := PackedColorArray()
var _spark_turn := PackedFloat32Array() ## Per spark: -1..1, its place in the kind's cone.
var _spark_speed := PackedFloat32Array() ## Per spark: 0.4..1; faster sparks fly further and live longer.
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
	_aux.resize(pool_size)
	_age.resize(pool_size)
	_size.resize(pool_size)
	_angle.resize(pool_size)
	_tint.resize(pool_size)
	_spark_turn.resize(pool_size * SPARKS)
	_spark_speed.resize(pool_size * SPARKS)
	_kind.fill(-1)
	_rng.randomize()
	set_process(false)


func pool_size() -> int:
	return _kind.size()


func active_count() -> int:
	return _active


## The kind of the most recent effect (-1 before the first).
func last_kind() -> int:
	return _last_kind


## Ends every effect at once.
func clear() -> void:
	_kind.fill(-1)
	_active = 0
	set_process(false)
	queue_redraw()


## Seconds an effect of `kind_id` lives. Subclasses override.
func _life(_kind_id: int) -> float:
	return 0.3


## Draws pool slot `i`, an effect of `kind_id`, at age share `u` (0..1). Subclasses override.
func _draw_effect(_i: int, _kind_id: int, _u: float) -> void:
	pass


## Starts an effect in the next pool slot (the oldest when the pool is full); returns the slot.
func _start(kind_id: int, at: Vector2, aux: Vector2, tint: Color, size: float, angle: float) -> int:
	if _kind.is_empty():
		return -1
	var i := _next
	_next = (_next + 1) % _kind.size()
	if _kind[i] < 0:
		_active += 1
	_kind[i] = kind_id
	_pos[i] = at
	_aux[i] = aux
	_age[i] = 0.0
	_size[i] = size
	_angle[i] = angle
	_tint[i] = tint
	for s: int in SPARKS:
		_spark_turn[i * SPARKS + s] = _rng.randf_range(-1.0, 1.0)
		_spark_speed[i * SPARKS + s] = _rng.randf_range(0.4, 1.0)
	_last_kind = kind_id
	set_process(true)
	queue_redraw()
	return i


func _process(delta: float) -> void:
	for i: int in _kind.size():
		if _kind[i] < 0:
			continue
		_age[i] += delta
		if _age[i] >= _life(_kind[i]):
			_kind[i] = -1
			_active -= 1
	if _active <= 0:
		_active = 0
		set_process(false)
	queue_redraw()


func _draw() -> void:
	for i: int in _kind.size():
		var kind_id := _kind[i]
		if kind_id >= 0:
			_draw_effect(i, kind_id, clampf(_age[i] / _life(kind_id), 0.0, 1.0))


## Effect `i`'s sparks at age share `u`, thrown from `origin` within `cone` radians either side of
## `heading` (PI for all round), out to `reach` px, falling `gravity` px by the end (negative
## rises), and cooling from `hot` to `cool`. Each spark is a soft streak along its flight; faster
## ones fly further and live longer.
func _sparks(i: int, u: float, origin: Vector2, count: int, heading: float, cone: float,
		reach: float, gravity: float, width: float, hot: Color, cool: Color) -> void:
	for s: int in mini(count, SPARKS):
		var k := _spark_speed[i * SPARKS + s]
		var su := u / (0.45 + 0.55 * k)
		if su >= 1.0:
			continue
		var dir := Vector2.from_angle(heading + _spark_turn[i * SPARKS + s] * cone)
		var travel := reach * k * (1.0 - pow(1.0 - su, 3.0))
		var speed := reach * k * 3.0 * (1.0 - su) * (1.0 - su)
		var head := origin + dir * travel + Vector2(0.0, gravity * su * su)
		var velocity := dir * speed + Vector2(0.0, 2.0 * gravity * su)
		var length := clampf(velocity.length() * 0.09, width * 1.5, reach * 0.4)
		var color := hot.lerp(cool, minf(1.0, su * 1.8))
		color.a *= (1.0 - su) * (1.0 - su * 0.4)
		FxDraw.streak(self, head - velocity.normalized() * length, head, width * (1.0 - su * 0.5), color)


## Effect `i`'s motes at age share `u`: small twinkling glows rising up to `rise` px from
## `origin` across `spread` px, swaying side to side and cooling from `hot` to `cool`.
func _motes(i: int, u: float, origin: Vector2, count: int, spread: float, rise: float,
		radius: float, hot: Color, cool: Color) -> void:
	for s: int in mini(count, SPARKS):
		var k := _spark_speed[i * SPARKS + s]
		var turn := _spark_turn[i * SPARKS + s]
		var delay := (1.0 - k) * 0.35
		var mu := (u - delay) / (1.0 - delay)
		if mu <= 0.0 or mu >= 1.0:
			continue
		var sway := sin(mu * TAU * (0.8 + k) + turn * PI) * spread * 0.08
		var at := origin + Vector2(turn * spread * 0.5 + sway, -rise * k * (1.0 - pow(1.0 - mu, 2.0)))
		var twinkle := 0.65 + 0.35 * sin(mu * 26.0 * k + turn * 9.0)
		var color := hot.lerp(cool, mu)
		color.a *= twinkle * sin(PI * minf(1.0, mu * 1.15))
		FxDraw.glow(self, at, radius * (0.6 + 0.6 * k), color)
