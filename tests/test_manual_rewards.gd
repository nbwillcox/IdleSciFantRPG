extends "res://tests/test_case.gd"
## Manual command's Swap, its modest bonus, and its achievements (ARCHITECTURE.md section 21,
## change 72).

const STAGE: int = 21
const BOSS_STAGE: int = 20


## A run of six level-30 units (four fielded, two in reserve) at `stage`, in manual command,
## run until a unit waits.
func _loop(stage: int = STAGE, seed_number: int = 4) -> StageLoop:
	var state := make_state(first_ids(6), 30, stage, seed_number)
	var loop := StageLoop.new(balance, catalog, state)
	loop.set_manual(true)
	_until_ready(loop)
	return loop


func _until_ready(loop: StageLoop) -> void:
	var guard := 0
	while not (loop.phase == StageLoop.Phase.BATTLE and loop.battle.is_waiting()) and guard < 4000:
		loop.tick()
		guard += 1


func _kinds(loop: StageLoop) -> Array[StringName]:
	var out: Array[StringName] = []
	for ev: Dictionary in loop.outbox:
		out.append(ev[BattleEvent.KEY_KIND])
	return out


func test_swap_brings_a_reserve_in_for_the_turn_and_keeps_the_change() -> void:
	var loop := _loop()
	var state := loop.state
	var slot := loop.battle.ready[0].id
	var leaving := state.party[slot]
	var reserve := 5
	check(not state.party.has(reserve), "unit 5 starts in the reserve")
	check_eq(loop.command(slot, Battle.Command.SWAP, state.party[(slot + 1) % 4]), Battle.Refusal.BAD_TARGET, "a unit already fielded cannot be swapped in")
	check_eq(loop.command(slot, Battle.Command.SWAP, 99), Battle.Refusal.BAD_TARGET, "nor one that does not exist")
	check(loop.battle.is_waiting(), "a refused swap spends nothing")
	loop.outbox.clear()
	check_eq(loop.command(slot, Battle.Command.SWAP, reserve), Battle.Refusal.OK, "a reserve unit swaps in")
	check_eq(state.party[slot], reserve, "the squad now fields it in that slot")
	check(not state.party.has(leaving), "and the other went to the reserve")
	var fielded: Combatant = null
	for c: Combatant in loop.battle.combatants:
		if c.id == slot:
			fielded = c
	check_eq(fielded.def_id, state.roster[reserve].def_id, "the fighter in the slot is the newcomer")
	check_eq(fielded.atb, 0, "its gauge starts empty: the swap was the turn")
	check(fielded.is_alive() and fielded.hp == fielded.max_hp, "it arrives at full health")
	check(_kinds(loop).has(BattleEvent.SPAWN), "a spawn event shows it")
	check(not loop.battle.ready.has(fielded), "and nobody waits in that slot")
	_until_ready(loop)
	check(loop.battle.is_waiting(), "the fight goes on")
	var again := StageLoop.new(balance, catalog, GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict()))))
	check_eq(again.state.party[slot], reserve, "the new squad is what the save holds")
	var plain := StageLoop.new(balance, catalog, make_state(first_ids(6), 30, STAGE, 4))
	check_eq(plain.command(0, Battle.Command.SWAP, 5), Battle.Refusal.NOT_READY, "AUTO has no swap: nobody waits for a command")


func test_manual_pays_a_modest_bonus_and_auto_pays_as_before() -> void:
	var b := balance
	check(b.manual_gold_pct > 0 and b.manual_gold_pct <= 25 and b.manual_xp_pct > 0 and b.manual_xp_pct <= 25, "the bonus is real and modest")
	var totals: Array[Array] = []
	for manual: bool in [false, true]:
		var state := make_state(first_ids(4), 60, 5, 7)
		var loop := StageLoop.new(b, catalog, state)
		loop.set_manual(manual)
		var gold := 0
		var xp := 0
		var guard := 0
		while loop.phase == StageLoop.Phase.BATTLE and guard < 4000:
			guard += 1
			loop.tick()
			while loop.phase == StageLoop.Phase.BATTLE and loop.battle.is_waiting():
				loop.command(loop.battle.ready[0].id, Battle.Command.AUTO)
		for ev: Dictionary in loop.outbox:
			if ev[BattleEvent.KEY_KIND] == BattleEvent.XP and int(ev[BattleEvent.KEY_DST]) == 0:
				xp = int(ev[BattleEvent.KEY_VALUE])
		gold = state.gold
		totals.append([gold, xp, int(state.records.get(Records.KILLS, 0))])
	check_eq(totals[1][2], totals[0][2], "the same battle either way: the same kills")
	check(totals[1][0] > totals[0][0] and totals[1][0] <= IntMath.apply_pct(totals[0][0], IntMath.PERCENT + b.manual_gold_pct) + totals[0][2],
		"manual pays about %d%% more gold (%d against %d)" % [b.manual_gold_pct, totals[1][0], totals[0][0]])
	check(totals[1][1] > totals[0][1] and totals[1][1] <= IntMath.apply_pct(totals[0][1], IntMath.PERCENT + b.manual_xp_pct) + 1,
		"and about %d%% more XP (%d against %d)" % [b.manual_xp_pct, totals[1][1], totals[0][1]])
	var bad := balance_copy()
	bad.manual_gold_pct = -1
	check(not bad.validate().is_empty(), "a negative bonus is refused")


func test_the_boss_tier_bonus_lifts_a_drop_without_moving_the_loot_stream() -> void:
	var b := balance
	var top := catalog.rarities.size()
	var lifted := 0
	var same_stream := true
	var artifacts_made := 0
	for seed_number: int in 60:
		var plain_state := make_state(first_ids(1), 30, BOSS_STAGE, seed_number)
		var manual_state := make_state(first_ids(1), 30, BOSS_STAGE, seed_number)
		var plain := LootRoller.roll_drop(plain_state, BOSS_STAGE, true, catalog, b)
		var bonus := LootRoller.roll_drop(manual_state, BOSS_STAGE, true, catalog, b, false, b.manual_boss_tier_bonus)
		same_stream = same_stream and JSON.stringify(plain_state.rng.to_dict()) == JSON.stringify(manual_state.rng.to_dict())
		if plain == null:
			check(bonus == null, "a drop that did not land still does not (seed %d)" % seed_number)
			continue
		var expected := plain.tier if plain.tier >= top - 1 else mini(plain.tier + b.manual_boss_tier_bonus, top - 1)
		check_eq(bonus.tier, expected, "seed %d: tier %d becomes %d" % [seed_number, plain.tier, expected])
		lifted += int(bonus.tier > plain.tier)
		artifacts_made += int(bonus.tier == top and plain.tier < top)
		check_eq(bonus.def_id, plain.def_id, "the same base drops")
	check(lifted > 0, "some drops are lifted a tier")
	check_eq(artifacts_made, 0, "the bonus never makes an artifact")
	check(same_stream, "the loot stream draws what it always did")


func test_manual_boss_wins_are_counted_and_earn_their_achievements() -> void:
	var loop := _loop(BOSS_STAGE, 6)
	var state := loop.state
	for unit: Unit in state.roster:
		unit.level = 200
	loop.restart_battle()
	loop.set_manual(true)
	var guard := 0
	while state.stage.stage == BOSS_STAGE and guard < 6000:
		guard += 1
		loop.tick()
		while loop.phase == StageLoop.Phase.BATTLE and loop.battle.is_waiting():
			loop.command(loop.battle.ready[0].id, Battle.Command.AUTO)
	check_eq(state.stage.stage, BOSS_STAGE + 1, "the boss fell in manual command")
	check_eq(int(state.records.get(Records.MANUAL_BOSSES, 0)), 1, "and was counted as a manual boss win")
	check_eq(int(state.records.get(Records.MANUAL_SUPERS, 0)), 0, "not as a super")
	var boss_def := catalog.find_achievement(&"manual_boss")
	var super_def := catalog.find_achievement(&"manual_super")
	check(boss_def != null and super_def != null, "both manual achievements are data")
	check(Achievements.is_met(state, boss_def, balance), "a manual boss win meets By Your Hand")
	check(not Achievements.is_met(state, super_def, balance), "but not the super boss one")
	state.records[Records.MANUAL_SUPERS] = 1
	check(Achievements.is_met(state, super_def, balance), "a manual super boss win meets it")
	var auto_state := make_state(first_ids(4), 200, BOSS_STAGE, 6)
	var auto := StageLoop.new(balance, catalog, auto_state)
	for _n: int in 6000:
		auto.tick()
	check(int(auto_state.records.get(Records.BOSSES, 0)) > 0, "AUTO beats bosses too")
	check_eq(int(auto_state.records.get(Records.MANUAL_BOSSES, 0)), 0, "but earns no manual credit")
	check(not Achievements.is_met(auto_state, boss_def, balance), "and no manual achievement")


const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const PHONES: Array[Vector2] = [Vector2(360, 640), Vector2(390, 844), Vector2(844, 390)]


func test_the_command_window_swaps_and_fits_with_every_command_showing() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var saved_state: GameState = Game.state
	var saved_loop: StageLoop = Game.loop
	ActivePlay.reset()
	UiNav.reset()
	Game.state = make_state(first_ids(6), 30, STAGE, 4)
	Supplies.add(Game.state, catalog.find_consumable(&"item_medkit"), 2)
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	tree.root.add_child(view)
	Game.stop()
	Game.call("_flush")
	var menu: CommandMenu = view.call("command_menu")
	(view.get_node("TopBar/MenuBar/ManualButton") as Button).pressed.emit()
	_until_ready(Game.loop)
	Game.call("_flush")
	var swap: Button = null
	for node: Node in menu.find_children("*", "Button", true, false):
		if (node as Button).text == "SWAP" and (node as Button).is_visible_in_tree():
			swap = node
	check(swap != null, "with units in reserve the window offers SWAP")
	for css: Vector2 in PHONES:
		Layout.simulate(css, true)
		for _i: int in 4:
			await tree.process_frame
		var safe := Layout.safe_rect()
		for node: Node in menu.find_children("*", "Button", true, false):
			var b := node as Button
			if b.is_visible_in_tree():
				check(safe.grow(1.0).encloses(b.get_global_rect()), "%dx%d: %s is on the screen" % [int(css.x), int(css.y), b.text])
		Layout.reset()
		for _i: int in 2:
			await tree.process_frame
	var slot := menu.unit_id
	swap.pressed.emit()
	check_eq(menu.mode, CommandMenu.Mode.ITEMS, "SWAP lists the reserve")
	var picks: Array[Button] = []
	for node: Node in menu.find_children("*", "Button", true, false):
		if (node as Button).is_visible_in_tree() and (node as Button).text.contains(" LV "):
			picks.append(node)
	check_eq(picks.size(), 2, "both reserve units, with their levels")
	var incoming := catalog.find_unit(Game.state.roster[4].def_id).display_name
	picks[0].pressed.emit()
	check_eq(Game.state.party[slot], 4, "choosing one fields it")
	var slots: Array = view.call("party_slots")
	check_eq((slots[slot] as UnitSlotView).display_name, incoming, "and the field shows the newcomer in that slot")
	var log_view: BattleLog = view.get_node("LogPanel/BattleLog")
	check(log_view.get_parsed_text().contains("falls back to the reserve"), "the log says who left")
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	Game.state = saved_state
	Game.loop = saved_loop
	UiNav.reset()
	ActivePlay.reset()
	Layout.reset()
