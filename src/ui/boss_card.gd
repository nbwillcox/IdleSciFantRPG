class_name BossCard
extends Control
## The boss cards (ARCHITECTURE.md section 12). When a boss spawns, a banner fades in over the
## upper field with the stage, the boss's name, and its flavor line, framed by magenta
## hairlines, then fades out. When a boss's fall ends, the victory card does the same in amber
## while the fanfare plays: "STAGE n // BOSS DEFEATED", VICTORY, and who fell. Cards never block
## input and never pause the fight.

const WARNING_TEXT: String = "WARNING  //  STAGE %d BOSS"
const SUPER_WARNING_TEXT: String = "!! WARNING  //  STAGE %d  //  SUPER BOSS !!"
const MYTHIC_WARNING_TEXT: String = "!! MYTHIC  //  %s  //  ONE OF %s !!"
const SUPER_HOLD_SHARE: float = 1.75 ## A super boss's card holds this much longer.
const VICTORY_TAG_TEXT: String = "STAGE %d  //  BOSS DEFEATED"
const VICTORY_TEXT: String = "VICTORY"
const FALLEN_TEXT: String = "%s has fallen."
const NAME_FONT_SIZE: int = 72
const NAME_FONT_MIN: int = 30 ## The mobile layout shrinks a long name to the screen, never below this.
const TOP_SHARE: float = 0.36 ## Banner top, as a share of the control's height.
const WIDTH: float = 1100.0
const HEIGHT: float = 220.0
const LINE_GAP: int = 6
const RULE_INSET: float = 40.0
const RULE_WIDTH: float = 2.0
const BAND_ALPHA: float = 0.7
const IN_SECONDS: float = 0.25
const OUT_SECONDS: float = 0.45
const SLIDE_PX: float = 60.0
const VICTORY_HOLD_S: float = 2.6
const VICTORY_IN_S: float = 0.4
const VICTORY_GROW: float = 1.18 ## The victory text settles from this scale.
const CHIP_BG_ALPHA: float = 0.16
const CHIP_BORDER_ALPHA: float = 0.8
const CHIP_MARGIN: Vector2 = Vector2(12.0, 2.0)

var _box: VBoxContainer
var _warning: Label
var _name: Label
var _flavor: Label
var _tween: Tween
var _hold_seconds: float = 1.6
var _rule_token: StringName = Palette.MAGENTA
var _victory: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_box = VBoxContainer.new()
	_box.add_theme_constant_override(&"separation", LINE_GAP)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_warning = _label(&"BossLabel")
	_warning.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_name = _label(&"TitleLabel")
	_name.add_theme_font_size_override(&"font_size", NAME_FONT_SIZE)
	_flavor = _label(&"SubHeader")
	_flavor.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_flavor.custom_minimum_size = Vector2(WIDTH, 0.0)
	resized.connect(_on_resized)


## A card on screen follows the window (a phone turned mid-card).
func _on_resized() -> void:
	if visible:
		_layout()


func setup(hold_seconds: float) -> void:
	_hold_seconds = hold_seconds


func is_showing() -> bool:
	return visible


## True while the card on screen is the victory card.
func is_victory() -> bool:
	return visible and _victory


## The card's warning line (tests).
func warning_text() -> String:
	return _warning.text


func boss_name() -> String:
	return _name.text


## Shows the card for `def` on `stage`, replacing any card still on screen.
func show_boss(def: EnemyDef, stage: int) -> void:
	_victory = false
	_restyle(Palette.AMBER if def.is_super else Palette.MAGENTA, false)
	_warning.text = (SUPER_WARNING_TEXT if def.is_super else WARNING_TEXT) % stage
	_name.text = def.display_name.to_upper()
	_flavor.text = def.flavor_text
	var mythic := MythicRules.roster_find(Data.catalog, def.id)
	if mythic != null:
		_restyle(Palette.MAGENTA, false)
		_warning.text = MYTHIC_WARNING_TEXT % [mythic.title.to_upper(), MythicVictory.count_word(Data.catalog.mythic_roster.mythics.size())]
		_flavor.text = mythic.lore
	_flavor.visible = not def.flavor_text.is_empty()
	_layout()
	if _tween != null:
		_tween.kill()
	visible = true
	modulate.a = 0.0
	_name.scale = Vector2.ONE
	var still := Settings.get_bool(Settings.REDUCE_MOTION)
	var home := _box.position
	if not still:
		_box.position.x -= SLIDE_PX
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "modulate:a", 1.0, IN_SECONDS)
	if not still:
		_tween.tween_property(_box, "position:x", home.x, IN_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.chain().tween_interval(_hold_seconds * (SUPER_HOLD_SHARE if def.is_super else 1.0))
	_tween.chain().tween_property(self, "modulate:a", 0.0, OUT_SECONDS)
	_tween.chain().tween_callback(hide)


## Shows the victory card for the fallen boss `def` on `stage`: amber, with VICTORY settling
## from slightly larger (held still under reduce motion).
func show_victory(def: EnemyDef, stage: int) -> void:
	_victory = true
	_restyle(Palette.AMBER, true)
	_warning.text = VICTORY_TAG_TEXT % stage
	_name.text = VICTORY_TEXT
	_flavor.text = FALLEN_TEXT % def.display_name
	_flavor.visible = true
	_layout()
	if _tween != null:
		_tween.kill()
	visible = true
	modulate.a = 0.0
	var still := Settings.get_bool(Settings.REDUCE_MOTION)
	_name.pivot_offset = Vector2(_box.size.x, _name.get_combined_minimum_size().y) * 0.5
	_name.scale = Vector2.ONE * (1.0 if still else VICTORY_GROW)
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "modulate:a", 1.0, VICTORY_IN_S)
	if not still:
		_tween.tween_property(_name, "scale", Vector2.ONE, VICTORY_IN_S * 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.chain().tween_interval(VICTORY_HOLD_S)
	_tween.chain().tween_property(self, "modulate:a", 0.0, OUT_SECONDS)
	_tween.chain().tween_callback(hide)


## Hides the card at once (a new battle started).
func dismiss() -> void:
	if _tween != null:
		_tween.kill()
	visible = false


## Colors the rules, the tag chip, and (for the victory card) the big text from `token`.
func _restyle(token: StringName, victory: bool) -> void:
	_rule_token = token
	if not victory:
		_warning.remove_theme_color_override(&"font_color")
		_warning.remove_theme_stylebox_override(&"normal")
		_name.remove_theme_color_override(&"font_color")
		return
	var color := Palette.color(token)
	_warning.add_theme_color_override(&"font_color", color)
	_name.add_theme_color_override(&"font_color", color)
	var chip := StyleBoxFlat.new()
	chip.bg_color = Color(color, CHIP_BG_ALPHA)
	chip.border_color = Color(color, CHIP_BORDER_ALPHA)
	chip.set_border_width_all(1)
	chip.set_corner_radius_all(2)
	chip.content_margin_left = CHIP_MARGIN.x
	chip.content_margin_right = CHIP_MARGIN.x
	chip.content_margin_top = CHIP_MARGIN.y
	chip.content_margin_bottom = CHIP_MARGIN.y
	_warning.add_theme_stylebox_override(&"normal", chip)


## Centers the text block inside the band (sized to its content, so it never drifts).
## The mobile layout narrows the block to the screen and shrinks the name to fit it.
func _layout() -> void:
	var width := WIDTH
	var name_size := NAME_FONT_SIZE
	if Layout.mobile:
		width = minf(WIDTH, size.x - 2.0 * Layout.margin())
		var wide := _name.get_theme_font(&"font").get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT_SIZE).x
		if wide > width:
			name_size = maxi(NAME_FONT_MIN, int(floorf(NAME_FONT_SIZE * width / wide)))
	_name.add_theme_font_size_override(&"font_size", name_size)
	_name.clip_text = Layout.mobile
	# A phone wraps the flavor line instead of trimming it.
	_flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if Layout.mobile else TextServer.AUTOWRAP_OFF
	_flavor.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if Layout.mobile else TextServer.OVERRUN_TRIM_ELLIPSIS
	_flavor.custom_minimum_size = Vector2(width, 0.0)
	_box.reset_size()
	_box.size = Vector2(width, _box.get_combined_minimum_size().y)
	_box.position = Vector2((size.x - width) * 0.5, size.y * TOP_SHARE + (HEIGHT - _box.size.y) * 0.5)
	queue_redraw()


func _draw() -> void:
	var top := size.y * TOP_SHARE
	var band := Palette.color(Palette.INK)
	band.a = BAND_ALPHA
	draw_rect(Rect2(0.0, top, size.x, HEIGHT), band)
	var rule := Palette.color(_rule_token)
	for y: float in [top, top + HEIGHT]:
		draw_line(Vector2(RULE_INSET, y), Vector2(size.x - RULE_INSET, y), rule, RULE_WIDTH)


func _label(variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(label)
	return label
