class_name StarterSelect
extends Control
## New game: pick one of starter_choices random units (ARCHITECTURE.md section 7). Each card
## shows the unit as a hologram with its look, scores, and skills. The others stay in the
## recruit pool. Emits `chosen` with the def id, or `back`. Keys: arrows move between cards,
## confirm picks a card and confirms again to begin (like a double click), and back returns.

signal chosen(def_id: StringName)
signal back

const BACK_ICON: Texture2D = preload("res://assets/ui/icons/back.svg")
const CARD_SIZE: Vector2 = Vector2(372, 0)
const PORTRAIT_HEIGHT: float = 250.0
const CARD_GAP: int = 24
const STAT_FONT_SIZE: int = 18
const STAT_LABEL_WIDTH: float = 64.0
const STAT_VALUE_WIDTH: float = 40.0
const STAT_BAR_HEIGHT: float = 6.0
const BEGIN_SIZE: Vector2 = Vector2(320, 64)

var _ids: Array[StringName] = []
var _cards: Array[PanelContainer] = []
var _portraits: Array[HoloPortrait] = []
var _selected: int = -1
var _begin: Button
var _back: Button
var _row: HBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := Panel.new()
	dim.theme_type_variation = &"DimPanel"
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	center.add_child(column)
	var caps := Label.new()
	caps.theme_type_variation = &"CapsLabel"
	caps.text = "NEW GAME"
	column.add_child(caps)
	var header := Label.new()
	header.theme_type_variation = &"HeaderLabel"
	header.text = "CHOOSE YOUR FIRST OPERATIVE"
	column.add_child(header)
	var note := Label.new()
	note.theme_type_variation = &"Small"
	note.text = "The other three stay in the recruit pool. You can hire them later with gold."
	column.add_child(note)
	column.add_child(HoloRule.new())
	_row = HBoxContainer.new()
	_row.add_theme_constant_override(&"separation", CARD_GAP)
	column.add_child(_row)
	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	_back = Button.new()
	_back.theme_type_variation = &"NavButton"
	_back.text = "BACK"
	_back.icon = BACK_ICON
	_back.pressed.connect(_on_back)
	buttons.add_child(_back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(spacer)
	_begin = Button.new()
	_begin.text = "BEGIN"
	_begin.custom_minimum_size = BEGIN_SIZE
	_begin.pressed.connect(_on_begin)
	buttons.add_child(_begin)
	visible = false


## Shows the choices for a new game.
func show_choices(ids: Array[StringName]) -> void:
	var opener := get_viewport().gui_get_focus_owner()
	_ids = ids
	_selected = -1
	OverlayPanel.clear_children(_row)
	_cards.clear()
	_portraits.clear()
	for index: int in ids.size():
		var card := _card(Data.catalog.find_unit(ids[index]), index)
		_row.add_child(card)
		_cards.append(card)
	_begin.disabled = true
	_begin.text = "BEGIN"
	var cards: Array[Control] = []
	cards.assign(_cards)
	UiNav.link_row(cards)
	UiNav.link_row([_back, _begin] as Array[Control], false)
	for card: Control in cards:
		card.focus_neighbor_bottom = card.get_path_to(_begin)
	_back.focus_neighbor_top = _back.get_path_to(_cards[0])
	_begin.focus_neighbor_top = _begin.get_path_to(_cards[0])
	visible = true
	UiNav.enter(self, opener)


## Key-mode focus starts on the picked card, or the first.
func default_focus() -> Control:
	return _cards[maxi(_selected, 0)] if not _cards.is_empty() else null


func selected_id() -> StringName:
	return _ids[_selected] if _selected >= 0 else &""


func select(index: int) -> void:
	_selected = index
	for i: int in _cards.size():
		var hot := i == index
		_cards[i].theme_type_variation = &"HotCardPanel" if hot else &"CardPanel"
		_portraits[i].lit = hot
		_portraits[i].queue_redraw()
	var def := Data.catalog.find_unit(_ids[index])
	_begin.disabled = false
	_begin.text = "BEGIN WITH %s" % def.display_name.get_slice(" ", 0).to_upper()
	_begin.focus_neighbor_top = _begin.get_path_to(_cards[index])
	Audio.play_sfx(&"click")


func _on_begin() -> void:
	if _selected < 0:
		return
	Audio.play_sfx(&"recruit")
	chosen.emit(_ids[_selected])


func _on_back() -> void:
	Audio.play_sfx(&"click")
	visible = false
	back.emit()
	UiNav.leave(self)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		_on_back()
		get_viewport().set_input_as_handled()


func _card(def: UnitDef, index: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"CardPanel"
	card.custom_minimum_size = CARD_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.focus_mode = Control.FOCUS_ALL
	card.gui_input.connect(_on_card_input.bind(index))
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	var portrait := HoloPortrait.new()
	portrait.texture = def.sprite
	portrait.custom_minimum_size = Vector2(0, PORTRAIT_HEIGHT)
	column.add_child(portrait)
	_portraits.append(portrait)
	column.add_child(_text(def.display_name, &"NameLabel"))
	var chips := HBoxContainer.new()
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chips.add_child(_chip(UiFormat.channel_name(def.channel)))
	chips.add_child(_chip(UiFormat.flavor_name(def.flavor).to_upper()))
	column.add_child(chips)
	var blurb := _text(def.flavor_text, &"Small")
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size = Vector2(0, 50)
	blurb.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	column.add_child(blurb)
	column.add_child(_stats(def))
	for skill: SkillDef in def.skills:
		var kind := "ACTIVE" if skill.kind == DefEnums.SkillKind.ACTIVE else "PASSIVE"
		var head := _text("%s  ·  %s" % [kind, skill.display_name.to_upper()], &"CapsLabel")
		column.add_child(head)
		var text := _text(skill.description, &"Small")
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(text)
	card.tooltip_text = UnitText.unit_tooltip(def, Data.balance.start_level, Data.balance)
	return card


func _stats(def: UnitDef) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override(&"v_separation", 0)
	var best := _best_scores()
	for ability: AbilityBlock.Ability in AbilityBlock.ALL:
		var name_label := _text(UiFormat.ability_name(ability), &"Small")
		name_label.add_theme_font_size_override(&"font_size", STAT_FONT_SIZE)
		name_label.custom_minimum_size = Vector2(STAT_LABEL_WIDTH, 0)
		grid.add_child(name_label)
		var bar := StatBar.new()
		bar.fill_token = Palette.CYAN
		bar.custom_minimum_size = Vector2(0, STAT_BAR_HEIGHT)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_values(def.abilities.get_score(ability), best.get_score(ability))
		grid.add_child(bar)
		var value := _text(str(def.abilities.get_score(ability)), &"Small")
		value.add_theme_font_size_override(&"font_size", STAT_FONT_SIZE)
		value.custom_minimum_size = Vector2(STAT_VALUE_WIDTH, 0)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(value)
	return grid


## The highest starting score in each ability across all units (bar scale).
func _best_scores() -> AbilityBlock:
	var best := AbilityBlock.new()
	for def: UnitDef in Data.catalog.units:
		for ability: AbilityBlock.Ability in AbilityBlock.ALL:
			best.set_score(ability, maxi(best.get_score(ability), def.abilities.get_score(ability)))
	return best


func _on_card_input(event: InputEvent, index: int) -> void:
	if event.is_action_pressed(&"ui_accept"):
		_cards[index].accept_event()
		if index == _selected:
			_on_begin()
		else:
			select(index)
		return
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.double_click and index == _selected:
		_on_begin()
		return
	select(index)


func _chip(text: String) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.theme_type_variation = &"ChipPanel"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(_text(text, &"CapsLabel"))
	return chip


func _text(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
