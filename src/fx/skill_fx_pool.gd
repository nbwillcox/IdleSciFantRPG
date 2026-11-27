class_name SkillFxPool
extends FxPool
## Skill and status effects (ARCHITECTURE.md section 12), from soft additive light (FxDraw): a
## unit using a skill lights a turning sigil at its feet with a pillar rising from it; an enrage
## flares red with rising flames and a shockwave; a heal blooms lime with a cross glint and
## motes climbing; a shield draws a hexagon barrier whose light sweeps up; a level-up raises a
## pillar of light with climbing rings and golden motes; a summoned enemy steps out of a rift
## portal; gold glints where it falls. Color: the accent for the party, magenta for enemies.

enum Kind { CAST, ENRAGE, HEAL, SHIELD, LEVEL_UP, PORTAL, COIN }

## Life in seconds, by Kind.
const LIFE: Array[float] = [0.75, 0.9, 0.9, 0.8, 1.15, 0.9, 0.65]
const POOL: int = 24
const GROUND_FLAT: float = 0.28 ## Height over width of a ring lying on the ground.
const ENRAGE_RED: Color = Color(1.0, 0.12, 0.08)
const ENRAGE_MIX: float = 0.5
const COIN_GLINTS: int = 6
const PORTAL_MOTES: int = 12

var _white := Color.WHITE
var _amber := Color.WHITE


## An effect of `kind` on a unit whose art is centered on `at` and stands on `feet` (this
## control's coordinates). `enemy_side` = magenta; `size` scales it (1 = a regular unit).
func spawn(kind: Kind, at: Vector2, feet: Vector2, enemy_side: bool, size: float = 1.0) -> void:
	var tint := Palette.color(Palette.MAGENTA if enemy_side else Palette.CYAN)
	match kind:
		Kind.HEAL:
			tint = Palette.color(Palette.LIME)
		Kind.COIN:
			tint = Palette.color(Palette.AMBER)
		Kind.ENRAGE:
			tint = Palette.color(Palette.MAGENTA).lerp(ENRAGE_RED, ENRAGE_MIX)
	_start(kind, at, feet, tint, size, _rng.randf() * TAU)


func _life(kind_id: int) -> float:
	return LIFE[kind_id]


func _draw() -> void:
	_white = Palette.color(Palette.TEXT)
	_amber = Palette.color(Palette.AMBER)
	super._draw()


func _draw_effect(i: int, kind_id: int, u: float) -> void:
	match kind_id:
		Kind.CAST:
			_draw_cast(i, u)
		Kind.ENRAGE:
			_draw_enrage(i, u)
		Kind.HEAL:
			_draw_heal(i, u)
		Kind.SHIELD:
			_draw_shield(i, u)
		Kind.LEVEL_UP:
			_draw_level_up(i, u)
		Kind.PORTAL:
			_draw_portal(i, u)
		Kind.COIN:
			_draw_coin(i, u)


## Fades in fast and out slowly over the effect's life.
static func _in_out(u: float, rise: float) -> float:
	return minf(1.0, u * rise) * (1.0 - u)


## A skill: a hexagram sigil turning on the ground in a ring of light, a pillar rising from it,
## motes lifting, and a quick flash on the user.
func _draw_cast(i: int, u: float) -> void:
	var s := _size[i]
	var tint := _tint[i]
	var feet := _aux[i]
	var a := _in_out(u, 8.0)
	var grow := FxDraw.ease_out(u * 1.6)
	var radius := 76.0 * s * (0.55 + 0.45 * grow)
	var spin := _angle[i] + u * 1.4
	var line := FxDraw.fade(tint.lerp(_white, 0.3), 0.95 * a)
	FxDraw.glow(self, feet, radius * 1.5, FxDraw.fade(tint, 0.45 * a), GROUND_FLAT)
	FxDraw.ring(self, feet, radius * 1.12, FxDraw.fade(tint, 0.9 * a), GROUND_FLAT)
	FxDraw.polygon(self, feet, 3, radius, spin, 2.0, line, GROUND_FLAT)
	FxDraw.polygon(self, feet, 3, radius, spin + PI, 2.0, line, GROUND_FLAT)
	FxDraw.beam(self, feet, Vector2.UP, 300.0 * s * (0.4 + 0.6 * grow), radius * 1.5, radius * 0.9, FxDraw.fade(tint, 0.55 * a))
	FxDraw.beam(self, feet, Vector2.UP, 220.0 * s * (0.4 + 0.6 * grow), radius * 0.5, radius * 0.2, FxDraw.fade(_white, 0.35 * a))
	_motes(i, u, feet, 10, radius * 1.6, 240.0 * s, 10.0 * s, _white, tint)
	FxDraw.glow(self, _pos[i], 90.0 * s, FxDraw.fade(_white, 0.45 * maxf(0.0, 1.0 - u * 4.0)))


## Enrage: a pulsing red flare-up, a shockwave and a ground ring, and flames rising off the body.
func _draw_enrage(i: int, u: float) -> void:
	var at := _pos[i]
	var s := _size[i]
	var tint := _tint[i]
	var f := 1.0 - u
	var grow := FxDraw.ease_out(u)
	var pulse := 0.75 + 0.25 * sin(u * TAU * 3.0)
	FxDraw.glow(self, at, 190.0 * s * (0.7 + 0.3 * grow), FxDraw.fade(tint, 0.6 * pulse * f))
	FxDraw.glow(self, at, 70.0 * s, FxDraw.fade(_white, 0.6 * maxf(0.0, 1.0 - u * 3.0)))
	FxDraw.ring(self, at, s * (50.0 + 230.0 * grow), FxDraw.fade(tint, 0.85 * f * f))
	FxDraw.ring(self, _aux[i], s * (40.0 + 160.0 * grow), FxDraw.fade(tint, 0.7 * f), GROUND_FLAT)
	_sparks(i, u, _aux[i], 16, -PI * 0.5, 0.75, 280.0 * s, -60.0 * s, 6.0 * s, _amber, tint)


## A heal: a lime bloom, a ground ring, a cross glint, and motes of light climbing the body.
func _draw_heal(i: int, u: float) -> void:
	var at := _pos[i]
	var s := _size[i]
	var tint := _tint[i]
	var a := _in_out(u, 6.0)
	FxDraw.glow(self, at, 130.0 * s * (0.85 + 0.15 * sin(u * PI)), FxDraw.fade(tint, 0.55 * a))
	FxDraw.ring(self, _aux[i], s * (36.0 + 70.0 * FxDraw.ease_out(u)), FxDraw.fade(tint, 0.8 * (1.0 - u)), GROUND_FLAT)
	var glint := maxf(0.0, 1.0 - u * 2.2)
	FxDraw.glint(self, at, 120.0 * s * FxDraw.ease_out(u * 3.0), 5.0 * s, PI * 0.5, FxDraw.fade(_white, 0.85 * glint))
	_motes(i, u, _aux[i], 14, 130.0 * s, 250.0 * s, 12.0 * s, _white, tint)


## A shield: a hexagon barrier snaps around the unit, with soft edges, a honeycomb inside, and a
## band of light sweeping up across it.
func _draw_shield(i: int, u: float) -> void:
	var at := _pos[i]
	var s := _size[i]
	var tint := _tint[i]
	var a := minf(1.0, u * 10.0) * (1.0 - clampf((u - 0.5) / 0.5, 0.0, 1.0))
	var radius := 118.0 * s * (0.75 + 0.25 * FxDraw.ease_out(u * 3.0))
	var shell := tint.lerp(_white, 0.5)
	FxDraw.glow(self, at, radius * 1.15, FxDraw.fade(tint, 0.22 * a))
	var prev := at + Vector2.from_angle(PI / 6.0) * radius
	for k: int in 6:
		var next := at + Vector2.from_angle(PI / 6.0 + TAU * (k + 1) / 6.0) * radius
		FxDraw.streak(self, prev, next, 14.0 * s, FxDraw.fade(tint, 0.55 * a))
		draw_line(prev, next, FxDraw.fade(shell, 0.95 * a), 2.0, true)
		prev = next
	var cell := radius * 0.28
	FxDraw.polygon(self, at, 6, cell, PI / 6.0, 1.5, FxDraw.fade(tint, 0.5 * a))
	for k: int in 6:
		var center := at + Vector2.from_angle(TAU * k / 6.0) * cell * sqrt(3.0)
		FxDraw.polygon(self, center, 6, cell, PI / 6.0, 1.5, FxDraw.fade(tint, 0.35 * a))
	var sweep := clampf(u * 1.8, 0.0, 1.0)
	var band := Vector2(at.x, at.y + radius * (0.85 - 1.7 * sweep))
	FxDraw.flare(self, band, 0.0, radius * 1.7, 12.0 * s, FxDraw.fade(_white, 0.6 * sin(PI * sweep)))


## A level-up: a pillar of light from the feet, rings climbing it, golden motes, and a flash.
func _draw_level_up(i: int, u: float) -> void:
	var s := _size[i]
	var tint := _tint[i]
	var feet := _aux[i]
	var a := _in_out(u, 10.0)
	var grow := FxDraw.ease_out(u * 2.0)
	FxDraw.beam(self, feet, Vector2.UP, 560.0 * s * grow, 120.0 * s, 70.0 * s, FxDraw.fade(tint, 0.65 * a))
	FxDraw.beam(self, feet, Vector2.UP, 480.0 * s * grow, 44.0 * s, 20.0 * s, FxDraw.fade(_white, 0.6 * a))
	FxDraw.glow(self, feet, 110.0 * s, FxDraw.fade(tint, 0.5 * a), GROUND_FLAT)
	for k: int in 3:
		var ru := clampf((u - k * 0.16) / 0.6, 0.0, 1.0)
		if ru <= 0.0 or ru >= 1.0:
			continue
		var y := feet.y - 260.0 * s * FxDraw.ease_out(ru)
		FxDraw.ring(self, Vector2(feet.x, y), s * (80.0 - 30.0 * ru), FxDraw.fade(tint.lerp(_white, 0.4), 0.9 * (1.0 - ru)), GROUND_FLAT)
	_motes(i, u, feet, 16, 150.0 * s, 340.0 * s, 11.0 * s, _white, _amber)
	FxDraw.glow(self, _pos[i], 150.0 * s, FxDraw.fade(_white, 0.5 * maxf(0.0, 1.0 - u * 3.0)))


## A summon: a rift opens as a tall ring of light with motes swirling into it, flashes as the
## enemy steps through, and closes.
func _draw_portal(i: int, u: float) -> void:
	var at := _pos[i]
	var s := _size[i]
	var tint := _tint[i]
	var open := FxDraw.ease_out(u * 2.5) * (1.0 - clampf((u - 0.7) / 0.3, 0.0, 1.0))
	var rx := 70.0 * s * open
	var ry := 150.0 * s * open
	if rx > 0.5:
		FxDraw.glow(self, at, rx * 1.4, FxDraw.fade(tint, 0.45 * open), ry / rx)
		FxDraw.ring(self, at, rx, FxDraw.fade(tint, 0.95 * open), ry / rx)
		FxDraw.ring(self, at, rx * 0.8, FxDraw.fade(_white, 0.5 * open), ry / rx)
	FxDraw.glow(self, at, 130.0 * s, FxDraw.fade(_white, 0.7 * exp(-pow((u - 0.35) / 0.1, 2.0))))
	for m: int in PORTAL_MOTES:
		var k := _spark_speed[i * SPARKS + m]
		var angle := TAU * m / PORTAL_MOTES + u * (5.0 + 3.0 * k)
		var shrink := 1.25 - 0.7 * u
		var mote := at + Vector2(cos(angle) * rx * shrink, sin(angle) * ry * shrink)
		FxDraw.glow(self, mote, 9.0 * s, FxDraw.fade(_white.lerp(tint, 0.5), 0.8 * open))


## Gold: amber glints popping up where an enemy fell.
func _draw_coin(i: int, u: float) -> void:
	var at := _pos[i]
	var s := _size[i]
	var tint := _tint[i]
	for g: int in COIN_GLINTS:
		var gu := (u - g * 0.07) / 0.55
		if gu <= 0.0 or gu >= 1.0:
			continue
		var slot := i * SPARKS + g
		var k := _spark_speed[slot]
		var glint := at + Vector2(_spark_turn[slot] * 60.0 * s, 20.0 * s - 70.0 * s * FxDraw.ease_out(gu))
		var a := sin(PI * gu)
		FxDraw.glint(self, glint, 34.0 * s * (0.6 + 0.4 * k), 3.0 * s, PI * 0.25 * k, FxDraw.fade(tint.lerp(_white, 0.35), a))
		FxDraw.glow(self, glint, 10.0 * s, FxDraw.fade(tint, 0.8 * a))
