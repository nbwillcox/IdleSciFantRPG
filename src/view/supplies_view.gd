class_name SuppliesView
extends OverlayPanel
## Supplies (ARCHITECTURE.md section 21, change 71): the consumables the save holds, and a
## small shop that sells them for gold. Items are used from the command window in manual
## command; AUTO and time away never use one. The Gear screen opens this (SUPPLIES) and adds
## it beside itself in Overlays on first use. Rules: Supplies; this only shows and asks.

const FRAME: Vector2 = Vector2(980, 860)
const HEIGHT_SHARE: float = 0.92
const TITLE_TEXT: String = "SUPPLIES"
const INTRO: String = "Used from the command window in manual command: a unit spends its turn to use one. Bosses beaten while you play leave some; the rest are for sale. Automatic play and time away never use them."
const GOLD_TEXT: String = "GOLD  %s"
const HELD_TEXT: String = "HELD %d / %d"
const BUY_TEXT: String = "BUY  %s"
const FULL_TEXT: String = "FULL"
const NEED_TIP: String = "Need %s more gold."
const FULL_TIP: String = "You hold as many as you can carry."
const BUY_TIP: String = "Buy one for %s gold."
const LOCK_S: float = 0.2 ## A double press buys once.

var _intro: Label
var _gold: Label
var _rows: VBoxContainer
var _buy_buttons: Dictionary[StringName, Button] = {}
var _held_labels: Dictionary[StringName, Label] = {}
var _locked_until: int = 0


func title() -> String:
	return TITLE_TEXT


func frame_size() -> Vector2:
	var view := Layout.viewport_size() if is_inside_tree() else Vector2(1920, 1080)
	return Vector2(minf(FRAME.x, floorf(view.x * HEIGHT_SHARE)), minf(FRAME.y, floorf(view.y * HEIGHT_SHARE)))


func scrolls_on_desktop() -> bool:
	return true


func frame_surface() -> Control:
	var surface := Panel.new()
	surface.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_BG, 1.0),
		RiftStyle.color(Palette.RIFT_TEAL, 0.55), 1, RiftStyle.BEVEL_FRAME))
	return surface


func build() -> void:
	body.add_theme_constant_override(&"separation", 12)
	_intro = RiftStyle.para(INTRO, 19, RiftStyle.color(Palette.RIFT_TEXT_2))
	body.add_child(_intro)
	_gold = RiftStyle.text("", RiftStyle.CAPS, 20, RiftStyle.color(Palette.RIFT_AMBER))
	_gold.name = "Gold"
	body.add_child(_gold)
	_rows = VBoxContainer.new()
	_rows.name = "Rows"
	_rows.add_theme_constant_override(&"separation", 8)
	body.add_child(_rows)
	for def: ConsumableDef in Data.catalog.consumables:
		_rows.add_child(_row(def))


func _row(def: ConsumableDef) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = String(def.id)
	card.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.9), RiftStyle.color(Palette.RIFT_BORDER)))
	var line := flow_box(Flow.STACK_NARROW, 12)
	card.add_child(line)
	var art := PaintedIcons.rect(def.id, 56.0)
	if art != null:
		art.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		line.add_child(art)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override(&"separation", 2)
	line.add_child(words)
	words.add_child(RiftStyle.text(def.display_name, RiftStyle.NAME, 22, RiftStyle.color(Palette.RIFT_TEXT)))
	words.add_child(RiftStyle.para(def.text(), 17, RiftStyle.color(Palette.RIFT_TEXT_2)))
	var held := RiftStyle.text("", RiftStyle.CAPS, 16, RiftStyle.color(Palette.RIFT_TEAL))
	words.add_child(held)
	_held_labels[def.id] = held
	var buy := Button.new()
	buy.name = "Buy"
	buy.set_meta(UiNav.KEY_META, String(def.id))
	RiftStyle.style_button(buy, Palette.RIFT_AMBER, 18)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Layout.set_min(buy, Vector2(190, 48))
	buy.pressed.connect(_on_buy.bind(def.id))
	line.add_child(buy)
	_buy_buttons[def.id] = buy
	return card


func content_key() -> String:
	return "supplies" # The rows never change; their figures do (refresh_light).


func refresh() -> void:
	refresh_light()


func refresh_light() -> void:
	var state := Game.state
	if state == null or _gold == null:
		return
	_gold.text = GOLD_TEXT % UiFormat.short_text(state.gold)
	_gold.tooltip_text = UiFormat.int_text(state.gold)
	for def: ConsumableDef in Data.catalog.consumables:
		_held_labels[def.id].text = HELD_TEXT % [Supplies.count(state, def.id), def.stack_max]
		var price := Supplies.price(state, def)
		var button := _buy_buttons[def.id]
		var check := Supplies.check_buy(state, def)
		button.disabled = check != Supplies.Buy.OK
		button.text = FULL_TEXT if check == Supplies.Buy.FULL else BUY_TEXT % UiFormat.short_text(price)
		match check:
			Supplies.Buy.FULL:
				button.tooltip_text = FULL_TIP
			Supplies.Buy.NO_GOLD:
				button.tooltip_text = NEED_TIP % UiFormat.short_text(price - state.gold)
			_:
				button.tooltip_text = BUY_TIP % UiFormat.int_text(price)


func apply_layout() -> void:
	title_label().add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_TEXT))
	RiftStyle.refit(self)


func buy_button(id: StringName) -> Button:
	return _buy_buttons.get(id)


func _on_buy(id: StringName) -> void:
	var now := Time.get_ticks_msec()
	if now < _locked_until:
		return
	_locked_until = now + int(LOCK_S * 1000.0)
	if Game.buy_supply(id) == Supplies.Buy.OK:
		Audio.play_sfx(&"click")
	refresh_light()
