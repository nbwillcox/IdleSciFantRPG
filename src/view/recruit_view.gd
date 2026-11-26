extends OverlayPanel
## Permanent upgrades: the recruit section (hire from the 20-unit pool) and the active party.
## Costs and hire checks come from core rules through Game; this view sends commands only.

const ROSTER_WIDTH: float = 680.0
const ACTIVE_TEXT: String = "ACTIVE"
const RESERVE_TEXT: String = "RESERVE"
const NOTE_TEXT: String = "Party changes apply from the next battle. Reserves earn half XP."

var _summary: Label
var _roster_list: VBoxContainer
var _recruit_list: VBoxContainer


func title() -> String:
	return "UPGRADES"


func build() -> void:
	_summary = Label.new()
	_summary.theme_type_variation = &"SubHeader"
	body.add_child(_summary)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(columns)
	_roster_list = _column(columns, "YOUR ROSTER", ROSTER_WIDTH)
	_recruit_list = _column(columns, "RECRUIT", 0.0)
	var note := Label.new()
	note.theme_type_variation = &"Small"
	note.text = NOTE_TEXT
	body.add_child(note)


func refresh() -> void:
	var state := Game.state
	var b := Data.balance
	var cost_text := "ROSTER FULL" if state.roster.size() >= b.roster_max else "NEXT HIRE %s GOLD" % UiFormat.int_text(Recruiting.next_cost(state, b))
	_summary.text = "ROSTER %d / %d    ACTIVE %d / %d    %s    YOU HAVE %s GOLD" % [
		state.roster.size(), b.roster_max, state.party.size(), b.party_size, cost_text, UiFormat.int_text(state.gold)]
	clear_children(_roster_list)
	for index: int in state.roster.size():
		_roster_list.add_child(_roster_card(state, index))
	clear_children(_recruit_list)
	for def: UnitDef in Data.catalog.units:
		if not state.has_unit(def.id):
			_recruit_list.add_child(_recruit_card(state, def))


func _roster_card(state: GameState, index: int) -> Control:
	var unit := state.roster[index]
	var def := Data.catalog.find_unit(unit.def_id)
	var active := state.party.has(index)
	var row := _card_row()
	var text := _text_column(row)
	text.add_child(_label("%s  Lv %d" % [def.display_name, unit.level], &"NameLabel"))
	text.add_child(_label("%s  ·  %s" % [UiFormat.channel_name(def.channel), UiFormat.flavor_name(def.flavor)], &"Small"))
	var toggle := Button.new()
	toggle.toggle_mode = true
	toggle.button_pressed = active
	toggle.text = ACTIVE_TEXT if active else RESERVE_TEXT
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.pressed.connect(Game.set_active.bind(index, not active))
	row.add_child(toggle)
	return row.get_parent()


func _recruit_card(state: GameState, def: UnitDef) -> Control:
	var row := _card_row()
	var text := _text_column(row)
	text.add_child(_label(def.display_name, &"NameLabel"))
	text.add_child(_label("%s  ·  %s" % [UiFormat.channel_name(def.channel), UiFormat.flavor_name(def.flavor)], &"Small"))
	var blurb := _label(def.flavor_text, &"Small")
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(blurb)
	var hire := Button.new()
	hire.focus_mode = Control.FOCUS_NONE
	var check := Recruiting.check_hire(state, def.id, Data.catalog, Data.balance)
	hire.disabled = check != Recruiting.Result.OK
	hire.text = "HIRE  %s" % UiFormat.int_text(Recruiting.next_cost(state, Data.balance))
	if check == Recruiting.Result.ROSTER_FULL:
		hire.text = "ROSTER FULL"
	hire.pressed.connect(Game.recruit.bind(def.id))
	row.add_child(hire)
	return row.get_parent()


func _column(parent: Control, heading: String, width: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(width, 0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL if width == 0.0 else Control.SIZE_FILL
	parent.add_child(column)
	column.add_child(_label(heading, &"SubHeader"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return list


func _card_row() -> HBoxContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"CardPanel"
	var row := HBoxContainer.new()
	card.add_child(row)
	return row


func _text_column(row: HBoxContainer) -> VBoxContainer:
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	return text


func _label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	return label
