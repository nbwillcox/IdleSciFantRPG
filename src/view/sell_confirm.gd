class_name SellConfirm
extends OverlayPanel
## Confirms a bulk sale from the Gear screen, or turning on auto-sell for artifacts (which sells
## the bag's artifacts at once). It shows the exact pieces it will sell, counted by rarity, and
## the gold, from the same rules the sale uses (Selling): junk, or bag artifacts; worn gear is
## never in the bag, so never sold. An artifact sale also lists each artifact it sells, with its
## picture (ItemIcon), name, and price. Opening it changes nothing.
##
## The set shown is the set sold. Confirm checks it again first: when loot, auto-equip, or
## auto-sell changed it while the dialog was open, nothing is sold and the dialog shows the new
## figures to confirm again. Confirm acts once (a second press does nothing); Cancel, Esc, or B
## close it and change nothing. Keys start on Cancel. The Gear screen adds it beside itself in
## Overlays on first use.
##
## One piece (Kind.ONE, open_for_piece): selling a protected piece or an artifact by hand asks
## here first, on its own, naming the piece. This is the only way a protected piece is sold:
## Game.sell_item refuses it until this confirmation says the player agreed (Selling.sell_one).

signal finished(done: bool)

enum Kind { JUNK, ARTIFACTS, AUTO_ARTIFACTS, ONE }

const FRAME: Vector2 = Vector2(900, 640)
const HEIGHT_SHARE: float = 0.9
const TITLES: PackedStringArray = ["SELL ALL JUNK", "SELL BAG ARTIFACTS", "AUTO-SELL ARTIFACTS", "SELL THIS PIECE"]
const PROTECTED_TITLE: String = "SELL PROTECTED PIECE"
const CONFIRMS: PackedStringArray = ["SELL %d FOR %s GOLD", "SELL %d FOR %s GOLD", "TURN ON", "SELL FOR %s GOLD"]
const ONE_WHY: String = "This sells one piece from the bag by hand. A sale cannot be undone."
const ONE_PROTECTED_WHY: String = "This piece is PROTECTED: junk sales, auto-sell, and the artifact sale skip it. Selling it here is the only way it leaves the bag, and a sale cannot be undone."
const ONE_ARTIFACT_WHY: String = "This is an artifact. %s. A sale cannot be undone."
const KEEP_PROTECTED_TEXT: String = "Equipped gear is never sold. %d protected %s in the bag %s kept."
const ONE_GONE_TEXT: String = "That piece is no longer in the bag, so nothing was sold."
const JUNK_WHY: String = "Junk is bag gear that would not raise any unit's score in its slot, by the score auto-equip uses. Artifacts are never junk."
const ARTIFACT_WHY: String = "Artifacts sell for about ten times what other gear fetches. Only bag artifacts sell: equipped artifacts stay on their units."
const AUTO_WHY: String = "While this is on, every artifact that drops is sold as soon as it lands in the bag, after auto-equip has put on any upgrade. Equipped artifacts are kept. It applies to the whole squad and is saved with your run."
const AUTO_NOW: String = "Turning it on also sells the %d %s in the bag now for %s gold."
const AUTO_NONE: String = "There are no artifacts in the bag right now, so nothing sells yet."
const KEEP_TEXT: String = "Equipped gear is never sold."
const CHANGED_TEXT: String = "The bag changed while this was open, so nothing was sold. These are the new figures: confirm again."
const EMPTY_TEXT: String = "Nothing in the bag fits this sale any more."
const PIECES_TEXT: String = "%d %s"
## The mobile layout: a shorter confirm (the count and gold are right above it).
const MOBILE_CONFIRM: String = "CONFIRM SALE"
const LIST_ICON_PX: float = 44.0

var kind: Kind = Kind.JUNK
var _uids: PackedInt32Array = PackedInt32Array()
var _gold: int = 0
var _one_uid: int = -1
var _one_protected: bool = false
var _keep: Label
var _count: Label
var _gold_label: Label
var _breakdown: Label
var _list: VBoxContainer
var _why: Label
var _now: Label
var _changed: PanelContainer
var _cancel: Button
var _confirm: Button
var _done: bool = false


func title() -> String:
	return PROTECTED_TITLE if kind == Kind.ONE and _one_protected else TITLES[kind]


func frame_size() -> Vector2:
	var view := Layout.viewport_size() if is_inside_tree() else Vector2(1920, 1080)
	return Vector2(FRAME.x, minf(FRAME.y, floorf(view.y * HEIGHT_SHARE)))


func scrolls_on_desktop() -> bool:
	return true


func frame_surface() -> Control:
	var surface := Panel.new()
	surface.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_BG, 1.0),
		RiftStyle.color(Palette.RIFT_AMBER, 0.6), 1, RiftStyle.BEVEL_FRAME))
	return surface


func default_focus() -> Control:
	return _cancel


func confirm_button() -> Button:
	return _confirm


func cancel_button() -> Button:
	return _cancel


## The uids this dialog would sell now (what it shows).
func shown_uids() -> PackedInt32Array:
	return _uids


func shown_gold() -> int:
	return _gold


func build() -> void:
	body.add_theme_constant_override(&"separation", 16)
	# The count and the gold: one line, or two on a narrow phone.
	var amount := HFlowContainer.new()
	amount.alignment = FlowContainer.ALIGNMENT_CENTER
	amount.add_theme_constant_override(&"h_separation", 18)
	amount.add_theme_constant_override(&"v_separation", 4)
	_count = RiftStyle.text("", RiftStyle.HEADING, 34, RiftStyle.color(Palette.RIFT_TEXT))
	amount.add_child(_count)
	var gold := HBoxContainer.new()
	gold.add_theme_constant_override(&"separation", 12)
	var coin := RiftStyle.icon("coin.svg", 40.0, RiftStyle.color(Palette.RIFT_AMBER))
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gold.add_child(coin)
	_gold_label = RiftStyle.text("", RiftStyle.HEADING, 34, RiftStyle.color(Palette.RIFT_AMBER))
	gold.add_child(_gold_label)
	amount.add_child(gold)
	body.add_child(amount)
	_breakdown = RiftStyle.para("", 20, RiftStyle.color(Palette.RIFT_TEXT_2))
	_breakdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_breakdown)
	_list = VBoxContainer.new()
	_list.name = "Pieces"
	_list.add_theme_constant_override(&"separation", 6)
	body.add_child(_list)
	body.add_child(RiftStyle.rule())
	_why = RiftStyle.para("", 20, RiftStyle.color(Palette.RIFT_TEXT))
	body.add_child(_why)
	_now = RiftStyle.para("", 20, RiftStyle.color(Palette.RIFT_TEXT))
	body.add_child(_now)
	_keep = RiftStyle.para(KEEP_TEXT, 19, RiftStyle.color(Palette.RIFT_TEAL))
	_keep.name = "Keep"
	body.add_child(_keep)
	_changed = RiftKit.notice("warning.svg", Palette.RIFT_AMBER)
	RiftKit.set_notice(_changed, "warning.svg", Palette.RIFT_AMBER, "BAG CHANGED", CHANGED_TEXT)
	body.add_child(_changed)
	# Cancel and Confirm sit under the scrolling body, outside it: on a short screen the text
	# scrolls and the two buttons stay in view without covering any of it.
	var actions := flow_box(Flow.STACK_NARROW, 16)
	actions.name = "Actions"
	(body.get_parent().get_parent() as Control).add_child(actions)
	_cancel = Button.new()
	_cancel.name = "Cancel"
	_cancel.text = "CANCEL"
	_cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RiftStyle.style_button(_cancel, Palette.RIFT_TEXT_2, 22)
	_cancel.pressed.connect(Audio.play_sfx.bind(&"click"))
	_cancel.pressed.connect(_on_cancel)
	actions.add_child(_cancel)
	_confirm = Button.new()
	_confirm.name = "Confirm"
	_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RiftStyle.style_button(_confirm, Palette.RIFT_AMBER, 22)
	_confirm.pressed.connect(_on_confirm)
	actions.add_child(_confirm)
	var pair: Array[Control] = [_cancel, _confirm]
	UiNav.link_row(pair, false)


func apply_layout() -> void:
	title_label().add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_AMBER))
	RiftStyle.refit(self)
	for button: Button in [_cancel, _confirm]:
		Layout.set_min(button, Vector2(0, maxf(64.0, Layout.touch_primary())))


## Opens to confirm selling the one bag piece `uid` by hand (a protected piece, or an artifact).
func open_for_piece(uid: int) -> void:
	_one_uid = uid
	var item := Game.state.inventory.find(uid)
	_one_protected = item != null and item.protected
	open_for(Kind.ONE)


## Opens for `sale_kind` with the pieces eligible right now.
func open_for(sale_kind: Kind) -> void:
	kind = sale_kind
	if kind != Kind.ONE:
		_one_uid = -1
		_one_protected = false
	title_label().text = title()
	close_button().accessibility_name = "Cancel %s" % title().to_lower()
	_done = false
	_changed.visible = false
	_snapshot()
	open()


## Nothing here follows the live game: the figures stay what the player is confirming.
func content_key() -> String:
	return "fixed"


func refresh() -> void:
	var catalog := Data.catalog
	var items := _items_now()
	var pieces := "piece" if _uids.size() == 1 else "pieces"
	if kind == Kind.ARTIFACTS or kind == Kind.AUTO_ARTIFACTS or (kind == Kind.ONE and not items.is_empty() and items[0].is_artifact()):
		pieces = "artifact" if _uids.size() == 1 else "artifacts"
	_count.text = PIECES_TEXT % [_uids.size(), pieces.to_upper()]
	_gold_label.text = "+%s" % UiFormat.short_text(_gold)
	_gold_label.tooltip_text = "%s gold" % UiFormat.int_text(_gold)
	_breakdown.text = _by_rarity(items, catalog)
	# Junk can run to forty pieces: it keeps the count and the breakdown. Artifacts list each.
	var listed: Array[GearItem] = []
	if kind != Kind.JUNK:
		listed = items
	_fill_list(listed, catalog)
	_why.text = [JUNK_WHY, ARTIFACT_WHY, AUTO_WHY, _one_why(items)][kind]
	# What the sale leaves alone, in figures: worn gear always, and the bag's protected pieces.
	var guarded := Selling.protected_pieces(Game.state).size()
	_keep.text = KEEP_TEXT if guarded == 0 or kind == Kind.ONE else KEEP_PROTECTED_TEXT % [guarded,
		"piece" if guarded == 1 else "pieces", "is" if guarded == 1 else "are"]
	_now.visible = kind == Kind.AUTO_ARTIFACTS
	var noun := "artifact" if _uids.size() == 1 else "artifacts"
	_now.text = AUTO_NOW % [_uids.size(), noun, UiFormat.short_text(_gold)] if not _uids.is_empty() else AUTO_NONE
	var sells := kind != Kind.AUTO_ARTIFACTS
	if sells and _uids.is_empty():
		_confirm.text = "NOTHING TO SELL"
		_breakdown.text = ONE_GONE_TEXT if kind == Kind.ONE else EMPTY_TEXT
	elif kind == Kind.ONE:
		_confirm.text = CONFIRMS[kind] % UiFormat.short_text(_gold)
	elif sells and Layout.mobile:
		_confirm.text = MOBILE_CONFIRM
	elif sells:
		_confirm.text = CONFIRMS[kind] % [_uids.size(), UiFormat.short_text(_gold)]
	else:
		_confirm.text = CONFIRMS[kind]
	_confirm.disabled = _done or (sells and _uids.is_empty())
	_confirm.accessibility_description = "%s. %s" % [_count.text.capitalize(), _gold_label.tooltip_text]


## The pieces an artifact sale covers, one line each: picture, name, price.
func _fill_list(items: Array[GearItem], catalog: Catalog) -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_list.visible = not items.is_empty()
	for item: GearItem in items:
		var line := HBoxContainer.new()
		line.name = "Piece_%d" % item.uid
		line.add_theme_constant_override(&"separation", 12)
		var icon := ItemIcon.new(LIST_ICON_PX)
		icon.show_item(item, catalog)
		line.add_child(icon)
		var label := RiftStyle.para("%s  ·  IL %s" % [GearText.item_name(item, catalog), UiFormat.short_text(item.item_level)], 19,
			GearText.rarity_color(item.tier, catalog))
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(label)
		var price := RiftStyle.text("+%s" % UiFormat.short_text(Selling.value(item, catalog, Data.balance)), RiftStyle.NAME, 19,
			RiftStyle.color(Palette.RIFT_AMBER))
		price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(price)
		_list.add_child(line)
	RiftStyle.refit(_list)


## The listed pieces' uids, in order (for tests).
func listed_uids() -> PackedInt32Array:
	var out := PackedInt32Array()
	for child: Node in _list.get_children():
		if not child.is_queued_for_deletion():
			out.append(int(String(child.name).trim_prefix("Piece_")))
	return out


## Why a one-piece sale asks: the piece is protected, or it is an artifact (with its effect).
func _one_why(items: Array[GearItem]) -> String:
	if items.is_empty():
		return ONE_WHY
	if items[0].protected:
		return ONE_PROTECTED_WHY
	if items[0].is_artifact():
		return ONE_ARTIFACT_WHY % GearText.effect_line(items[0], Data.catalog, Data.balance)
	return ONE_WHY


## The pieces this dialog's kind covers right now.
func _eligible() -> Array[GearItem]:
	if kind != Kind.ONE:
		return Selling.eligible(Game.state, kind != Kind.JUNK, Data.catalog, Data.balance)
	var out: Array[GearItem] = []
	var item := Game.state.inventory.find(_one_uid)
	if item != null and not item.relic:
		out.append(item)
	return out


## Takes the pieces eligible now as the set to confirm.
func _snapshot() -> void:
	_uids = PackedInt32Array()
	var items := _eligible()
	for item: GearItem in items:
		_uids.append(item.uid)
	_gold = Selling.total_value(items, Data.catalog, Data.balance)


## The shown pieces still in the bag (for the rarity breakdown).
func _items_now() -> Array[GearItem]:
	var out: Array[GearItem] = []
	for uid: int in _uids:
		var item := Game.state.inventory.find(uid)
		if item != null:
			out.append(item)
	return out


## "18 Common  ·  9 Good  ·  4 Rare", highest rarity last.
static func _by_rarity(items: Array[GearItem], catalog: Catalog) -> String:
	var counts: Dictionary[int, int] = {}
	for item: GearItem in items:
		counts[item.tier] = counts.get(item.tier, 0) + 1
	var tiers := counts.keys()
	tiers.sort()
	var parts := PackedStringArray()
	for tier: int in tiers:
		parts.append("%d %s" % [counts[tier], catalog.rarity(tier).display_name])
	return "  ·  ".join(parts)


## True when the eligible pieces are still exactly the confirmed ones.
func _unchanged() -> bool:
	var now := _eligible()
	if now.size() != _uids.size():
		return false
	for item: GearItem in now:
		if not _uids.has(item.uid):
			return false
	return true


func _on_confirm() -> void:
	if _done:
		return
	_done = true
	_confirm.disabled = true
	Audio.play_sfx(&"click")
	var ok := false
	if kind == Kind.AUTO_ARTIFACTS:
		ok = _unchanged()
		if ok:
			Game.set_auto_sell_artifacts(true)
			ok = Game.state.auto_sell_artifacts
	elif kind == Kind.ONE:
		# The player agreed to sell this very piece: the one call that may sell a protected one.
		ok = _unchanged() and not _uids.is_empty() and Game.sell_item(_one_uid, true) == Selling.One.SOLD
	else:
		ok = Game.sell_confirmed(_uids, kind == Kind.ARTIFACTS)
	if not ok:
		# The set changed: show the new one and let the player confirm again.
		_done = false
		_snapshot()
		_changed.visible = true
		refresh()
		return
	close()
	finished.emit(true)


func _on_cancel() -> void:
	close()
	finished.emit(false)
