class_name DoctrinePanel
extends OverlayPanel
## Choosing the save's doctrine (ARCHITECTURE.md section 8, "Doctrines"): the one permanent
## choice. Three cards say what each doctrine does in the words artifacts use, how its effects
## work, and what they combine with. Picking a card selects it; CHOOSE then makes it permanent
## (Game.choose_doctrine, once: a second press does nothing). Before doctrine_unlock_ascensions
## the cards can be read but not chosen; once a doctrine is chosen the panel shows which, and
## nothing can be changed. Cancel, Esc, or B close it and change nothing. Keys start on Cancel.
## The Ascension chamber adds it beside itself in Overlays on first use.

signal chosen(id: StringName)

const FRAME: Vector2 = Vector2(1320, 880)
const SHARE: float = 0.92
const TITLE_TEXT: String = "DOCTRINE"
const INTRO: String = "Choose one doctrine. It changes how your whole squad fights, in every battle, from the next one on. Ascension bonuses, Rift Perks, and upgrades stay exactly as they are."
const PERMANENT_TITLE: String = "PERMANENT"
const PERMANENT_LINE: String = "A doctrine is chosen once per save. It survives every ascension and can never be changed or removed."
const LOCKED_TITLE: String = "LOCKED"
const LOCKED_LINE: String = "Doctrines open at Ascension %d (you have ascended %d times). You can read them now."
const CHOSEN_TITLE: String = "CHOSEN"
const CHOSEN_LINE: String = "Your squad follows %s. This cannot be changed."
const SELECT_TEXT: String = "SELECT"
const SELECTED_TEXT: String = "SELECTED"
const YOURS_TEXT: String = "YOUR DOCTRINE"
const NOT_CHOSEN_TEXT: String = "NOT CHOSEN"
const CANCEL_TEXT: String = "CANCEL"
const CLOSE_TEXT: String = "CLOSE"
const PICK_TEXT: String = "SELECT A DOCTRINE"
const CONFIRM_TEXT: String = "CHOOSE %s FOR GOOD"
const EVERY_UNIT: String = "Every unit in the active squad:"
const RESPEC_TITLE: String = "SECOND THOUGHT"
const RESPEC_LINE: String = "Your squad follows %s. The Second Thought star lets you change it once this transcendence: choose another, and that change is used."
const RESPEC_CONFIRM: String = "CHANGE TO %s"

var _intro: Label
var _cards_box: BoxContainer
var _cards: Dictionary[StringName, PanelContainer] = {}
var _picks: Dictionary[StringName, Button] = {}
var _notice: PanelContainer
var _cancel: Button
var _confirm: Button
var _selected: StringName = &""
var _done: bool = false


func title() -> String:
	return TITLE_TEXT


func frame_size() -> Vector2:
	var view := Layout.viewport_size() if is_inside_tree() else Vector2(1920, 1080)
	return Vector2(minf(FRAME.x, floorf(view.x * SHARE)), minf(FRAME.y, floorf(view.y * SHARE)))


func scrolls_on_desktop() -> bool:
	return true


func frame_surface() -> Control:
	var surface := Panel.new()
	surface.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_BG, 1.0),
		RiftStyle.color(Palette.RIFT_VIOLET, 0.6), 1, RiftStyle.BEVEL_FRAME))
	return surface


func default_focus() -> Control:
	return _cancel


func confirm_button() -> Button:
	return _confirm


func cancel_button() -> Button:
	return _cancel


## The SELECT button on doctrine `id`'s card.
func pick_button(id: StringName) -> Button:
	return _picks.get(id)


func card(id: StringName) -> PanelContainer:
	return _cards.get(id)


func selected() -> StringName:
	return _selected


func notice_text() -> String:
	return ((_notice.get_child(0) as HBoxContainer).get_child(2).get_node("Line") as Label).text


## A card's words, top to bottom, joined by line breaks (for tests).
func card_text(id: StringName) -> String:
	var out := PackedStringArray()
	if _cards.has(id):
		for label: Node in _cards[id].find_children("*", "Label", true, false):
			out.append((label as Label).text)
	return "\n".join(out)


func build() -> void:
	close_button().accessibility_name = "Close doctrines"
	body.add_theme_constant_override(&"separation", 14)
	_intro = RiftStyle.para(INTRO, 20, RiftStyle.color(Palette.RIFT_TEXT_2))
	body.add_child(_intro)
	# What kind of choice this is comes before the cards, so it is read before any of them.
	_notice = RiftKit.notice("warning.svg", Palette.RIFT_AMBER)
	_notice.name = "Notice"
	body.add_child(_notice)
	_cards_box = flow_box(Flow.STACK_MOBILE, 16)
	_cards_box.name = "Cards"
	body.add_child(_cards_box)
	for def: DoctrineDef in Data.catalog.doctrines:
		_cards_box.add_child(_build_card(def))
	var actions := flow_box(Flow.STACK_NARROW, 16)
	actions.name = "Actions"
	(body.get_parent().get_parent() as Control).add_child(actions)
	_cancel = Button.new()
	_cancel.name = "Cancel"
	_cancel.text = CANCEL_TEXT
	_cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RiftStyle.style_button(_cancel, Palette.RIFT_TEXT_2, 22)
	_cancel.pressed.connect(Audio.play_sfx.bind(&"click"))
	_cancel.pressed.connect(close)
	actions.add_child(_cancel)
	_confirm = Button.new()
	_confirm.name = "Confirm"
	_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RiftStyle.style_button(_confirm, Palette.RIFT_VIOLET, 22)
	_confirm.pressed.connect(_on_confirm)
	actions.add_child(_confirm)
	var pair: Array[Control] = [_cancel, _confirm]
	UiNav.link_row(pair, false)


func _build_card(def: DoctrineDef) -> PanelContainer:
	var box := PanelContainer.new()
	box.name = "Doctrine_%s" % def.id
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_FILL
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	box.add_child(column)
	var name_label := RiftStyle.text(def.display_name.to_upper(), RiftStyle.HEADING, 26, RiftStyle.color(Palette.RIFT_VIOLET))
	name_label.name = "Name"
	column.add_child(name_label)
	column.add_child(RiftStyle.para(def.motto, 19, RiftStyle.color(Palette.RIFT_TEXT_2)))
	column.add_child(RiftStyle.rule(false, 0.6))
	column.add_child(RiftStyle.text(EVERY_UNIT, RiftStyle.CAPS, 15, RiftStyle.color(Palette.RIFT_TEXT_2)))
	for line: String in Doctrines.effect_lines(def):
		column.add_child(RiftStyle.para(line, 21, RiftStyle.color(Palette.RIFT_TEXT)))
	for note: String in Doctrines.notes(def, Data.balance):
		column.add_child(RiftStyle.para(note, 17, RiftStyle.color(Palette.RIFT_TEXT_2)))
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	push.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(push)
	var pick := Button.new()
	pick.name = "Pick"
	pick.toggle_mode = true
	pick.set_meta(UiNav.KEY_META, "doctrine:%s" % def.id)
	RiftStyle.style_button(pick, Palette.RIFT_VIOLET, 20)
	var violet := RiftStyle.color(Palette.RIFT_VIOLET)
	var picked := RiftStyle.box(Color(violet, 0.24), violet, 2, RiftStyle.BEVEL_BUTTON, 10.0)
	pick.add_theme_stylebox_override(&"pressed", picked)
	pick.add_theme_stylebox_override(&"hover_pressed", picked)
	Layout.set_min(pick, Vector2(0, 52))
	pick.pressed.connect(_on_pick.bind(def.id))
	column.add_child(pick)
	_cards[def.id] = box
	_picks[def.id] = pick
	return box


func apply_layout() -> void:
	title_label().add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_VIOLET))
	RiftStyle.refit(self)
	for button: Button in [_cancel, _confirm]:
		Layout.set_min(button, Vector2(0, maxf(64.0, Layout.touch_primary())))


func open() -> void:
	_done = false
	_selected = &""
	super.open()


func content_key() -> String:
	return "%d|%s|%s|%d" % [Game.state.lifetime_ascensions(), Game.state.doctrine, _selected, int(Doctrines.can_respec(Game.state, Data.catalog))]


func refresh() -> void:
	var state := Game.state
	var b := Data.balance
	var mine := Doctrines.chosen(state, Data.catalog)
	var unlocked := Doctrines.is_unlocked(state, b)
	var respec := mine != null and Doctrines.can_respec(state, Data.catalog) # The Second Thought star's one change.
	var open_choice := (mine == null and unlocked) or respec
	if not open_choice or (mine != null and _selected == mine.id):
		_selected = &""
	for def: DoctrineDef in Data.catalog.doctrines:
		var pick := _picks[def.id]
		var is_mine := mine != null and mine.id == def.id
		var is_picked := _selected == def.id
		pick.set_pressed_no_signal(is_picked or (is_mine and _selected == &""))
		pick.disabled = not open_choice or is_mine
		pick.text = YOURS_TEXT if is_mine else (NOT_CHOSEN_TEXT if (mine != null and not respec) else (SELECTED_TEXT if is_picked else SELECT_TEXT))
		pick.accessibility_name = "%s: %s" % [def.display_name, pick.text.capitalize()]
		pick.accessibility_description = " ".join(Doctrines.effect_lines(def))
		var lit := is_mine or is_picked
		var violet := RiftStyle.color(Palette.RIFT_VIOLET)
		_cards[def.id].add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.96),
			violet if lit else RiftStyle.color(Palette.RIFT_BORDER), 2 if lit else 1, RiftStyle.BEVEL_CARD, 16.0))
		_cards[def.id].modulate.a = 0.55 if mine != null and not is_mine and not respec else 1.0
	if respec:
		RiftKit.set_notice(_notice, "warning.svg", Palette.RIFT_AMBER, RESPEC_TITLE, RESPEC_LINE % mine.display_name)
	elif mine != null:
		RiftKit.set_notice(_notice, "check.svg", Palette.RIFT_TEAL, CHOSEN_TITLE, CHOSEN_LINE % mine.display_name)
	elif not unlocked:
		RiftKit.set_notice(_notice, "lock.svg", Palette.RIFT_TEXT_2, LOCKED_TITLE, LOCKED_LINE % [b.doctrine_unlock_ascensions, state.lifetime_ascensions()])
	else:
		RiftKit.set_notice(_notice, "warning.svg", Palette.RIFT_AMBER, PERMANENT_TITLE, PERMANENT_LINE)
	_cancel.text = CANCEL_TEXT if open_choice else CLOSE_TEXT
	_confirm.visible = open_choice
	var picked_def := Data.catalog.find_doctrine(_selected)
	_confirm.text = ((RESPEC_CONFIRM if respec else CONFIRM_TEXT) % picked_def.display_name.to_upper()) if picked_def != null else PICK_TEXT
	_confirm.disabled = picked_def == null or _done
	_confirm.accessibility_description = PERMANENT_LINE


func _on_pick(id: StringName) -> void:
	Audio.play_sfx(&"click")
	_selected = id
	_last_key = content_key()
	rebuild()


## Chooses once: the first press locks the button; the rules check again.
func _on_confirm() -> void:
	if _done or _selected == &"":
		return
	_done = true
	_confirm.disabled = true
	Audio.play_sfx(&"click")
	var id := _selected
	var done := Game.respec_doctrine(id) if Doctrines.can_respec(Game.state, Data.catalog) else Game.choose_doctrine(id)
	if not done:
		_done = false
		refresh()
		return
	close()
	chosen.emit(id)
