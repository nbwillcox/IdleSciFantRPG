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


func test_gear_panel_sell_button() -> void:
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	Game.stop()
	Game.state = _geared_state()
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	Game.state.inventory.items.append(_item(&"arc_blade", 1, 5, 30))
	var panel: OverlayPanel = view.get_node("Overlays/Gear")
	panel.open()
	var sell: Button = panel.body.get_child(panel.body.get_child_count() - 1).get_child(1)
	check(not sell.disabled and sell.text.contains("(1"), "button offers one piece")
	var gold_before := Game.state.gold
	sell.pressed.emit()
	check(Game.state.inventory.items.is_empty(), "bag emptied")
	check(Game.state.gold > gold_before, "gold paid")
	check(sell.disabled, "nothing left to sell")
	panel.close()
	view.get_parent().remove_child(view)
	view.free()
