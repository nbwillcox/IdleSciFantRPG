class_name ExpeditionsView
extends OverlayPanel
## Expeditions on screen (ARCHITECTURE.md section 21, change 85): who is out and for how much
## longer, CLAIM for those who are back, RECALL for those who are not, and the six
## destinations, each with SEND A UNIT, which opens the reserve units at home with the chance
## and the haul each would have. Everything shown is the main save's (Game.main_state()).
## The Upgrades screen opens it (EXPEDITIONS, or its key) and adds it beside itself in Overlays.

const FRAME: Vector2 = Vector2(1240, 900)
const HEIGHT_SHARE: float = 0.94
const TITLE_TEXT: String = "EXPEDITIONS"
const RULE_TEXT: String = "Expeditions advance while you play."
const RULE_TIP: String = "An expedition's time is counted in minutes of active play. It stands still while you are away, while the game is paused, and while it sits untouched."
const SEASON_TEXT: String = "These are your main save's expeditions. They keep moving during a season run."
const SLOTS_TEXT: String = "%d of %d out"
const OUT_HEAD: String = "OUT NOW"
const NONE_OUT: String = "Nobody is out. Pick a destination below and send a reserve unit."
const PLACES_HEAD: String = "DESTINATIONS"
const LEFT_TEXT: String = "%s of play left"
const BACK_TEXT: String = "BACK: READY TO CLAIM"
const CLAIM_TEXT: String = "CLAIM"
const RECALL_TEXT: String = "RECALL"
const RECALL_SURE_TEXT: String = "SURE? RECALL"
const RECALL_TIP: String = "Calls the unit home now. It brings nothing back. Press twice."
const SEND_TEXT: String = "SEND A UNIT"
const CANCEL_TEXT: String = "CANCEL"
const LOCKED_TEXT: String = "Opens when you reach %s (stage %d)."
const FULL_TEXT: String = "Every slot is taken (%d of %d). Claim or recall an expedition first."
const NO_UNIT_TEXT: String = "No reserve unit is at home. Hire one, or move one out of the squad."
const PLACE_TEXT: String = "%s  ·  %d min of play  ·  base chance %d%%"
const HAUL_TEXT: String = "Full haul: %s."
const PICK_TEXT: String = "%s   LV %s   %s"
const PICK_ODDS: String = "%d%% success  ·  %d%% haul"
const TRIP_TEXT: String = "%s  ·  %s"
const TRIP_ODDS: String = "%d%% success  ·  %d%% haul"
const REPORT_SUCCESS: String = "%s: %s came back with %s."
const REPORT_FAIL: String = "%s: %s had to turn back, with %s."
const NOTHING_TEXT: String = "nothing"
const BUTTON_WIDTH: float = 190.0

var _rule: Label
var _slots: Label
var _purse: Label
var _report: Label
var _out_list: VBoxContainer
var _place_list: VBoxContainer
var _picking: StringName = &"" ## The destination whose unit list is open.
var _recall_armed: int = -1 ## The number of the expedition whose RECALL was pressed once.
var _shown_key: String = ""
var _claims: Dictionary[int, Button] = {} ## By expedition number.
var _recalls: Dictionary[int, Button] = {}
var _meters: Dictionary[int, RiftMeter] = {}
var _times: Dictionary[int, Label] = {}
var _sends: Dictionary[StringName, Button] = {} ## By destination id.
var _picks: Dictionary[String, Button] = {} ## By "destination:unit".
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
		RiftStyle.color(Palette.RIFT_TEAL, 0.6), 1, RiftStyle.BEVEL_FRAME))
	return surface


func build() -> void:
	body.add_theme_constant_override(&"separation", 12)
	_rule = RiftStyle.para(RULE_TEXT, 21, RiftStyle.color(Palette.RIFT_AMBER))
	_rule.name = "Rule"
	_rule.tooltip_text = RULE_TIP
	_rule.mouse_filter = Control.MOUSE_FILTER_PASS
	body.add_child(_rule)
	var top := flow_box(Flow.STACK_NARROW, 6)
	top.name = "Top"
	body.add_child(top)
	_slots = RiftStyle.text("", RiftStyle.CAPS, 19, RiftStyle.color(Palette.RIFT_TEAL))
	_slots.name = "Slots"
	_slots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_slots)
	_purse = RiftStyle.para("", 19, RiftStyle.color(Palette.RIFT_TEXT))
	_purse.name = "Purse"
	_purse.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(PaintedIcons.strip(PaintedIcons.MATERIALS, 32.0))
	top.add_child(_purse)
	_report = RiftStyle.para("", 19, RiftStyle.color(Palette.RIFT_TEXT))
	_report.name = "Report"
	_report.visible = false
	body.add_child(_report)
	body.add_child(RiftKit.section_head("squad.svg", OUT_HEAD, ""))
	_out_list = VBoxContainer.new()
	_out_list.name = "Out"
	_out_list.add_theme_constant_override(&"separation", 10)
	body.add_child(_out_list)
	body.add_child(RiftKit.section_head("info.svg", PLACES_HEAD, ""))
	_place_list = VBoxContainer.new()
	_place_list.name = "Places"
	_place_list.add_theme_constant_override(&"separation", 10)
	body.add_child(_place_list)


func content_key() -> String:
	var state := Game.main_state()
	if state == null:
		return ""
	var parts := PackedStringArray([str(_picking), str(_recall_armed), str(Layout.narrow()), str(Game.in_season),
		str(ExpeditionRules.slots(state, Data.catalog, Data.balance)), str(Array(state.party)), str(state.roster.size())])
	for trip: Dictionary in state.expeditions:
		parts.append("%s:%s:%d:%s" % [trip.get(ExpeditionRules.KEY_DEST), trip.get(ExpeditionRules.KEY_UNIT), int(trip.get(ExpeditionRules.KEY_N, 0)), ExpeditionRules.is_back(trip)])
	for def: ExpeditionDef in Data.catalog.expeditions:
		parts.append(str(ExpeditionRules.is_open(state, def, Data.catalog)))
	if _picking != &"":
		for unit: Unit in state.roster:
			parts.append("%d:%d" % [unit.level, MasteryRules.level(state, unit.def_id, Data.balance)])
	return ",".join(parts)


func refresh() -> void:
	var state := Game.main_state()
	if state == null or _out_list == null:
		return
	var key := content_key()
	if key != _shown_key or _place_list.get_child_count() == 0:
		_shown_key = key
		_rebuild(state)
	refresh_light()


## The clocks, the bars and the purse, in place.
func refresh_light() -> void:
	var state := Game.main_state()
	if state == null or _slots == null:
		return
	var b := Data.balance
	_slots.text = SLOTS_TEXT % [state.expeditions.size(), ExpeditionRules.slots(state, Data.catalog, b)]
	_purse.text = purse_text(state)
	_rule.text = RULE_TEXT if not Game.in_season else "%s %s" % [RULE_TEXT, SEASON_TEXT]
	for trip: Dictionary in state.expeditions:
		var n := int(trip.get(ExpeditionRules.KEY_N, 0))
		if not _meters.has(n):
			continue
		var total := maxi(1, int(trip.get(ExpeditionRules.KEY_TOTAL, 1)))
		var left := int(trip.get(ExpeditionRules.KEY_LEFT, 0))
		_meters[n].set_values(total - left, total)
		_times[n].text = time_text(trip)


func apply_layout() -> void:
	title_label().add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_TEXT))
	_shown_key = "" # Rows turn into columns on a narrow screen: build them again.
	refresh()


func default_focus() -> Control:
	for n: int in _claims:
		return _claims[n]
	for id: String in _picks:
		return _picks[id]
	for id: StringName in _sends:
		if not _sends[id].disabled:
			return _sends[id]
	return close_button()


func _rebuild(state: GameState) -> void:
	var focused := ""
	var owner_of := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if owner_of != null and owner_of.has_meta(UiNav.KEY_META) and is_ancestor_of(owner_of):
		focused = str(owner_of.get_meta(UiNav.KEY_META))
	clear_children(_out_list)
	clear_children(_place_list)
	_claims.clear()
	_recalls.clear()
	_meters.clear()
	_times.clear()
	_sends.clear()
	_picks.clear()
	_cards.clear()
	if state.expeditions.is_empty():
		var none := RiftStyle.para(NONE_OUT, 19, RiftStyle.color(Palette.RIFT_TEXT_2))
		none.name = "NoneOut"
		_out_list.add_child(none)
	for index: int in state.expeditions.size():
		_out_list.add_child(_trip_row(state, index))
	for def: ExpeditionDef in Data.catalog.expeditions:
		var card := _place_card(state, def)
		_cards[def.id] = card
		_place_list.add_child(card)
	# A thumb that starts on a card or a row still scrolls the page under it.
	for list: Node in [_out_list, _place_list]:
		for node: Node in list.find_children("*", "Control", true, false):
			var control := node as Control
			if not control is BaseButton and control.mouse_filter == Control.MOUSE_FILTER_STOP:
				control.mouse_filter = Control.MOUSE_FILTER_PASS
	RiftStyle.refit(self)
	if focused != "" and UiNav.keyboard:
		for node: Node in find_children("*", "BaseButton", true, false):
			if node.has_meta(UiNav.KEY_META) and str(node.get_meta(UiNav.KEY_META)) == focused and not (node as BaseButton).disabled:
				(node as Control).grab_focus()
				return
		default_focus().grab_focus()


func _trip_row(state: GameState, index: int) -> PanelContainer:
	var trip := state.expeditions[index]
	var n := int(trip.get(ExpeditionRules.KEY_N, 0))
	var def := Data.catalog.find_expedition(StringName(str(trip.get(ExpeditionRules.KEY_DEST, ""))))
	var unit := Data.catalog.find_unit(StringName(str(trip.get(ExpeditionRules.KEY_UNIT, ""))))
	var back := ExpeditionRules.is_back(trip)
	var box := PanelContainer.new()
	box.name = "Trip_%d" % n
	box.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.96),
		RiftStyle.color(Palette.RIFT_AMBER if back else Palette.RIFT_BORDER), 1, RiftStyle.BEVEL_CARD, 10.0))
	var row := _row(12)
	box.add_child(row)
	var lead := HBoxContainer.new()
	lead.add_theme_constant_override(&"separation", 12)
	lead.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lead)
	if unit != null and unit.sprite != null:
		var thumb := TextureRect.new()
		thumb.texture = unit.sprite
		thumb.custom_minimum_size = Vector2(48, 60)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lead.add_child(thumb)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 4)
	lead.add_child(column)
	var head := RiftStyle.para(TRIP_TEXT % [def.display_name if def != null else str(trip.get(ExpeditionRules.KEY_DEST, "")), unit.display_name if unit != null else ""],
		21, RiftStyle.color(Palette.RIFT_TEXT))
	head.name = "Head"
	head.theme_type_variation = RiftStyle.NAME
	column.add_child(head)
	var meter := RiftMeter.new()
	meter.name = "Meter"
	meter.custom_minimum_size = Vector2(60, 6)
	meter.fill = Palette.RIFT_AMBER if back else Palette.RIFT_TEAL
	column.add_child(meter)
	_meters[n] = meter
	var time := RiftStyle.text("", RiftStyle.CAPS, 17, RiftStyle.color(Palette.RIFT_AMBER if back else Palette.RIFT_TEAL))
	time.name = "Time"
	column.add_child(time)
	_times[n] = time
	var odds := RiftStyle.para(TRIP_ODDS % [int(trip.get(ExpeditionRules.KEY_CHANCE, 0)), int(trip.get(ExpeditionRules.KEY_REWARD, 100))], 17, RiftStyle.color(Palette.RIFT_TEXT_2))
	odds.name = "Odds"
	column.add_child(odds)
	var button := Button.new()
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size = Vector2(BUTTON_WIDTH, maxf(48.0, Layout.touch_min()))
	if back:
		button.name = "Claim"
		button.text = CLAIM_TEXT
		button.set_meta(UiNav.KEY_META, "claim:%d" % n)
		RiftStyle.style_button(button, Palette.RIFT_AMBER, 20, RiftStyle.HEADING)
		button.pressed.connect(_on_claim.bind(n))
		_claims[n] = button
	else:
		button.name = "Recall"
		button.text = RECALL_SURE_TEXT if _recall_armed == n else RECALL_TEXT
		button.tooltip_text = RECALL_TIP
		button.accessibility_description = RECALL_TIP
		button.set_meta(UiNav.KEY_META, "recall:%d" % n)
		RiftStyle.style_button(button, Palette.RIFT_TEAL, 20, RiftStyle.HEADING)
		button.pressed.connect(_on_recall.bind(n))
		_recalls[n] = button
	row.add_child(button)
	return box


func _place_card(state: GameState, def: ExpeditionDef) -> PanelContainer:
	var b := Data.balance
	var catalog := Data.catalog
	var open := ExpeditionRules.is_open(state, def, catalog)
	var env := catalog.find_environment(def.environment)
	var box := PanelContainer.new()
	box.name = "Place_%s" % def.id
	box.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.96),
		RiftStyle.color(Palette.RIFT_TEAL if _picking == def.id else Palette.RIFT_BORDER), 1, RiftStyle.BEVEL_CARD, 10.0))
	var whole := VBoxContainer.new()
	whole.add_theme_constant_override(&"separation", 8)
	box.add_child(whole)
	var row := _row(12)
	whole.add_child(row)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 2)
	row.add_child(column)
	var name_label := RiftStyle.para(def.display_name, 22, RiftStyle.color(Palette.RIFT_TEXT if open else Palette.RIFT_TEXT_2))
	name_label.name = "Name"
	name_label.theme_type_variation = RiftStyle.NAME
	column.add_child(name_label)
	var place := RiftStyle.para(PLACE_TEXT % [env.display_name if env != null else "", def.minutes, def.success_pct], 18, RiftStyle.color(Palette.RIFT_TEAL if open else Palette.RIFT_TEXT_2))
	place.name = "Place"
	column.add_child(place)
	if not def.flavor_text.is_empty():
		column.add_child(RiftStyle.para(def.flavor_text, 18, RiftStyle.color(Palette.RIFT_TEXT_2)))
	var haul := RiftStyle.para(HAUL_TEXT % haul_text(def), 18, RiftStyle.color(Palette.RIFT_TEXT))
	haul.name = "Haul"
	column.add_child(haul)
	var full := state.expeditions.size() >= ExpeditionRules.slots(state, catalog, b)
	var homes := _at_home(state)
	var reason := ""
	if not open:
		reason = LOCKED_TEXT % [env.display_name if env != null else "", env.unlock_stage if env != null else 0]
	elif full:
		reason = FULL_TEXT % [state.expeditions.size(), ExpeditionRules.slots(state, catalog, b)]
	elif homes.is_empty():
		reason = NO_UNIT_TEXT
	if not reason.is_empty():
		var why := RiftStyle.para(reason, 18, RiftStyle.color(Palette.RIFT_AMBER))
		why.name = "Reason"
		column.add_child(why)
	var picking := _picking == def.id and reason.is_empty()
	var send := Button.new()
	send.name = "Send"
	send.text = CANCEL_TEXT if picking else SEND_TEXT
	send.disabled = not reason.is_empty()
	send.tooltip_text = reason
	send.accessibility_description = reason
	send.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	send.custom_minimum_size = Vector2(BUTTON_WIDTH, maxf(48.0, Layout.touch_min()))
	send.set_meta(UiNav.KEY_META, "send:%s" % def.id)
	RiftStyle.style_button(send, Palette.RIFT_TEAL, 20, RiftStyle.HEADING)
	send.pressed.connect(_on_send.bind(def.id))
	row.add_child(send)
	_sends[def.id] = send
	if picking:
		var picks := VBoxContainer.new()
		picks.name = "Picks"
		picks.add_theme_constant_override(&"separation", 6)
		whole.add_child(picks)
		for index: int in homes:
			var unit := state.roster[index]
			var unit_def := catalog.find_unit(unit.def_id)
			var pick := Button.new()
			pick.name = "Pick_%s" % unit.def_id
			pick.text = "%s\n%s" % [PICK_TEXT % [unit_def.display_name, UiFormat.short_text(unit.level), UnitText.mastery_title(MasteryRules.level(state, unit.def_id, b), b)],
				PICK_ODDS % [ExpeditionRules.success_pct(state, def, unit, b), ExpeditionRules.reward_pct(state, unit, b)]]
			pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
			pick.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			pick.custom_minimum_size = Vector2(0.0, maxf(56.0, Layout.touch_min()))
			pick.set_meta(UiNav.KEY_META, "pick:%s:%s" % [def.id, unit.def_id])
			RiftStyle.style_button(pick, Palette.RIFT_AMBER, 18)
			pick.pressed.connect(_on_pick.bind(def.id, index))
			picks.add_child(pick)
			_picks["%s:%s" % [def.id, unit.def_id]] = pick
	return box


## Roster indices of the units that could leave now: outside the squad and not already out.
static func _at_home(state: GameState) -> PackedInt32Array:
	var out := PackedInt32Array()
	for index: int in state.roster.size():
		if not state.party.has(index) and not ExpeditionRules.is_out(state, state.roster[index].def_id):
			out.append(index)
	return out


## A row on a wide screen, a column on a phone held upright.
static func _row(separation: int) -> BoxContainer:
	var box := BoxContainer.new()
	box.vertical = Layout.narrow()
	box.add_theme_constant_override(&"separation", separation)
	return box


func _on_send(dest_id: StringName) -> void:
	Audio.play_sfx(&"click")
	_picking = &"" if _picking == dest_id else dest_id
	_recall_armed = -1
	refresh()


func _on_pick(dest_id: StringName, roster_index: int) -> void:
	var result := Game.send_expedition(dest_id, roster_index)
	Audio.play_sfx(&"recruit" if result == ExpeditionRules.Result.OK else &"click")
	_picking = &""
	_recall_armed = -1
	_report.visible = false
	refresh()


func _on_claim(n: int) -> void:
	var state := Game.main_state()
	for index: int in state.expeditions.size():
		if int(state.expeditions[index].get(ExpeditionRules.KEY_N, -1)) != n:
			continue
		var outcome := Game.claim_expedition(index)
		if outcome != null:
			Audio.play_sfx(&"drop_rare" if outcome.success else &"drop")
			_report.text = report_text(outcome, Data.catalog)
			_report.add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_AMBER if outcome.success else Palette.RIFT_TEXT_2))
			_report.visible = true
		break
	_recall_armed = -1
	refresh()


func _on_recall(n: int) -> void:
	Audio.play_sfx(&"click")
	if _recall_armed != n:
		_recall_armed = n
		refresh()
		return
	var state := Game.main_state()
	for index: int in state.expeditions.size():
		if int(state.expeditions[index].get(ExpeditionRules.KEY_N, -1)) == n:
			Game.recall_expedition(index)
			break
	_recall_armed = -1
	refresh()


## "12:30 OF PLAY LEFT", or that it is back.
static func time_text(trip: Dictionary) -> String:
	if ExpeditionRules.is_back(trip):
		return BACK_TEXT
	return (LEFT_TEXT % ModesView.clock_text(int(trip.get(ExpeditionRules.KEY_LEFT, 0)))).to_upper()


## "6 Scrap Plating, 1 Aether Coil, 1 supply, gold, XP for the unit"
static func haul_text(def: ExpeditionDef) -> String:
	var parts := PackedStringArray()
	for grade: int in Materials.GRADES:
		if grade < def.materials.size() and def.materials[grade] > 0:
			parts.append("%d %s" % [def.materials[grade], Materials.name_of(grade)])
	if def.supplies > 0:
		parts.append("%d %s" % [def.supplies, "supply" if def.supplies == 1 else "supplies"])
	if def.gold_kills > 0:
		parts.append("gold")
	if def.xp_victories > 0:
		parts.append("XP for the unit")
	return ", ".join(parts)


## What a claim brought, in words: "+22 Scrap Plating, +1 Medkit, +1.2K gold, +3 levels".
static func gains_text(outcome: ExpeditionRules.Outcome, catalog: Catalog) -> String:
	var parts := PackedStringArray()
	for grade: int in mini(Materials.GRADES, outcome.materials.size()):
		if outcome.materials[grade] > 0:
			parts.append("+%s %s" % [UiFormat.short_text(outcome.materials[grade]), Materials.name_of(grade)])
	for id: StringName in outcome.supplies:
		var item := catalog.find_consumable(id)
		parts.append("+1 %s" % (item.display_name if item != null else String(id)))
	if outcome.gold > 0:
		parts.append("+%s gold" % UiFormat.short_text(outcome.gold))
	if outcome.levels > 0:
		parts.append("+%d level%s" % [outcome.levels, "" if outcome.levels == 1 else "s"])
	elif outcome.xp > 0:
		parts.append("+%s XP" % UiFormat.short_text(outcome.xp))
	return ", ".join(parts) if not parts.is_empty() else NOTHING_TEXT


static func report_text(outcome: ExpeditionRules.Outcome, catalog: Catalog) -> String:
	var def := catalog.find_expedition(outcome.dest)
	var unit := catalog.find_unit(outcome.unit)
	return (REPORT_SUCCESS if outcome.success else REPORT_FAIL) % [def.display_name if def != null else String(outcome.dest),
		unit.display_name if unit != null else String(outcome.unit), gains_text(outcome, catalog)]


## "Scrap Plating 12  //  Aether Coil 3  //  Riftglass Shard 0"
static func purse_text(state: GameState) -> String:
	var parts := PackedStringArray()
	for grade: int in Materials.GRADES:
		parts.append("%s %s" % [Materials.name_of(grade), UiFormat.short_text(Materials.count(state, grade))])
	return "  //  ".join(parts)


# --- For tests and tools --------------------------------------------------------------------

func rule_label() -> Label:
	return _rule


func slots_label() -> Label:
	return _slots


func purse_label() -> Label:
	return _purse


func report_label() -> Label:
	return _report


func out_list() -> VBoxContainer:
	return _out_list


func place_card(dest_id: StringName) -> PanelContainer:
	return _cards.get(dest_id)


func send_button(dest_id: StringName) -> Button:
	return _sends.get(dest_id)


func pick_button(dest_id: StringName, unit_id: StringName) -> Button:
	return _picks.get("%s:%s" % [dest_id, unit_id])


func pick_buttons() -> Array[Button]:
	var out: Array[Button] = []
	out.assign(_picks.values())
	return out


func claim_button(n: int) -> Button:
	return _claims.get(n)


func recall_button(n: int) -> Button:
	return _recalls.get(n)


func time_label(n: int) -> Label:
	return _times.get(n)


func meter(n: int) -> RiftMeter:
	return _meters.get(n)
