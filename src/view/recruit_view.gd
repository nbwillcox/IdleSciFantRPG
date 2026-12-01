extends RiftPanel
## The Upgrades screen (ARCHITECTURE.md sections 7 and 12), in the Ascension chamber's family
## (RiftPanel). Header: a cog emblem, UPGRADES, roster and active-party occupancy, gold, and the
## next hire's price. About two thirds of the width holds the four squad upgrades (UpgradeCard,
## two by two) and the owned roster (RosterTile, two columns, scrolling inside); one third holds
## recruitment: the next hire's price, the units for hire (RecruitRow, scrolling inside), and a
## notice that tells a full active party (hires still allowed; they join the reserve) from a
## full roster (no hires).
##
## Every price, check and rule comes from core (Upgrades, Recruiting) through Game, which checks
## funds and room again and pays once. After a purchase the card locks briefly; after a hire every
## hire button does, so a double click never buys twice or hires the next unit at the next price.
## Controls are updated in place (rows are rebuilt only when the roster changes), so gold ticks
## keep focus, hover, and scroll where they are.
##
## Mobile layout: the sections stack (upgrades, roster, recruitment), grids drop to one column
## on a narrow screen, and the page scrolls as one.

const SUBTITLE: String = "Strengthen your squad. Build your roster."
const ROSTER_TEXT: String = "ROSTER  %s / %s"
const ACTIVE_TEXT: String = "ACTIVE  %s / %s"
const GOLD_TEXT: String = "%s GOLD"
const GOLD_TIP: String = "Gold on hand: %s"
const NEXT_HIRE_TEXT: String = "NEXT HIRE %s"
const ROSTER_FULL_CAPTION: String = "ROSTER FULL"
const COST_TEXT: String = "NEXT HIRE  %s GOLD"
const COST_FULL_TEXT: String = "ROSTER FULL"
const RECRUITED_TEXT: String = "%d / %d recruited"
const EXPEDITIONS_TEXT: String = "EXPEDITIONS  %d / %d"
const EXPEDITIONS_BACK_TEXT: String = "EXPEDITIONS  %d BACK"
const EXPEDITIONS_TIP: String = "Send reserve units out for materials, supplies, gold and XP. Expeditions advance while you play. (%s)"
const NOTE_TEXT: String = "Party changes apply from the next battle. Reserves earn %s XP."
const PARTY_FULL_TITLE: String = "ACTIVE PARTY FULL"
const PARTY_FULL_LINE: String = "%d / %d active  ·  %d roster %s available. New recruits join the reserve."
const PARTY_OPEN_TITLE: String = "PARTY SLOTS OPEN"
const PARTY_OPEN_LINE: String = "%d / %d active. New recruits join the active party."
const ROSTER_FULL_TITLE: String = "ROSTER FULL"
const ROSTER_FULL_LINE: String = "%d / %d recruited. Hires are permanent, so no more units can join."
const HIRE_LOCK_SECONDS: float = 0.35
const GRID_GAP: int = 16

var _roster_chip: Label
var _active_chip: Label
var _columns: BoxContainer
var _left: VBoxContainer
var _upgrade_grid: GridContainer
var _cards: Dictionary[StringName, UpgradeCard] = {}
var _roster_head: HBoxContainer
var _roster_scroll: ScrollContainer
## The roster tiles (kept under these names for the nav tests).
var _roster_list: GridContainer
var _divider: ColorRect
var _right: VBoxContainer
var _cost_box: PanelContainer
var _cost_label: Label
var _recruit_scroll: ScrollContainer
var _recruit_list: VBoxContainer
var _recruit_rows: Dictionary[StringName, RecruitRow] = {}
var _expeditions_button: Button
var _expeditions_panel: ExpeditionsView
var _notice: PanelContainer
var _note: Label
var _hire_busy: bool = false


func title() -> String:
	return "UPGRADES"


func emblem_icon() -> String:
	return "cog_emblem.svg"


func subtitle_text() -> String:
	return SUBTITLE


func build_content() -> void:
	_roster_chip = add_chip()
	_active_chip = add_chip()
	_columns = BoxContainer.new()
	_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columns.add_theme_constant_override(&"separation", COLUMN_GAP)
	body.add_child(_columns)
	_left = VBoxContainer.new()
	_left.name = "Squad"
	_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left.size_flags_stretch_ratio = 2.0
	_left.add_theme_constant_override(&"separation", 14)
	_columns.add_child(_left)
	_left.add_child(RiftKit.section_head("layers.svg", "SQUAD UPGRADES", ""))
	_upgrade_grid = GridContainer.new()
	_upgrade_grid.name = "UpgradeGrid"
	_upgrade_grid.add_theme_constant_override(&"h_separation", GRID_GAP)
	_upgrade_grid.add_theme_constant_override(&"v_separation", GRID_GAP)
	_left.add_child(_upgrade_grid)
	for def: UpgradeDef in Data.catalog.upgrades:
		var card := UpgradeCard.new(def)
		card.buy_pressed.connect(_on_buy)
		card.settled.connect(_on_settled)
		_upgrade_grid.add_child(card)
		_cards[def.id] = card
	_roster_head = RiftKit.section_head("squad.svg", "YOUR ROSTER", "")
	# The heading and EXPEDITIONS share a line where there is room, and wrap where there is not.
	var roster_bar := HFlowContainer.new()
	roster_bar.name = "RosterBar"
	roster_bar.add_theme_constant_override(&"h_separation", 18)
	roster_bar.add_theme_constant_override(&"v_separation", 6)
	_left.add_child(roster_bar)
	roster_bar.add_child(_roster_head)
	_expeditions_button = Button.new()
	_expeditions_button.name = "Expeditions"
	_expeditions_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_expeditions_button.set_meta(UiNav.KEY_META, "expeditions")
	RiftStyle.style_button(_expeditions_button, Palette.RIFT_TEAL, 18)
	Layout.set_min(_expeditions_button, Vector2(0, 44))
	_expeditions_button.pressed.connect(_open_expeditions)
	roster_bar.add_child(_expeditions_button)
	closed.connect(_close_expeditions)
	_roster_scroll = rift_list()
	_roster_scroll.name = "RosterScroll"
	_left.add_child(_roster_scroll)
	_roster_list = GridContainer.new()
	_roster_list.name = "RosterList"
	_roster_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roster_list.add_theme_constant_override(&"h_separation", GRID_GAP)
	_roster_list.add_theme_constant_override(&"v_separation", 12)
	_roster_scroll.add_child(_roster_list)
	_divider = RiftStyle.rule(true)
	_columns.add_child(_divider)
	_build_recruit()
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 20)
	footer.add_child(RiftStyle.rule())
	_note = RiftStyle.text("", RiftStyle.BODY, 20, RiftStyle.color(Palette.RIFT_TEXT_2))
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.size_flags_stretch_ratio = 4.0
	footer.add_child(_note)
	footer.add_child(RiftStyle.rule())
	body.add_child(footer)


func _build_recruit() -> void:
	_right = VBoxContainer.new()
	_right.name = "Recruit"
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right.size_flags_stretch_ratio = 1.0
	_right.add_theme_constant_override(&"separation", 14)
	_columns.add_child(_right)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 14)
	var mark := RiftStyle.icon("recruit.svg", 40.0, RiftStyle.color(Palette.RIFT_TEAL))
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(mark)
	var words := VBoxContainer.new()
	words.add_theme_constant_override(&"separation", 0)
	words.add_child(RiftStyle.text("RECRUIT", RiftStyle.HEADING, 26, RiftStyle.color(Palette.RIFT_TEAL)))
	words.add_child(RiftStyle.text("Expand your roster.", RiftStyle.BODY, 20, RiftStyle.color(Palette.RIFT_TEXT_2)))
	head.add_child(words)
	_right.add_child(head)
	_cost_box = PanelContainer.new()
	_cost_box.name = "NextHire"
	_cost_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_cost_box.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_AMBER, 0.1),
		RiftStyle.color(Palette.RIFT_AMBER, 0.85), 1, RiftStyle.BEVEL_CARD, 14.0))
	var cost_row := HBoxContainer.new()
	cost_row.add_theme_constant_override(&"separation", 16)
	var coins := RiftStyle.icon("rift_tithe.svg", 44.0, RiftStyle.color(Palette.RIFT_AMBER))
	coins.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cost_row.add_child(coins)
	var line := RiftStyle.rule(true)
	line.color = RiftStyle.color(Palette.RIFT_AMBER, 0.45)
	cost_row.add_child(line)
	_cost_label = RiftStyle.text("", RiftStyle.CAPS, 24, RiftStyle.color(Palette.RIFT_AMBER))
	_cost_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_row.add_child(_cost_label)
	_cost_box.add_child(cost_row)
	_right.add_child(_cost_box)
	_recruit_scroll = rift_list()
	_recruit_scroll.name = "RecruitScroll"
	_right.add_child(_recruit_scroll)
	_recruit_list = VBoxContainer.new()
	_recruit_list.name = "RecruitList"
	_recruit_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recruit_list.add_theme_constant_override(&"separation", 10)
	_recruit_scroll.add_child(_recruit_list)
	_notice = RiftKit.notice("warning.svg", Palette.RIFT_AMBER)
	_notice.name = "PartyNotice"
	_right.add_child(_notice)


func layout_content() -> void:
	var mobile := Layout.mobile
	var narrow := Layout.narrow()
	_columns.vertical = mobile
	_columns.size_flags_vertical = Control.SIZE_FILL if mobile else Control.SIZE_EXPAND_FILL
	_columns.add_theme_constant_override(&"separation", 20 if mobile else COLUMN_GAP)
	_divider.visible = not mobile
	_upgrade_grid.columns = 1 if narrow else 2
	_roster_list.columns = 1 if narrow else 2
	for side: Control in [_left, _right]:
		side.size_flags_vertical = Control.SIZE_FILL if mobile else Control.SIZE_EXPAND_FILL
	for card: UpgradeCard in _cards.values():
		card.refit()
	for row: RecruitRow in _recruit_rows.values():
		row.refit()
	UiFormat.reserve_width(amount_label(), [GOLD_TEXT])
	UiFormat.reserve_width(caption_label(), [NEXT_HIRE_TEXT, ROSTER_FULL_CAPTION])
	UiFormat.reserve_width(_roster_chip, [ROSTER_TEXT.replace("%s", "##")])
	UiFormat.reserve_width(_active_chip, [ACTIVE_TEXT.replace("%s", "##")])
	UiFormat.reserve_width(_cost_label, [COST_TEXT, COST_FULL_TEXT])
	if _built and visible and Game.state != null:
		rebuild()


## The lists rebuild only when the roster or party changes; everything else updates in place.
func content_key() -> String:
	var state := Game.state
	var parts := PackedStringArray([str(state.hires), str(Array(state.party)), str(state.roster.size())])
	for trip: Dictionary in state.expeditions: # Who is out: their tiles say AWAY.
		parts.append(str(trip.get(ExpeditionRules.KEY_UNIT, "")))
	for unit: Unit in state.roster:
		parts.append("%s:%d" % [unit.def_id, unit.level])
	return ",".join(parts)


## Gold ticks: prices, shortfalls, and what is affordable, in place.
func refresh_light() -> void:
	var state := Game.state
	var b := Data.balance
	var catalog := Data.catalog
	_refresh_header(state, b)
	for card: UpgradeCard in _cards.values():
		card.refresh(state, catalog)
	for row: RecruitRow in _recruit_rows.values():
		row.refresh(state, catalog, b, _hire_busy)
	for tile: Node in _roster_list.get_children():
		(tile as RosterTile).show_mastery(b)


func refresh() -> void:
	var state := Game.state
	var b := Data.balance
	var catalog := Data.catalog
	_fill_roster(state, catalog, b)
	_fill_recruits(state, catalog)
	refresh_light()
	_refresh_notice(state, b)
	(_roster_head.get_node("Caption") as Label).text = RECRUITED_TEXT % [state.roster.size(), b.roster_max]
	(_roster_head.get_node("Caption") as Label).visible = true
	_note.text = NOTE_TEXT % ("half" if b.reserve_xp_pct * 2 == b.active_xp_pct else "%d%%" % b.reserve_xp_pct)
	_link_focus()


## EXPEDITIONS on the roster's heading: how many are out of how many slots, or how many are back.
func _refresh_expeditions() -> void:
	var main := Game.main_state()
	if main == null or _expeditions_button == null:
		return
	var back := 0
	for trip: Dictionary in main.expeditions:
		back += int(ExpeditionRules.is_back(trip))
	var slots := ExpeditionRules.slots(main, Data.catalog, Data.balance)
	_expeditions_button.text = EXPEDITIONS_BACK_TEXT % back if back > 0 else EXPEDITIONS_TEXT % [main.expeditions.size(), slots]
	_expeditions_button.tooltip_text = EXPEDITIONS_TIP % Bindings.label(Bindings.EXPEDITIONS)
	_expeditions_button.accessibility_description = _expeditions_button.tooltip_text
	RiftStyle.style_button(_expeditions_button, Palette.RIFT_AMBER if back > 0 else Palette.RIFT_TEAL, 18)


func _open_expeditions() -> void:
	Audio.play_sfx(&"click")
	expeditions_panel().open()


func _close_expeditions() -> void:
	if _expeditions_panel != null and _expeditions_panel.visible:
		_expeditions_panel.close()


## The Expeditions screen (made on first use, beside this panel in Overlays).
func expeditions_panel() -> ExpeditionsView:
	if _expeditions_panel == null:
		_expeditions_panel = ExpeditionsView.new()
		_expeditions_panel.name = "Expeditions"
		get_parent().add_child(_expeditions_panel)
	return _expeditions_panel


func expeditions_button() -> Button:
	return _expeditions_button


func _refresh_header(state: GameState, b: BalanceConfig) -> void:
	_refresh_expeditions()
	var full := state.roster.size() >= b.roster_max
	var cost := Recruiting.next_cost(state, b)
	_roster_chip.text = ROSTER_TEXT % [str(state.roster.size()), str(b.roster_max)]
	_active_chip.text = ACTIVE_TEXT % [str(state.party.size()), str(Constellation.party_cap(state, Data.catalog, b))]
	set_amount(GOLD_TEXT % UiFormat.short_text(state.gold), GOLD_TIP % UiFormat.int_text(state.gold))
	set_caption(ROSTER_FULL_CAPTION if full else NEXT_HIRE_TEXT % UiFormat.short_text(cost),
		"" if full else "Next hire: %s gold" % UiFormat.int_text(cost))
	_cost_label.text = COST_FULL_TEXT if full else COST_TEXT % UiFormat.short_text(cost)
	_cost_box.tooltip_text = "" if full else "The next hire costs %s gold. Each hire costs more than the last." % UiFormat.int_text(cost)


func _refresh_notice(state: GameState, b: BalanceConfig) -> void:
	var roster := state.roster.size()
	var active := state.party.size()
	if roster >= b.roster_max:
		RiftKit.set_notice(_notice, "warning.svg", Palette.RIFT_AMBER, ROSTER_FULL_TITLE, ROSTER_FULL_LINE % [roster, b.roster_max])
	elif active >= Constellation.party_cap(state, Data.catalog, b):
		var free := b.roster_max - roster
		RiftKit.set_notice(_notice, "warning.svg", Palette.RIFT_AMBER, PARTY_FULL_TITLE,
			PARTY_FULL_LINE % [active, Constellation.party_cap(state, Data.catalog, b), free, "space" if free == 1 else "spaces"])
	else:
		RiftKit.set_notice(_notice, "squad.svg", Palette.RIFT_TEAL, PARTY_OPEN_TITLE, PARTY_OPEN_LINE % [active, Constellation.party_cap(state, Data.catalog, b)])


func _fill_roster(state: GameState, catalog: Catalog, b: BalanceConfig) -> void:
	while _roster_list.get_child_count() < state.roster.size():
		var tile := RosterTile.new()
		tile.party_pressed.connect(_on_party)
		_roster_list.add_child(tile)
	while _roster_list.get_child_count() > state.roster.size():
		var extra := _roster_list.get_child(_roster_list.get_child_count() - 1)
		_roster_list.remove_child(extra)
		extra.queue_free()
	for index: int in state.roster.size():
		(_roster_list.get_child(index) as RosterTile).show_unit(state, index, catalog, b)


func _fill_recruits(state: GameState, catalog: Catalog) -> void:
	for id: StringName in _recruit_rows.keys():
		if state.has_unit(id):
			var gone := _recruit_rows[id]
			_recruit_rows.erase(id)
			_recruit_list.remove_child(gone)
			gone.queue_free()
	var at := 0
	for def: UnitDef in catalog.units:
		if state.has_unit(def.id):
			continue
		var row: RecruitRow = _recruit_rows.get(def.id)
		if row == null:
			row = RecruitRow.new(def)
			row.hire_pressed.connect(_on_hire)
			_recruit_rows[def.id] = row
			_recruit_list.add_child(row)
		_recruit_list.move_child(row, at)
		at += 1


func _link_focus() -> void:
	var cards: Array[Control] = []
	for card: UpgradeCard in _cards.values():
		cards.append(card.buy_button())
	UiNav.link_row(cards, false)
	UiNav.link_column(UiNav.focusables(_roster_list), false)
	UiNav.link_column(UiNav.focusables(_recruit_list), false)


func default_focus() -> Control:
	for def: UpgradeDef in Data.catalog.upgrades:
		return _cards[def.id].buy_button()
	return close_button()


# --- Actions --------------------------------------------------------------------------------

func _on_buy(id: StringName) -> void:
	var card := _cards[id]
	if card.is_busy():
		return
	Audio.play_sfx(&"click")
	if Game.buy_upgrade(id) != Upgrades.Result.OK:
		card.refresh(Game.state, Data.catalog)
		return
	card.begin_busy()


func _on_settled(id: StringName) -> void:
	_cards[id].refresh(Game.state, Data.catalog)


## Hires once: Game checks gold, room, and the unit again and pays once; then every hire button
## locks for HIRE_LOCK_SECONDS so a double click cannot land on the next unit at the next price.
func _on_hire(id: StringName) -> void:
	if _hire_busy:
		return
	Audio.play_sfx(&"click")
	if Game.recruit(id) != Recruiting.Result.OK:
		refresh_light()
		return
	_hire_busy = true
	refresh_light()
	if is_inside_tree():
		get_tree().create_timer(HIRE_LOCK_SECONDS).timeout.connect(end_hire_lock)


## Ends the lock after a hire (the timer calls it; tests may call it at once).
func end_hire_lock() -> void:
	_hire_busy = false
	if visible:
		refresh_light()


func _on_party(index: int, active: bool) -> void:
	Audio.play_sfx(&"click")
	Game.set_active(index, active)


# --- For tests and tools --------------------------------------------------------------------

func card(id: StringName) -> UpgradeCard:
	return _cards.get(id)


func recruit_row(id: StringName) -> RecruitRow:
	return _recruit_rows.get(id)


func recruit_rows() -> Array[RecruitRow]:
	var out: Array[RecruitRow] = []
	for child: Node in _recruit_list.get_children():
		out.append(child as RecruitRow)
	return out


func roster_tile(index: int) -> RosterTile:
	return _roster_list.get_child(index) as RosterTile


func notice() -> PanelContainer:
	return _notice


func hire_locked() -> bool:
	return _hire_busy


## The header's readouts as one line (for tests and logs).
func summary_text() -> String:
	return "    ".join(PackedStringArray([_roster_chip.text, _active_chip.text, amount_label().text, caption_label().text]))
