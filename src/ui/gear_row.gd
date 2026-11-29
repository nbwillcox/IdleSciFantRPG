class_name GearRow
extends PanelContainer
## One bag piece on the Gear screen: its art (a line icon for its gear base, tinted by rarity),
## its full name (rarity word first, in the rarity's color), category and item level, an
## ARTIFACT tag read from the item's own flag, its stats, the score change against what the
## selected unit wears in that slot (sign, figure, and the word HIGHER, LOWER or EQUAL), and
## EQUIP. The row keeps its piece's uid: the view reuses it while the piece stays in the bag.
##
## Desktop: one line. Compact (the mobile layout): the stats go under the name.

signal equip_pressed(uid: int)

const TILE_PX: float = 64.0
const ICON_PX: float = 42.0
const COMPARE_WIDTH: float = 104.0
const COMPACT_TILE_PX: float = 48.0
const COMPACT_COMPARE_WIDTH: float = 80.0
const EQUIP_TEXT: String = "EQUIP"
const SCORE_CAPTION: String = "SCORE"

var uid: int = -1
var _row: HBoxContainer
var _tile: PanelContainer
var _info: VBoxContainer
var _name: Label
var _category: Label
var _tag: Label
var _rule: ColorRect
var _stats: Label
var _value: Label
var _word: Label
var _equip: Button
var _style: StyleBoxFlat
var _hot_style: StyleBoxFlat
var _compact: bool = false
var _compare: VBoxContainer


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	_style = RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.96), RiftStyle.color(Palette.RIFT_BORDER), 1, RiftStyle.BEVEL_CARD, 10.0)
	_hot_style = RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 1.0), RiftStyle.color(Palette.RIFT_TEAL, 0.7), 1, RiftStyle.BEVEL_CARD, 10.0)
	add_theme_stylebox_override(&"panel", _style)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override(&"separation", 16)
	add_child(_row)
	_tile = PanelContainer.new()
	_tile.custom_minimum_size = Vector2(TILE_PX, TILE_PX)
	_tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(_tile)
	_info = VBoxContainer.new()
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.size_flags_stretch_ratio = 1.15
	_info.alignment = BoxContainer.ALIGNMENT_CENTER
	_info.add_theme_constant_override(&"separation", 0)
	_row.add_child(_info)
	_name = RiftStyle.para("", 25, RiftStyle.color(Palette.RIFT_TEXT))
	_name.theme_type_variation = RiftStyle.NAME
	_info.add_child(_name)
	# Category and the ARTIFACT tag wrap onto two lines where the row is narrow.
	var meta := HFlowContainer.new()
	meta.add_theme_constant_override(&"h_separation", 10)
	meta.add_theme_constant_override(&"v_separation", 0)
	_info.add_child(meta)
	_category = RiftStyle.text("", RiftStyle.CAPS, 16, RiftStyle.color(Palette.RIFT_TEXT_2))
	meta.add_child(_category)
	_tag = RiftStyle.text("ARTIFACT", RiftStyle.CAPS, 15, RiftStyle.color(Palette.RIFT_TEXT))
	meta.add_child(_tag)
	_rule = RiftStyle.rule(true, 0.8)
	_row.add_child(_rule)
	_stats = RiftStyle.para("", 20, RiftStyle.color(Palette.RIFT_TEXT))
	_stats.size_flags_stretch_ratio = 1.0
	_stats.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row.add_child(_stats)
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
	_equip.focus_entered.connect(_set_hot.bind(true))
	_equip.focus_exited.connect(_set_hot.bind(false))
	_row.add_child(_equip)
	mouse_entered.connect(_set_hot.bind(true))
	mouse_exited.connect(_set_hot.bind(false))


func equip_button() -> Button:
	return _equip


## Fills the row for `item` with its score change `delta` for the selected unit.
func show_item(item: GearItem, delta: int, item_score: int, worn: GearItem, worn_score: int, junk: bool, unit_name: String,
		catalog: Catalog, b: BalanceConfig) -> void:
	uid = item.uid
	name = "Row_%d" % item.uid
	var rarity := GearText.rarity_color(item.tier, catalog)
	_tile.add_theme_stylebox_override(&"panel", RiftStyle.box(Color(rarity, 0.08), Color(rarity, 0.45), 1, RiftStyle.BEVEL_CHIP))
	if _tile.get_child_count() == 0 or str(_tile.get_meta(&"icon", "")) != GearSort.icon_file(item.def_id, item.slot):
		for child: Node in _tile.get_children():
			child.queue_free()
		_tile.set_meta(&"icon", GearSort.icon_file(item.def_id, item.slot))
		_tile.add_child(RiftStyle.icon(GearSort.icon_file(item.def_id, item.slot), ICON_PX, rarity))
	else:
		(_tile.get_child(0) as TextureRect).self_modulate = rarity
	var full_name := GearText.item_name(item, catalog)
	_name.text = full_name
	_name.add_theme_color_override(&"font_color", rarity)
	_category.text = "%s  ·  IL %s" % [UiFormat.slot_name(item.slot).to_upper(), UiFormat.short_text(item.item_level)]
	_tag.visible = item.special
	_tag.add_theme_color_override(&"font_color", rarity)
	_stats.text = GearText.join_wrapping(GearText.stat_parts(item))
	_value.text = RiftKit.change_text(delta)
	_value.add_theme_color_override(&"font_color", RiftKit.change_color(delta))
	_word.text = RiftKit.change_word(delta)
	_word.add_theme_color_override(&"font_color", RiftKit.change_color(delta) if delta != 0 else RiftStyle.color(Palette.RIFT_TEXT_2))
	var worn_name := GearText.item_name(worn, catalog) if worn != null else "nothing"
	var lines := PackedStringArray([GearText.tooltip(item, catalog, b),
		"Score for %s: %s (equipped %s: %s)" % [unit_name, UiFormat.int_text(item_score), worn_name, UiFormat.int_text(worn_score)]])
	if junk:
		lines.append("Junk: no unit on the roster would score higher with it. Sells for %s gold." % UiFormat.int_text(Selling.value(item, catalog, b)))
	tooltip_text = "\n".join(lines)
	_equip.tooltip_text = tooltip_text
	_equip.set_meta(UiNav.KEY_META, "bag:%d" % item.uid)
	_equip.accessibility_name = "Equip %s, item level %d" % [full_name, item.item_level]
	_equip.accessibility_description = "Score %s, %s %s than %s's equipped %s." % [UiFormat.int_text(item_score),
		UiFormat.int_text(absi(delta)), "higher" if delta > 0 else ("lower" if delta < 0 else "equal"), unit_name, worn_name] \
		if delta != 0 else "Score %s, equal to %s's equipped %s." % [UiFormat.int_text(item_score), unit_name, worn_name]


## Compact: the stats go under the name and the rule hides (the mobile layout).
func set_compact(on: bool) -> void:
	if on == _compact and _stats.get_parent() != null:
		return
	_compact = on
	var home: Control = _info if on else _row
	if _stats.get_parent() != home:
		_stats.reparent(home, false)
	if not on:
		_row.move_child(_stats, _rule.get_index() + 1)
	_rule.visible = not on
	_row.add_theme_constant_override(&"separation", 10 if on else 16)
	_tile.custom_minimum_size = Vector2.ONE * (COMPACT_TILE_PX if on else TILE_PX)
	_compare.custom_minimum_size = Vector2(COMPACT_COMPARE_WIDTH if on else COMPARE_WIDTH, 0)
	_category.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if on else TextServer.AUTOWRAP_OFF
	_category.size_flags_horizontal = Control.SIZE_EXPAND_FILL if on else Control.SIZE_FILL
	RiftStyle.refit(self)


func _set_hot(on: bool) -> void:
	add_theme_stylebox_override(&"panel", _hot_style if on else _style)
