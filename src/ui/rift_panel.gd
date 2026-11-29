class_name RiftPanel
extends OverlayPanel
## A menu screen in the Ascension chamber's family (ARCHITECTURE.md section 12): the same nearly
## opaque obsidian frame (90% of the window, up to MAX_FRAME, scrolling inside when the window is
## short), a darker veil over the battle, and the same header: emblem, title over a subtitle,
## summary chips, a currency readout (icon, amount, caption), and Close. Gear and Upgrades extend
## it; they fill build_content() and layout_content() instead of build() and apply_layout().
##
## Mobile layout: the frame fills the safe area (OverlayPanel). On a narrow screen the chips and
## the readout drop into a strip under the title so the title keeps its room; a phone on its side
## keeps them in the header, which leaves the height to the content.

const WIDTH_SHARE: float = 0.9
const HEIGHT_SHARE: float = 0.94
const MAX_FRAME: Vector2 = Vector2(1728, 1012)
const MARGIN: int = 32
const FRAME_ALPHA: float = 0.99
const VEIL_ALPHA: float = 0.35
const TITLE_PX: int = 44
const EMBLEM_PX: float = 76.0
const META_ICON_PX: float = 46.0
const COLUMN_GAP: int = 32
## Desktop lists never shrink below this, so a short window scrolls the page instead of
## squeezing a list to nothing (browser zoom, small windows).
const LIST_MIN_HEIGHT: float = 240.0

var _shade: ColorRect
var _emblem: Control
var _subtitle: Label
var _title_box: VBoxContainer
var _chips: HBoxContainer
var _spacer: Control
var _meta: HBoxContainer
var _meta_rule: ColorRect
var _amount: Label
var _caption: Label
var _strip: HFlowContainer
var _surface_style: StyleBoxFlat
var _desktop_lists: Array[ScrollContainer] = []


# --- Overrides for subclasses -----------------------------------------------------------

## Icon file (assets/ui/icons) for the header emblem.
func emblem_icon() -> String:
	return ""


func subtitle_text() -> String:
	return ""


## Icon and color of the currency readout.
func meta_icon() -> String:
	return "coin.svg"


func meta_token() -> StringName:
	return Palette.RIFT_AMBER


## Create the screen's own controls (the header is ready).
func build_content() -> void:
	pass


## Move or resize the screen's own controls for the layout (after the header has moved).
func layout_content() -> void:
	pass


# --- The frame and header -----------------------------------------------------------------

func frame_size() -> Vector2:
	var view := Layout.viewport_size() if is_inside_tree() else Vector2(1920, 1080)
	return Vector2(minf(view.x * WIDTH_SHARE, MAX_FRAME.x), minf(view.y * HEIGHT_SHARE, MAX_FRAME.y)).floor()


func frame_margin() -> int:
	return MARGIN


func scrolls_on_desktop() -> bool:
	return true


func frame_surface() -> Control:
	var surface := Panel.new()
	_surface_style = RiftStyle.box(RiftStyle.color(Palette.RIFT_BG, FRAME_ALPHA), RiftStyle.color(Palette.RIFT_TEAL, 0.45), 1, RiftStyle.BEVEL_FRAME)
	surface.add_theme_stylebox_override(&"panel", _surface_style)
	return surface


func build() -> void:
	_shade = ColorRect.new()
	_shade.color = RiftStyle.color(Palette.RIFT_BG, VEIL_ALPHA)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	move_child(_shade, 1)
	_build_header()
	body.add_theme_constant_override(&"separation", 16)
	_strip = HFlowContainer.new()
	_strip.add_theme_constant_override(&"h_separation", 16)
	_strip.add_theme_constant_override(&"v_separation", 8)
	body.add_child(_strip)
	build_content()


func _build_header() -> void:
	var head := header()
	var title_node := title_label()
	head.add_theme_constant_override(&"separation", 20)
	head.remove_child(title_node)
	_emblem = Control.new()
	_emblem.custom_minimum_size = Vector2(EMBLEM_PX, EMBLEM_PX)
	_emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow := TextureRect.new()
	glow.texture = _glow_texture()
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_emblem.add_child(glow)
	var mark := RiftStyle.icon(emblem_icon(), EMBLEM_PX * 0.72, RiftStyle.color(Palette.RIFT_TEAL))
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_emblem.add_child(mark)
	head.add_child(_emblem)
	head.add_child(RiftStyle.rule(true, 0.8))
	_title_box = VBoxContainer.new()
	_title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_box.add_theme_constant_override(&"separation", 0)
	head.add_child(_title_box)
	title_node.size_flags_horizontal = Control.SIZE_FILL
	_title_box.add_child(title_node)
	_subtitle = RiftStyle.text(subtitle_text(), RiftStyle.BODY, 21, RiftStyle.color(Palette.RIFT_TEXT_2))
	_title_box.add_child(_subtitle)
	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override(&"separation", 16)
	_chips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_chips)
	_spacer = RiftKit.spacer()
	head.add_child(_spacer)
	_meta = HBoxContainer.new()
	_meta.add_theme_constant_override(&"separation", 14)
	_meta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_meta.mouse_filter = Control.MOUSE_FILTER_PASS
	_meta.add_child(RiftStyle.icon(meta_icon(), META_ICON_PX, RiftStyle.color(meta_token())))
	var amounts := VBoxContainer.new()
	amounts.add_theme_constant_override(&"separation", 0)
	amounts.alignment = BoxContainer.ALIGNMENT_CENTER
	_meta.add_child(amounts)
	_amount = RiftStyle.text("", RiftStyle.CAPS, 30, RiftStyle.color(meta_token()))
	_amount.name = "Amount"
	_amount.mouse_filter = Control.MOUSE_FILTER_PASS
	amounts.add_child(_amount)
	_caption = RiftStyle.text("", RiftStyle.BODY, 19, RiftStyle.color(Palette.RIFT_TEXT_2))
	_caption.name = "AmountCaption"
	_caption.mouse_filter = Control.MOUSE_FILTER_PASS
	amounts.add_child(_caption)
	head.add_child(_meta)
	_meta_rule = RiftStyle.rule(true, 0.8)
	head.add_child(_meta_rule)
	head.move_child(close_button(), -1)
	close_button().accessibility_name = "Close %s" % title().capitalize()


## Adds a summary chip to the header (desktop) or the strip (mobile). Returns its label.
func add_chip() -> Label:
	var box := RiftKit.chip("")
	_chips.add_child(box)
	return RiftKit.chip_label(box)


## The currency readout's amount and caption (tooltips carry the full figures).
func set_amount(value: String, tip: String) -> void:
	_amount.text = value
	_amount.tooltip_text = tip


func set_caption(value: String, tip: String = "") -> void:
	_caption.text = value
	_caption.tooltip_text = tip
	_caption.visible = not value.is_empty()


func amount_label() -> Label:
	return _amount


func caption_label() -> Label:
	return _caption


## A list that scrolls on its own on desktop (at least LIST_MIN_HEIGHT tall there) and grows to
## its content on the mobile layout, where the page scrolls.
func rift_list() -> ScrollContainer:
	var scroll := list_scroll()
	_desktop_lists.append(scroll)
	return scroll


func apply_layout() -> void:
	var mobile := Layout.mobile
	var title_node := title_label()
	title_node.add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_TEAL))
	if not mobile:
		title_node.add_theme_font_size_override(&"font_size", TITLE_PX)
	# Mobile drops the emblem and subtitle; the title says it.
	_emblem.visible = not mobile
	(header().get_child(_emblem.get_index() + 1) as Control).visible = not mobile
	_subtitle.visible = not mobile
	_surface_style.bg_color = RiftStyle.color(Palette.RIFT_BG, 1.0 if mobile else FRAME_ALPHA)
	for scroll: ScrollContainer in _desktop_lists:
		scroll.custom_minimum_size = Vector2(0, 0.0 if mobile else LIST_MIN_HEIGHT)
	# Fonts first (the mobile floor), then the screen's own layout (which reserves the readouts'
	# widths), so the header's width below is measured at its real size.
	RiftStyle.refit(self)
	layout_content()
	RiftStyle.refit(self)
	_place_header_pieces(not mobile or _header_width() <= _inner_width())


## Puts the chips and the readout in the header row (`in_header`) or in the strip under it.
func _place_header_pieces(in_header: bool) -> void:
	var head := header()
	var home: Control = head if in_header else _strip
	for piece: Control in [_chips, _meta]:
		if piece.get_parent() != home:
			piece.reparent(home, false)
	if in_header:
		head.move_child(_chips, _title_box.get_index() + 1)
		head.move_child(_meta, _spacer.get_index() + 1)
		head.move_child(_meta_rule, _meta.get_index() + 1)
		head.move_child(close_button(), -1)
	_spacer.visible = in_header
	_meta_rule.visible = in_header
	_title_box.size_flags_horizontal = Control.SIZE_FILL if in_header else Control.SIZE_EXPAND_FILL
	_strip.visible = not in_header


## The header row's width with the chips and the readout in it (summed from the pieces, whose
## own sizes are current; the row's cached size may not be yet).
func _header_width() -> float:
	var gap := float(header().get_theme_constant(&"separation"))
	var width := 0.0
	# Title, chips, spacer, readout, rule, close: six pieces, five gaps.
	for piece: Control in [_title_box, _chips, _spacer, _meta, _meta_rule, close_button()]:
		width += piece.get_combined_minimum_size().x
	return width + gap * 5.0


## The frame's width inside its margins.
func _inner_width() -> float:
	var margin := float(OverlayPanel.MOBILE_MARGIN if Layout.mobile else frame_margin())
	return frame().custom_minimum_size.x - 2.0 * margin


func _glow_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, RiftStyle.color(Palette.RIFT_VIOLET, 0.45))
	gradient.set_color(1, RiftStyle.color(Palette.RIFT_VIOLET, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	return texture
