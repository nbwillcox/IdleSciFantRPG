extends "res://tests/test_case.gd"
## Auto-sell and artifact keeping (ARCHITECTURE.md sections 3 and 8): from auto_sell_ascensions
## junk and bag artifacts can sell as they drop; from keep_artifacts_ascensions ascending keeps
## worn artifacts and sells the bag's artifacts and junk first.
##
## Tests that wait for a frame are coroutines (the runner awaits them).

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const TICK_GUARD: int = 400000
const STRONG_TIER: int = 5
const STRONG_LEVEL: int = 400
const ARTIFACT_TIER: int = 6


func _item(gear_id: StringName, tier: int, item_level: int, uid: int) -> GearItem:
	var rng := RandomNumberGenerator.new()
	rng.seed = uid
	return LootRoller.make_item(catalog.find_gear(gear_id), catalog.rarity(tier), item_level, uid, rng, balance)


## A strong party in strong gear, at `ascensions`, with two artifacts and two junk pieces in the
## bag (and uids clear of the run's own).
func _state(ascensions: int) -> GameState:
	var state := make_state(first_ids(balance.party_size), 80, 1, 2024)
	state.ascension.count = ascensions
	var uid := 9000
	for unit: Unit in state.roster:
		unit.gear[DefEnums.GearSlot.WEAPON] = _item(&"arc_blade", STRONG_TIER, STRONG_LEVEL, uid)
		unit.gear[DefEnums.GearSlot.ARMOR] = _item(&"plated_coat", STRONG_TIER, STRONG_LEVEL, uid + 1)
		unit.gear[DefEnums.GearSlot.ACCESSORY] = _item(&"ember_sigil", STRONG_TIER, STRONG_LEVEL, uid + 2)
		uid += 3
	state.inventory.items.append(_item(&"arc_blade", ARTIFACT_TIER, 5, uid))
	state.inventory.items.append(_item(&"ember_sigil", ARTIFACT_TIER, 5, uid + 1))
	state.inventory.items.append(_item(&"arc_blade", 1, 5, uid + 2))
	state.inventory.items.append(_item(&"plated_coat", 1, 5, uid + 3))
	return state


## Runs `loop` until its first drop has been handled; returns every event so far.
func _until_first_drop(loop: StageLoop) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var guard := 0
	while guard < TICK_GUARD:
		loop.tick()
		guard += 1
		var dropped := false
		for ev: Dictionary in loop.outbox:
			events.append(ev)
			dropped = dropped or ev[BattleEvent.KEY_KIND] == BattleEvent.DROP
		loop.outbox.clear()
		if dropped:
			break
	check(guard < TICK_GUARD, "a drop landed")
	return events


func _sales(events: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev: Dictionary in events:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.SELL:
			out.append(ev)
	return out


func test_thresholds_are_balance_fields() -> void:
	check_eq(balance.auto_sell_ascensions, 3, "auto-sell from the third ascension")
	check_eq(balance.keep_artifacts_ascensions, 5, "artifact keeping from the fifth")
	var state := _state(balance.auto_sell_ascensions - 1)
	check(not Selling.auto_sell_unlocked(state, balance), "locked before")
	state.ascension.count = balance.auto_sell_ascensions
	check(Selling.auto_sell_unlocked(state, balance), "unlocked at")
	check(not Selling.keeps_artifacts(state, balance), "keeping still locked")
	state.ascension.count = balance.keep_artifacts_ascensions
	check(Selling.keeps_artifacts(state, balance), "keeping unlocked at")
	check(balance.validate().is_empty(), "balance still valid")


func test_auto_sell_sells_junk_and_bag_artifacts_as_a_drop_lands() -> void:
	var state := _state(balance.auto_sell_ascensions)
	state.auto_sell_junk = true
	state.auto_sell_artifacts = true
	var gold_before := state.gold
	var sales := _sales(_until_first_drop(StageLoop.new(balance, catalog, state)))
	check(sales.size() >= 2, "junk and artifacts each sold (%d sales)" % sales.size())
	var paid := 0
	for ev: Dictionary in sales:
		check(BattleEvent.has_flag(ev, BattleEvent.FLAG_AUTO), "marked as auto-sold")
		paid += int(ev[BattleEvent.KEY_VALUE])
	check(Selling.artifacts(state).is_empty(), "no artifact left in the bag")
	check(Selling.junk(state, catalog, balance).is_empty(), "no junk left in the bag")
	check(state.gold >= gold_before + paid, "the sales were paid")
	for unit: Unit in state.roster:
		for item: GearItem in unit.gear:
			check(item != null, "worn gear stays on")


func test_auto_sell_only_sells_what_is_switched_on() -> void:
	var state := _state(balance.auto_sell_ascensions)
	state.auto_sell_junk = true
	var sales := _sales(_until_first_drop(StageLoop.new(balance, catalog, state)))
	for ev: Dictionary in sales:
		check(not BattleEvent.has_flag(ev, BattleEvent.FLAG_ARTIFACT), "no artifact sale with that toggle off")
	check_eq(Selling.artifacts(state).size(), 2, "both artifacts kept")
	check(Selling.junk(state, catalog, balance).is_empty(), "junk sold")


func test_auto_sell_waits_for_its_unlock() -> void:
	var state := _state(balance.auto_sell_ascensions - 1)
	state.auto_sell_junk = true
	state.auto_sell_artifacts = true
	var sales := _sales(_until_first_drop(StageLoop.new(balance, catalog, state)))
	check(sales.is_empty(), "nothing sold before the unlock")
	check_eq(Selling.artifacts(state).size(), 2, "artifacts still in the bag")


func test_auto_sell_settings_survive_a_save() -> void:
	var state := _state(balance.auto_sell_ascensions)
	state.auto_sell_junk = true
	var copy := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check(copy.auto_sell_junk and not copy.auto_sell_artifacts, "flags round-trip")
	var old := state.to_dict()
	old.erase("auto_sell_junk")
	old.erase("auto_sell_artifacts")
	var from_old := GameState.from_dict(old)
	check(not from_old.auto_sell_junk and not from_old.auto_sell_artifacts, "older saves start with auto-sell off")


## A party ready to ascend, wearing one artifact; the bag holds an artifact, a junk piece, and a
## piece that would upgrade unit 0.
func _ready_to_ascend(ascensions: int) -> Array:
	var state := _state(ascensions)
	state.inventory.items.clear()
	for unit: Unit in state.roster:
		unit.level = balance.ascension_min_level
	var worn := _item(&"arc_blade", ARTIFACT_TIER, 50, 9500)
	state.roster[0].gear[DefEnums.GearSlot.WEAPON] = worn
	var artifact := _item(&"ember_sigil", ARTIFACT_TIER, 5, 9501)
	var junk := _item(&"plated_coat", 1, 5, 9502)
	var useful := _item(&"plated_coat", STRONG_TIER, STRONG_LEVEL * 2, 9503)
	state.inventory.items.append_array([artifact, junk, useful])
	check(Selling.is_junk(state, junk, catalog, balance), "the weak piece is junk")
	check(not Selling.is_junk(state, useful, catalog, balance), "the strong piece is not")
	return [state, worn, artifact, junk]


func test_ascending_from_five_keeps_worn_artifacts_and_sells_the_bag() -> void:
	var setup := _ready_to_ascend(balance.keep_artifacts_ascensions)
	var state: GameState = setup[0]
	var worn: GearItem = setup[1]
	var expected := Selling.value(setup[2], catalog, balance) + Selling.value(setup[3], catalog, balance)
	check_eq(Selling.ascension_sale(state, catalog, balance).size(), 2, "the artifact and the junk sell")
	var gold := state.gold
	check(AscensionRules.ascend(state, balance, catalog) >= 0, "ascended")
	check_eq(state.gold, gold + expected, "paid for the artifact and the junk")
	check(state.roster[0].gear[DefEnums.GearSlot.WEAPON] == worn, "the worn artifact stays on")
	check(state.roster[0].gear[DefEnums.GearSlot.ARMOR] == null, "ordinary gear resets")
	check(state.inventory.items.is_empty(), "the bag is empty")
	check_eq(state.roster[0].level, RiftPerks.run_start_level(state, catalog, balance), "levels still reset")


func test_ascending_before_five_resets_every_piece() -> void:
	var setup := _ready_to_ascend(balance.keep_artifacts_ascensions - 1)
	var state: GameState = setup[0]
	check(Selling.ascension_sale(state, catalog, balance).is_empty(), "nothing sells")
	var gold := state.gold
	check(AscensionRules.ascend(state, balance, catalog) >= 0, "ascended")
	check_eq(state.gold, gold, "no gold from gear")
	for unit: Unit in state.roster:
		for item: GearItem in unit.gear:
			check(item == null, "all gear resets")
	check(state.inventory.items.is_empty(), "the bag is empty")


func test_gear_toggles_show_from_the_unlock_and_sell_at_once() -> void:
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(view)
	Game.stop()
	var state := Game.state
	var saved := [state.ascension.count, state.auto_sell_junk, state.auto_sell_artifacts, state.inventory.items.duplicate(), state.gold]
	var gear := view.get_node("Overlays/Gear") as OverlayPanel
	var junk_toggle := gear.get(&"_auto_sell_junk") as CheckButton
	state.ascension.count = balance.auto_sell_ascensions - 1
	gear.open()
	check(junk_toggle.is_visible_in_tree() and junk_toggle.disabled, "shown but locked before the unlock")
	check_eq((junk_toggle as RiftSwitch).state_text(), "LOCKED", "the switch says it is locked, in words")
	Game.set_auto_sell_junk(true)
	check(not state.auto_sell_junk, "cannot be switched on before the unlock")
	gear.close()
	state.ascension.count = balance.auto_sell_ascensions
	state.auto_sell_junk = false
	state.inventory.items.append(_item(&"arc_blade", ARTIFACT_TIER, 5, 9900))
	gear.open()
	check(not junk_toggle.disabled and not (gear.get(&"_auto_sell_artifacts") as CheckButton).disabled, "both switch at the unlock")
	check(not state.auto_sell_artifacts, "opening the screen switches nothing on")
	var sold: Array[Dictionary] = []
	var listen := func(ev: Dictionary) -> void:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.SELL:
			sold.append(ev)
	Events.sim_event.connect(listen)
	Game.set_auto_sell_artifacts(true)
	Events.sim_event.disconnect(listen)
	check(state.auto_sell_artifacts, "switched on")
	check(Selling.artifacts(state).is_empty(), "turning it on sells the bag's artifacts now")
	check(sold.size() == 1 and BattleEvent.has_flag(sold[0], BattleEvent.FLAG_AUTO), "one auto sale reported")
	gear.close()
	var ascension := view.get_node("Overlays/Ascension") as OverlayPanel
	state.ascension.count = balance.keep_artifacts_ascensions
	ascension.open()
	check((ascension.get(&"_sale") as Label).text.begins_with("Sells first"), "Ascension says what it sells")
	ascension.close()
	state.ascension.count = saved[0]
	state.auto_sell_junk = saved[1]
	state.auto_sell_artifacts = saved[2]
	state.inventory.items.assign(saved[3])
	state.gold = saved[4]
	view.get_parent().remove_child(view)
	view.free()
	UiNav.reset()
	await tree.process_frame
