extends "res://tests/test_case.gd"
## Transcendence and the Constellation on screen (ARCHITECTURE.md section 21, change 80): the
## Ascension chamber's button and key, the star map and buying, the confirmation, the squad of
## five on the field, the rift's two sets in MODES, Second Thought in the doctrine dialog, and
## the title's line.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const TITLE_SCENE: String = "res://src/scenes/title.tscn"
const TEST_SAVE: String = "user://test_constellation_title.json"
const STAGE: int = 33
const PHONES: Array[Vector2] = [Vector2(360, 640), Vector2(390, 844), Vector2(844, 390)]

var _saved_state: GameState
var _saved_loop: StageLoop


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for _i: int in count:
		await _tree().process_frame


## A save one press away from transcending: transcend_min_ascensions made, a deepest stage of 900.
func _veteran(units: int = 4) -> GameState:
	var state := make_state(first_ids(units), 60, STAGE, 5)
	state.ascension.count = balance.transcend_min_ascensions
	state.best_stage = 900
	state.transcend_best_stage = 900
	state.shards = 12
	return state


func _open(state: GameState) -> Control:
	_saved_state = Game.state
	_saved_loop = Game.loop
	ActivePlay.reset()
	UiNav.reset()
	Game.state = state
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	Game.stop()
	Game.call("_flush")
	return view


func _close(view: Control) -> void:
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	Game.state = _saved_state
	Game.loop = _saved_loop
	UiNav.reset()
	ActivePlay.reset()
	Layout.reset()


func _chamber(view: Control) -> OverlayPanel:
	return view.get_node("Overlays/Ascension")


func _stars(view: Control) -> ConstellationView:
	return _chamber(view).call("constellation_panel")


func _key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.physical_keycode = keycode
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func test_the_chamber_opens_the_constellation_and_a_star_is_bought() -> void:
	var view := _open(_veteran())
	var state := Game.state
	var chamber := _chamber(view)
	chamber.open()
	var button: Button = chamber.call("constellation_button")
	check(button.is_visible_in_tree() and button.text == "CONSTELLATION  ·  TRANSCEND READY", "the chamber's button says a transcendence is ready (%s)" % button.text)
	button.pressed.emit()
	var panel := _stars(view)
	await _frames()
	check(panel.visible, "it opens the Constellation")
	check_eq(panel.fragments_text(), "0 STAR FRAGMENTS", "no fragments yet")
	check(not panel.transcend_button().disabled and panel.reason_text().begins_with("Ready: pays"), "and it may transcend (%s)" % panel.reason_text())
	for realm: int in StarNodeDef.Realm.size():
		check(panel.tab(realm).text.begins_with(Constellation.realm_name(realm).to_upper()) and panel.tab(realm).text.ends_with("0/%d" % catalog.constellation.of_realm(realm).size()), "tab %d names its realm and its stars (%s)" % [realm, panel.tab(realm).text])
		var words := panel.tab(realm).get_theme_font(&"font").get_string_size(panel.tab(realm).text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, panel.tab(realm).get_theme_font_size(&"font_size")).x
		check(panel.tab(realm).size.x >= words, "tab %d is wide enough for its words (%d of %d px)" % [realm, int(panel.tab(realm).size.x), int(words)])
	check_eq(panel.star_map().buttons().size(), 9, "the first constellation shows its nine stars")
	check_eq(panel.selected(), &"v_bulwark_1", "opening on its first star")
	check(panel.buy_button().disabled and panel.status_text().contains("1 more needed"), "which cannot be bought without fragments (%s)" % panel.status_text())
	# Transcend from here, through the confirmation.
	panel.transcend_button().pressed.emit()
	var confirm := panel.confirm_panel()
	await _frames()
	check(confirm.visible, "TRANSCEND opens the confirmation")
	check_eq(confirm.shown_signature(), Game.transcend_plan().signature(), "which shows the plan that will be applied")
	var owed := Game.transcend_plan().fragments
	check_eq(owed, balance.transcend_min_ascensions + 9, "25 ascensions and stage 900 pay 34 fragments")
	confirm.confirm_button().pressed.emit()
	check(state.transcends == 1 and state.star_fragments == owed and state.ascension.count == 0, "confirming transcends")
	check(not confirm.visible and panel.visible, "back on the Constellation")
	await _frames()
	check_eq(panel.fragments_text(), "%d STAR FRAGMENTS" % owed, "with the fragments paid")
	check(panel.transcend_button().disabled and panel.reason_text().begins_with("Locked:"), "and no second transcendence until 25 more ascensions")
	check((view.get_node("TopBar/StageLabel") as Label).text == "STAGE %d" % balance.start_stage, "the battle screen is back at stage 1")
	# Buy along a path.
	check(not panel.buy_button().disabled and panel.buy_button().text == "BUY FOR 1", "the first star can be bought")
	panel.buy_button().pressed.emit()
	check(Constellation.owns(state, &"v_bulwark_1") and state.star_fragments == owed - 1, "BUY buys it for its price")
	check(panel.star_map().button(&"v_bulwark_1").owned, "its star is lit")
	check(panel.tab(StarNodeDef.Realm.VANGUARD).text.ends_with("1/9"), "and the tab counts it")
	panel.star_map().button(&"v_fifth_seat").pressed.emit()
	check_eq(panel.selected(), &"v_fifth_seat", "pressing a star chooses it")
	check(panel.buy_button().disabled and panel.status_text() == "Needs Bulwark IV first.", "a star far up the path names what it needs (%s)" % panel.status_text())
	panel.tab(StarNodeDef.Realm.ORACLE).pressed.emit()
	check(panel.star_map().button(&"o_prospector") != null and panel.star_map().button(&"v_bulwark_1") == null, "a tab shows its own constellation")
	check_eq(panel.selected(), &"o_prospector", "on its first star that can be bought")
	panel.close()
	chamber.call("refresh")
	check_eq(button.text, "CONSTELLATION  ·  %d FRAGMENTS" % (owed - 1), "the chamber's button shows the fragments on hand")
	chamber.close()
	# The key.
	check(Bindings.BATTLE.has(Bindings.CONSTELLATION) and Bindings.DEFAULT_KEYS[Bindings.CONSTELLATION] == KEY_T, "the Constellation is a rebindable action, on T")
	_key(KEY_T)
	check(panel.visible, "T opens it from the battle screen")
	_key(KEY_T)
	check(not panel.visible, "and closes it")
	_close(view)


func test_the_confirmation_states_the_plan_and_refuses_a_changed_run() -> void:
	var state := _veteran()
	state.perks[catalog.perks[0].id] = 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	state.inventory.items.append(LootRoller.make_item(catalog.find_gear(&"arc_blade"), catalog.rarity(6), 50, 900, rng, balance))
	var view := _open(state)
	var plan := Game.transcend_plan()
	var gains := "\n".join(TranscendConfirm.gain_lines(plan, balance))
	var losses := "\n".join(TranscendConfirm.loss_lines(plan))
	check(gains.contains("+34 Star Fragments (25 for ascensions spent, 9 for reaching stage 900)"), "it says what is paid and why (%s)" % gains)
	check(gains.contains("from selling 1 piece of gear"), "and the sale")
	check(losses.contains("Ascensions: 25 back to 0. All stats +250%  to  +0%"), "the ascension bonus that goes (%s)" % losses)
	check(losses.contains("Rift Shards: 12 lost. Rift Perks: 2 ranks lost."), "shards and perks")
	check(losses.contains("Gear: all 1 piece that are not relics are sold. Of those, 1 is an artifact.") or losses.contains("1 is an artifact"), "the gear, and the artifact in it")
	check(losses.contains("Stage: from stage %d back to stage 1" % STAGE), "the stage")
	var pressure := TranscendConfirm.pressure_line(plan, balance)
	check(pressure.contains("+100%") and pressure.contains("+40%") and pressure.contains("first 5"), "and what Rift Pressure becomes (%s)" % pressure)
	check(TranscendConfirm.keep_line(plan).contains("Every unlock"), "it lists what stays")
	var capped := _veteran()
	capped.transcends = balance.transcend_pressure_cap
	check(TranscendConfirm.pressure_line(TranscendRules.plan(capped, balance, catalog), balance).contains("adds none"), "past the cap it says this one adds no pressure")
	# A run that changed under the open dialog is not transcended; the new figures are shown.
	var panel := _stars(view)
	panel.open()
	panel.transcend_button().pressed.emit()
	var confirm := panel.confirm_panel()
	var shown := confirm.shown_signature()
	state.inventory.items.append(LootRoller.make_item(catalog.find_gear(&"arc_blade"), catalog.rarity(2), 50, 901, rng, balance))
	confirm.confirm_button().pressed.emit()
	check_eq(state.transcends, 0, "loot landed meanwhile: nothing happens")
	check(confirm.visible and (confirm.get("_changed") as Control).visible, "the dialog says the run changed")
	check(confirm.shown_signature() != shown and not confirm.confirm_button().disabled, "and shows the new figures to confirm")
	confirm.confirm_button().pressed.emit()
	check_eq(state.transcends, 1, "confirmed again, it transcends")
	confirm.confirm_button().pressed.emit()
	check_eq(state.transcends, 1, "once")
	check(confirm.cancel_button().text == "CANCEL", "Cancel is there to back out")
	panel.close()
	_close(view)


func test_the_constellation_fits_phones() -> void:
	var state := _veteran()
	state.star_fragments = 40
	var view := _open(state)
	var panel := _stars(view)
	for css: Vector2 in PHONES:
		Layout.simulate(css, true)
		await _frames(4)
		var where := "%dx%d" % [int(css.x), int(css.y)]
		var safe := Layout.safe_rect()
		panel.open()
		await _frames(4)
		check(safe.grow(1.0).encloses(panel.frame().get_global_rect()), "%s: the Constellation is inside the safe area" % where)
		check_eq(panel.star_map().mouse_filter, Control.MOUSE_FILTER_PASS, "%s: a drag that starts on the map's sky reaches the page and scrolls it" % where)
		var map_rect := panel.star_map().get_global_rect()
		check(map_rect.position.x >= safe.position.x - 1.0 and map_rect.end.x <= safe.end.x + 1.0, "%s: the map is not off the side" % where)
		var stars := panel.star_map().buttons()
		var clear := true
		for i: int in stars.size():
			var rect := stars[i].get_global_rect()
			check(map_rect.grow(1.0).encloses(rect), "%s: %s is on the map" % [where, stars[i].def.display_name])
			check(rect.size.x >= Layout.touch_min() - 1.0 and rect.size.y >= Layout.touch_min() - 1.0, "%s: %s is thumb-sized" % [where, stars[i].def.display_name])
			for j: int in range(i + 1, stars.size()):
				clear = clear and not rect.grow(-2.0).intersects(stars[j].get_global_rect().grow(-2.0))
		check(clear, "%s: no two stars overlap" % where)
		for button: Button in [panel.buy_button(), panel.transcend_button()]:
			var rect := button.get_global_rect()
			check(rect.position.x >= safe.position.x - 1.0 and rect.end.x <= safe.end.x + 1.0, "%s: %s is not off the side" % [where, button.text])
			check(rect.size.y >= Layout.touch_min() - 1.0, "%s: %s is thumb-sized" % [where, button.text])
		for realm: int in StarNodeDef.Realm.size():
			var rect := panel.tab(realm).get_global_rect()
			check(rect.position.x >= safe.position.x - 1.0 and rect.end.x <= safe.end.x + 1.0 and rect.size.y >= Layout.touch_min() - 1.0, "%s: tab %d is on the screen and thumb-sized" % [where, realm])
		panel.transcend_button().pressed.emit()
		await _frames(3)
		var confirm := panel.confirm_panel()
		check(safe.grow(1.0).encloses(confirm.frame().get_global_rect()), "%s: the confirmation is inside the safe area" % where)
		for button: Button in [confirm.cancel_button(), confirm.confirm_button()]:
			check(safe.grow(1.0).encloses(button.get_global_rect()) and button.size.y >= Layout.touch_min() - 1.0, "%s: %s is on the screen and thumb-sized" % [where, button.text])
		confirm.close()
		panel.close()
		Layout.reset()
		await _frames(2)
	_close(view)


func test_five_fighters_stand_on_the_field() -> void:
	var state := make_state(first_ids(6), 60, STAGE, 5)
	state.constellation = [&"v_fifth_seat"]
	Recruiting.set_active(state, 4, true, balance, catalog)
	var view := _open(state)
	var slots: Array = view.call("party_slots")
	check_eq(slots.size(), balance.party_size + CombatantFactory.EXTRA_PARTY_SLOTS, "the field has a fifth party slot")
	var fifth: UnitSlotView = slots[balance.party_size]
	check_eq(fifth.combatant_id, CombatantFactory.party_id(balance.party_size, balance), "the fifth fighter stands on it")
	check(fifth.visible and not fifth.display_name.is_empty(), "shown by name (%s)" % fifth.display_name)
	var clear := true
	for i: int in slots.size():
		for j: int in range(i + 1, slots.size()):
			var a: UnitSlotView = slots[i]
			var b: UnitSlotView = slots[j]
			clear = clear and not Rect2(a.position, a.size).grow(-4.0).intersects(Rect2(b.position, b.size).grow(-4.0))
	check(clear, "on the wide field no two of the five overlap")
	for _n: int in 300:
		Game.loop.tick()
	Game.call("_flush")
	check(fifth.combatant_id != BattleEvent.NONE, "and it is still there battles later")
	for css: Vector2 in PHONES:
		Layout.simulate(css, true)
		await _frames(4)
		var where := "%dx%d" % [int(css.x), int(css.y)]
		var safe := Layout.safe_rect()
		var spots := {}
		for slot: UnitSlotView in slots:
			var center := slot.get_global_rect().get_center()
			check(safe.has_point(center), "%s: %s stands on the screen" % [where, slot.display_name])
			var art := slot.sprite.get_global_rect()
			check(art.position.x >= -1.0 and art.end.x <= Layout.viewport_size().x + 1.0, "%s: %s is drawn wholly on the screen (%s)" % [where, slot.display_name, art])
			var bar := (slot.get_node("AtbBar") as Control).get_global_rect()
			check(bar.position.x >= -0.5 and bar.end.x <= Layout.viewport_size().x + 0.5, "%s: %s has its bars wholly on the screen (%s)" % [where, slot.display_name, bar])
			check((slot.get_node("AtbBar") as Control).get_global_rect().end.y <= (view.get_node("LogPanel") as Control).get_global_rect().position.y + 1.0,
				"%s: %s has its bars above the ticker" % [where, slot.display_name])
			spots[center.round()] = true
		check_eq(spots.size(), slots.size(), "%s: each of the five has its own place" % where)
		Layout.reset()
		await _frames(2)
	# Four fight again: the squad stands where it always did.
	Recruiting.set_active(state, 4, false, balance, catalog)
	Game.loop.restart_battle()
	Game.call("_flush")
	check_eq(fifth.combatant_id, BattleEvent.NONE, "with four, the fifth slot is empty")
	check_eq((slots[0] as UnitSlotView).position, Vector2(560, 130), "and the others are back on their marks")
	_close(view)


func test_modes_offers_the_fork_and_the_doctrine_panel_second_thought() -> void:
	var state := _veteran()
	state.constellation = [&"f_fork", &"o_second_thought"]
	state.doctrine = catalog.doctrines[0].id
	var view := _open(state)
	state.rift_next_at = maxi(1, state.active_seconds)
	state.active_seconds = state.rift_next_at
	Game.call("_update_rifts")
	check_eq(RiftRules.choices(state), 2, "with the Fork in the Rift the open rift has two sets")
	var modes: ModesView = view.get_node("Overlays/Modes")
	modes.open()
	var fork := modes.fork_button()
	var first := catalog.find_rift_modifier(state.rift_offer[0])
	var second := catalog.find_rift_modifier(state.rift_offer[RiftRules.OFFER_SIZE])
	check(fork.is_visible_in_tree(), "MODES shows OTHER MODIFIERS")
	check(modes.status_text().contains(first.display_name), "starting on the first set (%s)" % modes.status_text())
	fork.pressed.emit()
	check(modes.rift_choice() == 1 and modes.status_text().contains(second.display_name), "pressing it shows the second (%s)" % modes.status_text())
	fork.pressed.emit()
	check_eq(modes.rift_choice(), 0, "and again, the first")
	fork.pressed.emit()
	(modes.find_child("Enter", true, false) as Button).pressed.emit()
	check(Game.rift != null and Game.rift.modifiers[0].id == second.id, "ENTER fights under the set on screen")
	Game.leave_rift()
	# Without the star there is one set and no button.
	state.constellation = [&"o_second_thought"]
	state.rift_next_at = maxi(1, state.active_seconds)
	state.active_seconds = state.rift_next_at
	Game.call("_update_rifts")
	modes.open()
	check(RiftRules.choices(state) == 1 and not fork.is_visible_in_tree(), "without the star: one set, no button")
	modes.close()
	# Second Thought in the doctrine dialog.
	var chamber := _chamber(view)
	chamber.open()
	var dialog: DoctrinePanel = chamber.call("doctrine_panel")
	dialog.open()
	var other := catalog.doctrines[1]
	check(dialog.notice_text().contains("Second Thought star"), "the dialog says the doctrine may be changed once (%s)" % dialog.notice_text())
	check(dialog.pick_button(state.doctrine).disabled and not dialog.pick_button(other.id).disabled, "another doctrine can be picked, not the one held")
	dialog.pick_button(other.id).pressed.emit()
	check_eq(dialog.confirm_button().text, "CHANGE TO %s" % other.display_name.to_upper(), "Confirm says what it will do")
	dialog.confirm_button().pressed.emit()
	check(state.doctrine == other.id and state.doctrine_respec_used, "and it changes the doctrine, using the change")
	dialog.open()
	check(dialog.notice_text().contains("cannot be changed") and not dialog.confirm_button().visible, "after that it is permanent again")
	dialog.close()
	chamber.close()
	_close(view)


func test_the_title_names_a_transcended_save() -> void:
	var saved_state: GameState = Game.state
	var saved_path := SaveService.save_path
	var saved_enabled := SaveService.enabled
	SaveService.save_path = TEST_SAVE
	SaveService.enabled = true
	Game.state = make_state(first_ids(2), 30, 12, 3)
	Game.state.transcends = 2
	Game.state.ascension.count = 4
	check(SaveService.save_now(), "a save that transcended twice is written")
	var title: Control = (load(TITLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(title)
	await _frames()
	var detail: Label = title.get("_continue_detail")
	check(detail.text.contains("Ascension 4") and detail.text.contains("Transcendence 2"), "the title's Continue line says so (%s)" % detail.text)
	Game.state.transcends = 0
	SaveService.save_now()
	title.call("_refresh_menu")
	check(not detail.text.contains("Transcendence"), "and says nothing for a save that has not")
	title.get_parent().remove_child(title)
	title.free()
	SaveService.delete_save()
	SaveService.save_path = saved_path
	SaveService.enabled = saved_enabled
	Game.state = saved_state
	UiNav.reset()
