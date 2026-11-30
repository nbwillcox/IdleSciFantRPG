class_name BossDefeatFx
extends Control
## The boss defeat sequence (ARCHITECTURE.md section 12), after the 16-bit RPG boss deaths and
## staged as a finale. Two crashes: the boss flashes white, light bursts from it with a shock
## ring and a spray of sparks, and the field jolts. Then the boss trembles and burns red while
## god rays wheel out from it, and dissolves from the top down with embers lifting off the cut,
## under rolling fireballs and a pulsing red wash. Light gathers into it, and a final blast throws
## five fireballs, a shockwave that bends the picture as it crosses the field, a ground ring, a
## pillar of light, and a rain of sparks, leaving an afterglow. When the sequence ends it emits
## `finished`; BattleView then plays the fanfare and the victory card while Game holds the next
## stage. Sparks and the afterglow play out after that.
##
## Draws everything itself through FxDraw (additive, full rect, never blocks input) and drives
## the dying sprite's shader through UnitSprite.set_death.
##
## A super boss (play(..., true)) gets the long version: six crashes, a slower burn and
## dissolve, denser and larger fireballs, more rays in its own magenta and cyan, a final blast
## half again as large, then a second blast (a ring of fireballs and another shockwave) before
## the afterglow. Reduce motion keeps the burn,
## dissolve, fireballs, and light but drops the screen flashes, the jolts, the tremble, the
## bending shockwave, and the turning of the rays. Cosmetic only: it reads nothing from the sim.

signal finished
## A crash or blast that jolts the field (BattleView shakes it when the setting allows).
signal jolted
## A sound cue at a beat of the sequence (BattleView plays it through Audio).
signal cue(sfx_name: StringName)

const CRASH_TIMES: Array[float] = [0.0, 0.45]
const CRASH_FLASH_S: float = 0.14
const CRASH_FLASH_ALPHA: float = 0.5
const CRASH_RING_S: float = 0.55
const CRASH_RING_PX: float = 700.0
const CRASH_SPARKS: int = 26
const BURN_START_S: float = 0.9
const BURN_RAMP_S: float = 0.5
const DISSOLVE_START_S: float = 1.3
const DISSOLVE_END_S: float = 3.2
const TREMBLE_PX: float = 5.0 ## The burning boss trembles up to this much.
const EMBERS_PER_S: float = 70.0 ## Embers lifting off the dissolve cut.
const BURST_EVERY_S: float = 0.11
const BURST_SOUND_EVERY: int = 2 ## Every second burst also sounds (until the charge).
const CHARGE_S: float = 0.55 ## Light gathers into the boss this long before the final blast.
const CHARGE_RINGS: int = 3
const CHARGE_RING_PX: float = 520.0
const FINAL_AT_S: float = 3.3
const FINAL_FLASH_S: float = 0.45
const FINAL_FLASH_ALPHA: float = 0.5
## A screen flash is a radial bloom from the boss over a fainter wash of the whole screen.
const FLASH_BLOOM: float = 0.85
const FLASH_WASH: float = 0.22
const FINAL_BLASTS: int = 5
const FINAL_SPARKS: int = 70
const FINAL_EMBERS: int = 30
const SHOCK_S: float = 0.9 ## The final shockwave crosses the field in this long...
const SHOCK_PX: float = 1500.0 ## ...out to this radius...
const SHOCK_BEND_PX: float = 26.0 ## ...bending the picture this much at its front.
const SHOCK_THICKNESS_PX: float = 70.0
const PILLAR_S: float = 0.8
const PILLAR_PX: float = 1400.0
const AFTERGLOW_S: float = 1.4
const END_S: float = 3.8
## The red wash over the field while the boss burns: peak alpha, pulse rate, and fade-out.
const WASH_ALPHA: float = 0.2
const WASH_PULSE_HZ: float = 3.0
const WASH_FADE_S: float = 0.5
const WASH_COLOR: Color = Color(1.0, 0.08, 0.06)
## God rays: how many, how fast they turn, how long, how bright, and the burst at the blast.
const RAYS: int = 14
const RAY_SPIN: float = 0.22
const RAY_LENGTH: Vector2 = Vector2(460.0, 950.0)
const RAY_ALPHA: float = 0.5
const RAY_WIDTH: Vector2 = Vector2(34.0, 170.0) ## At the boss, and at the ray's end.
const RAY_BURST: float = 1.8
const RAY_BURST_FADE_S: float = 0.7
## Fireballs: a white core, an orange fireball in a red halo, a shock ring, and thrown sparks.
const POOL: int = 64
const BURST_LIFE_S: float = 0.55
const BLAST_LIFE_S: float = 0.9
const BURST_RADIUS: Vector2 = Vector2(46.0, 82.0)
const BLAST_RADIUS: Vector2 = Vector2(130.0, 210.0)
const EMBERS: int = 7 ## Sparks thrown by each fireball.
## Loose sparks and embers (the crashes, the cut, the blast).
const PARTICLES: int = 480
const SPARK: int = 0
const EMBER: int = 1
const SPARK_GRAVITY: float = 900.0
const EMBER_LIFT: float = -60.0
const DRAG_PER_S: float = 1.6
const CORE_COLOR: Color = Color(1.0, 0.97, 0.85)
const FIRE_COLOR: Color = Color(1.0, 0.55, 0.12)
const RING_COLOR: Color = Color(1.0, 0.16, 0.1)
const EMBER_COLOR: Color = Color(1.0, 0.42, 0.12)
const RAY_COLOR: Color = Color(1.0, 0.84, 0.6)
const SHOCKWAVE_SHADER: Shader = preload("res://src/fx/shockwave.gdshader")
## The super boss timeline and its scale (every size, count and reach multiplied by SUPER_SIZE).
const SUPER_CRASH_TIMES: Array[float] = [0.0, 0.35, 0.7, 1.0, 1.3, 1.55]
const SUPER_BURN_START_S: float = 2.0
const SUPER_DISSOLVE_START_S: float = 2.6
const SUPER_DISSOLVE_END_S: float = 6.2
const SUPER_FINAL_AT_S: float = 6.6
const SUPER_SECOND_AT_S: float = 7.3 ## The second blast.
const SUPER_END_S: float = 8.4
const SUPER_BURST_EVERY_S: float = 0.065
const SUPER_SIZE: float = 1.5
const SUPER_RAYS: int = 26
const SUPER_FINAL_BLASTS: int = 12
const SUPER_FINAL_SPARKS: int = 150
const SUPER_FINAL_EMBERS: int = 70
const SUPER_SECOND_BLASTS: int = 10
const SUPER_RAY_COLORS: Array[Color] = [Color(1.0, 0.84, 0.6), Color(1.0, 0.3, 0.85), Color(0.35, 0.95, 1.0)]
const SUPER_WASH_COLOR: Color = Color(0.55, 0.0, 0.35)

var _sprite: UnitSprite
var _super: bool = false
## This run's timeline (the boss or the super boss one).
var _crash_times: Array[float] = CRASH_TIMES
var _burn_start: float = BURN_START_S
var _dissolve_start: float = DISSOLVE_START_S
var _dissolve_end: float = DISSOLVE_END_S
var _final_at: float = FINAL_AT_S
var _second_at: float = -1.0
var _end: float = END_S
var _burst_every: float = BURST_EVERY_S
var _size: float = 1.0
var _rays: int = RAYS
var _second_done: bool = false
var _time: float = -1.0
var _clock: float = 0.0 ## Always runs while anything draws (turns the rays).
var _crashes_done: int = 0
var _next_burst: float = 0.0
var _bursts: int = 0
var _rumbled: bool = false
var _charged: bool = false
var _final_done: bool = false
var _reduce_motion: bool = false
var _flash_left: float = 0.0
var _flash_total: float = 1.0
var _flash_alpha: float = 0.0
var _wash: float = 0.0
var _center := Vector2.ZERO ## The boss's middle and feet, in this control's coordinates.
var _feet := Vector2.ZERO
var _crash_age := PackedFloat32Array()
var _final_age: float = -1.0
var _ember_carry: float = 0.0
var _pos := PackedVector2Array()
var _age := PackedFloat32Array()
var _life := PackedFloat32Array()
var _radius := PackedFloat32Array()
var _spin := PackedFloat32Array()
var _next: int = 0
var _p_pos := PackedVector2Array()
var _p_vel := PackedVector2Array()
var _p_age := PackedFloat32Array()
var _p_life := PackedFloat32Array()
var _p_size := PackedFloat32Array()
var _p_kind := PackedByteArray()
var _p_next: int = 0
var _ray_angle := PackedFloat32Array()
var _ray_length := PackedFloat32Array()
var _bend: ColorRect
var _bend_material: ShaderMaterial
var _rng := RandomNumberGenerator.new() ## Cosmetic only; never the sim's RNG.


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive
	_pos.resize(POOL)
	_age.resize(POOL)
	_life.resize(POOL)
	_radius.resize(POOL)
	_spin.resize(POOL)
	_life.fill(0.0)
	_p_pos.resize(PARTICLES)
	_p_vel.resize(PARTICLES)
	_p_age.resize(PARTICLES)
	_p_life.resize(PARTICLES)
	_p_size.resize(PARTICLES)
	_p_kind.resize(PARTICLES)
	_p_life.fill(0.0)
	_ray_angle.resize(SUPER_RAYS)
	_ray_length.resize(SUPER_RAYS)
	_crash_age.resize(SUPER_CRASH_TIMES.size())
	_crash_age.fill(-1.0)
	_rng.randomize()
	# The bending shockwave reads the screen behind it, so it draws under this control's light.
	_bend_material = ShaderMaterial.new()
	_bend_material.shader = SHOCKWAVE_SHADER
	_bend = ColorRect.new()
	_bend.name = "Shockwave"
	_bend.material = _bend_material
	_bend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bend.show_behind_parent = true
	_bend.visible = false
	add_child(_bend)
	_bend.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)


## Total length of the sequence in seconds.
static func duration() -> float:
	return END_S


## Total length of the super boss sequence in seconds.
static func super_duration() -> float:
	return SUPER_END_S


## True while the super boss version plays.
func is_super() -> bool:
	return _super and is_playing()


func is_playing() -> bool:
	return _time >= 0.0


## Seconds until `finished` (0 when idle).
func time_left() -> float:
	return maxf(0.0, _end - _time) if is_playing() else 0.0


func active_explosions() -> int:
	var count: int = 0
	for life: float in _life:
		if life > 0.0:
			count += 1
	return count


func active_particles() -> int:
	var count: int = 0
	for life: float in _p_life:
		if life > 0.0:
			count += 1
	return count


## Screen flash strength right now (0..1 of full white).
func flash_level() -> float:
	return _flash_alpha * (_flash_left / _flash_total) if _flash_left > 0.0 else 0.0


## Red wash strength right now (0..WASH_ALPHA).
func wash_level() -> float:
	return _wash


## God ray strength right now (0 before the burn).
func ray_level() -> float:
	var level := 0.0
	if is_playing():
		level = RAY_ALPHA * smoothstep(_burn_start, _final_at, _time)
	if _final_age >= 0.0:
		level = maxf(level, RAY_ALPHA * RAY_BURST * maxf(0.0, 1.0 - _final_age / RAY_BURST_FADE_S))
	return level


## True while the final shockwave bends the picture.
func is_bending() -> bool:
	return _bend.visible


## Plays the sequence on `sprite`, replacing any sequence still running; `super_boss` plays
## the long super boss version.
func play(sprite: UnitSprite, reduce_motion: bool, super_boss: bool = false) -> void:
	_sprite = sprite
	_reduce_motion = reduce_motion
	_super = super_boss
	_crash_times = SUPER_CRASH_TIMES if super_boss else CRASH_TIMES
	_burn_start = SUPER_BURN_START_S if super_boss else BURN_START_S
	_dissolve_start = SUPER_DISSOLVE_START_S if super_boss else DISSOLVE_START_S
	_dissolve_end = SUPER_DISSOLVE_END_S if super_boss else DISSOLVE_END_S
	_final_at = SUPER_FINAL_AT_S if super_boss else FINAL_AT_S
	_second_at = SUPER_SECOND_AT_S if super_boss else -1.0
	_end = SUPER_END_S if super_boss else END_S
	_burst_every = SUPER_BURST_EVERY_S if super_boss else BURST_EVERY_S
	_size = SUPER_SIZE if super_boss else 1.0
	_rays = SUPER_RAYS if super_boss else RAYS
	_second_done = false
	_time = 0.0
	_crashes_done = 0
	_next_burst = _burn_start
	_bursts = 0
	_rumbled = false
	_charged = false
	_final_done = false
	_flash_left = 0.0
	_wash = 0.0
	_final_age = -1.0
	_ember_carry = 0.0
	_crash_age.fill(-1.0)
	_life.fill(0.0)
	_p_life.fill(0.0)
	for r: int in _rays:
		_ray_angle[r] = TAU * (r + _rng.randf_range(-0.3, 0.3)) / _rays
		_ray_length[r] = _rng.randf_range(RAY_LENGTH.x, RAY_LENGTH.y) * _size
	sprite.begin_death()
	sprite.set_death(0.0, 0.0)
	_track_boss()
	set_process(true)
	_advance(0.0)


## Stops at once without emitting `finished` (a new battle started).
func cancel() -> void:
	_time = -1.0
	if _sprite != null and is_instance_valid(_sprite):
		_sprite.set_tremble(0.0)
	_sprite = null
	_flash_left = 0.0
	_wash = 0.0
	_final_age = -1.0
	_crash_age.fill(-1.0)
	_life.fill(0.0)
	_p_life.fill(0.0)
	_bend.visible = false
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	_advance(delta)


func _advance(delta: float) -> void:
	_clock += delta
	_flash_left = maxf(0.0, _flash_left - delta)
	_step_effects(delta)
	if is_playing():
		_time += delta
		_run_timeline(delta)
	_update_bend()
	queue_redraw()
	if not is_playing() and not _has_leftovers():
		set_process(false)


func _run_timeline(delta: float) -> void:
	_track_boss()
	while _crashes_done < _crash_times.size() and _time >= _crash_times[_crashes_done]:
		_crash()
	var burn := clampf((_time - _burn_start) / BURN_RAMP_S, 0.0, 1.0)
	var dissolve := clampf((_time - _dissolve_start) / (_dissolve_end - _dissolve_start), 0.0, 1.0)
	if _sprite != null and is_instance_valid(_sprite):
		var white := 1.0 if _crashes_done > 0 and _time - _crash_times[_crashes_done - 1] < CRASH_FLASH_S else 0.0
		_sprite.set_death(burn, dissolve)
		_sprite.set_white(white)
		var tremble := 0.0 if _reduce_motion or _final_done else TREMBLE_PX * burn * _size
		_sprite.set_tremble(tremble)
	if not _rumbled and _time >= _burn_start:
		_rumbled = true
		cue.emit(&"boss_rumble")
	if dissolve > 0.0 and dissolve < 1.0:
		_shed_embers(delta)
	while _time >= _next_burst and _next_burst < _final_at:
		_burst()
		_next_burst += _burst_every
	if not _charged and _time >= _final_at - CHARGE_S:
		_charged = true
		cue.emit(&"boss_charge")
	if not _final_done and _time >= _final_at:
		_final()
	if _second_at >= 0.0 and not _second_done and _time >= _second_at:
		_second_blast()
	var fade_from := _second_at if _second_at >= 0.0 else _final_at
	if _time < _burn_start:
		_wash = 0.0
	elif _time < _final_at:
		_wash = WASH_ALPHA * (0.75 + 0.25 * sin(TAU * WASH_PULSE_HZ * _time))
	else:
		_wash = WASH_ALPHA * clampf(1.0 - (_time - fade_from) / WASH_FADE_S, 0.0, 1.0)
	if _time >= _end:
		_time = -1.0
		_wash = 0.0
		finished.emit()


## Ages fireballs, loose particles, the crash rings, and the final blast's light.
func _step_effects(delta: float) -> void:
	for i: int in POOL:
		if _life[i] > 0.0:
			_age[i] += delta
			if _age[i] >= _life[i]:
				_life[i] = 0.0
	var drag := maxf(0.0, 1.0 - DRAG_PER_S * delta)
	for p: int in PARTICLES:
		if _p_life[p] <= 0.0:
			continue
		_p_age[p] += delta
		if _p_age[p] >= _p_life[p]:
			_p_life[p] = 0.0
			continue
		var gravity := SPARK_GRAVITY if _p_kind[p] == SPARK else EMBER_LIFT
		_p_vel[p] = _p_vel[p] * drag + Vector2(0.0, gravity * delta)
		_p_pos[p] += _p_vel[p] * delta
	for c: int in _crash_age.size():
		if _crash_age[c] >= 0.0:
			_crash_age[c] += delta
			if _crash_age[c] >= CRASH_RING_S:
				_crash_age[c] = -1.0
	if _final_age >= 0.0:
		_final_age += delta
		if _final_age >= AFTERGLOW_S:
			_final_age = -1.0


func _has_leftovers() -> bool:
	for age: float in _crash_age:
		if age >= 0.0:
			return true
	return _final_age >= 0.0 or active_explosions() > 0 or active_particles() > 0


func _crash() -> void:
	var index := _crashes_done
	_crashes_done += 1
	_screen_flash(CRASH_FLASH_S, CRASH_FLASH_ALPHA)
	_crash_age[index] = 0.0
	for _s: int in roundi(CRASH_SPARKS * _size):
		_emit_particle(SPARK, _center, Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(260.0, 900.0) * _size,
			_rng.randf_range(0.45, 0.9), _rng.randf_range(2.5, 5.0))
	cue.emit(&"boss_crash")
	jolted.emit()


func _burst() -> void:
	_bursts += 1
	_spawn(_point_on_boss(), _rng.randf_range(BURST_RADIUS.x, BURST_RADIUS.y) * _size, BURST_LIFE_S)
	if _bursts % BURST_SOUND_EVERY == 1 and not _charged:
		cue.emit(&"boss_burst") # Quiet while the charge swells.


func _final() -> void:
	_final_done = true
	_final_age = 0.0
	for i: int in (SUPER_FINAL_BLASTS if _super else FINAL_BLASTS):
		var spread := Vector2(_rng.randf_range(-60.0, 60.0), _rng.randf_range(-90.0, 50.0)) * (0.0 if i == 0 else _size)
		_spawn(_center + spread, _rng.randf_range(BLAST_RADIUS.x, BLAST_RADIUS.y) * _size, BLAST_LIFE_S)
	for _s: int in (SUPER_FINAL_SPARKS if _super else FINAL_SPARKS):
		var dir := Vector2.from_angle(_rng.randf() * TAU)
		_emit_particle(SPARK, _center + dir * 30.0, dir * _rng.randf_range(300.0, 1250.0) * _size, _rng.randf_range(0.6, 1.3), _rng.randf_range(2.5, 6.0))
	for _e: int in (SUPER_FINAL_EMBERS if _super else FINAL_EMBERS):
		var at := _center + Vector2(_rng.randf_range(-140.0, 140.0), _rng.randf_range(-120.0, 80.0))
		_emit_particle(EMBER, at, Vector2(_rng.randf_range(-70.0, 70.0), _rng.randf_range(-260.0, -60.0)), _rng.randf_range(0.9, 1.6), _rng.randf_range(3.0, 7.0))
	_screen_flash(FINAL_FLASH_S, FINAL_FLASH_ALPHA)
	cue.emit(&"boss_explode")
	jolted.emit()


## The super boss's second blast: a ring of fireballs around it, sparks, a stronger flash, and a
## second shockwave and pillar (the final blast's light starts over).
func _second_blast() -> void:
	_second_done = true
	_final_age = 0.0
	for i: int in SUPER_SECOND_BLASTS:
		var dir := Vector2.from_angle(TAU * i / SUPER_SECOND_BLASTS + _rng.randf_range(-0.2, 0.2))
		_spawn(_center + dir * _rng.randf_range(120.0, 260.0) * _size, _rng.randf_range(BLAST_RADIUS.x, BLAST_RADIUS.y) * _size, BLAST_LIFE_S * 1.2)
	_spawn(_center, BLAST_RADIUS.y * _size * 1.4, BLAST_LIFE_S * 1.4)
	for _s: int in SUPER_FINAL_SPARKS:
		var dir := Vector2.from_angle(_rng.randf() * TAU)
		_emit_particle(SPARK, _center + dir * 40.0, dir * _rng.randf_range(500.0, 1600.0), _rng.randf_range(0.7, 1.5), _rng.randf_range(3.0, 7.0))
	_screen_flash(FINAL_FLASH_S * 1.4, minf(0.8, FINAL_FLASH_ALPHA * 1.5))
	cue.emit(&"boss_explode")
	jolted.emit()


func _screen_flash(seconds: float, alpha: float) -> void:
	if _reduce_motion:
		return
	_flash_total = seconds
	_flash_left = seconds
	_flash_alpha = alpha


## Embers lift off the dissolve cut at EMBERS_PER_S, across the middle of the art.
func _shed_embers(delta: float) -> void:
	if _sprite == null or not is_instance_valid(_sprite):
		return
	var art := _art_local()
	var cut_y := (get_global_transform().affine_inverse() * Vector2(0.0, _sprite.cut_line_global_y())).y
	if cut_y > art.end.y:
		return
	_ember_carry += EMBERS_PER_S * delta
	while _ember_carry >= 1.0:
		_ember_carry -= 1.0
		var at := Vector2(_rng.randf_range(art.position.x + art.size.x * 0.18, art.end.x - art.size.x * 0.18), cut_y + _rng.randf_range(0.0, 18.0))
		_emit_particle(EMBER, at, Vector2(_rng.randf_range(-40.0, 40.0), _rng.randf_range(-170.0, -50.0)), _rng.randf_range(0.6, 1.3), _rng.randf_range(2.5, 6.0))


func _emit_particle(kind: int, at: Vector2, velocity: Vector2, life: float, size: float) -> void:
	var p := _p_next
	_p_next = (_p_next + 1) % PARTICLES
	_p_kind[p] = kind
	_p_pos[p] = at
	_p_vel[p] = velocity
	_p_age[p] = 0.0
	_p_life[p] = life
	_p_size[p] = size


## Keeps the boss's middle and feet current while its sprite exists.
func _track_boss() -> void:
	if _sprite == null or not is_instance_valid(_sprite):
		return
	var art := _art_local()
	_center = art.get_center()
	_feet = Vector2(art.get_center().x, art.end.y)


## A random point on the part of the boss not yet dissolved, in this control's coordinates.
func _point_on_boss() -> Vector2:
	var art := _art_local()
	var cut := 0.0 if _sprite == null or not is_instance_valid(_sprite) else _sprite.dissolve_amount()
	var top := lerpf(art.position.y, art.end.y - art.size.y * 0.15, cut)
	return Vector2(_rng.randf_range(art.position.x + art.size.x * 0.15, art.end.x - art.size.x * 0.15),
		_rng.randf_range(top, art.end.y - art.size.y * 0.05))


## The boss's drawn art in this control's coordinates.
func _art_local() -> Rect2:
	if _sprite == null or not is_instance_valid(_sprite):
		return Rect2(size * 0.5, Vector2.ONE)
	var rect := _sprite.art_rect()
	var to_local := get_global_transform().affine_inverse() * _sprite.get_global_transform()
	return Rect2(to_local * rect.position, rect.size * to_local.get_scale())


func _spawn(at: Vector2, radius: float, life: float) -> void:
	var i := _next
	_next = (_next + 1) % POOL
	_pos[i] = at
	_age[i] = 0.0
	_life[i] = life
	_radius[i] = radius
	_spin[i] = _rng.randf() * TAU


## The bending shockwave follows the final blast's ring (never under reduce motion).
func _update_bend() -> void:
	var su := _final_age / SHOCK_S if _final_age >= 0.0 else 2.0
	var on := su < 1.0 and not _reduce_motion
	_bend.visible = on
	if not on:
		return
	var radius := SHOCK_PX * _size * FxDraw.ease_out(su)
	_bend_material.set_shader_parameter(&"center", _center)
	_bend_material.set_shader_parameter(&"radius", radius)
	_bend_material.set_shader_parameter(&"thickness", SHOCK_THICKNESS_PX + radius * 0.06)
	_bend_material.set_shader_parameter(&"strength", SHOCK_BEND_PX * _size * pow(1.0 - su, 1.2))


func _draw() -> void:
	if _wash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(SUPER_WASH_COLOR if _super else WASH_COLOR, _wash))
	_draw_rays()
	_draw_crash_rings()
	_draw_charge()
	for i: int in POOL:
		if _life[i] > 0.0:
			_draw_explosion(_pos[i], _radius[i], _age[i] / _life[i], _spin[i])
	_draw_final()
	_draw_particles()
	var flash := flash_level()
	if flash > 0.0:
		FxDraw.glow(self, _center, size.x * 0.75, Color(1.0, 1.0, 1.0, flash * FLASH_BLOOM))
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 1.0, 1.0, flash * FLASH_WASH))


## God rays wheel out from the boss as it burns, and flare at the final blast.
func _draw_rays() -> void:
	var level := ray_level()
	if level <= 0.0:
		return
	var turn := 0.0 if _reduce_motion else _clock * RAY_SPIN
	var burst := 1.0 + (1.0 - clampf(_final_age / RAY_BURST_FADE_S, 0.0, 1.0)) * 0.6 if _final_age >= 0.0 else 1.0
	for r: int in _rays:
		var shimmer := 0.65 + 0.35 * sin(_clock * 3.1 + r * 1.7)
		var dir := Vector2.from_angle(_ray_angle[r] + turn * (1.0 if r % 2 == 0 else 0.7))
		var color := SUPER_RAY_COLORS[r % SUPER_RAY_COLORS.size()] if _super else RAY_COLOR
		FxDraw.beam(self, _center + dir * 20.0, dir, _ray_length[r] * burst, RAY_WIDTH.x, RAY_WIDTH.y * burst, Color(color, level * shimmer))


## Each crash throws a white shock ring and a quick bloom from the boss.
func _draw_crash_rings() -> void:
	for age: float in _crash_age:
		if age < 0.0:
			continue
		var u := age / CRASH_RING_S
		var f := 1.0 - u
		FxDraw.ring(self, _center, 80.0 + CRASH_RING_PX * _size * FxDraw.ease_out(u), Color(CORE_COLOR, 0.8 * f * f), 1.0, true)
		FxDraw.ring(self, _center, 60.0 + CRASH_RING_PX * 0.6 * _size * FxDraw.ease_out(u), Color(RAY_COLOR, 0.5 * f * f))
		FxDraw.glow(self, _center, 320.0 * _size * (0.6 + 0.4 * u), Color(CORE_COLOR, 0.5 * f * f * f))


## Before the final blast, rings of light close in on the boss and its core swells.
func _draw_charge() -> void:
	if not is_playing() or _time < _final_at - CHARGE_S or _time >= _final_at:
		return
	var cu := (_time - (_final_at - CHARGE_S)) / CHARGE_S
	for k: int in CHARGE_RINGS * (2 if _super else 1):
		var phase := fposmod(cu * 1.5 + float(k) / (CHARGE_RINGS * (2 if _super else 1)), 1.0)
		FxDraw.ring(self, _center, lerpf(CHARGE_RING_PX * _size, 30.0, phase), Color(RAY_COLOR, 0.75 * phase * cu))
	FxDraw.glow(self, _center, (60.0 + 160.0 * cu) * _size, Color(CORE_COLOR, 0.3 + 0.6 * cu))


## The final blast: a shockwave across the field, a ground ring, a pillar of light, an afterglow.
func _draw_final() -> void:
	if _final_age < 0.0:
		return
	var su := clampf(_final_age / SHOCK_S, 0.0, 1.0)
	if su < 1.0:
		var sf := 1.0 - su
		var reach_px := SHOCK_PX * _size
		FxDraw.ring(self, _center, reach_px * FxDraw.ease_out(su), Color(CORE_COLOR, 0.7 * pow(sf, 1.5)), 1.0, true)
		FxDraw.ring(self, _center, reach_px * 0.72 * FxDraw.ease_out(su), Color(FIRE_COLOR, 0.45 * sf * sf), 1.0, true)
		FxDraw.ring(self, _feet, reach_px * 0.75 * FxDraw.ease_out(su), Color(RAY_COLOR, 0.7 * sf), 0.2)
		if _super:
			FxDraw.ring(self, _center, reach_px * 0.55 * FxDraw.ease_out(su), Color(SUPER_RAY_COLORS[1], 0.5 * sf * sf), 1.0, true)
			FxDraw.ring(self, _center, reach_px * 0.4 * FxDraw.ease_out(su), Color(SUPER_RAY_COLORS[2], 0.45 * sf * sf), 1.0, true)
	var pu := clampf(_final_age / PILLAR_S, 0.0, 1.0)
	if pu < 1.0:
		var reach := PILLAR_PX * FxDraw.ease_out(pu * 3.0)
		FxDraw.beam(self, _center + Vector2(0.0, 60.0), Vector2.UP, reach, 280.0 * _size * (1.0 - pu * 0.5), 170.0 * _size, Color(RAY_COLOR, 0.8 * pow(1.0 - pu, 1.5)))
		FxDraw.beam(self, _center + Vector2(0.0, 40.0), Vector2.UP, reach * 0.9, 90.0 * _size * (1.0 - pu * 0.5), 40.0 * _size, Color(CORE_COLOR, 0.9 * (1.0 - pu) * (1.0 - pu)))
	var au := clampf(_final_age / AFTERGLOW_S, 0.0, 1.0)
	FxDraw.glow(self, _center, 280.0 * _size * (1.0 + 0.3 * au), Color(FIRE_COLOR, 0.5 * (1.0 - au) * (1.0 - au)))
	FxDraw.glow(self, _center, 150.0 * _size, Color(CORE_COLOR, 0.45 * pow(1.0 - au, 3.0)))


## One fireball at age share `u`: the white core dies first; three lobes of fire swell apart in a
## red halo, so it billows instead of staying round; a thin shock ring runs outward, and sparks
## fly off and fall.
func _draw_explosion(at: Vector2, radius: float, u: float, spin: float) -> void:
	var f := 1.0 - u
	var grow := 0.35 + 0.65 * sqrt(u)
	FxDraw.glow(self, at, radius * grow * 1.8, Color(RING_COLOR, 0.42 * f * f))
	for lobe: int in 3:
		var drift := Vector2.from_angle(spin + TAU * lobe / 3.0) * radius * 0.32 * grow
		var lobe_size := 0.8 + 0.25 * sin(spin * 5.0 + lobe * 2.3)
		FxDraw.glow(self, at + drift, radius * grow * lobe_size, Color(FIRE_COLOR, 0.62 * f * f))
	var core := maxf(0.0, 1.0 - u * 2.4)
	FxDraw.glow(self, at, radius * 0.62 * (0.7 + 0.3 * u), Color(CORE_COLOR, core))
	FxDraw.ring(self, at, radius * (0.5 + 1.2 * FxDraw.ease_out(u)), Color(FIRE_COLOR.lerp(CORE_COLOR, 0.3), 0.45 * f * f), 1.0, true)
	for e: int in EMBERS:
		var dir := Vector2.from_angle(spin + TAU * e / EMBERS + 0.3 * sin(spin * 7.0 + e))
		var k := 0.6 + 0.4 * absf(sin(spin * 13.0 + e * 1.7))
		var head := at + dir * radius * (0.3 + 1.6 * k * FxDraw.ease_out(u)) + Vector2(0.0, 90.0 * u * u)
		FxDraw.streak(self, head - dir * radius * 0.35 * f, head, 4.0 * f + 1.5, Color(FIRE_COLOR.lerp(CORE_COLOR, f * 0.5), f))


## Loose sparks (streaks along their flight, cooling white to red) and embers (soft twinkling
## motes, orange to red).
func _draw_particles() -> void:
	for p: int in PARTICLES:
		if _p_life[p] <= 0.0:
			continue
		var lu := _p_age[p] / _p_life[p]
		var f := 1.0 - lu
		var at := _p_pos[p]
		if _p_kind[p] == SPARK:
			var velocity := _p_vel[p]
			var length := clampf(velocity.length() * 0.035, 4.0, 60.0)
			var color := CORE_COLOR.lerp(FIRE_COLOR, minf(1.0, lu * 2.0)).lerp(RING_COLOR, maxf(0.0, lu * 2.0 - 1.0))
			FxDraw.streak(self, at - velocity.normalized() * length, at, _p_size[p] * (1.0 - lu * 0.5), Color(color, f))
		else:
			var twinkle := 0.7 + 0.3 * sin(_p_age[p] * 18.0 + p)
			FxDraw.glow(self, at, _p_size[p] * 2.4 * (1.0 - lu * 0.4), Color(EMBER_COLOR.lerp(RING_COLOR, lu), f * twinkle))
