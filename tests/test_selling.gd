extends "res://tests/test_case.gd"
## Selling junk: what counts as junk, the price formula, and the sell command.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"


func _item(gear_id: StringName, tier: int, item_level: int, uid: int) -> GearItem:
	var rng := RandomNumberGenerator.new()
	rng.seed = uid
	return LootRoller.make_item(catalog.find_gear(gear_id), catalog.rarity(tier), item_level, uid, rng, balance)


## One melee unit wearing a strong weapon, armor, and accessory.
func _geared_state() -> GameState:
	var ids: Array[StringName] = [&"orin_coilheart"]
	var state := make_state(ids, 30, 10, 3)
	var unit := state.roster[0]
	unit.gear[DefEnums.GearSlot.WEAPON] = _item(&"arc_blade", 5, 100, 1)
	unit.gear[DefEnums.GearSlot.ARMOR] = _item(&"plated_coat", 5, 100, 2)
	unit.gear[DefEnums.GearSlot.ACCESSORY] = _item(&"ember_sigil", 5, 100, 3)
	return state


func test_price_formula() -> void:
	for tier: int in [1, 3, 5]:
		for item_level: int in [1, 40, 300]:
			var item := _item(&"arc_blade", tier, item_level, 50 + tier)
			var expected := IntMath.apply_pct(balance.sell_base + balance.sell_per_item_level_x100 * item_level / IntMath.PERCENT, catalog.rarity(tier).sell_pct)
			check_eq(Selling.value(item, catalog, balance), expected, "tier %d iL %d" % [tier, item_level])
	check(Selling.value(_item(&"arc_blade", 5, 40, 9), catalog, balance) > Selling.value(_item(&"arc_blade", 1, 40, 9), catalog, balance), "rarer sells for more")


func test_artifacts_sell_for_ten_times_anything_else() -> void:
	for item_level: int in [1, 120, 400]:
		var artifact := _item(&"arc_blade", 6, item_level, 60)
		check(artifact.special, "tier 6 is an artifact")
		for tier: int in [1, 2, 3, 4, 5]:
			var other := Selling.value(_item(&"arc_blade", tier, item_level, 61), catalog, balance)
			check(Selling.value(artifact, catalog, balance) >= 10 * other, "artifact iL %d is worth 10x tier %d" % [item_level, tier])


func test_junk_is_what_no_unit_would_use() -> void:
	var state := _geared_state()
	var weak := _item(&"arc_blade", 1, 5, 10)
	var strong := _item(&"arc_blade", 5, 400, 11)
	state.inventory.items.append(weak)
	state.inventory.items.append(strong)
	check(Selling.is_junk(state, weak, catalog, balance), "a weak piece is junk")
	check(not Selling.is_junk(state, strong, catalog, balance), "an upgrade is not junk")
	var artifact := _item(&"arc_blade", 6, 5, 12)
	check(artifact.special, "tier 6 is an artifact")
	check(not Selling.is_junk(state, artifact, catalog, balance), "artifacts are never junk")
	state.roster.append(Unit.new(&"vex_hollowpoint", 1))
	check(not Selling.is_junk(state, weak, catalog, balance), "not junk while some unit has that slot empty")


func test_sell_junk_pays_and_keeps_the_rest() -> void:
	var state := _geared_state()
	var weak_a := _item(&"arc_blade", 1, 5, 20)
	var weak_b := _item(&"plated_coat", 2, 8, 21)
	var strong := _item(&"arc_blade", 5, 400, 22)
	state.inventory.items.append_array([weak_a, weak_b, strong] as Array[GearItem])
	state.gold = 100
	var expected := Selling.value(weak_a, catalog, balance) + Selling.value(weak_b, catalog, balance)
	check_eq(Selling.junk_value(state, catalog, balance), expected, "preview matches")
	var result := Selling.sell_junk(state, catalog, balance)
	check_eq(result[0], 2, "two pieces sold")
	check_eq(result[1], expected, "gold earned")
	check_eq(state.gold, 100 + expected, "gold added")
	check_eq(state.inventory.items.size(), 1, "the upgrade stays")
	check_eq(state.inventory.items[0].uid, strong.uid, "kept the right piece")
	check_eq(Selling.sell_junk(state, catalog, balance)[0], 0, "nothing left to sell")


func test_sell_artifacts_sells_only_bag_artifacts() -> void:
	var state := _geared_state()
	var worn := _item(&"arc_blade", 6, 50, 40)
	state.roster[0].gear[DefEnums.GearSlot.WEAPON] = worn
	var art_a := _item(&"plated_coat", 6, 50, 41)
	var art_b := _item(&"ember_sigil", 6, 80, 42)
	var weak := _item(&"arc_blade", 1, 5, 43)
	state.inventory.items.append_array([art_a, weak, art_b] as Array[GearItem])
	state.gold = 100
	check_eq(Selling.artifacts(state).size(), 2, "two artifacts in the bag")
	var expected := Selling.value(art_a, catalog, balance) + Selling.value(art_b, catalog, balance)
	check_eq(Selling.total_value(Selling.artifacts(state), catalog, balance), expected, "preview matches")
	var result := Selling.sell_artifacts(state, catalog, balance)
	check_eq(result[0], 2, "two sold")
	check_eq(result[1], expected, "gold earned")
	check_eq(state.gold, 100 + expected, "gold added")
	check_eq(state.inventory.items.size(), 1, "the plain piece stays")
	check_eq(state.inventory.items[0].uid, weak.uid, "kept the right piece")
	check(state.roster[0].gear[DefEnums.GearSlot.WEAPON] == worn, "the worn artifact stays on")
	check_eq(Selling.sell_artifacts(state, catalog, balance)[0], 0, "nothing left to sell")


func test_stat_line_breaks_only_between_stats() -> void:
	var artifact := _item(&"arc_blade", 6, 120, 70)
	var line := GearText.stat_line(artifact, true)
	var stats := line.split(" ")
	check_eq(stats.size(), artifact.affix_abilities.size() + 4, "one break point between each pair of stats")
	for piece: String in stats:
		check(not piece.is_empty(), "no empty pieces")
	check(line.begins_with(UiFormat.slot_name(artifact.slot)), "slot leads when asked")
	check(not GearText.stat_line(artifact).begins_with(UiFormat.slot_name(artifact.slot)), "no slot by default")


func test_gear_panel_sell_button() -> void:
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	Game.stop()
	Game.state = _geared_state()
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	Game.state.inventory.items.append(_item(&"arc_blade", 1, 5, 30))
	var panel: OverlayPanel = view.get_node("Overlays/Gear")
	panel.open()
	var sell: RiftPriceButton = panel.call("sell_junk_button")
	check(not sell.disabled and sell.caption_text().contains(" 1 "), "button offers one piece (%s)" % sell.caption_text())
	var gold_before := Game.state.gold
	sell.pressed.emit()
	var confirm: SellConfirm = panel.call("confirm_panel")
	check(confirm.visible, "selling asks first")
	check_eq(Game.state.inventory.items.size(), 1, "asking sells nothing")
	confirm.confirm_button().pressed.emit()
	check(Game.state.inventory.items.is_empty(), "bag emptied")
	check(Game.state.gold > gold_before, "gold paid")
	check(not confirm.visible, "the dialog closes")
	check(sell.disabled, "nothing left to sell")
	var sell_artifacts: RiftPriceButton = panel.call("sell_artifacts_button")
	check(sell_artifacts.visible and sell_artifacts.disabled and sell_artifacts.caption_text() == "NO ARTIFACTS TO SELL",
		"the artifact sale says, in words, there is nothing to sell")
	panel.close()
	view.get_parent().remove_child(view)
	view.free()


func test_gear_panel_sell_artifacts_button_confirms() -> void:
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	Game.stop()
	Game.state = _geared_state()
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	Game.state.auto_equip = false
	for uid: int in [80, 81, 82, 83, 84]:
		Game.state.inventory.items.append(_item([&"arc_blade", &"plated_coat", &"ember_sigil"][uid % 3], 6, 300, uid))
	var plain := _item(&"arc_blade", 1, 5, 90)
	Game.state.inventory.items.append(plain)
	var panel: OverlayPanel = view.get_node("Overlays/Gear")
	panel.open()
	var sell_artifacts: RiftPriceButton = panel.call("sell_artifacts_button")
	check(sell_artifacts.visible and not sell_artifacts.disabled, "button offered")
	check(sell_artifacts.caption_text().contains(" 5 "), "button counts five artifacts")
	# Long artifact stat lines wrap instead of widening the panel past its frame.
	var room: float = panel.frame_size().x - 2 * panel.frame_margin()
	check(panel.body.get_combined_minimum_size().x <= room, "gear panel fits its frame (%d <= %d)" % [panel.body.get_combined_minimum_size().x, room])
	var gold_before := Game.state.gold
	sell_artifacts.pressed.emit()
	var confirm: SellConfirm = panel.call("confirm_panel")
	check(confirm.visible and confirm.kind == SellConfirm.Kind.ARTIFACTS, "the first press only asks")
	check_eq(Selling.artifacts(Game.state).size(), 5, "nothing sold yet")
	check_eq(confirm.shown_uids().size(), 5, "the dialog counts the five bag artifacts")
	check_eq(confirm.shown_gold(), Selling.total_value(Selling.artifacts(Game.state), catalog, balance), "and their exact price")
	confirm.cancel_button().pressed.emit()
	check(not confirm.visible and Selling.artifacts(Game.state).size() == 5 and Game.state.gold == gold_before, "Cancel changes nothing")
	sell_artifacts.pressed.emit()
	confirm.confirm_button().pressed.emit()
	confirm.confirm_button().pressed.emit()
	check(Selling.artifacts(Game.state).is_empty(), "Confirm sells")
	check_eq(Game.state.gold, gold_before + confirm.shown_gold(), "gold paid once")
	check_eq(Game.state.inventory.items.size(), 1, "plain piece kept")
	check(sell_artifacts.disabled, "nothing left to sell")
	panel.close()
	view.get_parent().remove_child(view)
	view.free()
