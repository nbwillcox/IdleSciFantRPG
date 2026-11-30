class_name GearRow
extends PanelContainer
## One bag piece on the Gear screen: its picture (ItemIcon: the gear base's art in a rarity frame,
## with the artifact layers on artifacts and a lock on protected pieces), its full name (rarity
## word first, in the rarity's color), category and item level, an ARTIFACT badge naming its
## effect (read from GearItem.is_artifact()), a PROTECTED badge, its stats, an artifact's effect
## in a sentence (the same sentence everywhere: Artifacts), the score change against what the
## selected unit wears in that slot (sign, figure, and the word HIGHER, LOWER or EQUAL), and its
## actions: EQUIP, PROTECT (a toggle on this one piece), and SELL (this one piece, for its price).
## The row keeps its piece's uid: the view reuses it while the piece stays in the bag.
##
## Hovering the row shows GearTooltip (the picture beside the tooltip text). The text ends with
## the stat-by-stat difference against the selected unit's worn piece (GearCompare).
##
## Desktop: one line. Compact (the mobile layout): the stats go under the name, and PROTECT and
## SELL get a line of their own under the piece, thumb-sized and in words.

signal equip_pressed(uid: int)
signal protect_toggled(uid: int, on: bool)
signal sell_pressed(uid: int)

const TILE_PX: float = 64.0
const COMPARE_WIDTH: float = 96.0
const ROW_GAP: int = 12
const COMPACT_ROW_GAP: int = 10
const COMPACT_TILE_PX: float = 48.0
const COMPACT_COMPARE_WIDTH: float = 80.0
const EQUIP_TEXT: String = "EQUIP"
const SELL_TEXT: String = "SELL"
const SELL_PRICE_TEXT: String = "SELL  ·  +%s"
const PROTECT_TEXT: String = "PROTECT"
const PROTECTED_TEXT: String = "PROTECTED"
const SCORE_CAPTION: String = "SCORE"
const PROTECT_TIP: String = "Protect this piece: junk sales, auto-sell, and the artifact sale will skip it, and a full bag will never discard it."
const UNPROTECT_TIP: String = "Protected: bulk sales and auto-sell skip this piece. Press to remove the protection."
const SELL_TIP: String = "Sell this piece for %s gold."
const SELL_ASKS_TIP: String = "Sell this piece for %s gold. You confirm first."
const RELIC_TIP: String = "A mythic relic is permanent: it is never sold or discarded."
const LOCK_ICON: Texture2D = preload("res://assets/ui/icons/lock.svg")
const LOCK_ICON_PX: int = 22
const COMPACT_LOCK_ICON_PX: int = 30
const ACTION_SIZE: Vector2 = Vector2(46, 52)
const SELL_SIZE: Vector2 = Vector2(68, 52)

var uid: int = -1
var _frame: VBoxContainer
var _row: HBoxContainer
var _actions: HBoxContainer
var _icon: ItemIcon
var _item: GearItem
var _info: VBoxContainer
var _name: Label
var _category: Label
var _tag: PanelContainer
var _guard: PanelContainer
var _meta: HFlowContainer
var _rule: ColorRect
var _facts: VBoxContainer
var _stats: Label
var _effect: Label
var _value: Label
var _word: Label
var _equip: Button
var _lock: Button
var _sell: Button
var _style: StyleBoxFlat
var _hot_style: StyleBoxFlat
var _compact: bool = false
var _compare: VBoxContainer
var _price: int = 0
var _asks: bool = false


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	_style = RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.96), RiftStyle.color(Palette.RIFT_BORDER), 1, RiftStyle.BEVEL_CARD, 10.0)
	_hot_style = RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 1.0), RiftStyle.color(Palette.RIFT_TEAL, 0.7), 1, RiftStyle.BEVEL_CARD, 10.0)
	add_theme_stylebox_override(&"panel", _style)
	_frame = VBoxContainer.new()
	_frame.add_theme_constant_override(&"separation", 8)
	_frame.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_frame)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override(&"separation", ROW_GAP)
	_row.mouse_filter = Control.MOUSE_FILTER_PASS
	_frame.add_child(_row)
	_icon = ItemIcon.new(TILE_PX)
	_row.add_child(_icon)
	_info = VBoxContainer.new()
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.size_flags_stretch_ratio = 1.0
	_info.alignment = BoxContainer.ALIGNMENT_CENTER
	_info.add_theme_constant_override(&"separation", 0)
	_info.mouse_filter = Control.MOUSE_FILTER_PASS
	_row.add_child(_info)
	_name = RiftStyle.para("", 25, RiftStyle.color(Palette.RIFT_TEXT))
	_name.theme_type_variation = RiftStyle.NAME
	_info.add_child(_name)
	# Category and the badges wrap onto more lines where the row is narrow.
	var meta := HFlowContainer.new()
	_meta = meta
	meta.add_theme_constant_override(&"h_separation", 10)
	meta.add_theme_constant_override(&"v_separation", 2)
	meta.mouse_filter = Control.MOUSE_FILTER_PASS
	_info.add_child(meta)
	_category = RiftStyle.text("", RiftStyle.CAPS, 16, RiftStyle.color(Palette.RIFT_TEXT_2))
	meta.add_child(_category)
	_tag = ItemIcon.badge("", 15)
	meta.add_child(_tag)
	_guard = ItemIcon.protected_badge(15)
	meta.add_child(_guard)
	_rule = RiftStyle.rule(true, 0.8)
	_row.add_child(_rule)
	_facts = VBoxContainer.new()
	_facts.name = "Facts"
	_facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_facts.size_flags_stretch_ratio = 1.0
	_facts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_facts.add_theme_constant_override(&"separation", 0)
	_facts.mouse_filter = Control.MOUSE_FILTER_PASS
	_row.add_child(_facts)
	_stats = RiftStyle.para("", 20, RiftStyle.color(Palette.RIFT_TEXT))
	_facts.add_child(_stats)
	_effect = RiftStyle.para("", 18, ItemIcon.ARTIFACT_RED.lerp(RiftStyle.color(Palette.RIFT_TEXT), 0.55))
	_effect.name = "Effect"
	_facts.add_child(_effect)
	var compare := VBoxContainer.new()
	_compare = compare
	compare.custom_minimum_size = Vector2(COMPARE_WIDTH, 0)
	compare.alignment = BoxContainer.ALIGNMENT_CENTER
	compare.add_theme_constant_override(&"separation", -2)
	compare.mouse_filter = Control.MOUSE_FILTER_PASS
	_row.add_child(compare)
	var caption := RiftStyle.text(SCORE_CAPTION, RiftStyle.CAPS, 14, RiftStyle.color(Palette.RIFT_TEXT_2))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	compare.add_child(caption)
	_value = RiftStyle.text("", RiftStyle.NAME, 28, RiftStyle.color(Palette.RIFT_TEXT))
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	compare.add_child(_value)
	_word = RiftStyle.text("", RiftStyle.CAPS, 14, RiftStyle.color(Palette.RIFT_TEXT_2))
	_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	compare.add_child(_word)
	_equip = Button.new()
	_equip.name = "Equip"
	_equip.text = EQUIP_TEXT
	_equip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	RiftStyle.style_button(_equip, Palette.RIFT_TEAL, 22)
	Layout.set_min(_equip, Vector2(120, 52))
	_equip.pressed.connect(func() -> void: equip_pressed.emit(uid))
	_row.add_child(_equip)
	_lock = Button.new()
	_lock.name = "Protect"
	_lock.toggle_mode = true
	_lock.icon = LOCK_ICON
	_lock.expand_icon = true
	_lock.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	RiftStyle.style_button(_lock, Palette.RIFT_TEAL, 18)
	_lock.add_theme_constant_override(&"icon_max_width", LOCK_ICON_PX)
	var teal := RiftStyle.color(Palette.RIFT_TEAL)
	var chosen := RiftStyle.box(Color(teal, 0.22), teal, 2, RiftStyle.BEVEL_BUTTON, 10.0)
	_lock.add_theme_stylebox_override(&"pressed", chosen)
	_lock.add_theme_stylebox_override(&"hover_pressed", chosen)
	_lock.add_theme_color_override(&"icon_normal_color", RiftStyle.color(Palette.RIFT_TEXT_2))
	Layout.set_min(_lock, ACTION_SIZE)
	_lock.toggled.connect(func(on: bool) -> void: protect_toggled.emit(uid, on))
	_row.add_child(_lock)
	_sell = Button.new()
	_sell.name = "Sell"
	_sell.text = SELL_TEXT
	_sell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	RiftStyle.style_button(_sell, Palette.RIFT_AMBER, 18)
	Layout.set_min(_sell, SELL_SIZE)
	_sell.pressed.connect(func() -> void: sell_pressed.emit(uid))
	_row.add_child(_sell)
	_actions = HBoxContainer.new()
	_actions.name = "Actions"
	_actions.add_theme_constant_override(&"separation", 10)
	_actions.visible = false
	_frame.add_child(_actions)
	for button: Button in [_equip, _lock, _sell]:
		button.focus_entered.connect(_set_hot.bind(true))
		button.focus_exited.connect(_set_hot.bind(false))
	mouse_entered.connect(_set_hot.bind(true))
	mouse_exited.connect(_set_hot.bind(false))


func equip_button() -> Button:
	return _equip


## The PROTECT toggle (pressed while the piece is protected).
func protect_button() -> Button:
	return _lock


func sell_button() -> Button:
	return _sell


func icon() -> ItemIcon:
	return _icon


func artifact_badge_shown() -> bool:
	return _tag.visible


## The ARTIFACT badge's words ("ARTIFACT  ·  OVERCHARGE").
func artifact_badge_text() -> String:
	return (_tag.get_node("Words") as Label).text


func protected_badge_shown() -> bool:
	return _guard.visible


## The artifact's effect sentence shown on the row ("" on an ordinary piece).
func effect_text() -> String:
	return _effect.text if _effect.visible else ""


## Whether pressing SELL asks first (a protected piece or an artifact).
func sell_asks() -> bool:
	return _asks


## Hover shows the piece's picture beside the tooltip text.
func _make_custom_tooltip(for_text: String) -> Object:
	if _item == null:
		return null
	return GearTooltip.make(_item, for_text, Data.catalog, Data.balance)


## Fills the row for `item` with its score change `delta` for the selected unit.
func show_item(item: GearItem, delta: int, item_score: int, worn: GearItem, worn_score: int, junk: bool, unit_name: String,
		catalog: Catalog, b: BalanceConfig) -> void:
	uid = item.uid
	_item = item
	name = "Row_%d" % item.uid
	var rarity := GearText.rarity_color(item.tier, catalog)
	_icon.show_item(item, catalog)
	var full_name := GearText.item_name(item, catalog)
	_name.text = full_name
	_name.add_theme_color_override(&"font_color", rarity)
	_category.text = "%s  ·  IL %s" % [UiFormat.slot_name(item.slot).to_upper(), UiFormat.short_text(item.item_level)]
	_tag.visible = item.is_artifact()
	# Compact: the word alone (the effect's sentence under the stats starts with its name), so
	# a long effect name never widens the row past a phone's screen.
	(_tag.get_node("Words") as Label).text = Artifacts.ARTIFACT_WORD if _compact else GearText.badge_text(item, catalog)
	_guard.visible = item.protected
	_stats.text = GearText.join_wrapping(GearText.stat_parts(item))
	_effect.text = GearText.effect_line(item, catalog, b)
	_effect.visible = not _effect.text.is_empty()
	_value.text = RiftKit.change_text(delta)
	_value.add_theme_color_override(&"font_color", RiftKit.change_color(delta))
	_word.text = RiftKit.change_word(delta)
	_word.add_theme_color_override(&"font_color", RiftKit.change_color(delta) if delta != 0 else RiftStyle.color(Palette.RIFT_TEXT_2))
	var worn_name := GearText.item_name(worn, catalog) if worn != null else "nothing"
	var lines := PackedStringArray([GearText.tooltip(item, catalog, b), GearCompare.block(item, worn, unit_name, catalog, b),
		"Score for %s: %s (equipped %s: %s)" % [unit_name, UiFormat.int_text(item_score), worn_name, UiFormat.int_text(worn_score)]])
	_price = Selling.value(item, catalog, b)
	if junk:
		lines.append("Junk: no unit on the roster would score higher with it. Sells for %s gold." % UiFormat.int_text(_price))
	tooltip_text = "\n".join(lines)
	_equip.tooltip_text = tooltip_text
	_equip.set_meta(UiNav.KEY_META, "bag:%d" % item.uid)
	_equip.accessibility_name = "Equip %s, item level %d" % [full_name, item.item_level]
	_equip.accessibility_description = "Score %s, %s %s than %s's equipped %s." % [UiFormat.int_text(item_score),
		UiFormat.int_text(absi(delta)), "higher" if delta > 0 else ("lower" if delta < 0 else "equal"), unit_name, worn_name] \
		if delta != 0 else "Score %s, equal to %s's equipped %s." % [UiFormat.int_text(item_score), unit_name, worn_name]
	_show_actions(item, full_name)


## PROTECT and SELL for this piece. A relic has neither: it is permanent already.
func _show_actions(item: GearItem, full_name: String) -> void:
	_lock.set_meta(UiNav.KEY_META, "protect:%d" % item.uid)
	_sell.set_meta(UiNav.KEY_META, "sell:%d" % item.uid)
	_lock.set_pressed_no_signal(item.protected)
	_lock.disabled = item.relic
	_sell.disabled = item.relic
	_asks = item.protected or item.is_artifact()
	if item.relic:
		_lock.tooltip_text = RELIC_TIP
		_sell.tooltip_text = RELIC_TIP
	else:
		_lock.tooltip_text = UNPROTECT_TIP if item.protected else PROTECT_TIP
		_sell.tooltip_text = (SELL_ASKS_TIP if _asks else SELL_TIP) % UiFormat.int_text(_price)
	_lock.accessibility_name = ("Remove protection from %s" if item.protected else "Protect %s") % full_name
	_lock.accessibility_description = _lock.tooltip_text
	_sell.accessibility_name = "Sell %s for %s gold" % [full_name, UiFormat.int_text(_price)]
	_sell.accessibility_description = _sell.tooltip_text
	_label_actions()


## Desktop: the lock alone (its badge and tooltip carry the words) and SELL. Compact: both in
## words, the sale with its price.
func _label_actions() -> void:
	_lock.text = (PROTECTED_TEXT if _lock.button_pressed else PROTECT_TEXT) if _compact else ""
	_sell.text = SELL_PRICE_TEXT % UiFormat.short_text(_price) if _compact else SELL_TEXT


## Compact: the stats go under the name, the badges get their own lines under the category
## (beside it, a narrow column squeezed the category into a letter-wide strip), the rule hides,
## and PROTECT and SELL move to a line of their own (the mobile layout).
func set_compact(on: bool) -> void:
	if on == _compact and _facts.get_parent() != null:
		return
	_compact = on
	var home: Control = _info if on else _row
	if _facts.get_parent() != home:
		_facts.reparent(home, false)
	if not on:
		_row.move_child(_facts, _rule.get_index() + 1)
	var tag_home: Control = _info if on else _meta
	for badge: Control in [_tag, _guard]:
		if badge.get_parent() != tag_home:
			badge.reparent(tag_home, false)
	if on:
		_info.move_child(_tag, _meta.get_index() + 1)
		_info.move_child(_guard, _tag.get_index() + 1)
	var action_home: Control = _actions if on else _row
	for button: Button in [_lock, _sell]:
		if button.get_parent() != action_home:
			button.reparent(action_home, false)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if on else Control.SIZE_FILL
	_lock.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if on else HORIZONTAL_ALIGNMENT_CENTER
	_lock.add_theme_constant_override(&"icon_max_width", COMPACT_LOCK_ICON_PX if on else LOCK_ICON_PX)
	_actions.visible = on
	_rule.visible = not on
	_row.add_theme_constant_override(&"separation", COMPACT_ROW_GAP if on else ROW_GAP)
	_icon.set_px(COMPACT_TILE_PX if on else TILE_PX)
	_compare.custom_minimum_size = Vector2(COMPACT_COMPARE_WIDTH if on else COMPARE_WIDTH, 0)
	_category.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if on else TextServer.AUTOWRAP_OFF
	_category.size_flags_horizontal = Control.SIZE_EXPAND_FILL if on else Control.SIZE_FILL
	_label_actions()
	RiftStyle.refit(self)


func _set_hot(on: bool) -> void:
	add_theme_stylebox_override(&"panel", _hot_style if on else _style)
