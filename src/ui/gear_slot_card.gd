class_name GearSlotCard
extends PanelContainer
## One equipped slot in the Gear screen's sidebar: the slot's name with, when
## GearItem.is_artifact() says so, an ARTIFACT badge naming the effect beside it (and a PROTECTED
## badge on a protected piece); the worn piece's picture (ItemIcon, with the artifact layers on
## artifacts and a lock on a protected piece), full name (in its rarity's color, the rarity word
## first), item level and main stat, its bonus stats, and an artifact's effect in a sentence
## (Artifacts: the same words as everywhere else). The border takes the rarity's color.
## An empty slot says so in words. A PROTECT toggle marks this one piece: worn gear is never
## sold, but the mark stays with the piece when a swap sends it back to the bag. The toggle
## sits under the picture on desktop and, thumb-sized, at the card's end on the mobile layout.
## `details` folds the bonus stats, the badge and the effect away (the mobile layout's summary;
## the picture's emblem still marks an artifact). Hover shows GearTooltip.

signal protect_toggled(uid: int, on: bool)

const ART_PX: float = 80.0
const LOCK_ICON_PX: int = 18
const MOBILE_LOCK_ICON_PX: int = 30
const LOCK_SIZE: Vector2 = Vector2(ART_PX, 30)
## The toggle is a low bar on desktop: its boxes keep this much room above and below the lock.
const LOCK_MARGIN: float = 4.0
const MOBILE_LOCK_SIZE: Vector2 = Vector2(48, 48)
const PROTECT_TIP: String = "Protect this piece: when a swap sends it back to the bag, junk sales, auto-sell, and the artifact sale will skip it."
const UNPROTECT_TIP: String = "Protected: back in the bag, bulk sales and auto-sell skip this piece. Press to remove the protection."

var slot: int = 0
var _art: ItemIcon
var _item: GearItem
var _slot_label: Label
var _name: Label
var _main: Label
var _bonus: Label
var _artifact: PanelContainer
var _effect: Label
var _guard: PanelContainer
var _lock: Button
var _row: HBoxContainer
var _side: VBoxContainer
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
	_row = row
	row.add_theme_constant_override(&"separation", 16)
	add_child(row)
	_side = VBoxContainer.new()
	_side.alignment = BoxContainer.ALIGNMENT_CENTER
	_side.add_theme_constant_override(&"separation", 6)
	_side.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_side)
	_art = ItemIcon.new(ART_PX)
	_art.show_empty(gear_slot)
	_side.add_child(_art)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override(&"separation", 0)
	row.add_child(words)
	# The slot's name, then the badges on the same line (they wrap under it where the card is narrow).
	var head := HFlowContainer.new()
	head.name = "Head"
	head.add_theme_constant_override(&"h_separation", 10)
	head.add_theme_constant_override(&"v_separation", 2)
	head.mouse_filter = Control.MOUSE_FILTER_PASS
	words.add_child(head)
	_slot_label = RiftStyle.text(UiFormat.slot_name(gear_slot).to_upper(), RiftStyle.CAPS, 16, RiftStyle.color(Palette.RIFT_TEXT_2))
	_slot_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_slot_label)
	_artifact = ItemIcon.badge("", 15)
	head.add_child(_artifact)
	_guard = ItemIcon.protected_badge(15)
	head.add_child(_guard)
	_name = RiftStyle.para("", 24, RiftStyle.color(Palette.RIFT_TEXT))
	_name.theme_type_variation = RiftStyle.NAME
	words.add_child(_name)
	_main = RiftStyle.para("", 19, RiftStyle.color(Palette.RIFT_TEXT))
	words.add_child(_main)
	_bonus = RiftStyle.para("", 19, RiftStyle.color(Palette.RIFT_TEXT))
	words.add_child(_bonus)
	_effect = RiftStyle.para("", 18, ItemIcon.ARTIFACT_RED.lerp(RiftStyle.color(Palette.RIFT_TEXT), 0.55))
	_effect.name = "Effect"
	words.add_child(_effect)
	_lock = Button.new()
	_lock.name = "Protect"
	_lock.toggle_mode = true
	_lock.icon = GearRow.LOCK_ICON
	_lock.expand_icon = true
	_lock.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_lock.set_meta(UiNav.KEY_META, "worn_protect:%d" % gear_slot)
	RiftStyle.style_button(_lock, Palette.RIFT_TEAL, 18)
	_lock.add_theme_constant_override(&"icon_max_width", LOCK_ICON_PX)
	var teal := RiftStyle.color(Palette.RIFT_TEAL)
	var chosen := RiftStyle.box(Color(teal, 0.22), teal, 2, RiftStyle.BEVEL_BUTTON, 10.0)
	_lock.add_theme_stylebox_override(&"pressed", chosen)
	_lock.add_theme_stylebox_override(&"hover_pressed", chosen)
	_lock.add_theme_color_override(&"icon_normal_color", RiftStyle.color(Palette.RIFT_TEXT_2))
	for box_name: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		var slim := _lock.get_theme_stylebox(box_name).duplicate() as StyleBoxFlat
		slim.content_margin_top = LOCK_MARGIN
		slim.content_margin_bottom = LOCK_MARGIN
		_lock.add_theme_stylebox_override(box_name, slim)
	_lock.toggled.connect(_on_lock_toggled)
	_side.add_child(_lock)
	_place_lock()


## Desktop: under the picture, as wide as it. Mobile: at the card's end, thumb-sized.
func _place_lock() -> void:
	var home: Control = _row if Layout.mobile else _side
	if _lock.get_parent() != home:
		_lock.reparent(home, false)
	Layout.set_min(_lock, MOBILE_LOCK_SIZE if Layout.mobile else LOCK_SIZE)
	_lock.add_theme_constant_override(&"icon_max_width", MOBILE_LOCK_ICON_PX if Layout.mobile else LOCK_ICON_PX)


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
	_place_lock()
	_lock.visible = item != null
	if item == null:
		_name.text = "Empty"
		_name.add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_TEXT_2))
		_main.text = "No %s equipped." % UiFormat.slot_name(slot).to_lower()
		_has_bonus = false
		_effect.text = ""
		tooltip_text = "%s: empty" % UiFormat.slot_name(slot)
		accessibility_name = tooltip_text
		_artifact.set_meta(&"special", false)
		_apply_details()
		return
	var parts := GearText.stat_parts(item)
	_name.text = GearText.item_name(item, catalog)
	_name.add_theme_color_override(&"font_color", tint)
	_main.text = GearText.join_wrapping(PackedStringArray(["IL %s" % UiFormat.short_text(item.item_level), parts[0]]))
	_bonus.text = GearText.join_wrapping(parts.slice(1))
	_has_bonus = parts.size() > 1
	# The mobile layout: the word alone (the sentence under it starts with the effect's name),
	# so a long effect name never widens the card past the screen.
	(_artifact.get_node("Words") as Label).text = Artifacts.ARTIFACT_WORD if Layout.mobile else GearText.badge_text(item, catalog)
	_effect.text = GearText.effect_line(item, catalog, b)
	tooltip_text = "%s\nScore for %s: %s" % [GearText.tooltip(item, catalog, b), unit_name, UiFormat.int_text(item_score)]
	accessibility_name = "%s: %s" % [UiFormat.slot_name(slot), _name.text]
	accessibility_description = tooltip_text
	_artifact.set_meta(&"special", item.is_artifact())
	_lock.set_pressed_no_signal(item.protected)
	_lock.disabled = item.relic
	_lock.tooltip_text = GearRow.RELIC_TIP if item.relic else (UNPROTECT_TIP if item.protected else PROTECT_TIP)
	_lock.accessibility_name = ("Remove protection from %s" if item.protected else "Protect %s") % _name.text
	_lock.accessibility_description = _lock.tooltip_text
	_apply_details()


## Shows or folds the bonus stats, the artifact badge, and the effect's sentence.
func set_details(on: bool) -> void:
	_details = on
	_apply_details()


func name_text() -> String:
	return _name.text


func artifact_shown() -> bool:
	return _artifact.visible


## The ARTIFACT badge's words ("ARTIFACT  ·  OVERCHARGE").
func artifact_badge_text() -> String:
	return (_artifact.get_node("Words") as Label).text


## The artifact's effect sentence shown on the card ("" when folded or ordinary).
func effect_text() -> String:
	return _effect.text if _effect.visible else ""


func protected_badge_shown() -> bool:
	return _guard.visible


## The PROTECT toggle (hidden on an empty slot).
func protect_button() -> Button:
	return _lock


func icon() -> ItemIcon:
	return _art


## Hover shows the worn piece's picture beside the tooltip text.
func _make_custom_tooltip(for_text: String) -> Object:
	if _item == null:
		return null
	return GearTooltip.make(_item, for_text, Data.catalog, Data.balance)


func _on_lock_toggled(on: bool) -> void:
	if _item != null:
		protect_toggled.emit(_item.uid, on)


func _apply_details() -> void:
	var special := _has_item and bool(_artifact.get_meta(&"special", false))
	_bonus.visible = _has_item and _has_bonus and _details
	_artifact.visible = special and _details
	_effect.visible = special and _details and not _effect.text.is_empty()
	# The PROTECTED badge is short and matters when deciding a sale: it shows folded too.
	_guard.visible = _has_item and _item.protected
