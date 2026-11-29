class_name RiftBuyButton
extends Button
## A Rift Perk's buy button: "UPGRADE", a shard, and the cost, centered; or one word (MAX RANK,
## UPGRADING) with no price. The price box keeps the width of the widest short number, so a
## growing cost never moves the row. Text follows the button's state: teal on hover, readable
## secondary text when disabled. `busy` is the short lock after a purchase (no second press
## lands while it is set).

const CAPTION_PX: int = 20
const COST_PX: int = 22
const ICON_PX: float = 22.0
const HEIGHT: float = 52.0

var busy: bool = false
var _row: HBoxContainer
var _caption: Label
var _shard: TextureRect
var _cost: Label


func _init() -> void:
	text = ""
	RiftStyle.style_button(self, Palette.RIFT_TEAL, CAPTION_PX)
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override(&"separation", 8)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_row)
	_caption = RiftStyle.text("UPGRADE", RiftStyle.CAPS, CAPTION_PX, RiftStyle.color(Palette.RIFT_TEXT))
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(_caption)
	_shard = RiftStyle.icon("shard.svg", ICON_PX, RiftStyle.color(Palette.RIFT_VIOLET))
	_row.add_child(_shard)
	_cost = RiftStyle.text("0", RiftStyle.NAME, COST_PX, RiftStyle.color(Palette.RIFT_TEXT))
	_cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(_cost)
	Layout.set_min(self, Vector2(0, HEIGHT))


func _ready() -> void:
	UiFormat.reserve_width(_cost, ["%s"])


## Shows "UPGRADE <shard> cost" (cost a short number already).
func show_price(caption: String, cost: String) -> void:
	_caption.text = caption
	_cost.text = cost
	_shard.visible = true
	_cost.visible = true
	queue_redraw()


## Shows one word and no price (MAX RANK, UPGRADING).
func show_word(word: String) -> void:
	_caption.text = word
	_shard.visible = false
	_cost.visible = false
	queue_redraw()


## The price shown, for tests and accessibility ("" when no price shows).
func price_text() -> String:
	return _cost.text if _cost.visible else ""


func caption_text() -> String:
	return _caption.text


## After the layout changes: fonts to the floor, the price box measured again.
func refit() -> void:
	RiftStyle.refit(self)
	_shard.custom_minimum_size = Vector2.ONE * float(Layout.font(int(ICON_PX)))
	UiFormat.reserve_width(_cost, ["%s"])


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAW:
		_tint()


## Inner text follows the button's look: hover teal, disabled readable grey, busy amber.
func _tint() -> void:
	var col := RiftStyle.color(Palette.RIFT_TEXT)
	match get_draw_mode():
		DRAW_DISABLED:
			col = RiftStyle.color(Palette.RIFT_TEXT_2, 0.85)
		DRAW_HOVER, DRAW_HOVER_PRESSED:
			col = RiftStyle.color(Palette.RIFT_TEAL)
	if busy:
		col = RiftStyle.color(Palette.RIFT_AMBER)
	if _caption.get_theme_color(&"font_color") != col:
		_caption.add_theme_color_override(&"font_color", col)
		_cost.add_theme_color_override(&"font_color", col)
	_shard.self_modulate = RiftStyle.color(Palette.RIFT_VIOLET, 0.6 if disabled else 1.0)
