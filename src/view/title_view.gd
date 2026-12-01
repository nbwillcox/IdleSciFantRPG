extends Control
## Title screen (ARCHITECTURE.md section 12): nothing runs until the player picks. Continue
## loads the save; New Game shows four random starters; Settings works here too; Art Gallery
## opens the gallery page in the browser; Quit on desktop.
## The menu is a UiNav scope: keys start on Continue (or New Game) and wrap top to bottom.
## The backdrop is a random environment plate, and its music family plays.

const SAVE_RECOVERED: String = "Your save could not be read, so the last good copy (%s) was loaded instead. The unreadable file was kept as %s."
const SAVE_RECOVERED_TEMP: String = "The last save was cut short while it was being written. The complete copy it left was loaded."
const SAVE_CORRUPT: String = "Your save could not be read, and no good copy of it was found. It was kept as %s. Starting a new run will not delete it."
const SAVE_NEWER: String = "This save was made by a newer version of the game (save version %d; this version reads up to %d). Update the game to continue it. It has not been changed, and a new run will keep it beside the new save."
const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const SETTINGS_SCENE: PackedScene = preload("res://src/scenes/settings.tscn")
const BACKUP_SCENE: PackedScene = preload("res://src/scenes/backup.tscn")
const CONTROLS_SCENE: PackedScene = preload("res://src/scenes/controls.tscn")
const CREDITS_SCENE: PackedScene = preload("res://src/scenes/credits.tscn")
const HOLO_TEXT: Shader = preload("res://src/fx/holo_text.gdshader")
const GAME_KICKER: String = "IDLE"
const GAME_TITLE: String = "SCIFI RPG"
const GAME_TAGLINE: String = "AN ENDLESS RIFT ROGUELITE"
const SEASON_BADGE_TEXT: String = "  ·  %d season badge%s"
const TRANSCEND_TEXT: String = "  ·  Transcendence %d"
const FOOTER: String = "v%s  ·  ALL RIGHTS RESERVED"
const FOOTER_MARGIN: int = 36
const MENU_LEFT: float = 132.0
const MENU_WIDTH: float = 560.0
const LOGO_GAP: int = 64
const MENU_PADDING: int = 22
const ARM_SECONDS: float = 4.0
const NEW_TEXT: String = "NEW GAME"
const NEW_ARMED_TEXT: String = "ERASE RUN AND START OVER?"
## The same second press when the save in the way holds no run a new one would erase: an
## unreadable save or a newer version's, both of which a new run keeps.
const NEW_ARMED_KEPT_TEXT: String = "START A NEW RUN?"
## Mobile layout (Layout): the logo and menu center on the screen (side by side on a phone held
## sideways), the logo shrinks, and the menu narrows to the safe area.
const MOBILE_TITLE_SIZE: int = 58
const MOBILE_GAP: int = 28
const SIDE_MENU_WIDTH: float = 400.0
const SIDE_MENU_MIN: float = 300.0
const MOBILE_TITLE_MIN: int = 36
## The save note: indented to the menu entries' text in the menu; under the logo, set off from it.
const NOTE_INDENT: int = 31
const NOTE_RIGHT: int = 16
const NOTE_BELOW: int = 8
const NOTE_ABOVE: int = 16

var _backdrop: TitleBackdrop
var _continue: Button
var _continue_detail: Label
## What happened to the save when it could not simply be loaded (SaveService.report).
var _save_note: Label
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
var _stack: BoxContainer
var _title_label: Label
var _rule: HoloRule
var _menu_column: VBoxContainer
var _logo_column: VBoxContainer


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
	var stack := BoxContainer.new()
	stack.vertical = true
	stack.add_theme_constant_override(&"separation", LOGO_GAP)
	add_child(stack)
	_stack = stack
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
	Layout.changed.connect(_apply_layout)
	_apply_layout()
	_fade_in()
	# Dev-only previews: --title=starters or --title=settings.
	match Game.dev_arg("--title="):
		"starters":
			_on_new_game()
			if _new_armed:
				_on_new_game()
		"settings":
			_on_settings()


## Desktop: the block sits on the left, as built. Mobile layout: centered in the safe area,
## side by side on a phone held sideways, with a smaller logo and wrapping menu entries.
func _apply_layout() -> void:
	var mobile := Layout.mobile
	var narrow := Layout.upright()
	var safe := Layout.safe_rect()
	var menu_width := MENU_WIDTH
	var title_size := MOBILE_TITLE_SIZE
	if narrow:
		menu_width = minf(MENU_WIDTH, safe.size.x - 2.0 * (Layout.margin() + MENU_PADDING))
	elif mobile:
		# Side by side: the menu and the logo split the room, and the logo shrinks to its half.
		var room := safe.size.x - 2.0 * Layout.margin() - MOBILE_GAP - 2.0 * MENU_PADDING
		menu_width = clampf(room * 0.5, SIDE_MENU_MIN, SIDE_MENU_WIDTH)
		var logo_room := room - menu_width - MENU_PADDING
		var wide := _title_label.get_theme_font(&"font").get_string_size(GAME_TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, MOBILE_TITLE_SIZE).x
		if wide > logo_room:
			title_size = maxi(MOBILE_TITLE_MIN, int(floorf(MOBILE_TITLE_SIZE * logo_room / wide)))
	_stack.vertical = not mobile or narrow
	_stack.add_theme_constant_override(&"separation", MOBILE_GAP if mobile else LOGO_GAP)
	_menu_column.custom_minimum_size = Vector2(menu_width, 0)
	_rule.custom_minimum_size = Vector2(menu_width if narrow or not mobile else 0.0, 2)
	_logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER if mobile and not narrow else Control.SIZE_FILL
	_menu.size_flags_vertical = Control.SIZE_SHRINK_CENTER if mobile and not narrow else Control.SIZE_FILL
	if mobile:
		_title_label.add_theme_font_size_override(&"font_size", title_size)
	else:
		_title_label.remove_theme_font_size_override(&"font_size")
	for button: Control in _menu_buttons:
		(button as Button).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if mobile else TextServer.AUTOWRAP_OFF
	_continue_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if mobile else TextServer.AUTOWRAP_OFF
	_place_note(mobile and not narrow, menu_width)
	_stack.reset_size()
	if mobile:
		_stack.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_stack.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
		var nudge := Vector2(safe.get_center() - Layout.viewport_size() * 0.5)
		_stack.offset_left += nudge.x
		_stack.offset_right += nudge.x
		_stack.offset_top += nudge.y
		_stack.offset_bottom += nudge.y
	else:
		# Desktop places the block as it always has: sized with Continue showing, so the menu
		# does not move between a first visit and a return.
		var detail_row := _continue_detail.get_parent() as Control
		var had_save := _continue.visible
		_continue.visible = true
		detail_row.visible = true
		_stack.reset_size()
		_stack.grow_horizontal = Control.GROW_DIRECTION_END
		_stack.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, int(MENU_LEFT) - MENU_PADDING)
		_continue.visible = had_save
		detail_row.visible = had_save
	_footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, FOOTER_MARGIN if not mobile else int(Layout.margin()))
	if mobile:
		_footer.offset_left -= Layout.insets.z
		_footer.offset_right -= Layout.insets.z
		_footer.offset_top -= Layout.insets.w
		_footer.offset_bottom -= Layout.insets.w


## Puts the save note where it has room and gives it the width it will have there. In the menu
## it sits under Continue. Side by side (`beside`: a phone held sideways) the menu already fills
## the screen's height, so there the note goes under the logo.
## The width matters because a wrapped label only knows its height once it has a width, and its
## container gives it one at the next sort, after the block has been placed by its minimum
## size: until then the note asks for a line a word, tall enough to push the logo and the menu
## off the screen.
func _place_note(beside: bool, menu_width: float) -> void:
	var row := _save_note.get_parent() as MarginContainer
	var home: Container = _logo_column if beside else _menu_column
	if row.get_parent() != home:
		row.get_parent().remove_child(row)
		home.add_child(row)
		if not beside:
			home.move_child(row, _continue_detail.get_parent().get_index() + 1)
	row.add_theme_constant_override(&"margin_left", 0 if beside else NOTE_INDENT)
	row.add_theme_constant_override(&"margin_right", 0 if beside else NOTE_RIGHT)
	row.add_theme_constant_override(&"margin_top", NOTE_ABOVE if beside else 0)
	row.add_theme_constant_override(&"margin_bottom", 0 if beside else NOTE_BELOW)
	if not row.visible:
		return
	var room := _logo_column.get_combined_minimum_size().x if beside else menu_width - NOTE_INDENT - NOTE_RIGHT
	_save_note.size.x = maxf(1.0, room)
	_save_note.update_minimum_size()


func _build_logo(parent: Control) -> void:
	var pad := MarginContainer.new()
	pad.add_theme_constant_override(&"margin_left", MENU_PADDING)
	parent.add_child(pad)
	var logo := VBoxContainer.new()
	_logo = pad
	_logo_column = logo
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
	_title_label = title
	UiTheme.applied.connect(_tint_logo.bind(holo))
	_tint_logo(holo)
	var rule := HoloRule.new()
	rule.custom_minimum_size = Vector2(MENU_WIDTH, 2)
	logo.add_child(rule)
	_rule = rule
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
	_menu_column = column
	_continue = _menu_button(column, "CONTINUE", _on_continue)
	_continue_detail = Label.new()
	_continue_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_continue_detail.theme_type_variation = &"Small"
	_continue_detail.add_theme_constant_override(&"margin_left", 30)
	var detail_row := MarginContainer.new()
	detail_row.add_theme_constant_override(&"margin_left", 31)
	detail_row.add_theme_constant_override(&"margin_bottom", 8)
	detail_row.add_child(_continue_detail)
	column.add_child(detail_row)
	var note_row := MarginContainer.new() # Its margins and its place: _place_note().
	_save_note = Label.new()
	_save_note.name = "SaveNote"
	_save_note.theme_type_variation = &"Small"
	_save_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_save_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_note.add_theme_color_override(&"font_color", Palette.color(Palette.AMBER))
	note_row.add_child(_save_note)
	note_row.visible = false
	column.add_child(note_row)
	_new = _menu_button(column, NEW_TEXT, _on_new_game)
	_menu_button(column, "SETTINGS", _on_settings)
	_gallery = _menu_button(column, GalleryLink.BUTTON_TEXT, _on_gallery)
	_gallery.tooltip_text = GalleryLink.BUTTON_TIP
	_menu_button(column, "CREDITS", func() -> void: _credits.open())
	_quit = _menu_button(column, "QUIT", get_tree().quit)
	_quit.visible = not OS.has_feature("web")
	if ArcadeLink.embedded():
		_menu_button(column, ArcadeLink.BUTTON_TEXT, ArcadeLink.exit)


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


## What the title says about a save that was recovered, could not be read, or is from a newer
## version of the game ("" when the save simply loaded or there is none).
static func save_note(report: Dictionary) -> String:
	var kept := str(report.get(SaveService.REPORT_KEPT, ""))
	match int(report.get(SaveService.REPORT_HEALTH, SaveService.Health.NONE)):
		SaveService.Health.RECOVERED:
			if kept.is_empty():
				return SAVE_RECOVERED_TEMP
			return SAVE_RECOVERED % [str(report.get(SaveService.REPORT_FROM, "a copy")), kept]
		SaveService.Health.CORRUPT:
			return SAVE_CORRUPT % kept
		SaveService.Health.NEWER:
			return SAVE_NEWER % [int(report.get(SaveService.REPORT_VERSION, 0)), SaveService.SAVE_VERSION]
	return ""


func save_note_text() -> String:
	return _save_note.text if _save_note.get_parent().visible else ""


func _refresh_menu() -> void:
	var data := SaveService.load_save()
	_save_note.text = save_note(SaveService.report)
	(_save_note.get_parent() as Control).visible = not _save_note.text.is_empty()
	_continue.visible = not data.is_empty()
	_continue_detail.get_parent().visible = not data.is_empty()
	if not data.is_empty():
		var roster: Array = data.get("roster", [])
		_continue_detail.text = "Stage %d  ·  Level %d  ·  %d operative%s%s" % [
			int(data.get("stage", 1)), int(data.get("level", 1)), roster.size(), "" if roster.size() == 1 else "s",
			("  ·  Ascension %d" % int(data["ascensions"])) if int(data.get("ascensions", 0)) > 0 else ""]
		# A save that has transcended says so: its ascension count started again.
		var transcend: Dictionary = data.get("transcend", {}) if data.get("transcend") is Dictionary else {}
		if int(transcend.get("count", 0)) > 0:
			_continue_detail.text += TRANSCEND_TEXT % int(transcend["count"])
		# Season badges (one per week whose top threshold the save reached) show beside the run.
		var season: Dictionary = data.get("season", {}) if data.get("season") is Dictionary else {}
		var badges := int(season.get("badges", 0))
		if badges > 0:
			_continue_detail.text += SEASON_BADGE_TEXT % [badges, "" if badges == 1 else "s"]
	UiNav.link_column(_menu_buttons)
	_disarm_new()
	# A note that came or went changes the block's height: place it again (the first call,
	# from _ready, is placed there).
	if is_node_ready():
		_apply_layout()


func _on_continue() -> void:
	get_tree().change_scene_to_file(BATTLE_SCENE)


func _on_new_game() -> void:
	if SaveService.has_save() and not _new_armed:
		_new_armed = true
		_arm_serial += 1
		_new.text = _armed_text()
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


## What New Game asks before its second press: erasing is only the word for it when there is
## a run to erase (one Continue would load).
func _armed_text() -> String:
	return NEW_ARMED_TEXT if _continue.visible else NEW_ARMED_KEPT_TEXT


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
