class_name RiftStyle
extends RefCounted
## The Ascension chamber's look (ARCHITECTURE.md section 12): nearly opaque obsidian surfaces,
## restrained teal outlines, violet for shards, amber for milestones, from the Rift tokens in
## theme.tres (Palette.rift). Corners are bevelled (a one-segment StyleBoxFlat corner is a
## straight cut). Fonts come from the theme: Orbitron only for headings, Rajdhani for the rest.
##
## Text made here remembers its desktop size (TEXT_PX metadata); refit() raises it to the mobile
## font floor, or puts it back, whenever the layout changes.

const TEXT_PX: StringName = &"rift_px"
## Bevel sizes: frames, cards, buttons and chips.
const BEVEL_FRAME: int = 18
const BEVEL_CARD: int = 12
const BEVEL_BUTTON: int = 7
const BEVEL_CHIP: int = 5

## Theme types whose fonts the chamber borrows.
const HEADING: StringName = &"HeaderLabel"
const CAPS: StringName = &"CapsLabel"
const NAME: StringName = &"NameLabel"
const BODY: StringName = &"Small"


static func color(token: StringName, alpha: float = 1.0) -> Color:
	return Palette.rift(token, alpha)


## A bevelled box: cut top-left and bottom-right corners, small rounding on the other two.
static func box(bg: Color, border: Color, border_px: int = 1, bevel: int = BEVEL_CARD, margin: float = -1.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_px)
	style.corner_radius_top_left = bevel
	style.corner_radius_bottom_right = bevel
	style.corner_radius_top_right = mini(bevel, 2)
	style.corner_radius_bottom_left = mini(bevel, 2)
	style.corner_detail = 1
	style.anti_aliasing_size = 0.6
	if margin >= 0.0:
		style.set_content_margin_all(margin)
	return style


## A label in a theme type's font, at `px` (raised to the mobile floor by refit()), in `col`.
static func text(value: String, variation: StringName, px: int, col: Color) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = value
	label.set_meta(TEXT_PX, px)
	label.add_theme_font_size_override(&"font_size", Layout.font(px))
	label.add_theme_color_override(&"font_color", col)
	label.add_theme_constant_override(&"outline_size", 0)
	return label


## A text label that wraps inside its column.
static func para(value: String, px: int, col: Color) -> Label:
	var label := text(value, BODY, px, col)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


## An icon from assets/ui/icons, drawn sharp at `px` and tinted `col`.
static func icon(file: String, px: float, col: Color) -> TextureRect:
	var rect := TextureRect.new()
	# Drawn at twice the shown size (the mobile canvas scales it again), in half steps for the cache.
	rect.texture = IconSources.texture(file, maxf(1.0, snappedf(px / 16.0, 0.5)))
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(px, px)
	rect.self_modulate = col
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## A one-pixel line in the border color (horizontal unless `vertical`).
static func rule(vertical: bool = false, alpha: float = 1.0) -> ColorRect:
	var line := ColorRect.new()
	line.color = color(Palette.RIFT_BORDER, alpha)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if vertical:
		line.custom_minimum_size = Vector2(1, 0)
		line.size_flags_vertical = Control.SIZE_FILL
	else:
		line.custom_minimum_size = Vector2(0, 1)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return line


## Styles a button in the font of theme type `variation`: `accent` is the outline and hover color
## (teal for actions). Disabled keeps its text readable (secondary text, not a ghost). Focus keeps
## the theme's empty box: the FocusRing marks it.
static func style_button(button: Button, accent: StringName, px: int, variation: StringName = CAPS) -> void:
	var tint := color(accent)
	button.add_theme_font_override(&"font", Palette.THEME.get_font(&"font", variation))
	button.set_meta(TEXT_PX, px)
	button.add_theme_font_size_override(&"font_size", Layout.font(px))
	button.add_theme_stylebox_override(&"normal", box(color(Palette.RIFT_PANEL, 0.96), Color(tint, 0.55), 1, BEVEL_BUTTON, 10.0))
	button.add_theme_stylebox_override(&"hover", box(Color(tint, 0.16), tint, 1, BEVEL_BUTTON, 10.0))
	button.add_theme_stylebox_override(&"pressed", box(Color(tint, 0.28), tint, 2, BEVEL_BUTTON, 10.0))
	button.add_theme_stylebox_override(&"hover_pressed", box(Color(tint, 0.28), tint, 2, BEVEL_BUTTON, 10.0))
	button.add_theme_stylebox_override(&"disabled", box(color(Palette.RIFT_BG, 0.9), color(Palette.RIFT_BORDER), 1, BEVEL_BUTTON, 10.0))
	for key: StringName in [&"font_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		button.add_theme_color_override(key, color(Palette.RIFT_TEXT))
	button.add_theme_color_override(&"font_hover_color", tint)
	button.add_theme_color_override(&"font_disabled_color", color(Palette.RIFT_TEXT_2, 0.85))
	button.add_theme_color_override(&"icon_normal_color", tint)
	button.add_theme_color_override(&"icon_hover_color", tint)
	button.add_theme_color_override(&"icon_pressed_color", color(Palette.RIFT_TEXT))
	button.add_theme_color_override(&"icon_focus_color", tint)
	button.add_theme_color_override(&"icon_hover_pressed_color", color(Palette.RIFT_TEXT))
	button.add_theme_color_override(&"icon_disabled_color", color(Palette.RIFT_TEXT_2, 0.85))


## Puts every chamber text under `root` at its size for the current layout.
static func refit(root: Node) -> void:
	for child: Node in root.get_children():
		var control := child as Control
		if control != null and control.has_meta(TEXT_PX):
			control.add_theme_font_size_override(&"font_size", Layout.font(int(control.get_meta(TEXT_PX))))
		refit(child)


## Roman numerals for an ascension count (0 is "0"; past 3999, plain digits).
static func roman(n: int) -> String:
	if n <= 0 or n > 3999:
		return str(n)
	var values: Array[int] = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1]
	var marks: Array[String] = ["M", "CM", "D", "CD", "C", "XC", "L", "XL", "X", "IX", "V", "IV", "I"]
	var out := ""
	var left := n
	for i: int in values.size():
		while left >= values[i]:
			out += marks[i]
			left -= values[i]
	return out
