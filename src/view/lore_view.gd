class_name LoreView
extends OverlayPanel
## The lore log on screen (ARCHITECTURE.md section 21, change 88): the forty entries in reading
## order. One the save has unlocked shows its title and text (NEW until this screen has been
## opened once since); one it has not shows only how it is earned. Opening the screen marks
## everything read. The Records screen opens it (LORE) and adds it beside itself in Overlays.

const FRAME: Vector2 = Vector2(1100, 900)
const HEIGHT_SHARE: float = 0.94
const TITLE_TEXT: String = "LORE"
const COUNT_TEXT: String = "%d of %d entries found"
const NEW_TEXT: String = "NEW  ·  %s"
const LOCKED_TITLE: String = "NOT YET FOUND"

var _count: Label
var _list: VBoxContainer
var _shown_key: String = ""
var _new: Array[StringName] = [] ## The entries that were unread when the screen opened.
var _cards: Dictionary[StringName, PanelContainer] = {}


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
		RiftStyle.color(Palette.RIFT_VIOLET, 0.6), 1, RiftStyle.BEVEL_FRAME))
	return surface


func build() -> void:
	body.add_theme_constant_override(&"separation", 12)
	_count = RiftStyle.text("", RiftStyle.CAPS, 19, RiftStyle.color(Palette.RIFT_AMBER))
	_count.name = "Count"
	body.add_child(_count)
	_list = VBoxContainer.new()
	_list.name = "Entries"
	_list.add_theme_constant_override(&"separation", 10)
	body.add_child(_list)


func open() -> void:
	var state := Game.main_state()
	_new = state.lore_unread.duplicate() if state != null else []
	_shown_key = ""
	super.open()
	Game.read_lore()


func content_key() -> String:
	var state := Game.main_state()
	return "%s:%s:%s" % [state.lore.size(), _new.size(), Layout.narrow()] if state != null else ""


func refresh() -> void:
	var state := Game.main_state()
	if state == null or _list == null:
		return
	var key := content_key()
	if key == _shown_key and _list.get_child_count() > 0:
		return
	_shown_key = key
	clear_children(_list)
	_cards.clear()
	var catalog := Data.catalog
	for def: LoreDef in catalog.lore:
		var known := LoreRules.is_known(state, def.id)
		var fresh := _new.has(def.id)
		var box := PanelContainer.new()
		box.name = "Entry_%s" % def.id
		box.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.96 if known else 0.6),
			RiftStyle.color(Palette.RIFT_AMBER if fresh else Palette.RIFT_BORDER), 1, RiftStyle.BEVEL_CARD, 10.0))
		var column := VBoxContainer.new()
		column.add_theme_constant_override(&"separation", 4)
		column.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_child(column)
		var head := RiftStyle.para((NEW_TEXT % def.title if fresh else def.title) if known else LOCKED_TITLE, 21,
			RiftStyle.color((Palette.RIFT_AMBER if fresh else Palette.RIFT_TEXT) if known else Palette.RIFT_TEXT_2))
		head.name = "Title"
		head.theme_type_variation = RiftStyle.NAME
		head.mouse_filter = Control.MOUSE_FILTER_PASS
		column.add_child(head)
		var words := RiftStyle.para(def.text if known else LoreRules.hint(def, catalog, Data.balance), 19, RiftStyle.color(Palette.RIFT_TEXT if known else Palette.RIFT_TEXT_2))
		words.name = "Text"
		words.mouse_filter = Control.MOUSE_FILTER_PASS
		column.add_child(words)
		_list.add_child(box)
		_cards[def.id] = box
	_count.text = COUNT_TEXT % [state.lore.size(), catalog.lore.size()]
	RiftStyle.refit(self)


func apply_layout() -> void:
	title_label().add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_TEXT))
	_shown_key = ""
	refresh()


func count_label() -> Label:
	return _count


func card(id: StringName) -> PanelContainer:
	return _cards.get(id)


func title_of(id: StringName) -> String:
	return (card(id).find_child("Title", true, false) as Label).text


func text_of(id: StringName) -> String:
	return (card(id).find_child("Text", true, false) as Label).text
