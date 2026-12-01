class_name RecruitRow
extends PanelContainer
## One unit the player can hire on the Upgrades screen: its sprite, full name, role and style,
## a DETAILS toggle that opens its flavor text and skills in place (so they stay reachable by
## keys and touch where the row has no room for them), and HIRE with the next hire's price
## (Recruiting.next_cost). The hire button reads ROSTER FULL when no roster space is left, and
## is disabled while gold is short (the tooltip says by how much). Under the row, the mastery
## the unit already has (MasteryRules: it is kept from run to run) and its next unlock by name.

signal hire_pressed(id: StringName)
signal details_toggled(id: StringName, open: bool)

const THUMB: Vector2 = Vector2(52, 64)
const HIRE_TEXT: String = "HIRE"
const FULL_TEXT: String = "ROSTER FULL"
const BANNED_TEXT: String = "BANNED" ## A weekly season keeps this unit out of the pool.

var def: UnitDef
var _hire: RiftPriceButton
var _details_button: Button
var _details: VBoxContainer
var _mastery: Label
var _mastery_lines: VBoxContainer
var _mastery_key: String = ""


func _init(unit: UnitDef) -> void:
	def = unit
	name = "Recruit_%s" % unit.id
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.96), RiftStyle.color(Palette.RIFT_BORDER), 1, RiftStyle.BEVEL_CARD, 10.0))
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	add_child(column)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	column.add_child(row)
	var thumb := TextureRect.new()
	thumb.texture = unit.sprite
	thumb.custom_minimum_size = THUMB
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(thumb)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override(&"separation", 0)
	row.add_child(words)
	var title := RiftStyle.para(unit.display_name, 24, RiftStyle.color(Palette.RIFT_TEXT))
	title.theme_type_variation = RiftStyle.NAME
	words.add_child(title)
	words.add_child(RiftStyle.para("%s  ·  %s" % [UiFormat.channel_name(unit.channel), UiFormat.flavor_name(unit.flavor)], 18, RiftStyle.color(Palette.RIFT_TEXT_2)))
	_details_button = Button.new()
	_details_button.name = "Details"
	_details_button.toggle_mode = true
	_details_button.icon = IconSources.texture("info.svg", 1.0)
	_details_button.expand_icon = true
	_details_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_details_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	RiftStyle.style_button(_details_button, Palette.RIFT_TEAL, 16)
	_details_button.add_theme_constant_override(&"icon_max_width", 26)
	Layout.set_min(_details_button, Vector2(48, 48))
	_details_button.tooltip_text = "Details: %s" % unit.display_name
	_details_button.accessibility_name = "Details for %s" % unit.display_name
	_details_button.set_meta(UiNav.KEY_META, "details:%s" % unit.id)
	_details_button.toggled.connect(_on_details)
	row.add_child(_details_button)
	_hire = RiftPriceButton.new("coin.svg", Palette.RIFT_AMBER, Palette.RIFT_AMBER, 18)
	_hire.name = "Hire"
	_hire.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hire.set_meta(UiNav.KEY_META, "hire:%s" % unit.id)
	_hire.reserve([HIRE_TEXT], [FULL_TEXT])
	_hire.pressed.connect(func() -> void:
		if not _hire.busy and not _hire.disabled:
			hire_pressed.emit(def.id))
	row.add_child(_hire)
	_mastery = RiftStyle.para("", 17, RiftStyle.color(Palette.RIFT_TEAL))
	_mastery.name = "Mastery"
	column.add_child(_mastery)
	_details = VBoxContainer.new()
	_details.name = "DetailText"
	_details.add_theme_constant_override(&"separation", 4)
	_details.visible = false
	column.add_child(_details)
	if not unit.flavor_text.is_empty():
		_details.add_child(RiftStyle.para(unit.flavor_text, 19, RiftStyle.color(Palette.RIFT_TEXT)))
	for skill: SkillDef in unit.skills:
		_details.add_child(RiftStyle.para("%s: %s" % [skill.display_name, skill.description], 18, RiftStyle.color(Palette.RIFT_TEXT_2)))
	_mastery_lines = VBoxContainer.new()
	_mastery_lines.name = "MasteryLines"
	_mastery_lines.add_theme_constant_override(&"separation", 4)
	_details.add_child(_mastery_lines)


func mastery_label() -> Label:
	return _mastery


## The mastery lines the open details show.
func mastery_detail_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in _mastery_lines.get_children():
		out.append((child as Label).text)
	return out


func hire_button() -> RiftPriceButton:
	return _hire


func details_button() -> Button:
	return _details_button


func details_open() -> bool:
	return _details.visible


func set_details(open: bool) -> void:
	_details_button.set_pressed_no_signal(open)
	_details.visible = open


## Updates the hire button for the state (price, roster room, gold). `busy` is the view's short
## lock after any hire, so a double click never hires the next unit at the next price.
func refresh(state: GameState, catalog: Catalog, b: BalanceConfig, busy: bool) -> void:
	var check := Recruiting.check_hire(state, def.id, catalog, b)
	var cost := Recruiting.next_cost(state, b)
	_hire.busy = busy
	if check == Recruiting.Result.ROSTER_FULL:
		_hire.show_word(FULL_TEXT)
		_hire.tooltip_text = "Every roster space is taken (%d of %d)." % [state.roster.size(), b.roster_max]
	elif check == Recruiting.Result.BANNED:
		_hire.show_word(BANNED_TEXT)
		_hire.tooltip_text = "This week's season keeps %s out." % def.display_name
	else:
		_hire.show_price(HIRE_TEXT, UiFormat.short_text(cost))
		_hire.tooltip_text = "Hire %s for %s gold." % [def.display_name, UiFormat.int_text(cost)]
		if check == Recruiting.Result.NOT_ENOUGH_GOLD:
			_hire.tooltip_text += " You need %s more." % UiFormat.int_text(cost - state.gold)
	_hire.disabled = busy or check != Recruiting.Result.OK
	_hire.accessibility_name = "Hire %s" % def.display_name
	_hire.accessibility_description = _hire.tooltip_text
	_hire.queue_redraw()
	var mastery := MasteryRules.level(Game.main_state(), def.id, b)
	tooltip_text = UnitText.unit_tooltip(def, b.start_level, b, mastery)
	_mastery.text = "%s%s%s" % [UnitText.mastery_title(mastery, b), UnitText.SEPARATOR, UnitText.mastery_next(def, mastery, b)]
	_mastery.add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_AMBER if MasteryRules.is_awakened(mastery, b) else Palette.RIFT_TEAL))
	var key := "%d:%s" % [mastery, Game.in_season]
	if key != _mastery_key:
		_mastery_key = key
		for child: Node in _mastery_lines.get_children():
			_mastery_lines.remove_child(child)
			child.queue_free()
		for line: String in UnitText.mastery_lines(def, mastery, b):
			_mastery_lines.add_child(RiftStyle.para(line, 18, RiftStyle.color(Palette.RIFT_TEXT_2)))
		if Game.in_season:
			_mastery_lines.add_child(RiftStyle.para(UnitText.SEASON_REST, 18, RiftStyle.color(Palette.RIFT_AMBER)))


func refit() -> void:
	RiftStyle.refit(self)
	_hire.refit()


func _on_details(open: bool) -> void:
	_details.visible = open
	details_toggled.emit(def.id, open)
