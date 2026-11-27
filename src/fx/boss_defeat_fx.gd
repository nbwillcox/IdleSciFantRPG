class_name BossDefeatFx
extends Control
## The boss defeat sequence (ARCHITECTURE.md section 12), after the 16-bit RPG boss deaths:
## two crashes (the boss and the screen flash white, the field jolts), then the boss burns red
## and dissolves from the top down under rolling explosions, then one final blast. When the
## sequence ends it emits `finished`; BattleView then plays the victory fanfare while Game
## holds the next stage.
##
## Draws explosions and the screen flash and red wash itself (additive, full rect, never
## blocks input) and drives the dying sprite's shader through UnitSprite.set_death. Reduce
## motion keeps the burn, dissolve, and explosions but drops the white flashes and the jolts.
## Cosmetic only: it reads nothing from the sim.

signal finished
## A crash or blast that jolts the field (BattleView shakes it when the setting allows).
signal jolted
## A sound cue at a beat of the sequence (BattleView plays it through Audio).
signal cue(sfx_name: StringName)

const CRASH_TIMES: Array[float] = [0.0, 0.45]
const CRASH_FLASH_S: float = 0.14
const CRASH_FLASH_ALPHA: float = 0.5
const BURN_START_S: float = 0.9
const BURN_RAMP_S: float = 0.5
const DISSOLVE_START_S: float = 1.3
const DISSOLVE_END_S: float = 3.2
const BURST_EVERY_S: float = 0.11
const BURST_SOUND_EVERY: int = 2 ## Every second burst also sounds.
const FINAL_AT_S: float = 3.3
const FINAL_FLASH_S: float = 0.35
const FINAL_FLASH_ALPHA: float = 0.5
const FINAL_BLASTS: int = 5
const END_S: float = 3.8
## The red wash over the field while the boss burns: peak alpha, pulse rate, and fade-out.
const WASH_ALPHA: float = 0.2
const WASH_PULSE_HZ: float = 3.0
const WASH_FADE_S: float = 0.5
const WASH_COLOR: Color = Color(1.0, 0.08, 0.06)
## Explosions: a white core, an orange fireball, a red shock ring, and thrown embers.
const POOL: int = 40
const BURST_LIFE_S: float = 0.5
const BLAST_LIFE_S: float = 0.8
const BURST_RADIUS: Vector2 = Vector2(46.0, 82.0)
const BLAST_RADIUS: Vector2 = Vector2(120.0, 190.0)
const EMBERS: int = 7
const RING_POINTS: int = 40
const CORE_COLOR: Color = Color(1.0, 0.97, 0.85)
const FIRE_COLOR: Color = Color(1.0, 0.55, 0.12)
const RING_COLOR: Color = Color(1.0, 0.16, 0.1)

var _sprite: UnitSprite
var _time: float = -1.0
var _crashes_done: int = 0
var _next_burst: float = 0.0
var _bursts: int = 0
var _final_done: bool = false
var _reduce_motion: bool = false
var _flash_left: float = 0.0
var _flash_total: float = 1.0
var _flash_alpha: float = 0.0
var _wash: float = 0.0
var _pos := PackedVector2Array()
var _age := PackedFloat32Array()
var _life := PackedFloat32Array()
var _radius := PackedFloat32Array()
var _spin := PackedFloat32Array()
var _next: int = 0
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
	_rng.randomize()
	set_process(false)


## Total length of the sequence in seconds.
static func duration() -> float:
	return END_S


func is_playing() -> bool:
	return _time >= 0.0


## Seconds until `finished` (0 when idle).
func time_left() -> float:
	return maxf(0.0, END_S - _time) if is_playing() else 0.0


func active_explosions() -> int:
	var count: int = 0
	for life: float in _life:
		if life > 0.0:
			count += 1
	return count


## Screen flash strength right now (0..1 of full white).
func flash_level() -> float:
	return _flash_alpha * (_flash_left / _flash_total) if _flash_left > 0.0 else 0.0


## Red wash strength right now (0..WASH_ALPHA).
func wash_level() -> float:
	return _wash


## Plays the sequence on `sprite`, replacing any sequence still running.
func play(sprite: UnitSprite, reduce_motion: bool) -> void:
	_sprite = sprite
	_reduce_motion = reduce_motion
	_time = 0.0
	_crashes_done = 0
	_next_burst = BURN_START_S
	_bursts = 0
	_final_done = false
	_flash_left = 0.0
	_wash = 0.0
	_life.fill(0.0)
	sprite.begin_death()
	sprite.set_death(0.0, 0.0)
	set_process(true)
	_advance(0.0)


## Stops at once without emitting `finished` (a new battle started).
func cancel() -> void:
	_time = -1.0
	_sprite = null
	_flash_left = 0.0
	_wash = 0.0
	_life.fill(0.0)
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	_advance(delta)


func _advance(delta: float) -> void:
	if not is_playing():
		return
	_time += delta
	_flash_left = maxf(0.0, _flash_left - delta)
	for i: int in POOL:
		if _life[i] > 0.0:
			_age[i] += delta
			if _age[i] >= _life[i]:
				_life[i] = 0.0
	while _crashes_done < CRASH_TIMES.size() and _time >= CRASH_TIMES[_crashes_done]:
		_crash()
	if _sprite != null and is_instance_valid(_sprite):
		var burn := clampf((_time - BURN_START_S) / BURN_RAMP_S, 0.0, 1.0)
		var dissolve := clampf((_time - DISSOLVE_START_S) / (DISSOLVE_END_S - DISSOLVE_START_S), 0.0, 1.0)
		var white := 1.0 if _crashes_done > 0 and _time - CRASH_TIMES[_crashes_done - 1] < CRASH_FLASH_S else 0.0
		_sprite.set_death(burn, dissolve)
		_sprite.set_white(white)
	while _time >= _next_burst and _next_burst < FINAL_AT_S:
		_burst()
		_next_burst += BURST_EVERY_S
	if not _final_done and _time >= FINAL_AT_S:
		_final()
	if _time < BURN_START_S:
		_wash = 0.0
	elif _time < FINAL_AT_S:
		_wash = WASH_ALPHA * (0.75 + 0.25 * sin(TAU * WASH_PULSE_HZ * _time))
	else:
		_wash = WASH_ALPHA * clampf(1.0 - (_time - FINAL_AT_S) / WASH_FADE_S, 0.0, 1.0)
	queue_redraw()
	if _time >= END_S:
		_time = -1.0
		_wash = 0.0
		set_process(false)
		finished.emit()


func _crash() -> void:
	_crashes_done += 1
	_screen_flash(CRASH_FLASH_S, CRASH_FLASH_ALPHA)
	cue.emit(&"boss_crash")
	jolted.emit()


func _burst() -> void:
	_bursts += 1
	var at := _point_on_boss()
	_spawn(at, _rng.randf_range(BURST_RADIUS.x, BURST_RADIUS.y), BURST_LIFE_S)
	if _bursts % BURST_SOUND_EVERY == 1:
		cue.emit(&"boss_burst")


func _final() -> void:
	_final_done = true
	var center := _boss_center()
	for i: int in FINAL_BLASTS:
		var spread := Vector2(_rng.randf_range(-60.0, 60.0), _rng.randf_range(-90.0, 50.0)) * (0.0 if i == 0 else 1.0)
		_spawn(center + spread, _rng.randf_range(BLAST_RADIUS.x, BLAST_RADIUS.y), BLAST_LIFE_S)
	_screen_flash(FINAL_FLASH_S, FINAL_FLASH_ALPHA)
	cue.emit(&"boss_explode")
	jolted.emit()


func _screen_flash(seconds: float, alpha: float) -> void:
	if _reduce_motion:
		return
	_flash_total = seconds
	_flash_left = seconds
	_flash_alpha = alpha


## A random point on the part of the boss not yet dissolved, in this control's coordinates.
func _point_on_boss() -> Vector2:
	var art := _art_global()
	var cut := 0.0 if _sprite == null else _sprite.dissolve_amount()
	var top := lerpf(art.position.y, art.end.y - art.size.y * 0.15, cut)
	var global := Vector2(_rng.randf_range(art.position.x + art.size.x * 0.15, art.end.x - art.size.x * 0.15),
		_rng.randf_range(top, art.end.y - art.size.y * 0.05))
	return get_global_transform().affine_inverse() * global


func _boss_center() -> Vector2:
	return get_global_transform().affine_inverse() * _art_global().get_center()


func _art_global() -> Rect2:
	if _sprite == null or not is_instance_valid(_sprite):
		return Rect2(size * 0.5, Vector2.ONE)
	var rect := _sprite.art_rect()
	var xf := _sprite.get_global_transform()
	return Rect2(xf * rect.position, rect.size * xf.get_scale())


func _spawn(at: Vector2, radius: float, life: float) -> void:
	var i := _next
	_next = (_next + 1) % POOL
	_pos[i] = at
	_age[i] = 0.0
	_life[i] = life
	_radius[i] = radius
	_spin[i] = _rng.randf() * TAU


func _draw() -> void:
	if _wash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(WASH_COLOR, _wash))
	for i: int in POOL:
		if _life[i] <= 0.0:
			continue
		_draw_explosion(_pos[i], _radius[i], _age[i] / _life[i], _spin[i])
	var flash := flash_level()
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 1.0, 1.0, flash))


## One explosion at age share `u`: the core flashes and dies first, the fireball swells and
## fades, a shock ring runs outward, and embers fly off.
func _draw_explosion(at: Vector2, radius: float, u: float, spin: float) -> void:
	var fade := 1.0 - u
	var grow := 0.35 + 0.65 * sqrt(u)
	draw_circle(at, radius * grow, Color(FIRE_COLOR, 0.55 * fade * fade))
	draw_circle(at, radius * grow * 0.55, Color(FIRE_COLOR.lerp(CORE_COLOR, 0.5), 0.7 * fade * fade))
	var core := maxf(0.0, 1.0 - u * 2.2)
	if core > 0.0:
		draw_circle(at, radius * 0.4 * (0.6 + 0.4 * u), Color(CORE_COLOR, core))
	draw_arc(at, radius * (0.5 + 0.9 * u), 0.0, TAU, RING_POINTS, Color(RING_COLOR, 0.6 * fade), 6.0 * fade + 1.0, true)
	for e: int in EMBERS:
		var dir := Vector2.from_angle(spin + TAU * e / EMBERS)
		var reach := radius * (0.4 + 1.1 * sqrt(u)) * (0.75 + 0.25 * float(e % 3))
		draw_line(at + dir * reach * 0.7, at + dir * reach, Color(FIRE_COLOR, fade), 3.0 * fade + 1.0, true)
