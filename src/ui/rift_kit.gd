class_name RiftKit
extends RefCounted
## Small building blocks shared by the screens in the Ascension chamber's family (Gear,
## Upgrades): section headings, chips, notices, icon tiles, tab buttons, and the soft red that
## marks a lower score. Built on RiftStyle; every color comes from the Rift tokens.

const SECTION_ICON_PX: float = 34.0
const TILE_BEVEL: int = RiftStyle.BEVEL_CHIP
## A lower score's figure: the glowing rarity's red, softened toward the text color so it does
## not read as an artifact. The sign and the word LOWER say it too, never only the color.
const LOWER_SOFTEN: float = 0.25


## A section heading: icon, title, an optional caption (a count, a subtitle), then a rule that
## fills the row. Returns the row; the caption label is its child named "Caption".
static func section_head(icon_file: String, title: String, caption: String, token: StringName = Palette.RIFT_TEAL) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	if not icon_file.is_empty():
		var mark := RiftStyle.icon(icon_file, SECTION_ICON_PX, RiftStyle.color(token))
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(mark)
	var head := RiftStyle.text(title, RiftStyle.HEADING, 24, RiftStyle.color(token))
	head.name = "Title"
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(head)
	var note := RiftStyle.text(caption, RiftStyle.BODY, 20, RiftStyle.color(Palette.RIFT_TEXT_2))
	note.name = "Caption"
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	note.visible = not caption.is_empty()
	row.add_child(note)
	row.add_child(RiftStyle.rule(false, 0.8))
	return row


## A bordered chip with one caps label (BAG 31 / 40). Returns the chip; its label is child 0.
static func chip(value: String, px: int = 18, token: StringName = Palette.RIFT_TEXT_2) -> PanelContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.9),
		RiftStyle.color(token, 0.45), 1, RiftStyle.BEVEL_CHIP, 10.0))
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	var label := RiftStyle.text(value, RiftStyle.CAPS, px, RiftStyle.color(Palette.RIFT_TEXT))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	return box


static func chip_label(box: PanelContainer) -> Label:
	return box.get_child(0) as Label


## A tinted square holding an icon (item art, upgrade emblems).
static func tile(icon_file: String, side: float, icon_px: float, token: StringName, tint: Color = Color(0, 0, 0, 0)) -> PanelContainer:
	var col := tint if tint.a > 0.0 else RiftStyle.color(token)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override(&"panel", RiftStyle.box(Color(col, 0.08), Color(col, 0.4), 1, TILE_BEVEL))
	box.custom_minimum_size = Vector2(side, side)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(RiftStyle.icon(icon_file, icon_px, col))
	return box


## A notice box: icon, a caps title, and a wrapping line, in `token` (amber for warnings, teal
## for good news). Returns the box; set_notice() updates it.
static func notice(icon_file: String, token: StringName) -> PanelContainer:
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	box.add_child(row)
	var mark := RiftStyle.icon(icon_file, 34.0, RiftStyle.color(token))
	mark.name = "Icon"
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mark)
	row.add_child(RiftStyle.rule(true, 0.6))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override(&"separation", 0)
	row.add_child(words)
	var title := RiftStyle.text("", RiftStyle.CAPS, 21, RiftStyle.color(token))
	title.name = "Title"
	words.add_child(title)
	var line := RiftStyle.para("", 19, RiftStyle.color(Palette.RIFT_TEXT))
	line.name = "Line"
	words.add_child(line)
	_tint_notice(box, token)
	return box


## Sets a notice's words, icon and color.
static func set_notice(box: PanelContainer, icon_file: String, token: StringName, title: String, line: String) -> void:
	var row := box.get_child(0) as HBoxContainer
	var mark := row.get_node("Icon") as TextureRect
	mark.texture = IconSources.texture(icon_file, maxf(1.0, snappedf(mark.custom_minimum_size.x / 16.0, 0.5)))
	mark.self_modulate = RiftStyle.color(token)
	var words := row.get_child(2) as VBoxContainer
	var title_label := words.get_node("Title") as Label
	title_label.text = title
	title_label.add_theme_color_override(&"font_color", RiftStyle.color(token))
	(words.get_node("Line") as Label).text = line
	_tint_notice(box, token)


static func _tint_notice(box: PanelContainer, token: StringName) -> void:
	box.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(token, 0.08), RiftStyle.color(token, 0.7),
		1, RiftStyle.BEVEL_CARD, 14.0))


## A tab or filter button: a toggle in `group`, teal when chosen. Its text says what it shows.
static func tab_button(value: String, group: ButtonGroup, px: int = 20) -> Button:
	var button := Button.new()
	button.text = value
	button.toggle_mode = true
	button.button_group = group
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	RiftStyle.style_button(button, Palette.RIFT_TEAL, px)
	var teal := RiftStyle.color(Palette.RIFT_TEAL)
	var chosen := RiftStyle.box(Color(teal, 0.2), teal, 2, RiftStyle.BEVEL_BUTTON, 10.0)
	button.add_theme_stylebox_override(&"pressed", chosen)
	button.add_theme_stylebox_override(&"hover_pressed", chosen)
	button.add_theme_color_override(&"font_pressed_color", RiftStyle.color(Palette.RIFT_TEXT))
	button.add_theme_color_override(&"font_hover_pressed_color", RiftStyle.color(Palette.RIFT_TEXT))
	return button


## The color of a score change: teal for higher, soft red for lower, secondary text for equal.
static func change_color(delta: int) -> Color:
	if delta > 0:
		return RiftStyle.color(Palette.RIFT_TEAL)
	if delta < 0:
		return Palette.rarity(&"GLOWING").lerp(RiftStyle.color(Palette.RIFT_TEXT), LOWER_SOFTEN)
	return RiftStyle.color(Palette.RIFT_TEXT_2)


## A score change as text: "+12", "-173", "0".
static func change_text(delta: int) -> String:
	return ("+" + UiFormat.short_text(delta)) if delta > 0 else UiFormat.short_text(delta)


## The word that says which way a score change goes.
static func change_word(delta: int) -> String:
	if delta > 0:
		return "HIGHER"
	if delta < 0:
		return "LOWER"
	return "EQUAL"


## A spacer that takes the free room in a box.
static func spacer() -> Control:
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return space
