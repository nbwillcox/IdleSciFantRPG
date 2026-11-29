class_name GearSlotCard
extends PanelContainer
## One equipped slot in the Gear screen's sidebar: the slot's name, the worn piece's picture
## (ItemIcon, with the artifact layers on artifacts), full name (in its rarity's color, the rarity
## word first), item level and main stat, its bonus stats, and, when GearItem.is_artifact() says
## so, an ARTIFACT badge with its effect from the balance. The border takes the rarity's color.
## An empty slot says so in words. `details` folds the bonus stats and the badge away (the mobile
## layout's summary; the picture's emblem still marks an artifact). Hover shows GearTooltip.

const ART_PX: float = 80.0

var slot: int = 0
var _art: ItemIcon
var _item: GearItem
var _slot_label: Label
var _name: Label
var _main: Label
var _bonus: Label
var _artifact: PanelContainer
var _details: bool = true
var _has_item: bool = false
var _has_bonus: bool = false


func _init(gear_slot: int) -> void:
	slot = gear_slot
	name = "Slot_%d" % gear_slot
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	# Focusable so keys can reach the worn piece and show its tooltip.
	focus_mode = Control.FOCUS_ALL
	set_meta(UiNav.KEY_META, "worn:%d" % gear_slot)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	add_child(row)
	_art = ItemIcon.new(ART_PX)
	_art.show_empty(gear_slot)
	row.add_child(_art)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override(&"separation", 0)
	row.add_child(words)
	_slot_label = RiftStyle.text(UiFormat.slot_name(gear_slot).to_upper(), RiftStyle.CAPS, 16, RiftStyle.color(Palette.RIFT_TEXT_2))
	words.add_child(_slot_label)
	_name = RiftStyle.para("", 24, RiftStyle.color(Palette.RIFT_TEXT))
	_name.theme_type_variation = RiftStyle.NAME
	words.add_child(_name)
	_main = RiftStyle.para("", 19, RiftStyle.color(Palette.RIFT_TEXT))
	words.add_child(_main)
	_bonus = RiftStyle.para("", 19, RiftStyle.color(Palette.RIFT_TEXT))
	words.add_child(_bonus)
	_artifact = ItemIcon.badge("", 16)
	words.add_child(_artifact)


## Fills the card from the worn piece (null for an empty slot).
func show_item(item: GearItem, item_score: int, unit_name: String, catalog: Catalog, b: BalanceConfig) -> void:
	_has_item = item != null
	_item = item
	var tint := GearText.rarity_color(item.tier, catalog) if item != null else RiftStyle.color(Palette.RIFT_BORDER)
	add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.96),
		Color(tint, 0.75) if item != null else RiftStyle.color(Palette.RIFT_BORDER), 1, RiftStyle.BEVEL_CARD, 10.0))
	if item == null:
		_art.show_empty(slot)
	else:
		_art.show_item(item, catalog)
	if item == null:
		_name.text = "Empty"
		_name.add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_TEXT_2))
		_main.text = "No %s equipped." % UiFormat.slot_name(slot).to_lower()
		_has_bonus = false
		tooltip_text = "%s: empty" % UiFormat.slot_name(slot)
		accessibility_name = tooltip_text
		_apply_details()
		return
	var parts := GearText.stat_parts(item)
	_name.text = GearText.item_name(item, catalog)
	_name.add_theme_color_override(&"font_color", tint)
	_main.text = GearText.join_wrapping(PackedStringArray(["IL %s" % UiFormat.short_text(item.item_level), parts[0]]))
	_bonus.text = GearText.join_wrapping(parts.slice(1))
	_has_bonus = parts.size() > 1
	(_artifact.get_node("Words") as Label).text = GearText.artifact_line(b)
	tooltip_text = "%s\nScore for %s: %s" % [GearText.tooltip(item, catalog, b), unit_name, UiFormat.int_text(item_score)]
	accessibility_name = "%s: %s" % [UiFormat.slot_name(slot), _name.text]
	accessibility_description = tooltip_text
	_artifact.set_meta(&"special", item.is_artifact())
	_apply_details()


## Shows or folds the bonus stats and artifact line.
func set_details(on: bool) -> void:
	_details = on
	_apply_details()


func name_text() -> String:
	return _name.text


func artifact_shown() -> bool:
	return _artifact.visible


func icon() -> ItemIcon:
	return _art


## Hover shows the worn piece's picture beside the tooltip text.
func _make_custom_tooltip(for_text: String) -> Object:
	if _item == null:
		return null
	return GearTooltip.make(_item, for_text, Data.catalog, Data.balance)


func _apply_details() -> void:
	_bonus.visible = _has_item and _has_bonus and _details
	_artifact.visible = _has_item and bool(_artifact.get_meta(&"special", false)) and _details
