extends Node
## Applies display settings to the shared theme (ARCHITECTURE.md section 12): the accent scheme,
## glass density, reduced motion, and full screen. theme.tres is generated with CYAN as the
## accent; picking another scheme recolors every theme color and StyleBoxFlat that uses the
## current accent (alpha kept), so menus, bars, and Palette.color(CYAN) all follow.
## Also owns the shared glass material and the accent-drawn toggle and slider icons.

signal applied

const GLASS_SHADER: Shader = preload("res://src/fx/glass.gdshader")
const GLASS_SOLID_SHADER: Shader = preload("res://src/fx/glass_solid.gdshader")
const SCHEME_TYPE: StringName = &"Scheme"
const SKIP_TYPES: Array[StringName] = [&"Scheme", &"Rarity", &"Rift"]
## Menu order for the accent swatches (default first); ids must exist as Scheme colors.
const SCHEME_ORDER: Array[StringName] = [&"CYAN", &"AZURE", &"VIOLET", &"EMERALD", &"ICE", &"VOID", &"EMBER", &"ABYSS", &"AURORA", &"DUSK", &"TIDE"]
## Schemes a save has to earn (GameState.cosmetics): three on the rift reward track, three from
## a weekly season's top threshold.
const EARNED_SCHEMES: Array[StringName] = [&"VOID", &"EMBER", &"ABYSS", &"AURORA", &"DUSK", &"TIDE"]
const LOCKED_SCHEME_TIP: String = "Unlocks in MODES: on the rift reward track, or by a season's top score."
const RGB_EPSILON: float = 0.003
const TOGGLE_SIZE: Vector2i = Vector2i(56, 30)
const GRABBER_SIZE: int = 24
## The mobile layout draws the toggle and the slider grabber this much larger.
const MOBILE_ICON_SCALE: float = 1.5
const OFF_ALPHA: float = 0.45
const GLOW_ALPHA: float = 0.35
const MOTION_SWEEP: float = 1.0

var glass_material: ShaderMaterial
## Glass without a screen read, for always-visible bars. WebGL only blurs the first screen
## copy in a frame correctly, so at most one frosted panel should be on screen at a time.
var glass_solid_material: ShaderMaterial
var white_texture: ImageTexture
## The accent currently baked into the theme.
var accent: Color
var _icons_mobile: bool = false


func _ready() -> void:
	var white := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	white_texture = ImageTexture.create_from_image(white)
	glass_material = ShaderMaterial.new()
	glass_material.shader = GLASS_SHADER
	glass_material.set_shader_parameter(&"tint", Palette.color(Palette.INK))
	glass_solid_material = ShaderMaterial.new()
	glass_solid_material.shader = GLASS_SOLID_SHADER
	glass_solid_material.set_shader_parameter(&"tint", Palette.color(Palette.INK))
	accent = Palette.THEME.get_color(Palette.CYAN, Palette.PALETTE_TYPE)
	apply()
	_apply_window()
	Settings.changed.connect(_on_settings_changed)
	Layout.changed.connect(_on_layout_changed)


## The toggle and grabber icons follow the layout (larger for thumbs).
func _on_layout_changed() -> void:
	if Layout.mobile != _icons_mobile:
		_build_icons()
		Palette.THEME.emit_changed()


## Scheme ids in menu order (Scheme colors in theme.tres).
func scheme_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in SCHEME_ORDER:
		if Palette.THEME.has_color(id, SCHEME_TYPE):
			out.append(id)
	for id: String in Palette.THEME.get_color_list(SCHEME_TYPE):
		if not out.has(StringName(id)):
			out.append(StringName(id))
	return out


## Whether the player may use a scheme: the built-in ones always, an earned one once the run
## in play has unlocked it.
func is_scheme_unlocked(id: StringName) -> bool:
	return not EARNED_SCHEMES.has(id) or (Game.state != null and Game.state.cosmetics.has(id))


func scheme_color(id: StringName) -> Color:
	return Palette.THEME.get_color(id, SCHEME_TYPE)


## Applies the scheme, glass density, and motion settings from Settings.
func apply() -> void:
	var id := StringName(str(Settings.get_value(Settings.SCHEME)))
	if not Palette.THEME.has_color(id, SCHEME_TYPE) or not is_scheme_unlocked(id):
		id = Data.balance.default_scheme # A locked pick is kept in Settings and shown once it is earned.
	_recolor(scheme_color(id))
	for mat: ShaderMaterial in [glass_material, glass_solid_material]:
		mat.set_shader_parameter(&"accent", accent)
		mat.set_shader_parameter(&"density", Settings.get_int(Settings.GLASS_PCT) / float(IntMath.PERCENT))
		mat.set_shader_parameter(&"sweep", 0.0 if Settings.get_bool(Settings.REDUCE_MOTION) else MOTION_SWEEP)
	_build_icons()
	Palette.THEME.emit_changed()
	applied.emit()


func _on_settings_changed(key: StringName) -> void:
	if key in [Settings.SCHEME, Settings.GLASS_PCT, Settings.REDUCE_MOTION]:
		apply()
	elif key == Settings.FULLSCREEN:
		_apply_window()


func _apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if Settings.get_bool(Settings.FULLSCREEN) else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want and (want == DisplayServer.WINDOW_MODE_FULLSCREEN or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN):
		DisplayServer.window_set_mode(want)


## Swaps the current accent for `target` everywhere in the theme, keeping each alpha.
func _recolor(target: Color) -> void:
	var theme := Palette.THEME
	var from := accent
	var seen: Dictionary[StyleBox, bool] = {}
	for type: String in theme.get_type_list():
		if StringName(type) in SKIP_TYPES:
			continue
		for key: String in theme.get_color_list(type):
			var col := theme.get_color(key, type)
			if _same_rgb(col, from):
				theme.set_color(key, type, _with_alpha(target, col.a))
		for key: String in theme.get_stylebox_list(type):
			var box := theme.get_stylebox(key, type) as StyleBoxFlat
			if box == null or seen.has(box):
				continue
			seen[box] = true
			if _same_rgb(box.bg_color, from):
				box.bg_color = _with_alpha(target, box.bg_color.a)
			if _same_rgb(box.border_color, from):
				box.border_color = _with_alpha(target, box.border_color.a)
			if _same_rgb(box.shadow_color, from):
				box.shadow_color = _with_alpha(target, box.shadow_color.a)
	accent = Color(target.r, target.g, target.b, 1.0)


## Toggle and slider-grabber icons, drawn in the accent so they follow the scheme.
func _build_icons() -> void:
	var theme := Palette.THEME
	_icons_mobile = Layout.mobile
	var on := _toggle(true)
	var off := _toggle(false)
	for key: String in ["checked", "checked_mirrored"]:
		theme.set_icon(key, &"CheckButton", on)
	for key: String in ["unchecked", "unchecked_mirrored", "checked_disabled", "unchecked_disabled"]:
		theme.set_icon(key, &"CheckButton", off)
	theme.set_icon(&"grabber", &"HSlider", _grabber(false))
	theme.set_icon(&"grabber_highlight", &"HSlider", _grabber(true))
	theme.set_icon(&"grabber_disabled", &"HSlider", _grabber(false))


func _toggle(on: bool) -> ImageTexture:
	var k := MOBILE_ICON_SCALE if _icons_mobile else 1.0
	var toggle := Vector2i(Vector2(TOGGLE_SIZE) * k)
	var img := Image.create_empty(toggle.x, toggle.y, false, Image.FORMAT_RGBA8)
	var r := toggle.y * 0.5
	var knob_r := r - 5.0 * k
	var knob_x := toggle.x - r if on else r
	var track := _with_alpha(accent, 0.9) if on else _with_alpha(Palette.color(Palette.TEXT_2), 0.0)
	var rim := accent if on else _with_alpha(Palette.color(Palette.TEXT_2), OFF_ALPHA)
	var knob := Palette.color(Palette.INK) if on else _with_alpha(Palette.color(Palette.TEXT_2), 0.8)
	for y: int in toggle.y:
		for x: int in toggle.x:
			var p := Vector2(x + 0.5, y + 0.5)
			var cx := clampf(p.x, r, toggle.x - r)
			var d_pill := p.distance_to(Vector2(cx, r)) - (r - 1.0)
			var d_knob := p.distance_to(Vector2(knob_x, r)) - knob_r
			var col := Color(0, 0, 0, 0)
			col = _over(col, track, clampf(0.5 - d_pill, 0.0, 1.0))
			col = _over(col, rim, clampf(0.5 - absf(d_pill + 0.75), 0.0, 1.0))
			col = _over(col, knob, clampf(0.5 - d_knob, 0.0, 1.0))
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _grabber(hot: bool) -> ImageTexture:
	var k := MOBILE_ICON_SCALE if _icons_mobile else 1.0
	var grabber := int(GRABBER_SIZE * k)
	var img := Image.create_empty(grabber, grabber, false, Image.FORMAT_RGBA8)
	var c := grabber * 0.5
	var core := (6.0 if hot else 5.0) * k
	for y: int in grabber:
		for x: int in grabber:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(c, c))
			var col := _with_alpha(accent, GLOW_ALPHA * clampf(1.0 - d / c, 0.0, 1.0) * (1.6 if hot else 1.0))
			col = _over(col, accent, clampf(core + 0.5 - d, 0.0, 1.0))
			col = _over(col, Color.WHITE, clampf(core * 0.45 + 0.5 - d, 0.0, 1.0))
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _over(dst: Color, src: Color, coverage: float) -> Color:
	var a := src.a * coverage
	var out_a := a + dst.a * (1.0 - a)
	if out_a <= 0.0:
		return Color(0, 0, 0, 0)
	var rgb := (Color(src.r, src.g, src.b) * a + Color(dst.r, dst.g, dst.b) * dst.a * (1.0 - a)) / out_a
	return Color(rgb.r, rgb.g, rgb.b, out_a)


static func _same_rgb(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < RGB_EPSILON and absf(a.g - b.g) < RGB_EPSILON and absf(a.b - b.b) < RGB_EPSILON


static func _with_alpha(col: Color, alpha: float) -> Color:
	return Color(col.r, col.g, col.b, alpha)
