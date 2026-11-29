class_name RiftPriceButton
extends Button
## A purchase button in the chamber's colors: a caption, a currency icon, and the price,
## centered (UPGRADE <coin> 66,169; HIRE <coin> 8,000); or one word with no price (UPGRADING,
## ROSTER FULL). The price box keeps the width of the widest short number, so a growing price
## never moves the row. Inner text follows the button's state: the accent on hover, readable
## secondary text when disabled, amber while `busy` (the short lock after a purchase, so a double
## click buys once).

const CAPTION_PX: int = 20
const PRICE_PX: int = 22
const ICON_PX: float = 22.0
const HEIGHT: float = 52.0

var busy: bool = false
var accent: StringName = Palette.RIFT_TEAL
var icon_token: StringName = Palette.RIFT_AMBER
var _row: HBoxContainer
var _caption: Label
var _icon: TextureRect
var _price: Label
## Captions shown with a price, and words shown alone, that the button keeps room for.
var _captions: PackedStringArray = []
var _words: PackedStringArray = []


func _init(icon_file: String = "coin.svg", accent_token: StringName = Palette.RIFT_TEAL, icon_tint: StringName = Palette.RIFT_AMBER,
		caption_px: int = CAPTION_PX) -> void:
	text = ""
	accent = accent_token
	icon_token = icon_tint
	RiftStyle.style_button(self, accent, caption_px)
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override(&"separation", 8)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_row)
	_caption = RiftStyle.text("", RiftStyle.CAPS, caption_px, RiftStyle.color(Palette.RIFT_TEXT))
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(_caption)
	_icon = RiftStyle.icon(icon_file, ICON_PX, RiftStyle.color(icon_token))
	_row.add_child(_icon)
	_price = RiftStyle.text("0", RiftStyle.NAME, PRICE_PX, RiftStyle.color(Palette.RIFT_TEXT))
	_price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(_price)
	Layout.set_min(self, Vector2(0, HEIGHT))


func _ready() -> void:
	refit()


## Shows "caption <icon> price" (price a short number already).
func show_price(caption: String, price: String) -> void:
	_caption.text = caption
	_price.text = price
	_icon.visible = true
	_price.visible = true
	queue_redraw()


## Shows one word and no price.
func show_word(word: String) -> void:
	_caption.text = word
	_icon.visible = false
	_price.visible = false
	queue_redraw()


## The price shown ("" when no price shows), for tests and accessibility.
func price_text() -> String:
	return _price.text if _price.visible else ""


func caption_text() -> String:
	return _caption.text


## Keeps the button as wide as its widest caption with the widest price (or its widest lone
## word), so the row never moves as the caption or price changes. Call once with every caption
## shown with a price and every word shown alone.
func reserve(captions: PackedStringArray, words: PackedStringArray = []) -> void:
	_captions = captions
	_words = words
	refit()


## After the layout changes: fonts to the floor, the price box and the button width measured again.
func refit() -> void:
	RiftStyle.refit(self)
	_icon.custom_minimum_size = Vector2.ONE * float(Layout.font(int(ICON_PX)))
	if not is_inside_tree():
		return
	UiFormat.reserve_width(_price, ["%s"])
	if _captions.is_empty() and _words.is_empty():
		return
	var font := _caption.get_theme_font(&"font")
	var size_px := _caption.get_theme_font_size(&"font_size")
	var gap := float(_row.get_theme_constant(&"separation"))
	var inner := 0.0
	for caption: String in _captions:
		inner = maxf(inner, font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
			+ gap * 2.0 + _icon.custom_minimum_size.x + _price.custom_minimum_size.x)
	for word: String in _words:
		inner = maxf(inner, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x)
	var style := get_theme_stylebox(&"normal")
	var width := ceilf(inner + style.get_margin(SIDE_LEFT) + style.get_margin(SIDE_RIGHT))
	var own: Vector2 = get_meta(Layout.META_MIN, custom_minimum_size)
	Layout.set_min(self, Vector2(width, own.y))


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAW:
		_tint()


func _tint() -> void:
	var col := RiftStyle.color(Palette.RIFT_TEXT)
	match get_draw_mode():
		DRAW_DISABLED:
			col = RiftStyle.color(Palette.RIFT_TEXT_2, 0.85)
		DRAW_HOVER, DRAW_HOVER_PRESSED:
			col = RiftStyle.color(accent)
	if busy:
		col = RiftStyle.color(Palette.RIFT_AMBER)
	if _caption.get_theme_color(&"font_color") != col:
		_caption.add_theme_color_override(&"font_color", col)
		_price.add_theme_color_override(&"font_color", col)
	_icon.self_modulate = RiftStyle.color(icon_token, 0.6 if disabled else 1.0)
