class_name HitSparkPool
extends FxPool
## Hit sparks shaped by the attacker (ARCHITECTURE.md section 12), matching its sound, built from
## soft additive light (FxDraw). A gun hit flashes a white-hot core with an anamorphic flare, a
## glint, a shock ring, and ricochet sparks thrown back toward the shooter. A melee hit sweeps a
## tapered blade of light across the target with a white edge, a contact flash, and sparks flung
## along the cut. A spell blooms into a turning hexagram sigil with a light shaft and spiraling
## motes. A boss slam adds a heavy double shockwave, long rays, and falling sparks. A shield soak
## flashes a hexagon shell; a fall (KO) bursts into rings and rising shards. Color says who
## struck: the accent for the party, magenta for enemies (a fall takes the fallen side's color).
## Bigger targets get bigger sparks (`size`).

enum Kind { SHOT, SLASH, SPELL, SLAM, GUARD, KO }

## Life in seconds, by Kind.
const LIFE: Array[float] = [0.32, 0.38, 0.55, 0.6, 0.38, 0.7]
const JITTER_PX: float = 14.0
## Melee: the blade's arc (half its chord, and how far it bows up), how fast it is drawn, and
## when its tail starts to follow.
const SLASH_CHORD: float = 140.0
const SLASH_BOW: float = 46.0
const SLASH_WIDTH: float = 34.0
const SLASH_ECHO_PX: float = 20.0 ## The afterimage runs this far inside the blade...
const SLASH_ECHO_DELAY: float = 0.05 ## ...this far behind (share of life)...
const SLASH_ECHO_ALPHA: float = 0.45 ## ...this bright.
const SLASH_SEGMENTS: int = 14
const SLASH_DRAW_SHARE: float = 0.24
const SLASH_TAIL_START: float = 0.16
const SLASH_ANGLE_MIN: float = 0.3 ## Radians below level the cut runs (a downward diagonal).
const SLASH_ANGLE_MAX: float = 0.85
const SLASH_RISING_SHARE: float = 0.3 ## Of cuts that rise instead.
const SPELL_MOTES: int = 10

var _white := Color.WHITE


## A spark of `kind` centered on `at` (this control's coordinates). `enemy_side` = magenta (an
## enemy struck, or an enemy fell); `size` scales it (1 = a regular unit).
func spawn(kind: Kind, at: Vector2, enemy_side: bool, size: float = 1.0) -> void:
	var jitter := Vector2(_rng.randf_range(-JITTER_PX, JITTER_PX), _rng.randf_range(-JITTER_PX, JITTER_PX))
	var tint := Palette.color(Palette.MAGENTA if enemy_side else Palette.CYAN)
	var facing := PI if enemy_side else 0.0 ## The way the blow travels: the party strikes rightward.
	var angle := _rng.randf() * TAU
	if kind == Kind.SHOT:
		angle = facing
	elif kind == Kind.SLASH:
		angle = _rng.randf_range(SLASH_ANGLE_MIN, SLASH_ANGLE_MAX)
		if _rng.randf() < SLASH_RISING_SHARE:
			angle = -angle
		if enemy_side:
			angle = PI - angle
	_start(kind, at + jitter, at, tint, size, angle)


func _life(kind_id: int) -> float:
	return LIFE[kind_id]


func _draw() -> void:
	_white = Palette.color(Palette.TEXT)
	super._draw()


func _draw_effect(i: int, kind_id: int, u: float) -> void:
	match kind_id:
		Kind.SHOT:
			_draw_shot(i, u)
		Kind.SLASH:
			_draw_slash(i, u)
		Kind.SPELL:
			_draw_spell(i, u)
		Kind.SLAM:
			_draw_slam(i, u)
		Kind.GUARD:
			_draw_guard(i, u)
		Kind.KO:
			_draw_ko(i, u)


## Gun hit: a white-hot core, an anamorphic flare, a diagonal glint, a quick shock ring, and
## ricochet sparks thrown back toward the shooter.
func _draw_shot(i: int, u: float) -> void:
	var at := _pos[i]
	var s := _size[i]
	var tint := _tint[i]
	var f := 1.0 - u
	var grow := FxDraw.ease_out(u)
	FxDraw.glow(self, at, 130.0 * s * (0.75 + 0.25 * u), FxDraw.fade(tint, 0.75 * f * f))
	FxDraw.glow(self, at, 64.0 * s * (1.0 - 0.5 * u), FxDraw.fade(_white, f * f))
	FxDraw.flare(self, at, 0.0, 440.0 * s * (0.55 + 0.45 * grow), 16.0 * s * f + 2.0, FxDraw.fade(tint, f * f))
	FxDraw.flare(self, at, 0.0, 230.0 * s * (0.5 + 0.5 * grow), 5.0 * s, FxDraw.fade(_white, f * f))
	FxDraw.glint(self, at, 120.0 * s * (0.4 + 0.6 * grow), 6.0 * s, PI * 0.25, FxDraw.fade(_white, 0.8 * f * f))
	FxDraw.ring(self, at, s * (20.0 + 80.0 * grow), FxDraw.fade(tint, 0.55 * f * f), 1.0, true)
	_sparks(i, u, at, 12, _angle[i] + PI, 1.2, 180.0 * s, 90.0 * s, 5.0 * s, _white, tint)


## Melee hit: a tapered blade of light drawn quickly along a bowed arc through the target, its tail
## following, with a soft glow, a white cutting edge, a contact flash, and sparks along the cut.
func _draw_slash(i: int, u: float) -> void:
	var at := _pos[i]
	var s := _size[i]
	var tint := _tint[i]
	var cut := Vector2.from_angle(_angle[i])
	var bow := cut.orthogonal()
	if bow.y > 0.0:
		bow = -bow ## The arc bows upward.
	var chord := SLASH_CHORD * s
	var sag := SLASH_BOW * s
	var radius := (chord * chord + sag * sag) / (2.0 * sag)
	var center := at - bow * (radius - sag * 0.5)
	var mid := bow.angle()
	var half_sweep := asin(clampf(chord / radius, 0.0, 1.0))
	var sweep_sign := signf(bow.cross(cut)) if bow.cross(cut) != 0.0 else 1.0
	var head := minf(1.0, u / SLASH_DRAW_SHARE)
	var tail := pow(clampf((u - SLASH_TAIL_START) / (1.0 - SLASH_TAIL_START), 0.0, 1.0), 0.8)
	var life_fade := 1.0 - clampf((u - 0.55) / 0.45, 0.0, 1.0)
	var width := SLASH_WIDTH * s
	# An afterimage trails just inside the blade, then the blade itself.
	var echo_head := minf(1.0, maxf(0.0, u - SLASH_ECHO_DELAY) / SLASH_DRAW_SHARE)
	_blade(center, radius - SLASH_ECHO_PX * s, mid, half_sweep, sweep_sign, tail, echo_head, width * 0.55,
		FxDraw.fade(tint, SLASH_ECHO_ALPHA * life_fade), FxDraw.fade(_white, SLASH_ECHO_ALPHA * life_fade))
	_blade(center, radius, mid, half_sweep, sweep_sign, tail, head, width, FxDraw.fade(tint, life_fade), FxDraw.fade(_white, life_fade))
	var contact := clampf(1.0 - absf(u - SLASH_DRAW_SHARE * 0.5) / 0.22, 0.0, 1.0)
	if contact > 0.0:
		FxDraw.glow(self, at, 96.0 * s, FxDraw.fade(_white, 0.85 * contact))
		FxDraw.glint(self, at, 240.0 * s * contact, 6.0 * s, _angle[i], FxDraw.fade(_white, 0.9 * contact))
	FxDraw.glow(self, at, 130.0 * s, FxDraw.fade(tint, 0.45 * (1.0 - u)))
	if u > SLASH_DRAW_SHARE * 0.4:
		var su := (u - SLASH_DRAW_SHARE * 0.4) / (1.0 - SLASH_DRAW_SHARE * 0.4)
		_sparks(i, su, at, 11, _angle[i], 0.55, 190.0 * s, 130.0 * s, 5.0 * s, _white, tint)


## A tapered blade of light along the slash arc from `tail` to `head` (0..1 along it): a wide glow,
## a solid body, and a white edge along its outside, brighter toward the leading end.
func _blade(center: Vector2, radius: float, mid: float, half_sweep: float, sweep_sign: float,
		tail: float, head: float, width: float, tint: Color, edge: Color) -> void:
	if head <= tail or tint.a <= FxDraw.MIN_ALPHA:
		return
	var prev_t := tail
	var prev := _slash_point(center, radius, mid, half_sweep, sweep_sign, prev_t)
	for k: int in SLASH_SEGMENTS:
		var t := lerpf(tail, head, float(k + 1) / SLASH_SEGMENTS)
		var point := _slash_point(center, radius, mid, half_sweep, sweep_sign, t)
		var w0 := width * pow(sin(PI * prev_t), 0.7)
		var w1 := width * pow(sin(PI * t), 0.7)
		var lead0 := 0.35 + 0.65 * (prev_t - tail) / maxf(head - tail, 0.001)
		var lead1 := 0.35 + 0.65 * (t - tail) / maxf(head - tail, 0.001)
		var n0 := (prev - center).normalized()
		var n1 := (point - center).normalized()
		FxDraw.strip(self, prev + n0 * w0 * 1.5, prev - n0 * w0 * 1.5, point + n1 * w1 * 1.5, point - n1 * w1 * 1.5,
			FxDraw.fade(tint, 0.5 * lead0), FxDraw.fade(tint, 0.5 * lead1))
		FxDraw.strip(self, prev + n0 * w0 * 0.5, prev - n0 * w0 * 0.5, point + n1 * w1 * 0.5, point - n1 * w1 * 0.5,
			FxDraw.fade(tint, lead0), FxDraw.fade(tint, lead1), true)
		var e0 := prev + n0 * w0 * 0.24
		var e1 := point + n1 * w1 * 0.24
		FxDraw.strip(self, e0 + n0 * w0 * 0.17, e0 - n0 * w0 * 0.17, e1 + n1 * w1 * 0.17, e1 - n1 * w1 * 0.17,
			FxDraw.fade(edge, lead0), FxDraw.fade(edge, lead1), true)
		prev = point
		prev_t = t


## A point `t` (0..1) along the slash arc.
static func _slash_point(center: Vector2, radius: float, mid: float, half_sweep: float, sweep_sign: float, t: float) -> Vector2:
	return center + Vector2.from_angle(mid + sweep_sign * half_sweep * (2.0 * t - 1.0)) * radius


## Spell hit: a bloom with a white core, a shaft of light, a shock ring, a hexagram sigil turning
## as it grows, and motes spiraling outward.
func _draw_spell(i: int, u: float) -> void:
	var at := _pos[i]
	var s := _size[i]
	var tint := _tint[i]
	var f := 1.0 - u
	var grow := FxDraw.ease_out(u)
	FxDraw.glow(self, at, 140.0 * s * (0.5 + 0.5 * grow), FxDraw.fade(tint, 0.75 * f * f))
	FxDraw.glow(self, at, 62.0 * s * (1.0 - 0.6 * u), FxDraw.fade(_white, f * f))
	FxDraw.beam(self, at, Vector2.UP, 340.0 * s * (0.5 + 0.5 * grow), 56.0 * s, 16.0 * s, FxDraw.fade(tint, 0.7 * f * f))
	FxDraw.beam(self, at, Vector2.DOWN, 140.0 * s * (0.5 + 0.5 * grow), 56.0 * s, 16.0 * s, FxDraw.fade(tint, 0.4 * f * f))
	FxDraw.ring(self, at, s * (30.0 + 120.0 * grow), FxDraw.fade(tint, 0.6 * f * f))
	var spin := _angle[i] + u * 1.8
	var radius := 64.0 * s * (0.7 + 0.35 * grow)
	var line := FxDraw.fade(tint.lerp(_white, 0.45), f)
	FxDraw.polygon(self, at, 3, radius, spin, 2.5, line)
	FxDraw.polygon(self, at, 3, radius, PI - spin, 2.5, line)
	draw_arc(at, radius * 1.1, 0.0, TAU, 48, FxDraw.fade(line, 0.8), 2.0, true)
	for m: int in SPELL_MOTES:
		var k := _spark_speed[i * SPARKS + m]
		var angle := _angle[i] + TAU * m / SPELL_MOTES + u * (2.0 + 2.0 * k)
		var mote := at + Vector2.from_angle(angle) * s * (26.0 + 110.0 * k * sqrt(u))
		var color := _white.lerp(tint, u)
		color.a = (0.75 + 0.25 * sin(u * 30.0 + m)) * f
		FxDraw.glow(self, mote, 15.0 * s * (1.0 - 0.4 * u), color)


## Boss blow: a big white core, a wide halo, a double shockwave, six long rays, a level flare,
## and heavy sparks falling away.
func _draw_slam(i: int, u: float) -> void:
	var at := _pos[i]
	var s := _size[i]
	var tint := _tint[i]
	var f := 1.0 - u
	var grow := FxDraw.ease_out(u)
	FxDraw.glow(self, at, 240.0 * s * (0.6 + 0.4 * grow), FxDraw.fade(tint, 0.6 * f * f))
	FxDraw.glow(self, at, 96.0 * s * (1.0 - 0.5 * u), FxDraw.fade(_white, f * f * f))
	FxDraw.ring(self, at, s * (40.0 + 280.0 * grow), FxDraw.fade(tint, 0.8 * f * f))
	var late := clampf((u - 0.12) / 0.88, 0.0, 1.0)
	if late > 0.0:
		FxDraw.ring(self, at, s * (30.0 + 200.0 * FxDraw.ease_out(late)), FxDraw.fade(_white, 0.45 * (1.0 - late) * (1.0 - late)))
	for r: int in 6:
		var dir := Vector2.from_angle(_angle[i] + TAU * r / 6.0)
		var reach := 230.0 * s * (0.35 + 0.65 * sqrt(u)) * (0.7 + 0.3 * float(r % 2))
		FxDraw.streak(self, at + dir * reach * 0.15, at + dir * reach, 10.0 * s * f + 2.0, FxDraw.fade(tint, 0.9 * f * f))
	FxDraw.flare(self, at, 0.0, 420.0 * s * (0.5 + 0.5 * grow), 10.0 * s * f + 1.0, FxDraw.fade(tint, 0.7 * f * f))
	_sparks(i, u, at, 16, -PI * 0.5, PI, 260.0 * s, 240.0 * s, 4.5 * s, _white, tint)


## Shield soak: a hexagon shell flashes around the struck point, with honeycomb spokes, a ripple,
## and a few deflected sparks.
func _draw_guard(i: int, u: float) -> void:
	var at := _pos[i]
	var s := _size[i]
	var tint := _tint[i]
	var f := 1.0 - u
	var radius := 66.0 * s * (0.85 + 0.25 * FxDraw.ease_out(u))
	FxDraw.glow(self, at, 92.0 * s, FxDraw.fade(tint, 0.38 * f))
	FxDraw.polygon(self, at, 6, radius, PI / 6.0, 3.0, FxDraw.fade(_white, f))
	FxDraw.polygon(self, at, 6, radius * 0.5, PI / 6.0, 1.5, FxDraw.fade(tint, 0.6 * f))
	for k: int in 6:
		var corner := Vector2.from_angle(PI / 6.0 + TAU * k / 6.0)
		draw_line(at + corner * radius * 0.5, at + corner * radius, FxDraw.fade(tint, 0.45 * f), 1.5, true)
	FxDraw.ring(self, at, s * (40.0 + 70.0 * FxDraw.ease_out(u)), FxDraw.fade(_white, 0.5 * f * f))
	_sparks(i, u, at, 6, _angle[i], PI, 90.0 * s, 40.0 * s, 2.5 * s, _white, tint)


## A fall: a white flash, a colored halo, two rings, sparks, and shards of light drifting up as
## the unit breaks apart.
func _draw_ko(i: int, u: float) -> void:
	var at := _pos[i]
	var s := _size[i]
	var tint := _tint[i]
	var f := 1.0 - u
	var grow := FxDraw.ease_out(u)
	FxDraw.glow(self, at, 140.0 * s, FxDraw.fade(_white, 0.75 * maxf(0.0, 1.0 - u * 3.0)))
	FxDraw.glow(self, at, 180.0 * s * (0.6 + 0.4 * grow), FxDraw.fade(tint, 0.5 * f * f))
	FxDraw.ring(self, at, s * (40.0 + 200.0 * grow), FxDraw.fade(tint, 0.85 * f * f))
	FxDraw.ring(self, at, s * (20.0 + 140.0 * grow), FxDraw.fade(_white, 0.5 * f * f * f))
	_sparks(i, u, at, 11, -PI * 0.5, PI, 210.0 * s, 60.0 * s, 3.5 * s, _white, tint)
	for b: int in 5:
		var slot := i * SPARKS + 11 + b
		var k := _spark_speed[slot]
		var shard := at + Vector2(_spark_turn[slot] * 70.0 * s, 30.0 * s - 170.0 * s * k * grow)
		var half := Vector2(0.0, 24.0 * s * k)
		FxDraw.streak(self, shard - half, shard + half, 5.0 * s, FxDraw.fade(tint.lerp(_white, 0.4), 0.9 * f))
