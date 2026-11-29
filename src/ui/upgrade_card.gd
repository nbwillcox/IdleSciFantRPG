class_name UpgradeCard
extends PanelContainer
## One squad upgrade track on the Upgrades screen: its emblem, full name, level, the bonus it
## gives now (level x pct_per_level, as Upgrades.bonus_pct adds it), the price of the next level
## (RiftPriceButton: a gold coin and the short price; the full figure is in the tooltip), and a
## status line in words: Available, Need N gold (the exact shortfall, when it fits in full
## digits), or Insufficient gold. Prices and checks come from Upgrades.
##
## Pressing buy emits buy_pressed once; the view buys through Game and calls begin_busy() on
## success, which locks the button for LOCK_SECONDS (a double click buys one level).

signal buy_pressed(id: StringName)
signal settled(id: StringName)

const LOCK_SECONDS: float = 0.35
const TILE_PX: float = 76.0
const ICON_PX: float = 50.0
const AVAILABLE_TEXT: String = "Available"
const NEED_TEXT: String = "Need %s gold"
const SHORT_TEXT: String = "Insufficient gold"
const MAXED_TEXT: String = "Maximum level reached"
const BUSY_TEXT: String = "Upgrading..."

var def: UpgradeDef
var _name: Label
var _level: Label
var _effect: Label
var _buy: RiftPriceButton
var _status: Label
var _style: StyleBoxFlat
var _hot_style: StyleBoxFlat


func _init(track: UpgradeDef) -> void:
	def = track
	name = "Upgrade_%s" % track.id
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	_style = RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.96), RiftStyle.color(Palette.RIFT_BORDER), 1, RiftStyle.BEVEL_CARD, 14.0)
	_hot_style = RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 1.0), RiftStyle.color(Palette.RIFT_TEAL, 0.75), 1, RiftStyle.BEVEL_CARD, 14.0)
	add_theme_stylebox_override(&"panel", _style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 16)
	column.add_child(top)
	top.add_child(RiftKit.tile(icon_file(track), TILE_PX, ICON_PX, tint_token(track)))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override(&"separation", 0)
	top.add_child(info)
	_name = RiftStyle.para(track.display_name, 26, RiftStyle.color(Palette.RIFT_TEXT))
	_name.theme_type_variation = RiftStyle.NAME
	info.add_child(_name)
	_level = RiftStyle.text("", RiftStyle.CAPS, 18, RiftStyle.color(Palette.RIFT_TEAL))
	info.add_child(_level)
	_effect = RiftStyle.para("", 20, RiftStyle.color(Palette.RIFT_TEXT))
	info.add_child(_effect)
	column.add_child(RiftKit.spacer())
	_buy = RiftPriceButton.new("coin.svg", Palette.RIFT_TEAL, Palette.RIFT_AMBER)
	_buy.name = "Buy"
	_buy.set_meta(UiNav.KEY_META, "buy:%s" % track.id)
	_buy.pressed.connect(_on_buy)
	_buy.focus_entered.connect(_set_hot.bind(true))
	_buy.focus_exited.connect(_set_hot.bind(false))
	column.add_child(_buy)
	_status = RiftStyle.text("", RiftStyle.BODY, 19, RiftStyle.color(Palette.RIFT_TEXT_2))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_status)
	mouse_entered.connect(_set_hot.bind(true))
	mouse_exited.connect(_set_hot.bind(false))


## The emblem for a track's effect: a shield, a charged cell, a coin contract, an archive.
static func icon_file(track: UpgradeDef) -> String:
	match track.effect:
		DefEnums.UpgradeEffect.DAMAGE:
			return "up_cells.svg"
		DefEnums.UpgradeEffect.GOLD:
			return "up_contracts.svg"
		DefEnums.UpgradeEffect.XP:
			return "up_archive.svg"
	return "up_plating.svg"


static func tint_token(track: UpgradeDef) -> StringName:
	match track.effect:
		DefEnums.UpgradeEffect.GOLD:
			return Palette.RIFT_AMBER
		DefEnums.UpgradeEffect.XP:
			return Palette.RIFT_VIOLET
	return Palette.RIFT_TEAL


## The status line under the button for `check` at `cost` with `gold` on hand.
static func status_for(check: Upgrades.Result, cost: int, gold: int) -> String:
	match check:
		Upgrades.Result.OK:
			return AVAILABLE_TEXT
		Upgrades.Result.MAXED:
			return MAXED_TEXT
	var short := cost - gold
	return NEED_TEXT % UiFormat.int_text(short) if short < UiFormat.SHORT_FROM else SHORT_TEXT


func buy_button() -> RiftPriceButton:
	return _buy


func status_text() -> String:
	return _status.text


func is_busy() -> bool:
	return _buy.busy


func refresh(state: GameState, catalog: Catalog) -> void:
	var level := Upgrades.level(state, def.id)
	var check := Upgrades.check_buy(state, def.id, catalog)
	var cost := Upgrades.next_cost(state, def)
	var effect := UiFormat.upgrade_effect_name(def.effect)
	_level.text = "LV %s" % UiFormat.short_text(level)
	_effect.text = "+%s%% %s" % [UiFormat.short_text(level * def.pct_per_level), effect]
	if _buy.busy:
		_buy.disabled = true
		_buy.show_word("UPGRADING")
		_status.text = BUSY_TEXT
	elif check == Upgrades.Result.MAXED:
		_buy.disabled = true
		_buy.show_word("MAX LEVEL")
		_status.text = MAXED_TEXT
	else:
		_buy.disabled = check != Upgrades.Result.OK
		_buy.show_price("UPGRADE", UiFormat.short_text(cost))
		_status.text = status_for(check, cost, state.gold)
	_status.add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_TEAL if check == Upgrades.Result.OK else Palette.RIFT_TEXT_2))
	var next := "+%s%% %s at level %s" % [UiFormat.int_text((level + 1) * def.pct_per_level), effect, UiFormat.int_text(level + 1)]
	var price := "" if check == Upgrades.Result.MAXED else "\nNext level: %s for %s gold (you have %s)." % [next, UiFormat.int_text(cost), UiFormat.int_text(state.gold)]
	tooltip_text = "%s\n%s%s" % [def.display_name, def.flavor_text, price]
	_buy.tooltip_text = tooltip_text
	_buy.accessibility_name = "Upgrade %s, level %d" % [def.display_name, level]
	_buy.accessibility_description = "%s. Costs %s gold." % [_status.text, UiFormat.int_text(cost)]


## Locks the button after a purchase; settled fires when the lock ends.
func begin_busy() -> void:
	_buy.busy = true
	_buy.disabled = true
	_buy.show_word("UPGRADING")
	_status.text = BUSY_TEXT
	if is_inside_tree():
		get_tree().create_timer(LOCK_SECONDS).timeout.connect(end_busy)


func end_busy() -> void:
	if not _buy.busy:
		return
	_buy.busy = false
	_buy.queue_redraw()
	settled.emit(def.id)


func refit() -> void:
	RiftStyle.refit(self)
	_buy.refit()


func _on_buy() -> void:
	if _buy.busy or _buy.disabled:
		return
	buy_pressed.emit(def.id)


func _set_hot(on: bool) -> void:
	add_theme_stylebox_override(&"panel", _hot_style if on else _style)
