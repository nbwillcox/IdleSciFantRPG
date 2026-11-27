extends Control
## Title screen (ARCHITECTURE.md section 12): nothing runs until the player picks. Continue
## loads the save; New Game shows four random starters; Settings works here too; Art Gallery
## opens the gallery page in the browser; Quit on desktop.
## The menu is a UiNav scope: keys start on Continue (or New Game) and wrap top to bottom.
## The backdrop is a random environment plate, and its music family plays.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const SETTINGS_SCENE: PackedScene = preload("res://src/scenes/settings.tscn")
const BACKUP_SCENE: PackedScene = preload("res://src/scenes/backup.tscn")
const CONTROLS_SCENE: PackedScene = preload("res://src/scenes/controls.tscn")
const CREDITS_SCENE: PackedScene = preload("res://src/scenes/credits.tscn")
const HOLO_TEXT: Shader = preload("res://src/fx/holo_text.gdshader")
const GAME_KICKER: String = "IDLE"
const GAME_TITLE: String = "SCIFI RPG"
const GAME_TAGLINE: String = "AN ENDLESS RIFT ROGUELITE"
const FOOTER: String = "v%s  ·  ALL RIGHTS RESERVED"
const FOOTER_MARGIN: int = 36
const MENU_LEFT: float = 132.0
const MENU_WIDTH: float = 560.0
const LOGO_GAP: int = 64
const MENU_PADDING: int = 22
const ARM_SECONDS: float = 4.0
const NEW_TEXT: String = "NEW GAME"
const NEW_ARMED_TEXT: String = "ERASE RUN AND START OVER?"

var _backdrop: TitleBackdrop
var _continue: Button
var _continue_detail: Label
var _new: Button
var _gallery: Button
var _quit: Button
var _settings: OverlayPanel
var _credits: OverlayPanel
var _panels: Array[OverlayPanel] = []
var _starters: StarterSelect
var _menu: Control
var _menu_buttons: Array[Control] = []
var _logo: Control
var _footer: Label
var _new_armed: bool = false
var _arm_serial: int = 0
var _seed: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := Panel.new()
	background.theme_type_variation = &"BackgroundPanel"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_backdrop = TitleBackdrop.new()
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)
	var env := _random_env()
	if env != null:
		_backdrop.plate = env.plate
		Audio.play_family(env.music_family)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override(&"separation", LOGO_GAP)
	add_child(stack)
	_build_logo(stack)
	_build_menu(stack)
	# Logo and menu sit as one block, centered vertically on the left, at any aspect ratio.
	stack.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, int(MENU_LEFT) - MENU_PADDING)
	stack.grow_vertical = Control.GROW_DIRECTION_BOTH
	var footer := Label.new()
	_footer = footer
	footer.theme_type_variation = &"Small"
	footer.text = FOOTER % str(ProjectSettings.get_setting("application/config/version", ""))
	footer.modulate.a = 0.6
	add_child(footer)
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, FOOTER_MARGIN)
	_starters = StarterSelect.new()
	add_child(_starters)
	_starters.chosen.connect(_on_starter_chosen)
	_starters.back.connect(_show_menu)
	_settings = SETTINGS_SCENE.instantiate()
	add_child(_settings)
	_settings.set(&"in_game", false)
	_settings.connect(&"save_erased", _refresh_menu)
	var backup: OverlayPanel = BACKUP_SCENE.instantiate()
	add_child(backup)
	_settings.connect(&"backup_requested", backup.open)
	backup.connect(&"restored", _refresh_menu)
	_credits = CREDITS_SCENE.instantiate()
	add_child(_credits)
	var controls: OverlayPanel = CONTROLS_SCENE.instantiate()
	add_child(controls)
	_settings.connect(&"controls_requested", controls.open)
	# The title menu hides while a menu panel is open (Controls opens on top of Settings).
	_panels.assign([_settings, backup, _credits, controls])
	for panel: OverlayPanel in _panels:
		panel.visibility_changed.connect(_on_panel_visibility.bind(panel))
	_refresh_menu()
	UiNav.enter(_menu)
	_fade_in()
	# Dev-only previews: --title=starters or --title=settings.
	match Game.dev_arg("--title="):
		"starters":
			_on_new_game()
			if _new_armed:
				_on_new_game()
		"settings":
			_on_settings()


func _build_logo(parent: Control) -> void:
	var pad := MarginContainer.new()
	pad.add_theme_constant_override(&"margin_left", MENU_PADDING)
	parent.add_child(pad)
	var logo := VBoxContainer.new()
	_logo = pad
	logo.add_theme_constant_override(&"separation", 0)
	pad.add_child(logo)
	var kicker := Label.new()
	kicker.theme_type_variation = &"CapsLabel"
	kicker.text = GAME_KICKER
	kicker.add_theme_font_size_override(&"font_size", 30)
	logo.add_child(kicker)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = GAME_TITLE
	var holo := ShaderMaterial.new()
	holo.shader = HOLO_TEXT
	title.material = holo
	logo.add_child(title)
	UiTheme.applied.connect(_tint_logo.bind(holo))
	_tint_logo(holo)
	var rule := HoloRule.new()
	rule.custom_minimum_size = Vector2(MENU_WIDTH, 2)
	logo.add_child(rule)
	var tagline := Label.new()
	tagline.theme_type_variation = &"SubHeader"
	tagline.text = GAME_TAGLINE
	logo.add_child(tagline)


func _tint_logo(holo: ShaderMaterial) -> void:
	holo.set_shader_parameter(&"accent", Palette.color(Palette.CYAN))
	holo.set_shader_parameter(&"sweep", 0.0 if Settings.get_bool(Settings.REDUCE_MOTION) else 1.0)


func _build_menu(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"GlassPad"
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(panel)
	_menu = panel
	GlassPanel.attach(panel).bleed = MENU_PADDING
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(MENU_WIDTH, 0)
	column.add_theme_constant_override(&"separation", 4)
	panel.add_child(column)
	_continue = _menu_button(column, "CONTINUE", _on_continue)
	_continue_detail = Label.new()
	_continue_detail.theme_type_variation = &"Small"
	_continue_detail.add_theme_constant_override(&"margin_left", 30)
	var detail_row := MarginContainer.new()
	detail_row.add_theme_constant_override(&"margin_left", 31)
	detail_row.add_theme_constant_override(&"margin_bottom", 8)
	detail_row.add_child(_continue_detail)
	column.add_child(detail_row)
	_new = _menu_button(column, NEW_TEXT, _on_new_game)
	_menu_button(column, "SETTINGS", _on_settings)
	_gallery = _menu_button(column, GalleryLink.BUTTON_TEXT, _on_gallery)
	_gallery.tooltip_text = GalleryLink.BUTTON_TIP
	_menu_button(column, "CREDITS", func() -> void: _credits.open())
	_quit = _menu_button(column, "QUIT", get_tree().quit)
	_quit.visible = not OS.has_feature("web")


func _menu_button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"TitleButton"
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(Audio.play_sfx.bind(&"click"))
	button.pressed.connect(action)
	parent.add_child(button)
	_menu_buttons.append(button)
	return button


func _refresh_menu() -> void:
	var data := SaveService.load_save()
	_continue.visible = not data.is_empty()
	_continue_detail.get_parent().visible = not data.is_empty()
	if not data.is_empty():
		var roster: Array = data.get("roster", [])
		_continue_detail.text = "Stage %d  ·  Level %d  ·  %d operative%s%s" % [
			int(data.get("stage", 1)), int(data.get("level", 1)), roster.size(), "" if roster.size() == 1 else "s",
			("  ·  Ascension %d" % int(data["ascensions"])) if int(data.get("ascensions", 0)) > 0 else ""]
	UiNav.link_column(_menu_buttons)
	_disarm_new()


func _on_continue() -> void:
	get_tree().change_scene_to_file(BATTLE_SCENE)


func _on_new_game() -> void:
	if SaveService.has_save() and not _new_armed:
		_new_armed = true
		_arm_serial += 1
		_new.text = NEW_ARMED_TEXT
		_new.add_theme_color_override(&"font_color", Palette.color(Palette.MAGENTA))
		var serial := _arm_serial
		get_tree().create_timer(ARM_SECONDS).timeout.connect(func() -> void:
			if _new_armed and serial == _arm_serial:
				_disarm_new())
		return
	_disarm_new()
	_seed = randi()
	# Starters first: they note New Game as their opener before the menu hides.
	_starters.show_choices(Game.starter_choices(_seed))
	_set_title_visible(false)


func _disarm_new() -> void:
	_new_armed = false
	_new.text = NEW_TEXT
	_new.remove_theme_color_override(&"font_color")


func _on_settings() -> void:
	_settings.open()


func _on_gallery() -> void:
	GalleryLink.open()


func _on_panel_visibility(panel: OverlayPanel) -> void:
	if panel.visible:
		_set_title_visible(false)
	elif not _starters.visible and not _panels.any(func(other: OverlayPanel) -> bool: return other.visible):
		_set_title_visible(true)


func _show_menu() -> void:
	_set_title_visible(true)


func _set_title_visible(on: bool) -> void:
	_menu.visible = on
	_logo.visible = on
	_footer.visible = on


func _on_starter_chosen(def_id: StringName) -> void:
	Game.begin_new_run(def_id, _seed)
	get_tree().change_scene_to_file(BATTLE_SCENE)


func _random_env() -> EnvironmentDef:
	var with_plates: Array[EnvironmentDef] = []
	for def: EnvironmentDef in Data.catalog.environments:
		if def.plate != null:
			with_plates.append(def)
	return with_plates.pick_random() if not with_plates.is_empty() else null


func _fade_in() -> void:
	if Settings.get_bool(Settings.REDUCE_MOTION):
		return
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE)
