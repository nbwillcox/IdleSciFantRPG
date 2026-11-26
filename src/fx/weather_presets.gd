class_name WeatherPresets
extends RefCounted
## CPUParticles2D settings per weather type. Counts are capped by weather_max_particles.

const STREAK_SIZE: Vector2i = Vector2i(2, 18)
const DOT_SIZE: Vector2i = Vector2i(6, 6)
const PUFF_SIZE: Vector2i = Vector2i(64, 64)

static var _textures: Dictionary[StringName, Texture2D] = {}


## Returns {} for clear weather.
static func for_weather(weather: int, cap: int) -> Dictionary:
	match weather:
		DefEnums.Weather.RAIN:
			return {"amount": mini(cap, 180), "lifetime": 0.9, "texture": &"streak", "color": Palette.TEXT_2, "alpha": 0.45,
				"direction": Vector2(0.15, 1.0), "spread": 3.0, "speed": Vector2(900, 1150), "scale": Vector2(1.0, 1.4)}
		DefEnums.Weather.SNOW:
			return {"amount": mini(cap, 140), "lifetime": 11.0, "texture": &"dot", "color": Palette.TEXT, "alpha": 0.8,
				"direction": Vector2(0.1, 1.0), "spread": 25.0, "speed": Vector2(60, 120), "scale": Vector2(0.6, 1.2)}
		DefEnums.Weather.ASH:
			return {"amount": mini(cap, 120), "lifetime": 13.0, "texture": &"dot", "color": Palette.AMBER, "alpha": 0.7,
				"direction": Vector2(0.4, 1.0), "spread": 40.0, "speed": Vector2(40, 90), "scale": Vector2(0.4, 0.9)}
		DefEnums.Weather.FOG:
			return {"amount": mini(cap, 36), "lifetime": 18.0, "texture": &"puff", "color": Palette.TEXT_2, "alpha": 0.07,
				"direction": Vector2(1.0, 0.3), "spread": 15.0, "speed": Vector2(25, 50), "scale": Vector2(6.0, 10.0)}
		DefEnums.Weather.ION_STORM:
			return {"amount": mini(cap, 160), "lifetime": 0.7, "texture": &"streak", "color": Palette.CYAN, "alpha": 0.6,
				"direction": Vector2(0.45, 1.0), "spread": 6.0, "speed": Vector2(1100, 1400), "scale": Vector2(1.0, 1.6)}
	return {}


static func apply(p: CPUParticles2D, preset: Dictionary) -> void:
	p.amount = preset["amount"]
	p.lifetime = preset["lifetime"]
	p.preprocess = preset["lifetime"]
	p.texture = _texture(preset["texture"])
	var color := Palette.color(preset["color"])
	color.a = preset["alpha"]
	p.color = color
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.direction = preset["direction"]
	p.spread = preset["spread"]
	p.gravity = Vector2.ZERO
	var speed: Vector2 = preset["speed"]
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	var scale: Vector2 = preset["scale"]
	p.scale_amount_min = scale.x
	p.scale_amount_max = scale.y
	p.particle_flag_align_y = preset["texture"] == &"streak"
	p.local_coords = false


static func _texture(kind: StringName) -> Texture2D:
	if _textures.has(kind):
		return _textures[kind]
	var size: Vector2i = STREAK_SIZE if kind == &"streak" else (DOT_SIZE if kind == &"dot" else PUFF_SIZE)
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var center := Vector2(size) * 0.5
	for y: int in size.y:
		for x: int in size.x:
			var d := (Vector2(x, y) + Vector2(0.5, 0.5) - center) / center
			var a := 1.0 if kind == &"streak" else clampf(1.0 - d.length(), 0.0, 1.0)
			image.set_pixel(x, y, Color(1, 1, 1, a))
	var texture := ImageTexture.create_from_image(image)
	_textures[kind] = texture
	return texture
