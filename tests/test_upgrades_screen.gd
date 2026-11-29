extends "res://tests/test_case.gd"
## The Upgrades screen (ARCHITECTURE.md sections 7 and 12): the approved concept's state shows
## its figures, shortfalls come from exact prices, a purchase or hire is checked again and paid
## once (a double click buys once), the next hire's price follows every hire, a full active
## party is told apart from a full roster, and party changes wait for the next battle.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const FIXTURES: GDScript = preload("res://tests/fixtures/concept_fixtures.gd")


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for _i: int in count:
		await _tree().process_frame


## The run the tests found, put back on close (Game.state is shared by every test file).
var _saved_state: GameState
var _saved_loop: StageLoop


func _open(state: GameState) -> Array:
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	Game.stop()
	_saved_state = Game.state
	_saved_loop = Game.loop
	Game.state = state
	Game.loop = StageLoop.new(balance, catalog, state)
	var panel: OverlayPanel = view.get_node("Overlays/Recruit")
	panel.open()
	return [view, panel]


func _close(view: Control) -> void:
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	Game.state = _saved_state
	Game.loop = _saved_loop
	UiNav.reset()
	Layout.reset()


func _fixture() -> GameState:
	return FIXTURES.upgrades_state(catalog, balance)


func _notice_title(panel: OverlayPanel) -> String:
	return str((panel.call("notice") as Control).find_child("Title", true, false).get("text"))


func _notice_line(panel: OverlayPanel) -> String:
	return str((panel.call("notice") as Control).find_child("Line", true, false).get("text"))


func test_the_concept_state_shows_its_figures() -> void:
	var opened := _open(_fixture())
	var panel: OverlayPanel = opened[1]
	var summary := str(panel.call("summary_text"))
	for part: String in ["ROSTER  4 / 10", "ACTIVE  4 / 4", "64,056 GOLD", "NEXT HIRE 8,000"]:
		check(summary.contains(part), "header shows %s (%s)" % [part, summary])
	var want := {&"reinforced_plating": ["LV 23", "+23% max HP", "66,169", "Need 2,113 gold"],
		&"overcharge_cells": ["LV 30", "+30% damage", "237K", "Insufficient gold"],
		&"bounty_contracts": ["LV 36", "+36% gold per kill", "707K", "Insufficient gold"],
		&"tactical_archive": ["LV 35", "+35% victory XP", "589K", "Insufficient gold"]}
	for id: StringName in want:
		var card: UpgradeCard = panel.call("card", id)
		check_eq((card.get("_level") as Label).text, want[id][0], "%s level" % id)
		check_eq((card.get("_effect") as Label).text, want[id][1], "%s bonus" % id)
		check_eq(card.buy_button().price_text(), want[id][2], "%s price" % id)
		check_eq(card.status_text(), want[id][3], "%s status" % id)
		check(card.buy_button().disabled, "%s is unaffordable at 64,056 gold" % id)
		check(card.buy_button().tooltip_text.contains(UiFormat.int_text(Upgrades.next_cost(Game.state, card.def))), "%s tooltip has the full price" % id)
	var roles := ["RANGED  ·  Gun Magic", "MELEE  ·  Magitek", "CASTER  ·  Magical Engineering", "MELEE  ·  Steampunk"]
	for i: int in 4:
		var tile: RosterTile = panel.call("roster_tile", i)
		check_eq((tile.get("_role") as Label).text, roles[i], "roster %d role" % i)
		check_eq((tile.get("_level") as Label).text, "LV 22", "roster %d level" % i)
		check(tile.is_active() and tile.party_button().text == "ACTIVE", "roster %d active, in words" % i)
	var rows: Array[RecruitRow] = panel.call("recruit_rows")
	var names := [&"orin_coilheart", &"brask_ironvane", &"sable_quickhex", &"dace_runeslinger"]
	for i: int in names.size():
		check_eq(rows[i].def.id, names[i], "candidate %d" % i)
		check(not rows[i].hire_button().disabled and rows[i].hire_button().price_text() == "8,000", "candidate %d hires for 8,000" % i)
	check_eq(rows.size(), catalog.units.size() - 4, "every unit not owned is for hire")
	check_eq(_notice_title(panel), "ACTIVE PARTY FULL", "a full party is a notice, not a block")
	check(_notice_line(panel).contains("6 roster spaces available"), "with the roster room left")
	check_eq((panel.get("_note") as Label).text, "Party changes apply from the next battle. Reserves earn half XP.", "the footnote")
	_close(opened[0])


func test_shortfalls_use_exact_prices_and_a_purchase_pays_once() -> void:
	var state := _fixture()
	var def := catalog.find_upgrade(&"overcharge_cells")
	var cost := Upgrades.next_cost(state, def)
	state.gold = cost - 1
	var opened := _open(state)
	var panel: OverlayPanel = opened[1]
	var card: UpgradeCard = panel.call("card", def.id)
	check_eq(card.status_text(), "Need 1 gold", "one gold short of 237K, by the exact price")
	check(card.buy_button().disabled, "still disabled")
	state.gold = cost
	Events.state_changed.emit()
	check(not card.buy_button().disabled and card.status_text() == UpgradeCard.AVAILABLE_TEXT, "exactly enough is enough")
	card.buy_button().pressed.emit()
	card.buy_button().pressed.emit()
	check_eq(Upgrades.level(state, def.id), 31, "a double click buys one level")
	check_eq(state.gold, 0, "the exact price was paid once")
	check(card.is_busy() and card.buy_button().disabled, "the card locks briefly")
	card.end_busy()
	check_eq(card.buy_button().price_text(), UiFormat.short_text(Upgrades.next_cost(state, def)), "the next price shows")
	state.gold = 5
	check_eq(Game.buy_upgrade(def.id), Upgrades.Result.NOT_ENOUGH_GOLD, "Game checks the funds again")
	check_eq(state.gold, 5, "and takes nothing")
	_close(opened[0])


func test_gold_ticks_update_in_place() -> void:
	var state := _fixture()
	var opened := _open(state)
	var panel: OverlayPanel = opened[1]
	var card: UpgradeCard = panel.call("card", &"reinforced_plating")
	var row: RecruitRow = panel.call("recruit_row", &"orin_coilheart")
	state.gold += 1
	Events.state_changed.emit()
	check_eq(card.status_text(), "Need 2,112 gold", "the shortfall follows the gold")
	check(is_instance_valid(row) and panel.call("recruit_row", &"orin_coilheart") == row, "rows are not rebuilt")
	check((panel.call("amount_label") as Label).text == "64,057 GOLD", "the readout follows")
	_close(opened[0])


func test_hiring_pays_once_and_the_next_price_follows() -> void:
	var state := _fixture()
	var opened := _open(state)
	var panel: OverlayPanel = opened[1]
	var gold := state.gold
	var orin: RecruitRow = panel.call("recruit_row", &"orin_coilheart")
	var brask: RecruitRow = panel.call("recruit_row", &"brask_ironvane")
	orin.hire_button().pressed.emit()
	check(state.has_unit(&"orin_coilheart") and state.roster.size() == 5, "Orin hired")
	check_eq(state.gold, gold - 8000, "8,000 paid once")
	check(not state.party.has(4), "a full party: the recruit joins the reserve (Recruiting's rule)")
	check(panel.call("recruit_row", &"orin_coilheart") == null, "Orin leaves the list")
	check(panel.call("hire_locked"), "every hire button locks briefly")
	brask.hire_button().pressed.emit()
	check(not state.has_unit(&"brask_ironvane"), "a quick second click hires no one")
	panel.call("end_hire_lock")
	check_eq(brask.hire_button().price_text(), "16,000", "the next hire costs 16,000")
	check(str(panel.call("summary_text")).contains("NEXT HIRE 16,000"), "and the header says so")
	check(not brask.hire_button().disabled, "affordable at %d gold" % state.gold)
	state.gold = 15999
	Events.state_changed.emit()
	check(brask.hire_button().disabled and brask.hire_button().tooltip_text.contains("You need 1 more"), "one short, by the exact price")
	check_eq(Game.recruit(&"brask_ironvane"), Recruiting.Result.NOT_ENOUGH_GOLD, "Game checks the funds again")
	var copy := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check(copy.has_unit(&"orin_coilheart") and copy.hires == 4 and Array(copy.party) == Array(state.party), "the hire survives a save")
	_close(opened[0])


func test_a_full_roster_blocks_hires_and_says_so() -> void:
	var state := _fixture()
	for def: UnitDef in catalog.units:
		if state.roster.size() >= balance.roster_max:
			break
		if not state.has_unit(def.id):
			state.roster.append(Unit.new(def.id, 1))
	state.gold = 1_000_000_000
	var opened := _open(state)
	var panel: OverlayPanel = opened[1]
	for row: RecruitRow in panel.call("recruit_rows"):
		check(row.hire_button().disabled and row.hire_button().caption_text() == "ROSTER FULL", "%s cannot be hired" % row.def.id)
	check_eq(_notice_title(panel), "ROSTER FULL", "the notice tells a full roster apart")
	check(str(panel.call("summary_text")).contains("ROSTER FULL"), "and the header")
	_close(opened[0])


func test_party_buttons_follow_the_rules_and_wait_for_the_next_battle() -> void:
	var state := _fixture()
	state.roster.append(Unit.new(&"orin_coilheart", 22))
	state.hires += 1
	var opened := _open(state)
	var panel: OverlayPanel = opened[1]
	var orin: RosterTile = panel.call("roster_tile", 4)
	check(not orin.is_active() and orin.party_button().text == "RESERVE", "a reserve says so")
	check(orin.party_button().disabled and orin.party_button().tooltip_text.contains("full"), "a full party blocks it, and says why")
	var fighting := PackedStringArray()
	for c: Combatant in Game.loop.battle.combatants:
		if c.side == DefEnums.Side.PARTY:
			fighting.append(c.def_id)
	(panel.call("roster_tile", 1) as RosterTile).party_button().pressed.emit()
	check(not state.party.has(1), "Kael moves to reserve")
	check_eq(_notice_title(panel), "PARTY SLOTS OPEN", "the notice follows")
	orin = panel.call("roster_tile", 4)
	check(not orin.party_button().disabled, "Orin may now join")
	orin.party_button().pressed.emit()
	check(state.party.has(4), "Orin joins the active party")
	var still := PackedStringArray()
	for c: Combatant in Game.loop.battle.combatants:
		if c.side == DefEnums.Side.PARTY:
			still.append(c.def_id)
	check_eq(still, fighting, "the battle under way keeps its fighters")
	Game.loop.restart_battle()
	var next := PackedStringArray()
	for c: Combatant in Game.loop.battle.combatants:
		if c.side == DefEnums.Side.PARTY:
			next.append(c.def_id)
	check(next.has("orin_coilheart") and not next.has("kael_voltguard"), "the next battle fields the new party")
	check_eq(Progression.xp_share(100, true, balance), 50, "reserves earn half XP")
	for i: int in state.roster.size():
		if state.party.has(i) and state.party.size() > 1:
			Game.set_active(i, false)
	var last: RosterTile = panel.call("roster_tile", state.party[0])
	check(last.party_button().disabled and last.party_button().tooltip_text.contains("stays"), "the last active unit cannot leave")
	_close(opened[0])


func test_details_open_in_place_for_keys_and_touch() -> void:
	var opened := _open(_fixture())
	var panel: OverlayPanel = opened[1]
	var row: RecruitRow = panel.call("recruit_row", &"orin_coilheart")
	check(not row.details_open(), "folded at first")
	check_eq(row.details_button().accessibility_name, "Details for Orin Coilheart", "an accessible name")
	row.details_button().button_pressed = true
	check(row.details_open(), "the toggle opens the flavor text and skills")
	var text := (row.get("_details") as Control).get_child(0) as Label
	check_eq(text.text, row.def.flavor_text, "the unit's own flavor text")
	_close(opened[0])


func test_desktop_fits_its_frame() -> void:
	var opened := _open(_fixture())
	var panel: OverlayPanel = opened[1]
	await _frames(3)
	var frame := panel.frame().get_global_rect().grow(1.0)
	var controls: Array[Control] = [panel.close_button(), panel.call("notice"), (panel.call("roster_tile", 3) as RosterTile).party_button()]
	for def: UpgradeDef in catalog.upgrades:
		controls.append((panel.call("card", def.id) as UpgradeCard).buy_button())
	for control: Control in controls:
		check(frame.encloses(control.get_global_rect()), "%s inside the frame (%s in %s)" % [control.name, control.get_global_rect(), frame])
	_close(opened[0])
