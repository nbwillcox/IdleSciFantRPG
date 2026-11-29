extends OverlayPanel
## Permanent upgrades: gold-bought upgrade tracks, the recruit section (hire from the 20-unit
## pool), and the active party. Costs and checks come from core rules; this view sends commands only.
## Keys: the upgrade cards are a row; each list is a column that scrolls to the focused card.

const ROSTER_WIDTH: float = 680.0
const THUMB_SIZE: Vector2 = Vector2(52, 64)
const ACTIVE_TEXT: String = "ACTIVE"
const RESERVE_TEXT: String = "RESERVE"
const NOTE_TEXT: String = "Party changes apply from the next battle. Reserves earn half XP."
## Summary chips and button texts; %s is a short number (UiFormat.short_text), # one digit when
## reserving room.
const ROSTER_TEXT: String = "ROSTER %d / %d"
const ACTIVE_TEXT_CHIP: String = "ACTIVE %d / %d"
const NEXT_HIRE_TEXT: String = "NEXT HIRE %s GOLD"
const ROSTER_FULL_TEXT: String = "ROSTER FULL"
const HAVE_TEXT: String = "YOU HAVE %s GOLD"
const BUY_TEXT: String = "BUY  %s"
const MAX_TEXT: String = "MAX"
const HIRE_TEXT: String = "HIRE  %s"
const COST_TIP: String = "Next level: %s gold."
const HIRE_TIP: String = "Hire for %s gold."
const GOLD_TIP: String = "You have %s gold."

## The summary: roster, active party, next hire, and gold as separate chips, so a gold tick
## never rewraps the line.
var _summary: HFlowContainer
var _roster_chip: Label
var _active_chip: Label
var _hire_chip: Label
var _gold_chip: Label
var _upgrade_row: BoxContainer
var _roster_list: VBoxContainer
var _recruit_list: VBoxContainer
var _roster_column: VBoxContainer


func title() -> String:
	return "UPGRADES"


func build() -> void:
	_summary = chip_row()
	body.add_child(_summary)
	_roster_chip = _chip()
	_active_chip = _chip()
	_hire_chip = _chip()
	_gold_chip = _chip()
	_upgrade_row = flow_box(Flow.STACK_MOBILE)
	body.add_child(_upgrade_row)
	var columns := flow_box()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(columns)
	_roster_list = _column(columns, "YOUR ROSTER", ROSTER_WIDTH)
	_roster_column = _roster_list.get_parent().get_parent() as VBoxContainer
	_recruit_list = _column(columns, "RECRUIT", 0.0)
	var note := wrapped(Label.new())
	note.theme_type_variation = &"Small"
	note.text = NOTE_TEXT
	body.add_child(note)


## The mobile layout shares the width evenly instead of fixing the roster column. The chips
## get room for their widest values in the current fonts.
func apply_layout() -> void:
	var mobile := Layout.mobile
	var digits := UiFormat.DIGIT_SLOT.repeat(2)
	UiFormat.reserve_width(_roster_chip, [ROSTER_TEXT.replace("%d", digits)])
	UiFormat.reserve_width(_active_chip, [ACTIVE_TEXT_CHIP.replace("%d", digits)])
	UiFormat.reserve_width(_hire_chip, [NEXT_HIRE_TEXT, ROSTER_FULL_TEXT])
	UiFormat.reserve_width(_gold_chip, [HAVE_TEXT])
	_roster_column.custom_minimum_size = Vector2(0.0 if mobile else ROSTER_WIDTH, 0)
	_roster_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL if mobile else Control.SIZE_FILL
	if _built and visible and Game.state != null:
		rebuild()


## Card text wraps on the mobile layout; on desktop a card is as wide as its text.
func _fit(label: Label) -> Label:
	return wrapped(label) if Layout.mobile else label


## Rebuild only when the roster, party, levels, upgrade levels, or what is affordable changes.
func content_key() -> String:
	var state := Game.state
	var parts := PackedStringArray([str(state.hires), str(Array(state.party))])
	for unit: Unit in state.roster:
		parts.append("%s:%d" % [unit.def_id, unit.level])
	parts.append(str(state.gold >= Recruiting.next_cost(state, Data.balance)))
	for def: UpgradeDef in Data.catalog.upgrades:
		parts.append("%d:%s" % [Upgrades.level(state, def.id), str(Upgrades.check_buy(state, def.id, Data.catalog) == Upgrades.Result.OK)])
	return ",".join(parts)


func refresh_light() -> void:
	_refresh_summary()


func refresh() -> void:
	var state := Game.state
	_refresh_summary()
	clear_children(_upgrade_row)
	for def: UpgradeDef in Data.catalog.upgrades:
		_upgrade_row.add_child(_upgrade_card(state, def))
	clear_children(_roster_list)
	for index: int in state.roster.size():
		_roster_list.add_child(_roster_card(state, index))
	clear_children(_recruit_list)
	for def: UnitDef in Data.catalog.units:
		if not state.has_unit(def.id):
			_recruit_list.add_child(_recruit_card(state, def))
	UiNav.link_row(UiNav.focusables(_upgrade_row))
	UiNav.link_column(UiNav.focusables(_roster_list), false)
	UiNav.link_column(UiNav.focusables(_recruit_list), false)


func _refresh_summary() -> void:
	var state := Game.state
	var b := Data.balance
	var full := state.roster.size() >= b.roster_max
	_roster_chip.text = ROSTER_TEXT % [state.roster.size(), b.roster_max]
	_active_chip.text = ACTIVE_TEXT_CHIP % [state.party.size(), b.party_size]
	_hire_chip.text = ROSTER_FULL_TEXT if full else NEXT_HIRE_TEXT % UiFormat.short_text(Recruiting.next_cost(state, b))
	_hire_chip.tooltip_text = "" if full else HIRE_TIP % UiFormat.int_text(Recruiting.next_cost(state, b))
	_gold_chip.text = HAVE_TEXT % UiFormat.short_text(state.gold)
	_gold_chip.tooltip_text = GOLD_TIP % UiFormat.int_text(state.gold)


## The summary as one line (for tests and logs).
func summary_text() -> String:
	var parts := PackedStringArray()
	for chip: Label in [_roster_chip, _active_chip, _hire_chip, _gold_chip]:
		parts.append(chip.text)
	return "    ".join(parts)


func _roster_card(state: GameState, index: int) -> Control:
	var unit := state.roster[index]
	var def := Data.catalog.find_unit(unit.def_id)
	var active := state.party.has(index)
	var row := _card_row()
	row.add_child(_thumb(def))
	var text := _text_column(row)
	text.add_child(_fit(_label("%s  Lv %d" % [def.display_name, unit.level], &"NameLabel")))
	text.add_child(_fit(_label("%s  ·  %s" % [UiFormat.channel_name(def.channel), UiFormat.flavor_name(def.flavor)], &"Small")))
	var toggle := Button.new()
	toggle.toggle_mode = true
	toggle.button_pressed = active
	toggle.text = ACTIVE_TEXT if active else RESERVE_TEXT
	toggle.set_meta(UiNav.KEY_META, "party:%d" % index)
	toggle.pressed.connect(Game.set_active.bind(index, not active))
	row.add_child(toggle)
	(row.get_parent() as Control).tooltip_text = UnitText.unit_tooltip(def, unit.level, Data.balance)
	return row.get_parent()


## Desktop: text over the buy button, as the Rift Perk cards, so a longer level line or cost
## never widens a card past its share of the row (the four already fill it). Mobile layout:
## text beside the button, the cards stacked.
func _upgrade_card(state: GameState, def: UpgradeDef) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = &"CardPanel"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.tooltip_text = def.flavor_text
	var row := BoxContainer.new()
	row.vertical = not Layout.mobile
	card.add_child(row)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var level := Upgrades.level(state, def.id)
	text.add_child(_fit(_label(def.display_name, &"NameLabel")))
	text.add_child(_fit(_label("Lv %d  ·  +%d%% %s" % [level, level * def.pct_per_level, UiFormat.upgrade_effect_name(def.effect)], &"Small")))
	var buy := Button.new()
	buy.set_meta(UiNav.KEY_META, "buy:%s" % def.id)
	var check := Upgrades.check_buy(state, def.id, Data.catalog)
	buy.disabled = check != Upgrades.Result.OK
	buy.text = MAX_TEXT if check == Upgrades.Result.MAXED else BUY_TEXT % UiFormat.short_text(Upgrades.next_cost(state, def))
	buy.tooltip_text = "+%d%% %s per level" % [def.pct_per_level, UiFormat.upgrade_effect_name(def.effect)]
	if check != Upgrades.Result.MAXED:
		buy.tooltip_text += "\n" + COST_TIP % UiFormat.int_text(Upgrades.next_cost(state, def))
	UiFormat.reserve_width(buy, [BUY_TEXT, MAX_TEXT])
	buy.pressed.connect(Game.buy_upgrade.bind(def.id))
	buy.pressed.connect(Audio.play_sfx.bind(&"click"))
	row.add_child(buy)
	return card


func _recruit_card(state: GameState, def: UnitDef) -> Control:
	var row := _card_row()
	row.add_child(_thumb(def))
	var text := _text_column(row)
	text.add_child(_fit(_label(def.display_name, &"NameLabel")))
	text.add_child(_fit(_label("%s  ·  %s" % [UiFormat.channel_name(def.channel), UiFormat.flavor_name(def.flavor)], &"Small")))
	var blurb := _label(def.flavor_text, &"Small")
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(blurb)
	var hire := Button.new()
	hire.set_meta(UiNav.KEY_META, "hire:%s" % def.id)
	var check := Recruiting.check_hire(state, def.id, Data.catalog, Data.balance)
	hire.disabled = check != Recruiting.Result.OK
	hire.text = HIRE_TEXT % UiFormat.short_text(Recruiting.next_cost(state, Data.balance))
	hire.tooltip_text = HIRE_TIP % UiFormat.int_text(Recruiting.next_cost(state, Data.balance))
	if check == Recruiting.Result.ROSTER_FULL:
		hire.text = ROSTER_FULL_TEXT
		hire.tooltip_text = ""
	UiFormat.reserve_width(hire, [HIRE_TEXT, ROSTER_FULL_TEXT])
	hire.pressed.connect(Game.recruit.bind(def.id))
	row.add_child(hire)
	(row.get_parent() as Control).tooltip_text = UnitText.unit_tooltip(def, Data.balance.start_level, Data.balance)
	return row.get_parent()


func _column(parent: Control, heading: String, width: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(width, 0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL if width == 0.0 else Control.SIZE_FILL
	parent.add_child(column)
	column.add_child(_label(heading, &"SubHeader"))
	var scroll := list_scroll()
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return list


## A small sprite thumbnail for a unit card.
func _thumb(def: UnitDef) -> TextureRect:
	var thumb := TextureRect.new()
	thumb.texture = def.sprite
	thumb.custom_minimum_size = THUMB_SIZE
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return thumb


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


## A summary chip: a SubHeader label that takes the pointer so its tooltip (the full figure)
## shows.
func _chip() -> Label:
	var chip := _label("", &"SubHeader")
	chip.mouse_filter = Control.MOUSE_FILTER_PASS
	_summary.add_child(chip)
	return chip


func _label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	return label
