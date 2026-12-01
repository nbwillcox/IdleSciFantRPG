class_name EnvBackdrop
extends Control
## Background behind the battle: two PlateLayers for the 2.5 s crossfade, a time-of-day tint,
## and CPUParticles2D weather with capped counts. Listens to Events.env_changed only.

const TINT_MIX: Dictionary[int, float] = {
	DefEnums.TimeOfDay.DAWN: 0.25, DefEnums.TimeOfDay.DAY: 0.0,
	DefEnums.TimeOfDay.DUSK: 0.3, DefEnums.TimeOfDay.NIGHT: 0.2,
}
const NIGHT_DIM: float = 0.65
const STORM_FLASH_ALPHA: float = 0.12
const STORM_FLASH_SECONDS: float = 0.25
const STORM_GAP_MIN: float = 3.0
const STORM_GAP_MAX: float = 7.0
const LABEL_MARGIN: Vector2 = Vector2(40, 112)
const MS_PER_SECOND: float = 1000.0

var _plates: Control
var _front: PlateLayer
var _back: PlateLayer
var _weather: CPUParticles2D
var _flash: ColorRect
var _label: Label
var _storm_wait: float = 0.0
var _flash_left: float = 0.0
var _storming: bool = false
var _weather_kind: int = DefEnums.Weather.CLEAR


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plates = Control.new()
	_plates.set_anchors_preset(Control.PRESET_FULL_RECT)
	_plates.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plates)
	_back = _make_layer()
	_front = _make_layer()
	var vignette := Vignette.new()
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(vignette)
	_weather = CPUParticles2D.new()
	add_child(_weather)
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Palette.color(Palette.CYAN)
	_flash.modulate.a = 0.0
	add_child(_flash)
	_label = Label.new()
	_label.theme_type_variation = &"Small"
	_label.position = LABEL_MARGIN
	add_child(_label)
	Events.env_changed.connect(_on_env_changed)
	resized.connect(_layout_weather)
	Settings.changed.connect(_on_setting_changed)


## The environment line (name, time of day, weather): where the layout wants it, or hidden.
func place_label(at: Vector2, shown: bool) -> void:
	_label.position = at
	_label.visible = shown


func _on_setting_changed(key: StringName) -> void:
	if key == Settings.REDUCE_EFFECTS:
		_apply_weather(_weather_kind)


func _on_env_changed(env_id: StringName, time_of_day: int, weather: int) -> void:
	var def: EnvironmentDef = null
	for candidate: EnvironmentDef in Data.catalog.environments:
		if candidate.id == env_id:
			def = candidate
	if def == null:
		return
	var swap := _back
	_back = _front
	_front = swap
	_plates.move_child(_front, -1)
	_front.show_env(def)
	_front.modulate = _tint(time_of_day)
	var target_alpha := _front.modulate.a
	_front.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_front, "modulate:a", target_alpha, Data.balance.env_crossfade_ms / MS_PER_SECOND)
	_apply_weather(weather)
	_label.text = "%s  ·  %s  ·  %s%s" % [def.display_name, _enum_text(DefEnums.TimeOfDay, time_of_day),
		_enum_text(DefEnums.Weather, weather), "" if def.plate != null else "  (placeholder plate)"]


func _tint(time_of_day: int) -> Color:
	var white := Palette.color(Palette.TEXT)
	match time_of_day:
		DefEnums.TimeOfDay.DAWN:
			return white.lerp(Palette.color(Palette.AMBER), TINT_MIX[time_of_day])
		DefEnums.TimeOfDay.DUSK:
			return white.lerp(Palette.color(Palette.MAGENTA), TINT_MIX[time_of_day])
		DefEnums.TimeOfDay.NIGHT:
			var night := white.lerp(Palette.color(Palette.CYAN), TINT_MIX[time_of_day]) * NIGHT_DIM
			night.a = 1.0
			return night
	return white


## Reduce effects drops the weather particles (the storm's flashes stay).
func _apply_weather(weather: int) -> void:
	_weather_kind = weather
	_storming = weather == DefEnums.Weather.ION_STORM
	_storm_wait = STORM_GAP_MIN
	var preset := WeatherPresets.for_weather(weather, Data.balance.weather_max_particles)
	_weather.emitting = false
	if preset.is_empty() or Settings.get_bool(Settings.REDUCE_EFFECTS):
		return
	WeatherPresets.apply(_weather, preset)
	_layout_weather()
	_weather.restart()
	_weather.emitting = true


func _layout_weather() -> void:
	_weather.position = Vector2(size.x * 0.5, 0.0)
	_weather.emission_rect_extents = Vector2(size.x * 0.6, 1.0)


func _process(delta: float) -> void:
	if not _storming and _flash_left <= 0.0:
		return
	if _flash_left > 0.0:
		_flash_left -= delta
		_flash.modulate.a = STORM_FLASH_ALPHA * maxf(_flash_left, 0.0) / STORM_FLASH_SECONDS
		return
	_storm_wait -= delta
	if _storm_wait <= 0.0:
		_flash_left = STORM_FLASH_SECONDS
		_storm_wait = randf_range(STORM_GAP_MIN, STORM_GAP_MAX)


## Shows `plate` in place of the environment (null: the environment again). A rift run has a
## sky of its own; the rotation underneath goes on untouched.
func show_override(plate: Texture2D) -> void:
	for layer: PlateLayer in [_front, _back]:
		if layer != null and layer.override != plate:
			layer.override = plate
			layer.queue_redraw()


func override_plate() -> Texture2D:
	return _front.override if _front != null else null


func _make_layer() -> PlateLayer:
	var layer := PlateLayer.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plates.add_child(layer)
	return layer


static func _enum_text(enum_dict: Dictionary, value: int) -> String:
	return str(enum_dict.find_key(value)).replace("_", " ").capitalize()
