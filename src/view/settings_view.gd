extends OverlayPanel
## Settings (ARCHITECTURE.md section 12): audio, accent scheme and glass density, motion and
## feedback, full screen, the Controls panel (opened on top), and run actions. Values live in the Settings autoload; this view only
## reads and sets them. In game it offers Main Menu, Art Gallery, and a guarded Reset Save; on
## the title screen, a guarded Erase Save. Keys: sliders step with left and right; each column
## is linked top to bottom; the swatch grid uses Godot's spatial focus search.

signal main_menu_requested
signal save_erased
signal backup_requested
signal controls_requested

const FRAME: Vector2 = Vector2(1280, 800)
const LABEL_WIDTH: float = 230.0
const NARROW_LABEL_WIDTH: float = 170.0
const NARROW_COLUMN_GAP: int = 20
const SWATCH_COLUMNS: int = 3
const NARROW_SWATCH_COLUMNS: int = 2
const STYLE_NAMES: PackedStringArray = ["WAIT", "ACTIVE", "TURN-BASED"]
const STYLE_TEXT: String = "COMBAT STYLE: %s"
const STYLE_TIP: String = "Manual command. Wait: the fight waits for each command. Active: enemies keep acting while you choose. Turn-based: nothing moves between turns."
const VALUE_WIDTH: float = 70.0
const SLIDER_STEP: float = 5.0
const COLUMN_GAP: int = 56
const SWATCH_PX: int = 22
const ARM_SECONDS: float = 4.0
const RESET_TEXT: String = "RESET SAVE"
const ERASE_TEXT: String = "ERASE SAVE"
const ARMED_TEXT: String = "PRESS AGAIN TO ERASE EVERYTHING"
const MAIN_MENU_TEXT: String = "SAVE AND EXIT TO MAIN MENU"
const CONTROLS_TEXT: String = "KEYBOARD AND CONTROLLER"
const TOGGLES: Array[Array] = [
	[&"heavy_hit_shake", "Screen shake on heavy hits"],
	[&"damage_numbers", "Floating damage numbers"],
	[&"reduce_motion", "Reduce motion"],
	[&"reduce_effects", "Reduce effects"],
	[&"haptics", "Vibration"],
	[&"fullscreen", "Full screen"],
]
const TOGGLE_TIPS: Dictionary[StringName, String] = {
	&"reduce_effects": "Lighter drawing for phones: menus without the blur, no weather, no blitz streaks.",
	&"haptics": "A short buzz on taps and on big moments (a boss falling, an ascension, an artifact).",
}

## True inside a run (battle scene); false on the title screen.
var in_game: bool = true

var _sliders: Dictionary[StringName, HSlider] = {}
var _values: Dictionary[StringName, Label] = {}
var _checks: Dictionary[StringName, CheckButton] = {}
var _swatches: Dictionary[StringName, Button] = {}
var _columns: BoxContainer
var _swatch_grid: GridContainer
var _slider_labels: Array[Label] = []
var _run_header: Label
var _main_menu: Button
var _gallery: Button
var _reset_note: Label
var _platform_note: Label
var _reset: Button
var _left_controls: Array[Control] = []
var _right_controls: Array[Control] = []
var _style_button: Button
var _armed: bool = false
var _arm_serial: int = 0


func title() -> String:
	return "SETTINGS"


func frame_size() -> Vector2:
	return FRAME


func build() -> void:
	var columns := flow_box(Flow.STACK_NARROW, COLUMN_GAP)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(columns)
	_columns = columns
	var left := _column(columns)
	var right := _column(columns)
	left.add_child(_header("AUDIO"))
	_slider_row(left, Settings.MUSIC_PCT, "Music")
	_slider_row(left, Settings.SFX_PCT, "Effects")
	_left_controls.assign([_sliders[Settings.MUSIC_PCT], _sliders[Settings.SFX_PCT]])
	left.add_child(_header("MOTION AND FEEDBACK"))
	for entry: Array in TOGGLES:
		var check := CheckButton.new()
		check.text = entry[1]
		check.tooltip_text = TOGGLE_TIPS.get(entry[0], "")
		check.toggled.connect(_on_toggled.bind(entry[0]))
		left.add_child(check)
		_checks[entry[0]] = check
		_left_controls.append(check)
	left.add_child(_header("CONTROLS"))
	var controls := Button.new()
	controls.text = CONTROLS_TEXT
	controls.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	controls.pressed.connect(func() -> void:
		Audio.play_sfx(&"click")
		controls_requested.emit())
	left.add_child(controls)
	_left_controls.append(controls)
	right.add_child(_header("ACCENT COLOR"))
	var grid := GridContainer.new()
	grid.columns = SWATCH_COLUMNS
	right.add_child(grid)
	_swatch_grid = grid
	var group := ButtonGroup.new()
	for id: StringName in UiTheme.scheme_ids():
		var swatch := Button.new()
		swatch.toggle_mode = true
		swatch.button_group = group
		swatch.text = String(id)
		swatch.icon = _dot(UiTheme.scheme_color(id))
		swatch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		swatch.pressed.connect(Settings.set_value.bind(Settings.SCHEME, id))
		swatch.pressed.connect(Audio.play_sfx.bind(&"click"))
		grid.add_child(swatch)
		_swatches[id] = swatch
	_slider_row(right, Settings.GLASS_PCT, "Glass density")
	# Where achievements live, and what the platform offers (nothing is claimed that is not there).
	left.add_child(_header("ACHIEVEMENTS AND CLOUD"))
	_platform_note = Label.new()
	_platform_note.name = "PlatformNote"
	_platform_note.theme_type_variation = &"Small"
	_platform_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_platform_note.text = "\n".join(PlatformServices.status_lines())
	left.add_child(_platform_note)
	_style_button = Button.new()
	_style_button.name = "CombatStyle"
	_style_button.tooltip_text = STYLE_TIP
	_style_button.pressed.connect(_on_style_pressed)
	right.add_child(_style_button)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(spacer)
	_run_header = _header("RUN")
	right.add_child(_run_header)
	_main_menu = Button.new()
	_main_menu.text = MAIN_MENU_TEXT
	_main_menu.pressed.connect(_on_main_menu)
	right.add_child(_main_menu)
	_gallery = Button.new()
	_gallery.text = GalleryLink.BUTTON_TEXT
	_gallery.tooltip_text = GalleryLink.BUTTON_TIP
	_gallery.pressed.connect(func() -> void:
		Audio.play_sfx(&"click")
		GalleryLink.open())
	right.add_child(_gallery)
	var backup := Button.new()
	backup.text = "BACKUP AND RESTORE"
	backup.pressed.connect(func() -> void:
		Audio.play_sfx(&"click")
		close()
		backup_requested.emit())
	right.add_child(backup)
	_reset_note = Label.new()
	_reset_note.theme_type_variation = &"Small"
	_reset_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reset_note.text = "Erasing removes your roster, gold, gear, and upgrades. Settings are kept."
	right.add_child(_reset_note)
	_reset = Button.new()
	_reset.pressed.connect(_on_reset_pressed)
	right.add_child(_reset)
	_right_controls.assign([_sliders[Settings.GLASS_PCT], _style_button, _main_menu, _gallery, backup, _reset])
	closed.connect(_disarm)
	UiTheme.applied.connect(_refresh_swatch_state)


## A phone held upright stacks the two columns, with narrower labels and two swatches a row.
func apply_layout() -> void:
	var narrow := Layout.narrow()
	_columns.add_theme_constant_override(&"separation", NARROW_COLUMN_GAP if narrow else COLUMN_GAP)
	_swatch_grid.columns = NARROW_SWATCH_COLUMNS if narrow else SWATCH_COLUMNS
	for label: Label in _slider_labels:
		label.custom_minimum_size = Vector2(NARROW_LABEL_WIDTH if narrow else LABEL_WIDTH, 0)
	if visible:
		_show_device_toggles()


## Reduce effects shows on the mobile layout, Vibration where the device can vibrate, and Full
## screen on desktop builds.
func _show_device_toggles() -> void:
	_checks[Settings.FULLSCREEN].visible = not OS.has_feature("web")
	_checks[Settings.REDUCE_EFFECTS].visible = Layout.mobile
	_checks[Settings.HAPTICS].visible = Layout.can_vibrate()
	UiNav.link_column(_left_controls, false)


func refresh() -> void:
	for key: StringName in _sliders:
		_sliders[key].set_value_no_signal(Settings.get_int(key))
		_values[key].text = "%d%%" % Settings.get_int(key)
	for key: StringName in _checks:
		_checks[key].set_pressed_no_signal(Settings.get_bool(key))
	_show_device_toggles()
	_refresh_swatch_state()
	_refresh_style()
	_run_header.text = "RUN" if in_game else "DATA"
	_main_menu.visible = in_game
	# The title screen has its own Art Gallery button.
	_gallery.visible = in_game
	var can_erase := in_game or SaveService.has_save()
	_reset_note.visible = can_erase
	_reset.visible = can_erase
	UiNav.link_column(_left_controls, false)
	UiNav.link_column(_right_controls, false)
	_disarm()


## The Achievements and Cloud lines (for tests).
func platform_text() -> String:
	return _platform_note.text


func is_armed() -> bool:
	return _armed


func reset_button() -> Button:
	return _reset


## Manual command's turn model: one button that steps Wait, Active, Turn-based.
func _on_style_pressed() -> void:
	Audio.play_sfx(&"click")
	Settings.set_value(Settings.COMBAT_STYLE, (Settings.get_int(Settings.COMBAT_STYLE) + 1) % STYLE_NAMES.size())
	_refresh_style()
	if Game.manual and Game.loop != null: # A fight under way takes the new style at once.
		Game.loop.set_manual(true, Settings.get_int(Settings.COMBAT_STYLE) == Settings.STYLE_ACTIVE)


func _refresh_style() -> void:
	_style_button.text = STYLE_TEXT % STYLE_NAMES[clampi(Settings.get_int(Settings.COMBAT_STYLE), 0, STYLE_NAMES.size() - 1)]


func _refresh_swatch_state() -> void:
	var current := StringName(str(Settings.get_value(Settings.SCHEME)))
	for id: StringName in _swatches:
		var unlocked := UiTheme.is_scheme_unlocked(id)
		_swatches[id].set_pressed_no_signal(id == current and unlocked)
		_swatches[id].disabled = not unlocked
		_swatches[id].tooltip_text = "" if unlocked else UiTheme.LOCKED_SCHEME_TIP


func _on_toggled(on: bool, key: StringName) -> void:
	Settings.set_value(key, on)
	Audio.play_sfx(&"click")


func _on_slider(value: float, key: StringName) -> void:
	Settings.set_value(key, int(value))
	_values[key].text = "%d%%" % int(value)
	if key != Settings.GLASS_PCT:
		Audio.play_sfx(&"click")


func _on_main_menu() -> void:
	Audio.play_sfx(&"click")
	close()
	main_menu_requested.emit()


func _on_reset_pressed() -> void:
	Audio.play_sfx(&"click")
	if not _armed:
		_armed = true
		_arm_serial += 1
		_reset.text = ARMED_TEXT
		_reset.add_theme_color_override(&"font_color", Palette.color(Palette.MAGENTA))
		var serial := _arm_serial
		get_tree().create_timer(ARM_SECONDS).timeout.connect(func() -> void:
			if _armed and serial == _arm_serial:
				_disarm())
		return
	_disarm()
	close()
	if in_game:
		Game.reset_run()
	else:
		SaveService.delete_save()
		save_erased.emit()


func _disarm() -> void:
	_armed = false
	_reset.text = RESET_TEXT if in_game else ERASE_TEXT
	_reset.remove_theme_color_override(&"font_color")


func _column(parent: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 12)
	parent.add_child(column)
	return column


func _header(text: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"SubHeader"
	label.text = text
	return label


func _slider_row(parent: Control, key: StringName, label_text: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(LABEL_WIDTH, 0)
	row.add_child(label)
	_slider_labels.append(label)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = IntMath.PERCENT
	slider.step = SLIDER_STEP
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(_on_slider.bind(key))
	row.add_child(slider)
	var value := Label.new()
	value.theme_type_variation = &"Small"
	value.custom_minimum_size = Vector2(VALUE_WIDTH, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	_sliders[key] = slider
	_values[key] = value


## A small filled circle in `color` (the scheme swatch icon).
func _dot(color: Color) -> ImageTexture:
	var img := Image.create_empty(SWATCH_PX, SWATCH_PX, false, Image.FORMAT_RGBA8)
	var c := SWATCH_PX * 0.5
	for y: int in SWATCH_PX:
		for x: int in SWATCH_PX:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(c, c))
			img.set_pixel(x, y, Color(color.r, color.g, color.b, clampf(c - 1.0 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)
