extends "res://tests/test_case.gd"
## The battle scene builds, reacts to sim events only, and runs live battles without errors.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const TICK_DELTA: float = 0.1


func _open() -> Control:
	var scene: PackedScene = load(BATTLE_SCENE)
	var view: Control = scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	return view


func _close(view: Control) -> void:
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()


func _emit(kind: StringName, src: int, dst: int, value: int, flags: int, def_id: StringName = &"") -> void:
	var ev := BattleEvent.make(kind, 0, src, dst, value, flags)
	if def_id != &"":
		ev[BattleEvent.KEY_DEF] = def_id
	Events.sim_event.emit(ev)


func test_layout_has_four_party_and_five_enemy_slots() -> void:
	var view := _open()
	check_eq(view.call("party_slots").size(), balance.party_size + CombatantFactory.EXTRA_PARTY_SLOTS, "party slots (the fifth is the Fifth Seat's)")
	check_eq(view.call("enemy_slots").size(), balance.enemy_count_max, "enemy slots")
	var numbers: DamageNumberPool = view.get_node("DamageNumbers")
	check_eq(numbers.pool_size(), balance.damage_number_pool, "damage number pool")
	var speed: SpeedBar = view.get_node("TopBar/MenuBar/SpeedBar")
	check_eq(speed.get_child_count(), balance.speed_options.size(), "speed buttons")
	_close(view)


func test_regroup_chip_counts_regroup_fights() -> void:
	var view := _open()
	Game.stop()
	var chip: Label = view.get_node("TopBar/RegroupLabel")
	var start := BattleEvent.make(BattleEvent.BATTLE_START, 0, BattleEvent.NONE, BattleEvent.NONE, 17, BattleEvent.FLAG_REGROUP)
	start[BattleEvent.KEY_REGROUP] = 2
	Events.sim_event.emit(start)
	check(chip.visible, "regroup chip shown")
	check_eq(chip.text, "REGROUP 2/%d" % balance.regroup_victories, "chip counts the fight")
	check_eq((view.get_node("TopBar/StageLabel") as Label).text, "STAGE 17", "stage label")
	_emit(BattleEvent.BATTLE_START, BattleEvent.NONE, BattleEvent.NONE, 18, 0)
	check(not chip.visible, "chip hidden once the party pushes on")
	_emit(BattleEvent.BATTLE_START, BattleEvent.NONE, BattleEvent.NONE, 20, BattleEvent.FLAG_BOSS)
	check(not chip.visible, "chip hidden on a boss stage")
	_close(view)


func test_view_follows_events() -> void:
	var view := _open()
	Game.stop()
	var enemy_id: int = balance.party_size
	_emit(BattleEvent.BATTLE_START, BattleEvent.NONE, BattleEvent.NONE, 10, BattleEvent.FLAG_BOSS)
	_emit(BattleEvent.SPAWN, 0, 0, 80, 0, &"orin_coilheart")
	_emit(BattleEvent.SPAWN, enemy_id, 0, 50, BattleEvent.FLAG_ENEMY | BattleEvent.FLAG_BOSS, &"null_warden")
	var party_slot: UnitSlotView = view.call("party_slots")[0]
	var enemy_slot: UnitSlotView = view.call("enemy_slots")[0]
	var other_enemy: UnitSlotView = view.call("enemy_slots")[1]
	check_eq(party_slot.display_name, "Orin Coilheart", "party name from def")
	check_eq(enemy_slot.display_name, "Null Warden", "enemy name from def")
	check(enemy_slot.visible and not other_enemy.visible, "only spawned enemy slots show")
	check((view.get_node("TopBar/BossLabel") as Label).visible, "boss tag shown")
	check_eq((view.get_node("TopBar/StageLabel") as Label).text, "STAGE 10", "stage label")
	_emit(BattleEvent.HIT, 0, enemy_id, 30, 0)
	check_eq(enemy_slot.hp, 20, "hp drops by event value")
	var numbers: DamageNumberPool = view.get_node("DamageNumbers")
	check_eq(numbers.active_count(), 1, "one floating number")
	_emit(BattleEvent.HIT, 0, enemy_id, 30, 0)
	_emit(BattleEvent.KO, 0, enemy_id, 0, BattleEvent.FLAG_ENEMY)
	check_eq(enemy_slot.hp, 0, "hp floors at 0")
	check(enemy_slot.sprite.knocked_out, "KO shown")
	var log: BattleLog = view.get_node("LogPanel/BattleLog")
	check(log.get_parsed_text().contains("Null Warden is down."), "log shows KO")
	check_eq(log.line_count(), balance.log_lines, "log keeps four lines")
	_close(view)


func test_gear_panel_opens_and_lists() -> void:
	var view := _open()
	var rng := RandomNumberGenerator.new()
	Game.state.inventory.items.append(LootRoller.make_item(catalog.find_gear(&"arc_blade"), catalog.rarity(6), 40, 9001, rng, balance))
	var panel: OverlayPanel = view.get_node("Overlays/Gear")
	(view.get_node("TopBar/MenuBar/GearButton") as Button).pressed.emit()
	check(panel.visible, "gear panel opens")
	check(panel.body.get_child_count() > 0, "panel built")
	Game.equip(0, 9001)
	check_eq(Game.state.roster[0].gear[DefEnums.GearSlot.WEAPON].uid, 9001, "equip command applied")
	panel.close()
	check(not panel.visible, "gear panel closes")
	_close(view)


func test_live_battles_at_each_speed() -> void:
	var view := _open()
	var ascensions := Game.state.ascension.count
	var last := balance.speed_options.size() - 1
	Game.state.ascension.count = SpeedRules.unlock_at(last, balance)
	for index: int in balance.speed_options.size():
		check(Game.set_speed(index), "speed %d can be picked once unlocked" % index)
		for _i: int in 400:
			Game._process(TICK_DELTA)
	check(Game.loop.total_ticks > 0, "loop advanced")
	var party_slot: UnitSlotView = view.call("party_slots")[0]
	check(party_slot.combatant_id == 0 or Game.loop.phase == StageLoop.Phase.INTERMISSION, "party slot 0 occupied in battle")
	check_eq(Game.speed_multiplier(), balance.speed_options[last], "last speed selected")
	Game.state.ascension.count = ascensions
	Game.set_speed(0)
	_close(view)


func test_field_is_centered_and_numbers_stay_below_top_bar() -> void:
	var view := _open()
	var field: Control = view.get_node("Field")
	check_eq(field.size, Vector2(1920, 1080), "field keeps the 1920x1080 design box")
	check_eq(field.anchor_left, 0.5, "field anchored to the center")
	var numbers: DamageNumberPool = view.get_node("DamageNumbers")
	var top_bar: Control = view.get_node("TopBar")
	check_eq(numbers.min_y, top_bar.size.y, "numbers clamp to the top bar")
	numbers.spawn("99", Vector2(500, 0), Palette.MAGENTA)
	for _i: int in 30:
		numbers._process(TICK_DELTA * 0.5)
		for label: Node in numbers.get_children():
			if (label as Label).visible:
				check((label as Label).position.y >= numbers.min_y, "number stays below the top bar")
	check(not (view.get_node("SoundHint") as Label).visible, "no sound hint off the web")
	_close(view)
