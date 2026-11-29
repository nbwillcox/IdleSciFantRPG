extends "res://tests/test_case.gd"
## The Gear screen (ARCHITECTURE.md sections 3 and 12): the approved concept's state shows its
## figures, comparisons use the auto-equip score against the selected unit's worn piece, filters
## and sorts change only the list, equipping swaps through EquipRules, automation switches show
## and change run settings, and bulk sales confirm first and sell exactly what was confirmed.
##
## Tests that wait for a frame are coroutines (the runner awaits them).

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const FIXTURES: GDScript = preload("res://tests/fixtures/concept_fixtures.gd")


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for _i: int in count:
		await _tree().process_frame


## The battle scene with the sim stopped, `state` loaded, and the Gear screen open.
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
	var gear: OverlayPanel = view.get_node("Overlays/Gear")
	gear.open()
	return [view, gear]


func _close(view: Control) -> void:
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	Game.state = _saved_state
	Game.loop = _saved_loop
	UiNav.reset()
	Layout.reset()


func _fixture() -> GameState:
	return FIXTURES.gear_state(catalog, balance)


func _names(rows: Array[GearRow]) -> PackedStringArray:
	var out := PackedStringArray()
	for row: GearRow in rows:
		out.append(GearText.item_name(Game.state.inventory.find(row.uid), catalog))
	return out


func test_the_concept_state_shows_its_figures() -> void:
	var opened := _open(_fixture())
	var gear: OverlayPanel = opened[1]
	await _frames()
	check_eq((gear.call("amount_label") as Label).text, "64,342 GOLD", "gold readout")
	var chip := (gear.get("_bag_chip") as Label).text
	check(chip.contains("31 / 40") and not chip.contains("FULL"), "bag occupancy (%s)" % chip)
	var expected_tabs := ["Vex Hollowpoint", "Kael Voltguard", "Tamsin Gearwright", "Hester Boilerheart"]
	for i: int in expected_tabs.size():
		var tab: Button = gear.call("tab", i)
		check_eq(tab.text, "%s  ·  LV 22" % expected_tabs[i], "tab %d" % i)
		check_eq(tab.button_pressed, i == 0, "only Vex is selected (tab %d)" % i)
	var rows: Array[GearRow] = gear.call("rows")
	check_eq(rows.size(), 31, "every bag piece is listed")
	var want := [[101, "Common Arc Blade", -173], [102, "Good Sigil Revolver", -181], [103, "Good Sigil Revolver", -185],
		[104, "Common Rivet Maul", -200], [105, "Good Brass Cuirass", -22]]
	for i: int in want.size():
		var row := rows[i]
		check_eq(row.uid, want[i][0], "row %d is the concept's piece" % i)
		var item := Game.state.inventory.find(row.uid)
		check_eq(GearText.item_name(item, catalog), want[i][1], "row %d name" % i)
		check_eq(GearSort.change(Game.state, 0, item, catalog, balance), want[i][2], "row %d score change" % i)
		check_eq((row.get("_value") as Label).text, str(want[i][2]), "row %d shows the change with its sign" % i)
		check_eq((row.get("_word") as Label).text, "LOWER", "row %d says which way, in words" % i)
	check_eq((rows[1].get("_stats") as Label).text.replace(GearText.NBSP, " "), "POWER +16  ·  ZEAL +7", "the first revolver's stats")
	check_eq((rows[2].get("_stats") as Label).text.replace(GearText.NBSP, " "), "POWER +15  ·  INT +6", "the second revolver's stats")
	check(rows[1] != rows[2] and rows[1].equip_button().get_meta(UiNav.KEY_META) != rows[2].equip_button().get_meta(UiNav.KEY_META),
		"the two revolvers are two rows with their own uids")
	var note := (gear.get("_compare_note") as Label).text
	check(note.begins_with("Compared with Vex Hollowpoint's equipped gear"), "the comparison says what it compares with")
	var switches: Array[RiftSwitch] = [gear.call("auto_equip_switch"), gear.call("auto_junk_switch"), gear.call("auto_artifacts_switch")]
	check_eq([switches[0].state_text(), switches[1].state_text(), switches[2].state_text()], ["ON", "OFF", "OFF"], "automation states in words")
	check(switches[0].button_pressed and not switches[1].button_pressed and not switches[2].button_pressed, "and as checked values")
	var sell: RiftPriceButton = gear.call("sell_junk_button")
	check(sell.caption_text().contains(" 31 ") and sell.price_text() == "+775" and not sell.disabled, "Sell all junk: 31 pieces, +775 gold")
	var artifacts: RiftPriceButton = gear.call("sell_artifacts_button")
	check(artifacts.disabled and artifacts.caption_text() == "NO ARTIFACTS TO SELL", "worn artifacts do not make the artifact sale available")
	_close(opened[0])


func test_the_equipped_sidebar_reads_item_data() -> void:
	var state := _fixture()
	var opened := _open(state)
	var gear: OverlayPanel = opened[1]
	var weapon: GearSlotCard = gear.call("slot_card", DefEnums.GearSlot.WEAPON)
	var armor: GearSlotCard = gear.call("slot_card", DefEnums.GearSlot.ARMOR)
	var accessory: GearSlotCard = gear.call("slot_card", DefEnums.GearSlot.ACCESSORY)
	check_eq(weapon.name_text(), "Glowing Rivet Maul", "weapon")
	check_eq(armor.name_text(), "Rare Rune Harness", "armor")
	check_eq(accessory.name_text(), "Glowing Ion Band", "accessory")
	check(weapon.artifact_shown() and accessory.artifact_shown() and not armor.artifact_shown(), "artifact lines follow the items")
	check_eq((weapon.get("_main") as Label).text.replace(GearText.NBSP, " "), "IL 40  ·  POWER +40", "the maul's level and power")
	check_eq((weapon.get("_bonus") as Label).text.replace(GearText.NBSP, " "), "STR +11  ·  INT +11  ·  AGI +11  ·  DEX +11  ·  RES +11", "the maul's bonus stats")
	check_eq((accessory.get("_main") as Label).text.replace(GearText.NBSP, " "), "IL 20  ·  AGI +10", "the band's main stat")
	# The artifact line comes from the item's flag, not its rarity or color.
	state.roster[0].gear[DefEnums.GearSlot.WEAPON].special = false
	Events.state_changed.emit()
	gear.call("rebuild")
	check(not weapon.artifact_shown() and weapon.name_text() == "Glowing Rivet Maul", "no flag, no artifact line, same name")
	state.roster[0].gear[DefEnums.GearSlot.ARMOR] = null
	gear.call("rebuild")
	check_eq(armor.name_text(), "Empty", "an empty slot says so")
	_close(opened[0])


func test_comparisons_follow_the_selected_unit_and_its_gear() -> void:
	var state := _fixture()
	var opened := _open(state)
	var gear: OverlayPanel = opened[1]
	gear.call("select_unit", 1)
	check_eq(gear.call("selected_unit"), 1, "Kael selected")
	check((gear.call("tab", 1) as Button).button_pressed and not (gear.call("tab", 0) as Button).button_pressed, "the tab follows")
	for row: GearRow in gear.call("rows"):
		var item := state.inventory.find(row.uid)
		check_eq((row.get("_value") as Label).text, RiftKit.change_text(GearSort.change(state, 1, item, catalog, balance)), "row %d compares with Kael's piece" % row.uid)
	check((gear.get("_compare_note") as Label).text.contains("Kael Voltguard"), "the note names Kael")
	gear.call("select_unit", 0)
	# A better piece for Vex flips the word to HIGHER.
	var better: GearItem = FIXTURES.piece(900, &"sigil_revolver", 5, 60, 80, [[AbilityBlock.Ability.DEX, 30]], catalog)
	state.inventory.items.append(better)
	Events.state_changed.emit()
	var row: GearRow = gear.call("row_for", 900)
	check(row != null and (row.get("_word") as Label).text == "HIGHER" and (row.get("_value") as Label).text.begins_with("+"), "an upgrade reads HIGHER with a plus")
	_close(opened[0])


func test_manual_equip_swaps_even_a_lower_score() -> void:
	var state := _fixture()
	var opened := _open(state)
	var gear: OverlayPanel = opened[1]
	var maul := state.roster[0].gear[DefEnums.GearSlot.WEAPON]
	var before := state.inventory.items.size()
	var row: GearRow = gear.call("row_for", 101)
	row.equip_button().pressed.emit()
	check_eq(state.roster[0].gear[DefEnums.GearSlot.WEAPON].uid, 101, "the Common Arc Blade is worn, though it scores lower")
	check(state.inventory.find(maul.uid) == maul, "the maul went back to the bag")
	check_eq(state.inventory.items.size(), before, "a swap keeps the bag's count")
	check(gear.call("row_for", maul.uid) != null, "the maul has a row now")
	check(not Game.equip(0, 101), "a second equip of the same uid does nothing")
	check_eq(state.inventory.items.size(), before, "and changes nothing")
	# Every slot equips the same way, by uid.
	for uid: int in [105]:
		(gear.call("row_for", uid) as GearRow).equip_button().pressed.emit()
	check_eq(state.roster[0].gear[DefEnums.GearSlot.ARMOR].uid, 105, "armor")
	var charm: GearItem = FIXTURES.piece(901, &"clockwork_charm", 2, 10, 5, [], catalog)
	state.inventory.items.append(charm)
	Events.state_changed.emit()
	(gear.call("row_for", 901) as GearRow).equip_button().pressed.emit()
	check_eq(state.roster[0].gear[DefEnums.GearSlot.ACCESSORY].uid, 901, "accessory")
	check(not Game.equip(7, 104), "an unknown unit equips nothing")
	_close(opened[0])


func test_a_full_bag_swaps_without_overflowing() -> void:
	var state := _fixture()
	var rng := RandomNumberGenerator.new()
	while state.inventory.items.size() < balance.inventory_max:
		state.inventory.items.append(LootRoller.make_item(catalog.find_gear(&"ward_ring"), catalog.rarity(1), 3, state.next_item_uid, rng, balance))
		state.next_item_uid += 1
	var opened := _open(state)
	var gear: OverlayPanel = opened[1]
	check((gear.get("_bag_chip") as Label).text.contains("FULL"), "the chip says FULL")
	check((gear.call("full_notice") as Control).visible, "the full-bag notice shows")
	(gear.call("row_for", 102) as GearRow).equip_button().pressed.emit()
	check_eq(state.inventory.items.size(), balance.inventory_max, "a swap in a full bag keeps 40 / 40")
	check(state.inventory.find(1) != null, "the displaced maul is in the bag, not lost")
	state.roster[1].gear[DefEnums.GearSlot.WEAPON] = null
	gear.call("select_unit", 1)
	(gear.call("row_for", 103) as GearRow).equip_button().pressed.emit()
	check_eq(state.inventory.items.size(), balance.inventory_max - 1, "into an empty slot the bag shrinks")
	check(not (gear.call("full_notice") as Control).visible, "and the notice goes")
	_close(opened[0])


func test_filters_and_sorts_change_only_the_list() -> void:
	var state := _fixture()
	# Two identical pieces: they stay two rows, in uid order, under every sort.
	state.inventory.items.append(FIXTURES.piece(951, &"arc_blade", 1, 3, 2, [], catalog))
	state.inventory.items.append(FIXTURES.piece(950, &"arc_blade", 1, 3, 2, [], catalog))
	var order := PackedInt32Array()
	for item: GearItem in state.inventory.items:
		order.append(item.uid)
	var opened := _open(state)
	var gear: OverlayPanel = opened[1]
	for filter: int in GearSort.Filter.size():
		gear.call("set_filter", filter)
		var rows: Array[GearRow] = gear.call("rows")
		var expected := 0
		for item: GearItem in state.inventory.items:
			expected += 1 if GearSort.keeps(filter, item) else 0
		check_eq(rows.size(), expected, "%s lists its pieces" % GearSort.FILTER_NAMES[filter])
		for row: GearRow in rows:
			check(GearSort.keeps(filter, state.inventory.find(row.uid)), "%s keeps only its slot" % GearSort.FILTER_NAMES[filter])
	gear.call("set_filter", GearSort.Filter.ALL)
	for sort: int in GearSort.Sort.size():
		gear.call("set_sort", sort)
		var uids := PackedInt32Array()
		for row: GearRow in gear.call("rows"):
			uids.append(row.uid)
		check(uids.find(950) >= 0 and uids.find(950) == uids.find(951) - 1, "%s: identical pieces keep uid order" % GearSort.SORT_NAMES[sort])
		check_eq(uids, _sorted_again(state, sort), "%s is deterministic" % GearSort.SORT_NAMES[sort])
	gear.call("set_sort", GearSort.Sort.SCORE)
	var deltas: Array[int] = []
	for row: GearRow in gear.call("rows"):
		deltas.append(GearSort.change(state, 0, state.inventory.find(row.uid), catalog, balance))
	var sorted := deltas.duplicate()
	sorted.sort()
	sorted.reverse()
	check_eq(deltas, sorted, "SORT: SCORE puts the best change first")
	var after := PackedInt32Array()
	for item: GearItem in state.inventory.items:
		after.append(item.uid)
	check_eq(after, order, "the bag itself never reorders")
	_close(opened[0])


## The same sort over a copy of the bag in reverse order: a deterministic sort lists the same.
func _sorted_again(state: GameState, sort: int) -> PackedInt32Array:
	var copy := GameState.from_dict(state.to_dict())
	copy.inventory.items.reverse()
	var out := PackedInt32Array()
	for item: GearItem in GearSort.listed(copy, 0, GearSort.Filter.ALL, sort as GearSort.Sort, catalog, balance):
		out.append(item.uid)
	return out


func test_empty_and_unmatched_lists_say_so() -> void:
	var state := _fixture()
	state.inventory.items.clear()
	var opened := _open(state)
	var gear: OverlayPanel = opened[1]
	var notice: PanelContainer = gear.call("empty_notice")
	check(notice.visible and not (gear.call("bag_scroll") as Control).visible, "an empty bag shows a notice instead of a list")
	check(notice.find_child("Title", true, false).get("text") == "BAG EMPTY", "in words")
	var sell: RiftPriceButton = gear.call("sell_junk_button")
	check(sell.disabled and sell.caption_text() == "NO JUNK TO SELL", "and no sale to offer")
	state.inventory.items.append(FIXTURES.piece(960, &"arc_blade", 1, 3, 2, [], catalog))
	Events.state_changed.emit()
	gear.call("set_filter", GearSort.Filter.ACCESSORIES)
	check(notice.visible and str(notice.find_child("Title", true, false).get("text")) == "NO ACCESSORIES", "a filter with no match says so")
	check(str(notice.find_child("Line", true, false).get("text")).contains("1 other piece is under All"), "and what All holds")
	gear.call("set_filter", GearSort.Filter.ALL)
	check(not notice.visible and (gear.call("rows") as Array).size() == 1, "All lists it")
	_close(opened[0])


func test_automation_switches_show_and_change_run_settings() -> void:
	var state := _fixture()
	var opened := _open(state)
	var gear: OverlayPanel = opened[1]
	var auto: RiftSwitch = gear.call("auto_equip_switch")
	var junk: RiftSwitch = gear.call("auto_junk_switch")
	var artifacts: RiftSwitch = gear.call("auto_artifacts_switch")
	check(not state.auto_sell_junk and not state.auto_sell_artifacts, "opening the screen sells nothing and switches nothing on")
	check(auto.accessibility_description.contains("Whole squad"), "the scope is read out with the state")
	auto.button_pressed = false
	check(not state.auto_equip and auto.state_text() == "OFF", "auto-equip off")
	auto.button_pressed = true
	check(state.auto_equip, "and on again")
	# Auto-sell for artifacts asks first and explains.
	var bag_artifact: GearItem = FIXTURES.piece(970, &"ward_ring", 6, 40, 30, [], catalog)
	state.inventory.items.append(bag_artifact)
	Events.state_changed.emit()
	artifacts.button_pressed = true
	var confirm: SellConfirm = gear.call("confirm_panel")
	check(confirm.visible and confirm.kind == SellConfirm.Kind.AUTO_ARTIFACTS, "turning it on opens the explanation")
	check(not state.auto_sell_artifacts and not artifacts.button_pressed, "nothing changes until confirmed")
	check(str((confirm.get("_now") as Label).text).contains("1 artifact in the bag now"), "it says what it sells now")
	confirm.cancel_button().pressed.emit()
	check(not state.auto_sell_artifacts and state.inventory.find(970) != null, "Cancel leaves it off and the artifact in the bag")
	artifacts.button_pressed = true
	confirm.confirm_button().pressed.emit()
	check(state.auto_sell_artifacts and artifacts.button_pressed, "Confirm turns it on")
	check(state.inventory.find(970) == null, "and sells the bag's artifact")
	check(state.roster[0].gear[DefEnums.GearSlot.WEAPON].special, "the worn artifact stays on")
	junk.button_pressed = true
	check(state.auto_sell_junk and Selling.junk(state, catalog, balance).is_empty(), "auto-sell junk sells the junk at once")
	var copy := GameState.from_dict(state.to_dict())
	check(copy.auto_equip and copy.auto_sell_junk and copy.auto_sell_artifacts, "the switches survive a save")
	_close(opened[0])


func test_auto_sell_is_locked_before_its_ascension() -> void:
	var state := _fixture()
	state.ascension.count = balance.auto_sell_ascensions - 1
	var opened := _open(state)
	var gear: OverlayPanel = opened[1]
	var junk: RiftSwitch = gear.call("auto_junk_switch")
	check(junk.disabled and junk.state_text() == "LOCKED", "locked, in words")
	check(junk.accessibility_description.contains("Unlocks at ascension %d" % balance.auto_sell_ascensions), "the reason is read out")
	check(str((gear.get("_automation_label") as Label).text).contains("ASCENSION %d" % balance.auto_sell_ascensions), "and shown")
	_close(opened[0])


func test_bulk_sales_confirm_cancel_and_check_again() -> void:
	var state := _fixture()
	state.auto_equip = false
	var opened := _open(state)
	var gear: OverlayPanel = opened[1]
	var sell: RiftPriceButton = gear.call("sell_junk_button")
	var gold := state.gold
	sell.pressed.emit()
	var confirm: SellConfirm = gear.call("confirm_panel")
	check_eq(confirm.shown_uids().size(), 31, "the dialog counts the 31 junk pieces")
	check_eq(confirm.shown_gold(), 775, "for 775 gold")
	check(confirm.confirm_button().text == "SELL 31 FOR 775 GOLD", "the confirm button says so (%s)" % confirm.confirm_button().text)
	check_eq(UiNav.default_focus(confirm), confirm.cancel_button(), "keys start on Cancel")
	confirm.cancel_button().pressed.emit()
	check(state.inventory.items.size() == 31 and state.gold == gold, "Cancel changes nothing")
	# Loot lands while the dialog is open: the shown set no longer matches, so nothing sells and
	# the dialog shows the new figures.
	sell.pressed.emit()
	var gone := state.inventory.items[0]
	state.inventory.remove(gone.uid)
	Events.state_changed.emit()
	check_eq(confirm.shown_uids().size(), 31, "the dialog keeps the figures being confirmed")
	confirm.confirm_button().pressed.emit()
	check(confirm.visible, "a changed bag asks again")
	check(state.gold == gold and state.inventory.items.size() == 30, "and sells nothing")
	check((confirm.get("_changed") as Control).visible, "it says the bag changed")
	check_eq(confirm.shown_uids().size(), 30, "with the new count")
	# Junk that lands after the figures were shown is not sold with the confirmed set.
	var late: GearItem = FIXTURES.piece(980, &"ward_ring", 1, 2, 1, [], catalog)
	state.inventory.items.append(late)
	check(Selling.is_junk(state, late, catalog, balance), "the late piece is junk too")
	var shown := confirm.shown_gold()
	confirm.confirm_button().pressed.emit()
	check(not confirm.visible, "confirming the new figures sells")
	check_eq(state.gold, gold + shown, "gold credited once, exactly")
	check(state.inventory.items.size() == 1 and state.inventory.find(980) == late, "only the confirmed pieces are gone")
	check(state.roster[0].gear[DefEnums.GearSlot.WEAPON] != null and state.roster[0].gear[DefEnums.GearSlot.ACCESSORY] != null, "equipped gear is never sold")
	check(not Game.sell_confirmed(PackedInt32Array([980, 981]), false), "a set with a missing piece sells nothing")
	check(state.inventory.find(980) != null, "the late piece stays")
	check(Game.sell_confirmed(PackedInt32Array([980, 980]), false), "a repeated uid sells once")
	check(state.inventory.items.is_empty(), "sold")
	_close(opened[0])


func test_repeated_confirm_presses_sell_once() -> void:
	var state := _fixture()
	var opened := _open(state)
	var gear: OverlayPanel = opened[1]
	var gold := state.gold
	(gear.call("sell_junk_button") as Button).pressed.emit()
	var confirm: SellConfirm = gear.call("confirm_panel")
	var events: Array[Dictionary] = []
	var listen := func(ev: Dictionary) -> void:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.SELL:
			events.append(ev)
	Events.sim_event.connect(listen)
	confirm.call("_on_confirm")
	confirm.call("_on_confirm")
	confirm.confirm_button().pressed.emit()
	Events.sim_event.disconnect(listen)
	check_eq(events.size(), 1, "one sale reported")
	check_eq(state.gold, gold + 775, "paid once")
	_close(opened[0])


func test_rows_stay_put_when_loot_lands() -> void:
	var state := _fixture()
	var opened := _open(state)
	var gear: OverlayPanel = opened[1]
	var row: GearRow = gear.call("row_for", 103)
	var scroll: ScrollContainer = gear.call("bag_scroll")
	await _frames()
	scroll.scroll_vertical = 200
	await _frames()
	var before := scroll.scroll_vertical
	state.inventory.items.append(FIXTURES.piece(990, &"ward_ring", 1, 2, 1, [], catalog))
	Events.state_changed.emit()
	await _frames()
	check(is_instance_valid(row) and gear.call("row_for", 103) == row, "the same row object stays for the same piece")
	check_eq(scroll.scroll_vertical, before, "the list keeps its scroll")
	_close(opened[0])


func test_the_concept_state_survives_a_save() -> void:
	var state := _fixture()
	var copy := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check_eq(copy.inventory.items.size(), 31, "bag")
	for i: int in state.inventory.items.size():
		check_eq(copy.inventory.items[i].uid, state.inventory.items[i].uid, "piece %d keeps its uid" % i)
	check(copy.roster[0].gear[DefEnums.GearSlot.WEAPON].special and not copy.roster[0].gear[DefEnums.GearSlot.ARMOR].special, "artifact flags")
	for item: GearItem in copy.inventory.items:
		check_eq(GearSort.change(copy, 0, item, catalog, balance), GearSort.change(state, 0, state.inventory.find(item.uid), catalog, balance), "comparison of %d" % item.uid)


func test_desktop_fits_its_frame_and_a_short_window_scrolls() -> void:
	var opened := _open(_fixture())
	var gear: OverlayPanel = opened[1]
	await _frames(3)
	var frame := gear.frame().get_global_rect().grow(1.0)
	for control: Control in [gear.call("tab", 3), gear.call("sell_junk_button"), gear.call("sell_artifacts_button"),
			gear.call("auto_artifacts_switch"), gear.call("slot_card", 2), gear.close_button()]:
		check(frame.encloses(control.get_global_rect()), "%s inside the frame at 1920x1080 (%s in %s)" % [control.name, control.get_global_rect(), frame])
	check((gear.call("bag_scroll") as ScrollContainer).vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED, "the bag scrolls inside")
	check((gear.call("bag_scroll") as Control).custom_minimum_size.y >= RiftPanel.LIST_MIN_HEIGHT, "and never squeezes below its floor")
	check(gear.scrolls_as_page(), "a window too short for the frame scrolls the page instead")
	_close(opened[0])
