class_name PerkCard
extends PanelContainer
## One Rift Perk in the Ascension chamber: its icon, name, rank (with a pip meter when it has a
## cap: exactly level of max pips lit), the effect per rank and its limit, the total now and
## after the next rank (PerkText), and the buy area (RiftBuyButton and a status line that says
## Available, Insufficient shards, Upgrading, or Maximum rank in words, not only color).
##
## Pressing buy emits buy_pressed once; the view buys through Game and calls begin_busy() on
## success, which locks the button for LOCK_SECONDS (a double click buys one rank) and pulses
## the card. Reduce motion drops the pulse, not the lock.

signal buy_pressed(id: StringName)
## The lock after a purchase ended: the view refreshes the card.
signal settled(id: StringName)

const LOCK_SECONDS: float = 0.35
const PULSE_SECONDS: float = 0.55
const MARGIN: float = 16.0
const MOBILE_MARGIN: float = 16.0
const TILE_PX: float = 60.0
const ICON_PX: float = 38.0
const PIPS_HEIGHT: float = 6.0

const AVAILABLE_TEXT: String = "Available"
const SHORT_TEXT: String = "Insufficient shards"
const BUSY_TEXT: String = "Upgrading…"
const MAXED_TEXT: String = "Maximum rank reached"

var def: RiftPerkDef
var _name: Label
var _rank: Label
var _pips: RiftMeter
var _effect: Label
var _limit: Label
var _now: Label
var _next: Label
var _next_caption: Label
var _buy: RiftBuyButton
var _status: Label
var _tile: PanelContainer
var _hot: bool = false
var _flash: float = 0.0
var _style_normal: StyleBoxFlat
var _style_hot: StyleBoxFlat
var _style_maxed: StyleBoxFlat
var _maxed: bool = false
var _pulse: Tween


func _init(perk: RiftPerkDef) -> void:
	def = perk
	name = "Perk_%s" % perk.id
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	_style_normal = RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.96), RiftStyle.color(Palette.RIFT_BORDER), 1, RiftStyle.BEVEL_CARD, MARGIN)
	_style_hot = RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 1.0), RiftStyle.color(Palette.RIFT_TEAL, 0.75), 1, RiftStyle.BEVEL_CARD, MARGIN)
	_style_maxed = RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.96), RiftStyle.color(Palette.RIFT_TEAL, 0.35), 1, RiftStyle.BEVEL_CARD, MARGIN)
	add_theme_stylebox_override(&"panel", _style_normal)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 14)
	column.add_child(top)
	var tint := tint_token(perk)
	_tile = PanelContainer.new()
	_tile.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(tint, 0.08), RiftStyle.color(tint, 0.35), 1, RiftStyle.BEVEL_CHIP))
	_tile.custom_minimum_size = Vector2(TILE_PX, TILE_PX)
	_tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tile.add_child(RiftStyle.icon(icon_file(perk), ICON_PX, RiftStyle.color(tint)))
	top.add_child(_tile)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override(&"separation", 2)
	top.add_child(info)
	_name = RiftStyle.text(perk.display_name, RiftStyle.NAME, 25, RiftStyle.color(Palette.RIFT_TEXT))
	info.add_child(_name)
	_rank = RiftStyle.text("", RiftStyle.CAPS, 17, RiftStyle.color(Palette.RIFT_TEAL))
	info.add_child(_rank)
	_pips = RiftMeter.new()
	_pips.custom_minimum_size = Vector2(0, PIPS_HEIGHT)
	_pips.visible = perk.max_level > 0
	info.add_child(_pips)
	_effect = RiftStyle.para(PerkText.effect_line(perk), 20, RiftStyle.color(Palette.RIFT_TEXT))
	column.add_child(_effect)
	_limit = RiftStyle.para("", 18, RiftStyle.color(Palette.RIFT_TEXT_2))
	column.add_child(_limit)
	var values := HBoxContainer.new()
	values.add_theme_constant_override(&"separation", 12)
	column.add_child(values)
	_now = _value_box(values, "NOW", Palette.RIFT_TEXT, null)
	_next_caption = RiftStyle.text("NEXT RANK", RiftStyle.CAPS, 14, RiftStyle.color(Palette.RIFT_TEXT_2))
	_next = _value_box(values, "", Palette.RIFT_TEAL, _next_caption)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	_buy = RiftBuyButton.new()
	_buy.name = "Buy"
	_buy.size_flags_horizontal = Control.SIZE_FILL
	_buy.set_meta(UiNav.KEY_META, "perk_%s" % perk.id)
	_buy.pressed.connect(_on_buy)
	_buy.focus_entered.connect(_set_hot.bind(true))
	_buy.focus_exited.connect(_set_hot.bind(false))
	column.add_child(_buy)
	_status = RiftStyle.text("", RiftStyle.BODY, 18, RiftStyle.color(Palette.RIFT_TEXT_2))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_status)
	mouse_entered.connect(_set_hot.bind(true))
	mouse_exited.connect(_set_hot.bind(false))


## Icon file for a perk: assets/ui/icons/<id>.svg (each perk has its own).
static func icon_file(perk: RiftPerkDef) -> String:
	var file := "%s.svg" % perk.id
	return file if IconSources.SVG.has(file) else "shard.svg"


## Icon color: amber for gold and veterans, violet for treasure, teal for the rest.
static func tint_token(perk: RiftPerkDef) -> StringName:
	match perk.effect:
		DefEnums.PerkEffect.GOLD_PCT, DefEnums.PerkEffect.START_LEVEL:
			return Palette.RIFT_AMBER
		DefEnums.PerkEffect.RARITY_PCT:
			return Palette.RIFT_VIOLET
	return Palette.RIFT_TEAL


func buy_button() -> RiftBuyButton:
	return _buy


func is_busy() -> bool:
	return _buy.busy


## Updates every line from the game state. Keeps the busy look while the lock runs.
func refresh(state: GameState, catalog: Catalog, b: BalanceConfig) -> void:
	var level := RiftPerks.level(state, def.id)
	var check := RiftPerks.check_buy(state, def.id, catalog)
	var cost := RiftPerks.next_cost(state, def)
	_maxed = check == RiftPerks.Result.MAXED
	_rank.text = PerkText.rank_text(def, level)
	_pips.set_values(level, def.max_level, def.max_level)
	_pips.tooltip_text = "Rank %d of %d" % [level, def.max_level]
	var limit := PerkText.limit_line(def, state, b)
	_limit.text = limit
	_limit.visible = not limit.is_empty()
	_now.text = PerkText.total_text(def, state, catalog, b, 0)
	_next.text = "Max rank" if _maxed else PerkText.total_text(def, state, catalog, b, 1)
	_next.add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_TEXT_2 if _maxed else Palette.RIFT_TEAL))
	if _buy.busy:
		_buy.disabled = true
		_buy.show_word("UPGRADING")
		_status.text = BUSY_TEXT
	elif _maxed:
		_buy.disabled = true
		_buy.show_word("MAX RANK")
		_status.text = MAXED_TEXT
	else:
		_buy.disabled = check != RiftPerks.Result.OK
		_buy.show_price("UPGRADE", UiFormat.short_text(cost))
		_status.text = AVAILABLE_TEXT if check == RiftPerks.Result.OK else SHORT_TEXT
	_tint_status()
	var costs := "" if _maxed else "Next rank: %s Rift Shards (you have %s)." % [UiFormat.int_text(cost), UiFormat.int_text(state.shards)]
	tooltip_text = "%s\n%s\n%s" % [def.display_name, def.description, costs if not _maxed else MAXED_TEXT]
	_buy.tooltip_text = tooltip_text
	_buy.accessibility_name = "Upgrade %s, %s" % [def.display_name, _rank.text]
	_buy.accessibility_description = "%s %s" % [_status.text + ".", costs]
	_apply_style()


## Locks the button after a purchase and pulses the card; settled fires when the lock ends.
func begin_busy() -> void:
	_buy.busy = true
	_buy.disabled = true
	_buy.show_word("UPGRADING")
	_status.text = BUSY_TEXT
	_tint_status()
	_pulse_card()
	if is_inside_tree():
		get_tree().create_timer(LOCK_SECONDS).timeout.connect(end_busy)


## Ends the purchase lock (the timer calls it; tests may call it at once).
func end_busy() -> void:
	if not _buy.busy:
		return
	_buy.busy = false
	_buy.queue_redraw()
	settled.emit(def.id)


## After the layout changes: font floor, tile, and margins for the mobile layout.
func refit() -> void:
	RiftStyle.refit(self)
	_buy.refit()
	var margin := MOBILE_MARGIN if Layout.mobile else MARGIN
	for style: StyleBoxFlat in [_style_normal, _style_hot, _style_maxed]:
		style.set_content_margin_all(margin)


## Teal when it can be bought, amber while a purchase settles, secondary text otherwise.
func _tint_status() -> void:
	var token := Palette.RIFT_TEXT_2
	if _status.text == AVAILABLE_TEXT:
		token = Palette.RIFT_TEAL
	elif _status.text == BUSY_TEXT:
		token = Palette.RIFT_AMBER
	_status.add_theme_color_override(&"font_color", RiftStyle.color(token))


func _value_box(parent: HBoxContainer, caption: String, token: StringName, caption_label: Label) -> Label:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio = 1.0
	box.add_theme_constant_override(&"separation", 0)
	parent.add_child(box)
	var head := caption_label if caption_label != null else RiftStyle.text(caption, RiftStyle.CAPS, 14, RiftStyle.color(Palette.RIFT_TEXT_2))
	box.add_child(head)
	var value := RiftStyle.text("", RiftStyle.NAME, 22, RiftStyle.color(token))
	value.clip_text = true
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(value)
	return value


func _on_buy() -> void:
	if _buy.busy or _buy.disabled:
		return
	buy_pressed.emit(def.id)


func _set_hot(on: bool) -> void:
	_hot = on
	_apply_style()


func _apply_style() -> void:
	var style := _style_hot if _hot else (_style_maxed if _maxed else _style_normal)
	if get_theme_stylebox(&"panel") != style:
		add_theme_stylebox_override(&"panel", style)


func _pulse_card() -> void:
	if _pulse != null:
		_pulse.kill()
	if Settings.get_bool(Settings.REDUCE_MOTION) or not is_inside_tree():
		_flash = 0.0
		return
	_flash = 1.0
	_pulse = create_tween()
	_pulse.tween_method(_set_flash, 1.0, 0.0, PULSE_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_flash(value: float) -> void:
	_flash = value
	queue_redraw()


func _draw() -> void:
	if _flash <= 0.0:
		return
	var glow := RiftStyle.box(RiftStyle.color(Palette.RIFT_TEAL, 0.10 * _flash), RiftStyle.color(Palette.RIFT_TEAL, _flash), 2, RiftStyle.BEVEL_CARD)
	draw_style_box(glow, Rect2(Vector2.ZERO, size))
