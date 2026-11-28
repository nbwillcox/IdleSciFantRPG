extends Node
## Responsive layout service (ARCHITECTURE.md section 12). Classifies the window once per
## resize and tells the views: phone or desktop layout, orientation, size class, and the safe
## area (notch, rounded corners, home indicator). Views read it and listen to `changed` instead
## of each measuring the window.
##
## Desktop keeps the project's 1920x1080 canvas. A phone or tablet gets a smaller logical canvas
## (its short side is always `compact_base` or `regular_base` logical pixels), so text and
## buttons come out large enough for thumbs, and each screen reflows for it. Sizes are theme
## tokens (theme.tres `Mobile` constants): on the narrowest phone (360 CSS px) `touch_min` is
## 48 CSS px and `font_min` 14.7.
##
## On the mobile layout it also: raises every theme font below `font_min`, grows every button
## and slider to `touch_min`, shows a control's tooltip on a long press (TouchTips), and gives
## a light haptic tick on button presses (web vibration API, behind the Haptics setting).
##
## Dev-only `--layout=mobile|desktop` (or `?layout=` on the web) forces a layout.

signal changed

enum SizeClass { COMPACT, REGULAR, LARGE }

const TOKENS: StringName = &"Mobile"
## A touch-first device (coarse pointer) is a phone under this short side, in CSS px...
const PHONE_MAX_CSS: float = 600.0
## ...and a tablet under this one.
const TOUCH_MAX_CSS: float = 1000.0
## With a mouse, only a window this small gets the phone layout (no laptop screen is).
const TINY_MAX_CSS: float = 500.0
const FORCE_ARG: String = "--layout="
const FORCE_MOBILE: String = "mobile"
const FORCE_DESKTOP: String = "desktop"
const META_MIN: StringName = &"layout_min"
## Vibration lengths, in ms.
const HAPTIC_TICK: int = 8
const HAPTIC_MEDIUM: int = 22
const HAPTIC_STRONG: int = 55
## A phone draws icons larger than the 32 px they are imported at: the mobile layout redraws
## them from their SVG at this scale.
const ICON_SCALE: float = 2.5
## One read of the page: CSS size, coarse pointer, safe-area insets (from the #safe-probe
## element's padding in web/shell.html), and the ?layout= override.
const PROBE_JS: String = """(function(){var p=document.getElementById('safe-probe');var s=p?getComputedStyle(p):null;
function px(k){return s?(parseFloat(s[k])||0):0}
var q='';try{q=new URLSearchParams(location.search).get('layout')||''}catch(e){}
return [window.innerWidth,window.innerHeight,(window.matchMedia&&matchMedia('(pointer: coarse)').matches)?1:0,
px('paddingLeft'),px('paddingTop'),px('paddingRight'),px('paddingBottom'),q].join(',')})()"""
const REDUCED_MOTION_JS: String = "(window.matchMedia&&matchMedia('(prefers-reduced-motion: reduce)').matches)?1:0"
const VIBRATE_CHECK_JS: String = "(typeof navigator.vibrate==='function')?1:0"

## True on the phone and tablet layout.
var mobile: bool = false
var portrait: bool = false
var size_class: SizeClass = SizeClass.LARGE
## Safe-area insets in logical pixels: x left, y top, z right, w bottom.
var insets: Vector4 = Vector4.ZERO
var tips: TouchTips

var _forced: String = ""
var _pinned: bool = false
var _busy: bool = false
var _desktop_base: Vector2i = Vector2i(1920, 1080)
var _signature: String = ""
var _font_backup: Array[Array] = []
var _vibrate_ok: bool = false
var _sharp: Dictionary[String, Texture2D] = {}
## Browsers refuse to vibrate before the player's first tap.
var _tapped: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_desktop_base = Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width", 1920)),
		int(ProjectSettings.get_setting("display/window/size/viewport_height", 1080)))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(FORCE_ARG):
			_forced = arg.trim_prefix(FORCE_ARG)
	var layer := CanvasLayer.new()
	layer.layer = TouchTips.LAYER
	add_child(layer)
	tips = TouchTips.new()
	layer.add_child(tips)
	if OS.has_feature("web"):
		_vibrate_ok = int(JavaScriptBridge.eval(VIBRATE_CHECK_JS)) == 1
	get_tree().node_added.connect(_on_node_added)
	get_tree().root.size_changed.connect(refresh)
	refresh()
	_first_run_defaults()


func _input(event: InputEvent) -> void:
	if not _tapped and (event is InputEventScreenTouch or event is InputEventMouseButton):
		_tapped = true
		set_process_input(false)


## Phone or desktop layout for a page of `css` size. `coarse` is a touch-first pointer;
## `forced` is "mobile", "desktop", or "". `auto` is false where only a forced layout applies
## (desktop builds).
static func classify(css: Vector2, coarse: bool, forced: String, auto: bool = true) -> Dictionary:
	var short := minf(css.x, css.y)
	var is_mobile := auto and short < (TOUCH_MAX_CSS if coarse else TINY_MAX_CSS)
	if forced == FORCE_MOBILE:
		is_mobile = true
	elif forced == FORCE_DESKTOP:
		is_mobile = false
	var cls := SizeClass.LARGE
	if is_mobile:
		cls = SizeClass.COMPACT if short < PHONE_MAX_CSS else SizeClass.REGULAR
	return {"mobile": is_mobile, "portrait": css.y > css.x, "size_class": cls}


## A Mobile theme token (theme.tres), in logical pixels.
static func token(id: StringName) -> int:
	return Palette.THEME.get_constant(id, TOKENS)


## The smallest side of anything tappable on the mobile layout (0 on desktop).
func touch_min() -> float:
	return float(token(&"touch_min")) if mobile else 0.0


## Primary actions on the mobile layout (0 on desktop).
func touch_primary() -> float:
	return float(token(&"touch_primary")) if mobile else 0.0


## `size`, raised to the mobile font floor on the mobile layout.
func font(size: int) -> int:
	return maxi(size, token(&"font_min")) if mobile else size


## Screen-edge padding on the mobile layout.
func margin() -> float:
	return float(token(&"margin"))


## A crisper copy of a UI icon for the mobile layout, which draws icons larger than their
## imported size: redrawn from its SVG text (IconSources) at ICON_SCALE. Desktop, and any
## texture that is not one of those icons, get `icon` itself.
func sharp_icon(icon: Texture2D) -> Texture2D:
	if not mobile or icon == null:
		return icon
	var file := icon.resource_path.get_file()
	if not IconSources.SVG.has(file):
		return icon
	if not _sharp.has(file):
		var made: Texture2D = icon
		var image := Image.new()
		if image.load_svg_from_string(IconSources.SVG[file], ICON_SCALE) == OK:
			made = ImageTexture.create_from_image(image)
		_sharp[file] = made
	return _sharp[file]


## True when the mobile layout is too narrow for side-by-side columns (any phone held upright,
## and a small or notched one on its side).
func narrow() -> bool:
	return mobile and safe_rect().size.x < float(token(&"narrow_max"))


## True on a phone or tablet held upright (the battle screen's dock-and-stack layout).
func upright() -> bool:
	return mobile and portrait


func viewport_size() -> Vector2:
	return get_tree().root.get_visible_rect().size


## The part of the canvas clear of notches, rounded corners, and the home indicator.
func safe_rect() -> Rect2:
	var view := viewport_size()
	return Rect2(insets.x, insets.y, view.x - insets.x - insets.z, view.y - insets.y - insets.w)


## Reads the window (and the page, on the web) and applies the layout. Runs on every resize.
func refresh() -> void:
	if _busy or _pinned:
		return
	var window := get_tree().root
	var css := Vector2(window.size)
	var coarse := false
	var css_insets := Vector4.ZERO
	var forced := _forced
	var web := OS.has_feature("web")
	if web:
		var parts := str(JavaScriptBridge.eval(PROBE_JS)).split(",")
		if parts.size() >= 8 and parts[0].to_float() > 0.0 and parts[1].to_float() > 0.0:
			css = Vector2(parts[0].to_float(), parts[1].to_float())
			coarse = parts[2] == "1"
			css_insets = Vector4(parts[3].to_float(), parts[4].to_float(), parts[5].to_float(), parts[6].to_float())
			if forced.is_empty():
				forced = parts[7]
	_apply(css, coarse, css_insets, forced, web, false)


## Test and preview hook: lays the game out as on a page of `css` CSS pixels, with the canvas
## pinned to that page's logical size (the headless window cannot be resized). `css_insets` is
## the safe area in CSS pixels. Undo with reset().
func simulate(css: Vector2, coarse: bool = true, css_insets: Vector4 = Vector4.ZERO, forced: String = "") -> void:
	_pinned = true
	_apply(css, coarse, css_insets, forced, true, true)


## Back to the real window (after simulate()).
func reset() -> void:
	_pinned = false
	var window := get_tree().root
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	_signature = ""
	refresh()


func _apply(css: Vector2, coarse: bool, css_insets: Vector4, forced: String, auto: bool, pin: bool) -> void:
	_busy = true
	var result := classify(css, coarse, forced, auto)
	var was_mobile := mobile
	mobile = result["mobile"]
	portrait = result["portrait"]
	size_class = result["size_class"]
	var base := _desktop_base
	var scale := minf(css.x / base.x, css.y / base.y)
	if mobile:
		var side := token(&"compact_base") if size_class == SizeClass.COMPACT else token(&"regular_base")
		base = Vector2i(side, side)
		scale = minf(css.x, css.y) / side
	var logical := css / maxf(scale, 0.0001)
	var window := get_tree().root
	if pin:
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		base = Vector2i(logical.round())
	if window.content_scale_size != base:
		window.content_scale_size = base
	insets = css_insets / maxf(scale, 0.0001) if mobile else Vector4.ZERO
	if mobile != was_mobile:
		_apply_font_floor()
		_refit_all(window)
	_busy = false
	var signature := "%s|%s|%d|%s|%s" % [mobile, portrait, size_class, logical.round(), insets.round()]
	if signature != _signature:
		_signature = signature
		changed.emit()


## First launch only: phones start with Reduce effects on, and a system-wide "reduce motion"
## preference starts Reduce motion on. Both stay the player's to change.
func _first_run_defaults() -> void:
	if not Settings.persist or Settings.had_file():
		return
	if mobile and size_class == SizeClass.COMPACT:
		Settings.set_value(Settings.REDUCE_EFFECTS, true)
	if OS.has_feature("web") and int(JavaScriptBridge.eval(REDUCED_MOTION_JS)) == 1:
		Settings.set_value(Settings.REDUCE_MOTION, true)


# --- Font floor ---------------------------------------------------------------------------

## On the mobile layout no theme font is smaller than font_min; desktop gets its sizes back.
func _apply_font_floor() -> void:
	var theme := Palette.THEME
	for entry: Array in _font_backup:
		theme.set_font_size(entry[1], entry[0], entry[2])
	_font_backup.clear()
	if not mobile:
		return
	var floor_px := token(&"font_min")
	for type: String in theme.get_font_size_type_list():
		for id: String in theme.get_font_size_list(type):
			var size := theme.get_font_size(id, type)
			if size < floor_px:
				_font_backup.append([type, id, size])
				theme.set_font_size(id, type, floor_px)


# --- Touch targets ------------------------------------------------------------------------

func _on_node_added(node: Node) -> void:
	if mobile and (node is BaseButton or node is Slider):
		# Deferred: after whoever made it has set its own minimum size. By id: a rebuilt list may
		# free the node before the frame ends.
		_fit_touch_later.call_deferred(node.get_instance_id())


## Sets a control's own minimum size (what it would have on desktop); the mobile layout still
## grows buttons and sliders to touch_min. Views use this for sizes that follow the layout.
func set_min(control: Control, size: Vector2) -> void:
	control.set_meta(META_MIN, size)
	if control is BaseButton or control is Slider:
		_fit_touch(control)
	else:
		control.custom_minimum_size = size


func _fit_touch_later(id: int) -> void:
	var control := instance_from_id(id) as Control
	if control != null and control.is_inside_tree():
		_fit_touch(control)


## Buttons are at least touch_min on both sides, sliders at least that tall. The control's own
## minimum size is kept in metadata, so desktop gets it back.
func _fit_touch(control: Control) -> void:
	if not is_instance_valid(control):
		return
	if not control.has_meta(META_MIN):
		control.set_meta(META_MIN, control.custom_minimum_size)
	var own: Vector2 = control.get_meta(META_MIN)
	var side := touch_min()
	if control is Slider:
		control.custom_minimum_size = Vector2(own.x, maxf(own.y, side))
		return
	control.custom_minimum_size = Vector2(maxf(own.x, side), maxf(own.y, side))
	var button := control as BaseButton
	if mobile and button != null and not button.pressed.is_connected(_on_button_pressed):
		button.pressed.connect(_on_button_pressed)


func _refit_all(node: Node) -> void:
	for child: Node in node.get_children():
		if child is BaseButton or child is Slider:
			_fit_touch(child)
		_refit_all(child)


func _on_button_pressed() -> void:
	haptic(HAPTIC_TICK)


# --- Haptics ------------------------------------------------------------------------------

## True where the device can vibrate (the Haptics setting only shows there).
func can_vibrate() -> bool:
	return _vibrate_ok


## A short vibration, when the device supports it and the Haptics setting is on.
func haptic(ms: int) -> void:
	if not _vibrate_ok or not _tapped or not Settings.get_bool(Settings.HAPTICS):
		return
	JavaScriptBridge.eval("navigator.vibrate(%d)" % ms)
