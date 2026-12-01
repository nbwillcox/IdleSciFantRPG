class_name PlateLayer
extends Control
## One background plate. Draws the environment's plate texture, or until the art pass a
## placeholder: a sky gradient toward the environment's accent color and a hard skyline.

const SKY_MIX: float = 0.35
const HORIZON: float = 0.62
const SKYLINE_COLUMNS: int = 18
const LIGHT_COUNT: int = 40
const LIGHT_SIZE: Vector2 = Vector2(6, 10)
const LIGHT_ALPHA: float = 0.55
const SILHOUETTE_MIX: float = 0.12
## Painted plates are dimmed so the units in front stay readable.
const PLATE_BRIGHTNESS: Color = Color(0.5, 0.5, 0.55, 1.0)

var env: EnvironmentDef
var override: Texture2D ## Drawn in place of the environment's plate while set (the far side of a rift).


func show_env(def: EnvironmentDef) -> void:
	env = def
	queue_redraw()


func _draw() -> void:
	if override != null:
		draw_texture_rect(override, _cover_rect(override.get_size()), false, PLATE_BRIGHTNESS)
		return
	if env == null:
		return
	if env.plate != null:
		draw_texture_rect(env.plate, _cover_rect(env.plate.get_size()), false, PLATE_BRIGHTNESS)
		return
	var ink := Palette.color(Palette.INK)
	var accent := Palette.color(env.accent_token)
	var top := ink
	var bottom := ink.lerp(accent, SKY_MIX)
	draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(0, size.y)]),
		PackedColorArray([top, top, bottom, bottom]))
	var rng := RandomNumberGenerator.new()
	rng.seed = String(env.id).hash()
	var silhouette := ink.lerp(accent, SILHOUETTE_MIX)
	var base_y := size.y * HORIZON
	var column_w := size.x / SKYLINE_COLUMNS
	for i: int in SKYLINE_COLUMNS + 1:
		var x := i * column_w
		var h := rng.randf_range(0.08, 0.32) * size.y
		draw_colored_polygon(_shape(env.skyline, x, column_w, base_y, h, rng), silhouette)
	draw_rect(Rect2(0, base_y, size.x, size.y - base_y), silhouette)
	var light := accent
	light.a = LIGHT_ALPHA
	for _i: int in LIGHT_COUNT:
		var p := Vector2(rng.randf() * size.x, base_y - rng.randf() * size.y * 0.25)
		draw_rect(Rect2(p, LIGHT_SIZE), light)


## Scales the plate to cover the whole control (aspect kept), centered.
func _cover_rect(tex_size: Vector2) -> Rect2:
	var fit := maxf(size.x / tex_size.x, size.y / tex_size.y)
	var draw_size := tex_size * fit
	return Rect2((size - draw_size) * 0.5, draw_size)


func _shape(style: DefEnums.Skyline, x: float, w: float, base_y: float, h: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	match style:
		DefEnums.Skyline.CRYSTALS:
			return PackedVector2Array([Vector2(x, base_y), Vector2(x + w * rng.randf_range(0.3, 0.7), base_y - h), Vector2(x + w, base_y)])
		DefEnums.Skyline.STACKS:
			var stack_w := w * 0.35
			return PackedVector2Array([Vector2(x, base_y), Vector2(x, base_y - h * 0.4), Vector2(x + stack_w, base_y - h * 0.4),
				Vector2(x + stack_w, base_y - h), Vector2(x + stack_w * 2.0, base_y - h), Vector2(x + stack_w * 2.0, base_y - h * 0.4),
				Vector2(x + w, base_y - h * 0.4), Vector2(x + w, base_y)])
		DefEnums.Skyline.DOMES:
			var pts := PackedVector2Array([Vector2(x, base_y)])
			for k: int in 9:
				var a := PI * float(k) / 8.0
				pts.append(Vector2(x + w * 0.5 - cos(a) * w * 0.5, base_y - sin(a) * h * 0.6))
			pts.append(Vector2(x + w, base_y))
			return pts
	return PackedVector2Array([Vector2(x, base_y), Vector2(x, base_y - h), Vector2(x + w * 0.8, base_y - h),
		Vector2(x + w * 0.8, base_y - h * 0.6), Vector2(x + w, base_y - h * 0.6), Vector2(x + w, base_y)])
