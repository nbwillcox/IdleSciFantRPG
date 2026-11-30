extends "res://tests/test_case.gd"
## Supplies (ARCHITECTURE.md section 21, change 71): consumables as data, held in the save,
## used through the sim by manual command only, bought with gold, and dropped by bosses during
## active play.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const STAGE: int = 21
const PHONES: Array[Vector2] = [Vector2(360, 640), Vector2(390, 844), Vector2(844, 390)]

var _saved_state: GameState
var _saved_loop: StageLoop


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for _i: int in count:
		await _tree().process_frame


func _def(id: StringName) -> ConsumableDef:
	return catalog.find_consumable(id)


## A manual battle of two units against one tough, idle hound; the first unit is ready.
func _battle() -> Battle:
	var party := make_party(first_ids(2), 30)
	for c: Combatant in party:
		c.atb_fill = 0
		c.dodge_pct = 0
		c.max_hp = 10_000
		c.hp = c.max_hp
	party[0].atb_fill = balance.atb_max
	var foe := CombatantFactory.from_enemy(0, catalog.find_enemy(&"rift_hound"), STAGE, balance)
	foe.atb_fill = 0
	foe.dodge_pct = 0
	foe.max_hp = 1_000_000
	foe.hp = foe.max_hp
	var enemies: Array[Combatant] = [foe]
	var battle := Battle.new(STAGE, party, enemies, RngStreams.new(3), free_gauge(), catalog)
	battle.set_manual(true)
	battle.step()
	return battle


func _last(battle: Battle, kind: StringName) -> Dictionary:
	for i: int in range(battle.events.size() - 1, -1, -1):
		if battle.events[i][BattleEvent.KEY_KIND] == kind:
			return battle.events[i]
	return {}


func _use(battle: Battle, id: StringName, target: int = BattleEvent.NONE) -> Battle.Refusal:
	return battle.command(0, Battle.Command.ITEM, target, 0, _def(id))


func test_seven_consumables_are_data_with_sentences_and_no_borrowed_ids() -> void:
	check_eq(catalog.consumables.size(), 7, "seven consumables in the catalog")
	var kinds := {}
	for def: ConsumableDef in catalog.consumables:
		check(def.is_valid(), "%s is well formed" % def.id)
		check(not def.text().is_empty(), "%s says what it does" % def.id)
		check(def.price_base > 0 and def.stack_max >= 1, "%s has a price and a cap" % def.id)
		check(catalog.find_gear(def.id) == null and catalog.find_skill(def.id) == null, "%s shares no id with gear or a skill" % def.id)
		kinds[def.kind] = true
	check_eq(kinds.size(), ConsumableDef.Kind.size(), "every kind of consumable is used")
	check(catalog.validate().is_empty(), "the catalog is valid with them (%s)" % ", ".join(catalog.validate()))
	check_eq(_def(&"item_nano_revive").aim(), ConsumableDef.Aim.FALLEN_ALLY, "a revive aims at the fallen")
	check_eq(_def(&"item_rift_bomb").aim(), ConsumableDef.Aim.NONE, "a bomb needs no target")
	check_eq(_def(&"item_medkit").aim(), ConsumableDef.Aim.ALLY, "a medkit aims at an ally")


func test_each_consumable_does_what_its_sentence_says() -> void:
	var b := balance
	var heal := _battle()
	var hurt := heal.combatants[1]
	check_eq(_use(heal, &"item_medkit", 1), Battle.Refusal.NO_EFFECT, "a medkit on a full-health ally is refused")
	check(heal.is_waiting(), "and spends nothing")
	hurt.hp = 1000
	check_eq(_use(heal, &"item_medkit", 1), Battle.Refusal.OK, "on a hurt ally it goes through")
	check_eq(hurt.hp, 1000 + IntMath.apply_pct(hurt.max_hp, _def(&"item_medkit").pct), "healing its percent of max HP")
	check_eq(heal.combatants[0].turns, 1, "it took the user's turn")
	check_eq(_last(heal, BattleEvent.ITEM)[BattleEvent.KEY_DEF], &"item_medkit", "and the event names the item")
	var revive := _battle()
	var fallen := revive.combatants[1]
	check_eq(_use(revive, &"item_nano_revive", 1), Battle.Refusal.BAD_TARGET, "a revive on the living is refused")
	fallen.hp = 0
	revive.set(&"_alive", PackedInt32Array([1, 1]))
	check_eq(_use(revive, &"item_nano_revive", 1), Battle.Refusal.OK, "a revive on the fallen goes through")
	check_eq(fallen.hp, IntMath.apply_pct(fallen.max_hp, _def(&"item_nano_revive").pct), "back at its percent of max HP")
	check_eq(_last(revive, BattleEvent.REVIVE)[BattleEvent.KEY_DST], 1, "with a revive event")
	revive.combatants[0].hp = 0
	revive.call("_land", revive.combatants[2].id, revive.combatants[0], 0, 0)
	check(not revive.is_over(), "the revived unit counts: the squad is not wiped while it stands")
	var gauge := _battle()
	check_eq(_use(gauge, &"item_overclock", 1), Battle.Refusal.OK, "an overclock shot is used on an ally")
	check_eq(gauge.combatants[1].atb, IntMath.apply_pct(b.atb_max, _def(&"item_overclock").pct), "filling its turn gauge")
	var shield := _battle()
	check_eq(_use(shield, &"item_shield_cell", 1), Battle.Refusal.OK, "a shield cell is used on an ally")
	check_eq(shield.combatants[1].shield, IntMath.apply_pct(shield.combatants[1].max_hp, _def(&"item_shield_cell").pct), "shielding its percent of max HP")
	var purge := _battle()
	check_eq(_use(purge, &"item_purge", 1), Battle.Refusal.NO_EFFECT, "a purge with no Bleed to end is refused")
	purge.combatants[1].bleed_stacks = 3
	purge.set(&"_bleeding", 1)
	check_eq(_use(purge, &"item_purge", 1), Battle.Refusal.OK, "with Bleed it goes through")
	check_eq(purge.combatants[1].bleed_stacks, 0, "and ends it")
	var bomb := _battle()
	var foe := bomb.combatants[2]
	check_eq(_use(bomb, &"item_rift_bomb"), Battle.Refusal.OK, "a rift bomb needs no target")
	check_eq(foe.max_hp - foe.hp, IntMath.apply_pct(HitResolver.raw_attack(bomb.combatants[0]), _def(&"item_rift_bomb").pct), "and hits the enemy for its percent of the user's attack")
	var lens := _battle()
	check_eq(_use(lens, &"item_focus_scope", 0), Battle.Refusal.OK, "a focus scope may be used on the user itself")
	check(lens.combatants[0].crit_next, "its next hit is marked")
	lens.step()
	lens.step()
	lens.command(0, Battle.Command.ATTACK, lens.combatants[2].id)
	check(BattleEvent.has_flag(_last(lens, BattleEvent.HIT), BattleEvent.FLAG_CRIT), "and that hit is critical")
	check(not lens.combatants[0].crit_next, "once")
	check_eq(lens.command(0, Battle.Command.ITEM, 0, 0, null), Battle.Refusal.NOT_READY, "a unit that is not ready cannot use one")


func test_the_stock_is_spent_only_when_an_item_is_used_and_auto_never_uses_one() -> void:
	var state := make_state(first_ids(2), 30, STAGE, 4)
	Supplies.add(state, _def(&"item_rift_bomb"), 2)
	check_eq(Supplies.count(state, &"item_rift_bomb"), 2, "two bombs held")
	check_eq(Supplies.add(state, _def(&"item_rift_bomb"), 9), 1, "only up to the cap")
	check_eq(Supplies.count(state, &"item_rift_bomb"), _def(&"item_rift_bomb").stack_max, "the stack is full")
	var loop := StageLoop.new(balance, catalog, state)
	for _n: int in 3000:
		loop.tick()
	check_eq(Supplies.count(state, &"item_rift_bomb"), 3, "five minutes of AUTO use none")
	loop.set_manual(true)
	var guard := 0
	while not loop.battle.is_waiting() and guard < 2000:
		loop.tick()
		guard += 1
	var unit := loop.battle.ready[0].id
	check_eq(loop.command(unit, Battle.Command.ITEM, BattleEvent.NONE, 0, &"item_medkit"), Battle.Refusal.NO_ITEM, "an item the save does not hold is refused")
	check_eq(loop.command(unit, Battle.Command.ITEM, 0, 0, &"item_rift_bomb"), Battle.Refusal.OK, "a held one is used")
	check_eq(Supplies.count(state, &"item_rift_bomb"), 2, "and one is taken")
	var again := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check_eq(Supplies.count(again, &"item_rift_bomb"), 2, "supplies survive a save")
	var old: Dictionary = state.to_dict()
	old.erase("supplies")
	old.erase("supply_rolls")
	old["version"] = 8
	var data := SaveMigrations.migrate(old)
	check_eq(int(data["version"]), SaveMigrations.CURRENT, "a version 8 save migrates")
	check(data["supplies"] is Dictionary and (data["supplies"] as Dictionary).is_empty(), "holding none")
	check_eq(int(data["supply_rolls"]), 0, "with no drop rolled")


func test_the_shop_sells_for_gold_up_to_the_cap() -> void:
	var state := make_state(first_ids(1), 10, 5, 2)
	var medkit := _def(&"item_medkit")
	state.best_stage = 100
	var price := Supplies.price(state, medkit)
	check_eq(price, medkit.price_base + medkit.price_per_stage * 100, "the price rises with the best stage")
	state.gold = price - 1
	check_eq(Supplies.buy(state, medkit), Supplies.Buy.NO_GOLD, "one gold short buys nothing")
	check_eq(Supplies.count(state, medkit.id), 0, "and nothing changes")
	state.gold = price * 3
	check_eq(Supplies.buy(state, medkit), Supplies.Buy.OK, "enough gold buys one")
	check_eq(state.gold, price * 2, "for exactly its price")
	state.supplies[medkit.id] = medkit.stack_max
	check_eq(Supplies.buy(state, medkit), Supplies.Buy.FULL, "a full stack takes no more")
	check_eq(state.gold, price * 2, "and costs nothing")


func test_bosses_leave_supplies_only_while_the_player_is_here() -> void:
	var state := make_state(first_ids(1), 10, 5, 2)
	var first := Supplies.roll_drop(state, catalog, balance, true)
	check_eq(first.size(), balance.supply_super_drops, "a super boss leaves its sure number")
	check_eq(state.supply_rolls, 1, "and the roll is counted")
	var twin := make_state(first_ids(1), 10, 5, 2)
	var same := Supplies.roll_drop(twin, catalog, balance, true)
	check_eq(same[0].id, first[0].id, "the same save rolls the same drop")
	var seen := 0
	for _n: int in 400:
		seen += Supplies.roll_drop(state, catalog, balance, false).size()
	var share := seen * IntMath.PERCENT / 400
	check(absi(share - balance.supply_boss_drop_pct) <= 10, "an ordinary boss leaves one about %d%% of the time (%d%%)" % [balance.supply_boss_drop_pct, share])
	var rng_before := JSON.stringify(state.rng.to_dict())
	Supplies.roll_drop(state, catalog, balance, false)
	check_eq(JSON.stringify(state.rng.to_dict()), rng_before, "no saved stream moves")
	_saved_state = Game.state
	_saved_loop = Game.loop
	ActivePlay.reset()
	Game.state = make_state(first_ids(1), 10, 5, 2)
	var win := BattleEvent.make(BattleEvent.VICTORY, 0, BattleEvent.NONE, BattleEvent.NONE, 100, BattleEvent.FLAG_BOSS | BattleEvent.FLAG_SUPER)
	var found: Array[StringName] = []
	var note := func(id: StringName) -> void: found.append(id)
	Events.supply_found.connect(note)
	ActivePlay.set_focused(false)
	Game.call("_roll_supplies", win)
	check(Game.state.supplies.is_empty() and found.is_empty(), "away: a beaten boss leaves nothing")
	check_eq(Game.state.supply_rolls, 0, "and no roll is spent")
	ActivePlay.set_focused(true)
	Game.call("_roll_supplies", win)
	check_eq(found.size(), balance.supply_super_drops, "here: the super boss's supplies are found and announced")
	Events.supply_found.disconnect(note)
	Game.state = _saved_state
	Game.loop = _saved_loop
	ActivePlay.reset()


func _open_view() -> Control:
	_saved_state = Game.state
	_saved_loop = Game.loop
	ActivePlay.reset()
	UiNav.reset()
	Game.state = make_state(first_ids(2), 30, STAGE, 4)
	Game.state.gold = 1_000_000
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	Game.stop()
	Game.call("_flush")
	return view


func _close_view(view: Control) -> void:
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	Game.state = _saved_state
	Game.loop = _saved_loop
	UiNav.reset()
	ActivePlay.reset()
	Layout.reset()


func _button(root: Node, text: String) -> Button:
	for node: Node in root.find_children("*", "Button", true, false):
		if (node as Button).text.begins_with(text) and (node as Button).is_visible_in_tree():
			return node
	return null


func test_the_command_window_lists_held_items_and_uses_one() -> void:
	var view := _open_view()
	var menu: CommandMenu = view.call("command_menu")
	(view.get_node("TopBar/MenuBar/ManualButton") as Button).pressed.emit()
	var guard := 0
	while not Game.loop.battle.is_waiting() and guard < 2000:
		Game.loop.tick()
		guard += 1
	Game.call("_flush")
	var item := _button(menu, "ITEM")
	check(item != null and item.disabled, "ITEM is greyed while the save holds no supplies")
	check_eq(item.tooltip_text, CommandMenu.NO_ITEMS_TIP, "and says where they come from")
	Supplies.add(Game.state, _def(&"item_rift_bomb"), 2)
	Supplies.add(Game.state, _def(&"item_shield_cell"), 1)
	menu.call("_open_for", menu.unit_id)
	item = _button(menu, "ITEM")
	check(not item.disabled, "with supplies it is live")
	item.pressed.emit()
	check_eq(menu.mode, CommandMenu.Mode.ITEMS, "ITEM opens the list")
	check(_button(menu, "RIFT BOMB x2") != null and _button(menu, "SHIELD CELL x1") != null, "each held item with its count")
	check(_button(menu, "MEDKIT") == null, "and nothing the save does not hold")
	_button(menu, "BACK").pressed.emit()
	check_eq(menu.mode, CommandMenu.Mode.MENU, "BACK returns to the commands")
	_button(menu, "ITEM").pressed.emit()
	_button(menu, "SHIELD CELL").pressed.emit()
	check_eq(menu.mode, CommandMenu.Mode.TARGET, "an item for an ally asks which ally")
	var targets: PackedInt32Array = menu.get("_targets")
	check(targets.size() == 2 and targets[0] < balance.party_size, "the cursor walks the squad")
	_button(menu, "BACK").pressed.emit()
	_button(menu, "ITEM").pressed.emit()
	var unit := menu.unit_id
	_button(menu, "RIFT BOMB").pressed.emit()
	check_eq(Supplies.count(Game.state, &"item_rift_bomb"), 1, "a bomb needs no target: it is used at once and one is taken")
	check(menu.unit_id != unit or menu.mode == CommandMenu.Mode.IDLE, "and the unit's turn is over")
	var log_view: BattleLog = view.get_node("LogPanel/BattleLog")
	check(log_view.get_parsed_text().contains("uses Rift Bomb"), "the log narrates the item")
	_close_view(view)


func test_the_supplies_panel_shows_stock_and_sells_on_every_layout() -> void:
	var view := _open_view()
	var gear: OverlayPanel = view.get_node("Overlays/Gear")
	gear.open()
	await _frames()
	var open_button: Button = gear.call("supplies_button")
	check(open_button != null and open_button.is_visible_in_tree(), "the Gear screen has a SUPPLIES button")
	open_button.pressed.emit()
	var panel: SuppliesView = gear.call("supplies_panel")
	await _frames()
	check(panel.visible, "it opens the Supplies panel")
	var medkit := _def(&"item_medkit")
	var buy := panel.buy_button(medkit.id)
	var price := Supplies.price(Game.state, medkit)
	check(buy.text.contains(UiFormat.short_text(price)), "the button states the price (%s)" % buy.text)
	var gold := Game.state.gold
	buy.pressed.emit()
	buy.pressed.emit()
	check_eq(Supplies.count(Game.state, medkit.id), 1, "a double press buys one")
	check_eq(Game.state.gold, gold - price, "for one price")
	Game.state.gold = 0
	panel.refresh_light()
	check(buy.disabled and buy.tooltip_text.contains("more gold"), "without the gold the button is greyed and says how much is missing")
	Game.state.gold = 1_000_000
	Game.state.supplies[medkit.id] = medkit.stack_max
	panel.refresh_light()
	check(buy.disabled and buy.text == SuppliesView.FULL_TEXT, "a full stack reads FULL")
	for css: Vector2 in PHONES:
		Layout.simulate(css, true)
		await _frames(4)
		var where := "%dx%d" % [int(css.x), int(css.y)]
		var safe := Layout.safe_rect()
		check(safe.grow(1.0).encloses(panel.frame().get_global_rect()), "%s: the panel is inside the safe area" % where)
		for def: ConsumableDef in catalog.consumables:
			var b := panel.buy_button(def.id)
			check(b.size.y >= Layout.touch_min() - 1.0 and b.size.x >= Layout.touch_min() - 1.0, "%s: BUY %s is thumb-sized" % [where, def.id])
			check(b.get_global_rect().position.x >= safe.position.x - 1.0 and b.get_global_rect().end.x <= safe.end.x + 1.0, "%s: BUY %s is not off the side" % [where, def.id])
		Layout.reset()
		await _frames(2)
	panel.close()
	gear.close()
	_close_view(view)
