class_name RiftTear
extends Control
## A tear in the air over the battlefield while a Rift Incursion is open: a jagged violet seam
## with a pale core, breathing slowly. Drawn in code; under reduce motion it holds still.

const POINTS: int = 9
const JAG: float = 0.32 ## How far the seam wanders, as a share of the width.
const GLOW_WIDTHS: PackedFloat32Array = [26.0, 14.0, 6.0]
const GLOW_ALPHAS: PackedFloat32Array = [0.12, 0.3, 0.75]
const CORE_WIDTH: float = 2.5
const PULSE_HZ: float = 0.45
const PULSE_DEPTH: float = 0.35
const SEED: int = 7

var _seam: PackedVector2Array = PackedVector2Array()
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_build)
	_build()


func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	_seam = PackedVector2Array()
	for index: int in POINTS:
		var along := float(index) / float(POINTS - 1)
		var sway := 0.0 if index == 0 or index == POINTS - 1 else rng.randf_range(-JAG, JAG)
		_seam.append(Vector2(size.x * (0.5 + sway), size.y * along))
	queue_redraw()


func _process(delta: float) -> void:
	if not visible or Settings.get_bool(Settings.REDUCE_MOTION):
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	if _seam.size() < 2:
		return
	var breath := 1.0 - PULSE_DEPTH * (0.5 + 0.5 * sin(_time * TAU * PULSE_HZ))
	var violet := Palette.color(Palette.RIFT_VIOLET)
	for index: int in GLOW_WIDTHS.size():
		var glow := violet
		glow.a = GLOW_ALPHAS[index] * breath
		draw_polyline(_seam, glow, GLOW_WIDTHS[index], true)
	var core := Color(1.0, 0.95, 1.0, 0.9 * breath)
	draw_polyline(_seam, core, CORE_WIDTH, true)
