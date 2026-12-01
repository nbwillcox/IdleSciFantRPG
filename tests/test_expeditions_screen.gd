extends "res://tests/test_case.gd"
## Expeditions on screen (ARCHITECTURE.md section 21, change 85): opened from the Upgrades
## screen or by its key; it says plainly that expeditions advance while you play; a reserve
## unit is sent from a destination's card, claimed when it is back, recalled with two presses;
## a unit that is out reads AWAY on its roster tile and is not offered for a swap.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const PHONES: Array[Vector2] = [Vector2(360, 640), Vector2(390, 844), Vector2(844, 390)]
const HARBOR: StringName = &"harbor_salvage"
const STEPPE: StringName = &"steppe_survey"
const DIVE: StringName = &"riftglass_dive"

var _saved_state: GameState
var _saved_loop: StageLoop
var _saved_intro: bool = true


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for _i: int in count:
		await _tree().process_frame


## Seven units at level 60 (four active), stage 40: the harbor, the steppe, the foundry and
## the observatory are open; the canyon and the glass sea are not.
func _state() -> GameState:
	var state := make_state(first_ids(7), 60, 40, 31)
	state.best_stage = 40
	state.run_best_stage = 40
	state.gold = 10
	return state


func _open(state: GameState) -> Control:
	_saved_state = Game.state
	_saved_loop = Game.loop
	ActivePlay.reset()
	UiNav.reset()
	_saved_intro = Game.intro_seen
	Game.intro_seen = true # No opening panel in the way of the keys.
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	Game.stop()
	Game.state = state
	Game.loop = StageLoop.new(balance, catalog, state)
	Game.call("_flush")
	var intro := view.get_node("Overlays/Intro") as OverlayPanel
	if intro.visible:
		intro.close()
	return view


func _close(view: Control) -> void:
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	Game.state = _saved_state
	Game.loop = _saved_loop
	Game.intro_seen = _saved_intro
	UiNav.reset()
	ActivePlay.reset()
	Layout.reset()


func _recruit(view: Control) -> OverlayPanel:
	var panel: OverlayPanel = view.get_node("Overlays/Recruit")
	panel.open()
	return panel


func _expeditions(view: Control) -> ExpeditionsView:
	var recruit := _recruit(view)
	await _frames()
	(recruit.call("expeditions_button") as Button).pressed.emit()
	await _frames()
	return recruit.call("expeditions_panel")


## A key pressed and let go, through the engine's input (so the action map is used).
func _press(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func test_the_upgrades_screen_opens_it_and_it_says_when_it_moves() -> void:
	var state := _state()
	var view := _open(state)
	var recruit := _recruit(view)
	await _frames()
	var button: Button = recruit.call("expeditions_button")
	check_eq(button.text, "EXPEDITIONS  0 / 2", "the roster's heading carries EXPEDITIONS with the slots")
	check(button.tooltip_text.contains("Expeditions advance while you play."), "its tip says when they move")
	button.pressed.emit()
	await _frames()
	var panel: ExpeditionsView = recruit.call("expeditions_panel")
	check(panel.visible, "pressing it opens the screen")
	check_eq(panel.title(), "EXPEDITIONS", "titled EXPEDITIONS")
	check_eq(panel.rule_label().text, "Expeditions advance while you play.", "the rule is said plainly")
	check(panel.rule_label().is_visible_in_tree(), "where it can be seen")
	check_eq(panel.slots_label().text, "0 of 2 out", "nobody is out")
	check_eq(panel.purse_label().text, "Scrap Plating 0  //  Aether Coil 0  //  Riftglass Shard 0", "the materials are counted")
	check(panel.out_list().get_child_count() == 1 and (panel.out_list().get_child(0) as Label).text == ExpeditionsView.NONE_OUT, "and the list says so")
	for def: ExpeditionDef in catalog.expeditions:
		var card := panel.place_card(def.id)
		check(card != null and (card.find_child("Name", true, false) as Label).text == def.display_name, "%s has a card" % def.id)
		var env := catalog.find_environment(def.environment)
		check((card.find_child("Place", true, false) as Label).text == "%s  ·  %d min of play  ·  base chance %d%%" % [env.display_name, def.minutes, def.success_pct], "%s names its place, its minutes of play and its chance" % def.id)
		check((card.find_child("Haul", true, false) as Label).text.begins_with("Full haul: "), "%s lists its haul" % def.id)
	check(not panel.send_button(HARBOR).disabled, "an open place can be sent to")
	check(panel.send_button(DIVE).disabled, "a locked one cannot")
	check_eq((panel.place_card(DIVE).find_child("Reason", true, false) as Label).text, "Opens when you reach Riftglass Sea (stage 100).", "and says what opens it")
	check_eq(ExpeditionsView.haul_text(catalog.find_expedition(DIVE)), "20 Scrap Plating, 12 Aether Coil, 3 Riftglass Shard, 2 supplies, gold, XP for the unit", "a haul in words")
	_close(view)


func test_a_unit_is_sent_from_a_destination_card() -> void:
	var state := _state()
	var view := _open(state)
	var panel: ExpeditionsView = await _expeditions(view)
	check(panel.pick_buttons().is_empty(), "no unit list until a destination is chosen")
	panel.send_button(HARBOR).pressed.emit()
	await _frames()
	check_eq(panel.send_button(HARBOR).text, "CANCEL", "the card's button now cancels")
	check_eq(panel.pick_buttons().size(), 3, "the three reserve units are offered")
	for index: int in state.party:
		check(panel.pick_button(HARBOR, state.roster[index].def_id) == null, "a squad member is not")
	var unit := state.roster[4]
	var def := catalog.find_unit(unit.def_id)
	var pick := panel.pick_button(HARBOR, unit.def_id)
	check(pick.text.contains(def.display_name) and pick.text.contains("LV 60") and pick.text.contains("MASTERY 0"), "a unit shows its name, level and mastery (%s)" % pick.text)
	check(pick.text.contains("%d%% success" % ExpeditionRules.success_pct(state, catalog.find_expedition(HARBOR), unit, balance)) and pick.text.contains("106% haul"), "and the chance and haul it would have")
	panel.send_button(HARBOR).pressed.emit()
	await _frames()
	check(panel.pick_buttons().is_empty(), "CANCEL closes the list")
	panel.send_button(HARBOR).pressed.emit()
	await _frames()
	panel.pick_button(HARBOR, unit.def_id).pressed.emit()
	await _frames()
	check_eq(state.expeditions.size(), 1, "pressing a unit sends it")
	check_eq(panel.slots_label().text, "1 of 2 out", "the slots count it")
	var n := int(state.expeditions[0][ExpeditionRules.KEY_N])
	check(panel.recall_button(n) != null and panel.claim_button(n) == null, "it can be recalled, not yet claimed")
	check_eq(panel.time_label(n).text, "15:00 OF PLAY LEFT", "and shows its time in minutes of play")
	check(panel.meter(n).fraction() < 0.01, "with an empty bar")
	# Time moves the clock and the bar in place.
	var row := panel.out_list().get_child(0)
	Game.advance_expeditions(450)
	panel.refresh_light()
	check_eq(panel.time_label(n).text, "7:30 OF PLAY LEFT", "half way, the clock says so")
	check(absf(panel.meter(n).fraction() - 0.5) < 0.01, "and the bar is half full")
	check(panel.out_list().get_child(0) == row, "without rebuilding the row")
	# The slot cap is said on every card.
	panel.send_button(STEPPE).pressed.emit()
	await _frames()
	check_eq(panel.pick_buttons().size(), 2, "the unit that is out is no longer offered")
	panel.pick_button(STEPPE, state.roster[5].def_id).pressed.emit()
	await _frames()
	check(panel.send_button(HARBOR).disabled and panel.send_button(STEPPE).disabled, "with both slots out nothing more can be sent")
	check_eq((panel.place_card(HARBOR).find_child("Reason", true, false) as Label).text, "Every slot is taken (2 of 2). Claim or recall an expedition first.", "and the card says why")
	_close(view)


func test_claim_pays_and_reports_and_recall_takes_two_presses() -> void:
	var state := _state()
	var view := _open(state)
	var panel: ExpeditionsView = await _expeditions(view)
	Game.send_expedition(HARBOR, 4)
	Game.send_expedition(STEPPE, 5)
	await _frames()
	var first := int(state.expeditions[0][ExpeditionRules.KEY_N])
	var second := int(state.expeditions[1][ExpeditionRules.KEY_N])
	# RECALL arms on the first press and acts on the second.
	panel.recall_button(second).pressed.emit()
	await _frames()
	check_eq(state.expeditions.size(), 2, "one press recalls nothing")
	check_eq(panel.recall_button(second).text, "SURE? RECALL", "it asks first")
	panel.recall_button(second).pressed.emit()
	await _frames()
	check_eq(state.expeditions.size(), 1, "the second press brings the unit home")
	check(not ExpeditionRules.is_out(state, state.roster[5].def_id), "it is free again")
	# CLAIM appears when the time is up.
	Game.advance_expeditions(15 * 60)
	await _frames()
	check(panel.claim_button(first) != null and panel.recall_button(first) == null, "a returned expedition offers CLAIM")
	check_eq(panel.time_label(first).text, "BACK: READY TO CLAIM", "and says it is back")
	var recruit: OverlayPanel = view.get_node("Overlays/Recruit")
	check_eq((recruit.call("expeditions_button") as Button).text, "EXPEDITIONS  1 BACK", "the Upgrades screen says one is back")
	var expected := ExpeditionRules.outcome(state, 0, catalog, balance)
	var gold := state.gold
	panel.claim_button(first).pressed.emit()
	await _frames()
	check(state.expeditions.is_empty(), "claiming frees the slot")
	check_eq(state.gold, gold + expected.gold, "and pays the gold")
	check_eq(Materials.count(state, 0), expected.materials[0], "and the materials")
	check(panel.report_label().visible and panel.report_label().text == ExpeditionsView.report_text(expected, catalog), "a line says what came back (%s)" % panel.report_label().text)
	check(panel.report_label().text.begins_with("Harbor Salvage Run: %s " % catalog.find_unit(state.roster[4].def_id).display_name), "naming the place and the unit")
	check_eq(panel.purse_label().text, ExpeditionsView.purse_text(state), "the purse shows the new count")
	check_eq(panel.slots_label().text, "0 of 2 out", "and nobody is out")
	_close(view)


func test_what_came_back_is_said_in_words() -> void:
	var out := ExpeditionRules.Outcome.new()
	out.dest = DIVE
	out.unit = &"wick_cogspark"
	out.success = true
	out.materials = PackedInt32Array([22, 13, 3])
	out.supplies = [catalog.consumables[0].id]
	out.gold = 1250
	out.xp = 9000
	out.levels = 2
	check_eq(ExpeditionsView.gains_text(out, catalog), "+22 Scrap Plating, +13 Aether Coil, +3 Riftglass Shard, +1 %s, +%s gold, +2 levels" % [catalog.consumables[0].display_name, UiFormat.short_text(1250)], "a full haul")
	check_eq(ExpeditionsView.report_text(out, catalog), "Riftglass Dive: Wick Cogspark came back with %s." % ExpeditionsView.gains_text(out, catalog), "a success")
	var poor := ExpeditionRules.Outcome.new()
	poor.dest = HARBOR
	poor.unit = &"wick_cogspark"
	poor.materials = PackedInt32Array([0, 0, 0])
	check_eq(ExpeditionsView.report_text(poor, catalog), "Harbor Salvage Run: Wick Cogspark had to turn back, with nothing.", "a failure with empty hands")
	poor.xp = 40
	poor.materials[0] = 1
	check_eq(ExpeditionsView.gains_text(poor, catalog), "+1 Scrap Plating, +40 XP", "XP that paid for no level is said as XP")


func test_a_unit_that_is_out_reads_away_and_is_not_offered_for_a_swap() -> void:
	var state := _state()
	var view := _open(state)
	var recruit := _recruit(view)
	await _frames()
	var tile: RosterTile = recruit.call("roster_tile", 4)
	check_eq(tile.party_button().text, "RESERVE", "a reserve unit at home")
	Game.send_expedition(HARBOR, 4)
	await _frames()
	tile = recruit.call("roster_tile", 4)
	check_eq(tile.party_button().text, "AWAY", "out on an expedition, its tile reads AWAY")
	check(tile.party_button().disabled and tile.party_button().tooltip_text.contains("On an expedition."), "and it cannot be fielded from there")
	check_eq((recruit.call("roster_tile", 5) as RosterTile).party_button().text, "RESERVE", "the others are as they were")
	check_eq((recruit.call("expeditions_button") as Button).text, "EXPEDITIONS  1 / 2", "the heading counts it")
	Game.set_active(state.party[3], false)
	check(not Game.set_active(4, true), "nor can the game field it")
	Game.recall_expedition(0)
	await _frames()
	check_eq((recruit.call("roster_tile", 4) as RosterTile).party_button().text, "RESERVE", "recalled, it is a reserve unit again")
	_close(view)


func test_the_key_opens_it_from_the_battle_and_a_return_is_logged() -> void:
	check(Bindings.BATTLE.has(Bindings.EXPEDITIONS) and Bindings.DEFAULT_KEYS[Bindings.EXPEDITIONS] == KEY_X, "Expeditions is a rebindable action, on X")
	check(Bindings.NAMES.has(Bindings.EXPEDITIONS) and Bindings.DEFAULT_BUTTONS.has(Bindings.EXPEDITIONS), "with a name and a controller button")
	var state := _state()
	var view := _open(state)
	await _frames()
	var recruit: OverlayPanel = view.get_node("Overlays/Recruit")
	var panel: ExpeditionsView = recruit.call("expeditions_panel")
	check(not panel.visible, "closed to begin with")
	_press(KEY_X)
	await _frames()
	check(panel.visible, "X opens it from the battle screen")
	_press(KEY_X)
	await _frames()
	check(not panel.visible, "and X closes it")
	Game.send_expedition(HARBOR, 4)
	Game.advance_expeditions(15 * 60)
	var log: BattleLog = view.get_node("LogPanel/BattleLog")
	var name_of := catalog.find_unit(state.roster[4].def_id).display_name
	check(log.get_parsed_text().contains("%s is back from the Harbor Salvage Run." % name_of), "the log says who is back")
	check(log.get_parsed_text().contains("Claim it in EXPEDITIONS (%s)." % Bindings.label(Bindings.EXPEDITIONS)), "and where to claim it, with its key")
	_close(view)


func test_it_fits_phones_and_a_thumb_can_scroll_it() -> void:
	for css: Vector2 in PHONES:
		var state := _state()
		var view := _open(state)
		Layout.simulate(css, true)
		await _frames(4)
		var panel: ExpeditionsView = await _expeditions(view)
		Game.send_expedition(HARBOR, 4)
		await _frames()
		panel.send_button(STEPPE).pressed.emit()
		await _frames(4)
		var where := "%d x %d" % [int(css.x), int(css.y)]
		var screen := Rect2(Vector2.ZERO, panel.get_viewport_rect().size).grow(1.0)
		var n := int(state.expeditions[0][ExpeditionRules.KEY_N])
		var buttons: Array[Button] = [panel.recall_button(n), panel.send_button(HARBOR), panel.send_button(STEPPE)]
		buttons.append_array(panel.pick_buttons())
		for button: Button in buttons:
			var rect := button.get_global_rect()
			check(rect.position.x >= screen.position.x and rect.end.x <= screen.end.x, "%s: %s stays on the screen sideways" % [where, button.name])
			check(rect.size.y >= Layout.touch_min() - 0.5, "%s: %s is thumb sized (%d px)" % [where, button.name, int(rect.size.y)])
		check(panel.pick_buttons().size() == 2, "%s: the unit list is open" % where)
		for label: Label in [panel.rule_label(), panel.slots_label(), panel.purse_label(), panel.time_label(n)]:
			var rect := label.get_global_rect()
			check(rect.position.x >= screen.position.x and rect.end.x <= screen.end.x, "%s: %s stays on the screen" % [where, label.name])
		check(panel.scrolls_as_page(), "%s: the page scrolls" % where)
		for list: Control in [panel.out_list(), panel.place_card(HARBOR)]:
			for node: Node in list.find_children("*", "Control", true, false):
				if not node is BaseButton:
					check((node as Control).mouse_filter != Control.MOUSE_FILTER_STOP, "%s: %s lets a thumb scroll the page" % [where, node.name])
		_close(view)
