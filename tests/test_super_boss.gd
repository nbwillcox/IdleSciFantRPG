extends "res://tests/test_case.gd"
## Super bosses: every super_boss_every stages a super boss (its own shuffled roster) stands
## alone on the boss stage, far tougher than a boss, paying super gold, XP, and several
## high-tier drops; it towers over the field, weighs on it, plays its own theme, and falls in
## the long defeat sequence.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const STEP: float = 0.05


func _supers() -> Array[EnemyDef]:
	return catalog.super_boss_enemies()


func test_roster_is_separate_and_painted() -> void:
	var supers := _supers()
	check_eq(supers.size(), 9, "nine super bosses")
	for def: EnemyDef in supers:
		check(def.is_boss and def.is_super, "%s is a super boss" % def.id)
		check(def.sprite != null, "%s has art" % def.id)
		check(not catalog.boss_enemies().has(def), "%s never guards an ordinary boss stage" % def.id)
	check_eq(balance.super_boss_every % balance.boss_every, 0, "super stages are boss stages")
	check(balance.validate().is_empty(), "balance still validates")


func test_super_stages_field_one_super_boss_without_repeats() -> void:
	var seen: Array[StringName] = []
	for lap: int in _supers().size():
		var stage := (lap + 1) * balance.super_boss_every
		var spawned := StageSpawner.spawn(stage, catalog, RngStreams.new(5), balance, 0)
		check_eq(spawned.size(), 1, "the super boss stands alone at stage %d" % stage)
		check(spawned[0].is_super and spawned[0].is_boss, "stage %d is a super boss" % stage)
		check(not seen.has(spawned[0].def_id), "%s not repeated within a lap" % spawned[0].def_id)
		seen.append(spawned[0].def_id)
	var boss := StageSpawner.spawn(balance.super_boss_every + balance.boss_every, catalog, RngStreams.new(5), balance, 0)
	check(boss[0].is_boss and not boss[0].is_super, "the next boss stage is an ordinary boss")
	var firsts := {}
	for seed_number: int in 20:
		firsts[StageSpawner.spawn(balance.super_boss_every, catalog, RngStreams.new(seed_number), balance, 0)[0].def_id] = true
	check(firsts.size() >= 4, "runs meet different first super bosses (%d)" % firsts.size())


func test_super_bosses_hit_harder_and_last_longer() -> void:
	var stage := balance.super_boss_every
	var boss_def := catalog.boss_enemies()[0]
	var super_def := _supers()[0]
	var boss := CombatantFactory.from_enemy(0, boss_def, stage, balance)
	var titan := CombatantFactory.from_enemy(0, super_def, stage, balance)
	var hp_ratio := float(EnemyScaling.hp(stage, super_def, balance)) / EnemyScaling.hp(stage, boss_def, balance) * boss_def.hp_pct / super_def.hp_pct
	check(absf(hp_ratio - balance.super_hp_pct / 100.0) < 0.05, "super HP multiplier applies (%.2f)" % hp_ratio)
	check(titan.power > boss.power, "it hits harder (%d vs %d)" % [titan.power, boss.power])
	check(titan.max_hp >= boss.max_hp * 2, "it lasts far longer (%d vs %d)" % [titan.max_hp, boss.max_hp])
	check(Economy.gold_per_kill(stage, 0, true, balance, true) > Economy.gold_per_kill(stage, 0, true, balance) * 5, "glorious gold")
	check(Progression.victory_xp(stage, true, balance, true) > Progression.victory_xp(stage, true, balance) * 2, "and XP")


func test_super_loot_is_plentiful_and_high_tier() -> void:
	for seed_number: int in 30:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_number
		var tier := LootRoller.roll_super_tier(0, catalog, rng, balance)
		check(tier >= balance.super_min_tier, "drop tier %d at least %d" % [tier, balance.super_min_tier])
	var state := make_state(first_ids(1), 1, balance.super_boss_every, 3)
	var drops := 0
	for _i: int in balance.super_drops:
		if LootRoller.roll_drop(state, balance.super_boss_every, true, catalog, balance, true) != null:
			drops += 1
	check_eq(drops, balance.super_drops, "a super boss always drops every piece")


func test_a_won_super_battle_pays_everything() -> void:
	var state := make_state(first_ids(4), 600, balance.super_boss_every, 9)
	var loop := StageLoop.new(balance, catalog, state)
	check(loop.battle.is_super, "stage %d is a super battle" % balance.super_boss_every)
	var start: Dictionary = loop.battle.events[0]
	check(BattleEvent.has_flag(start, BattleEvent.FLAG_SUPER) and BattleEvent.has_flag(start, BattleEvent.FLAG_BOSS), "the start carries BOSS and SUPER")
	var drops := 0
	var super_gold := false
	var guard := 0
	while loop.phase == StageLoop.Phase.BATTLE and guard < 200000:
		loop.tick()
		guard += 1
		for ev: Dictionary in loop.outbox:
			if ev[BattleEvent.KEY_KIND] == BattleEvent.DROP:
				drops += 1
			if ev[BattleEvent.KEY_KIND] == BattleEvent.GOLD and BattleEvent.has_flag(ev, BattleEvent.FLAG_SUPER):
				super_gold = true
		loop.outbox.clear()
	check_eq(loop.battle.outcome, Battle.Outcome.VICTORY, "a level-600 squad wins")
	check(super_gold, "the kill pays super gold")
	check_eq(drops, balance.super_drops, "the win drops %d pieces" % balance.super_drops)


func _open() -> Control:
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	Game.stop()
	Game.release_hold()
	return view


func _close(view: Control) -> void:
	Game.stop()
	Game.release_hold()
	view.get_parent().remove_child(view)
	view.free()


func _emit(kind: StringName, src: int, dst: int, value: int, flags: int, def_id: StringName = &"") -> void:
	var ev := BattleEvent.make(kind, 0, src, dst, value, flags)
	if def_id != &"":
		ev[BattleEvent.KEY_DEF] = def_id
	Events.sim_event.emit(ev)


func _run(fx: BossDefeatFx, seconds: float) -> void:
	var t := 0.0
	while t < seconds - 0.0001:
		fx._process(STEP)
		t += STEP


func test_super_boss_towers_weighs_and_falls_long() -> void:
	Settings.set_value(Settings.REDUCE_MOTION, false)
	var view := _open()
	var slot: UnitSlotView = view.call("enemy_slots")[0]
	var presence: SuperPresence = view.get_node("SuperPresence")
	var fx: BossDefeatFx = view.get_node("BossDefeatFx")
	var boss_flags := BattleEvent.FLAG_ENEMY | BattleEvent.FLAG_BOSS
	var super_flags := boss_flags | BattleEvent.FLAG_SUPER
	Events.env_changed.emit(&"neon_harbor", DefEnums.TimeOfDay.DAY, DefEnums.Weather.CLEAR)
	_emit(BattleEvent.BATTLE_START, BattleEvent.NONE, BattleEvent.NONE, 90, BattleEvent.FLAG_BOSS)
	_emit(BattleEvent.SPAWN, 0, 0, 500, 0, &"juno_starshot")
	_emit(BattleEvent.SPAWN, balance.party_size, 0, 5000, boss_flags, &"null_warden")
	var boss_size := slot.sprite.art_rect().size
	check_eq(presence.level(), 0.0, "an ordinary boss brings no super presence")
	var super_id: StringName = _supers()[0].id
	_emit(BattleEvent.BATTLE_START, BattleEvent.NONE, BattleEvent.NONE, 100, BattleEvent.FLAG_BOSS | BattleEvent.FLAG_SUPER)
	check_eq(Audio.current_family, &"superboss", "the super boss has its own theme")
	_emit(BattleEvent.SPAWN, 0, 0, 500, 0, &"juno_starshot")
	_emit(BattleEvent.SPAWN, balance.party_size, 0, 50000, super_flags, super_id)
	check(slot.sprite.is_super, "the sprite knows it is a super boss")
	var super_size := slot.sprite.art_rect().size
	check(super_size.y > boss_size.y * 1.15 or super_size.x > boss_size.x * 1.15, "it towers over a boss (%s vs %s)" % [super_size, boss_size])
	var card: BossCard = view.get_node("BossCard")
	check(card.warning_text().contains("SUPER BOSS"), "the card warns of a super boss")
	check(Game.hold_left() >= balance.super_entrance_ms / 1000.0 - 0.05, "its arrival holds the fight longer")
	presence._process(2.0)
	check(presence.level() > 0.9, "its presence darkens the field")
	_emit(BattleEvent.HIT, balance.party_size, 0, 120, BattleEvent.FLAG_ENEMY)
	check(presence.impact_level() > 0.0, "its blows land with a pulse")
	_emit(BattleEvent.KO, 0, balance.party_size, 0, super_flags)
	check(fx.is_super(), "it falls in the super sequence")
	check(fx.time_left() > BossDefeatFx.duration() + 3.0, "a much longer fall (%.1f s)" % fx.time_left())
	var cues: Array[StringName] = []
	fx.cue.connect(func(n: StringName) -> void: cues.append(n))
	_run(fx, BossDefeatFx.SUPER_FINAL_AT_S + 0.1)
	check(fx.active_explosions() >= BossDefeatFx.SUPER_FINAL_BLASTS, "a huge final blast")
	_run(fx, BossDefeatFx.SUPER_SECOND_AT_S - BossDefeatFx.SUPER_FINAL_AT_S)
	check_eq(cues.count(&"boss_explode"), 2, "then a second blast")
	_run(fx, BossDefeatFx.SUPER_END_S - BossDefeatFx.SUPER_SECOND_AT_S + STEP)
	check(not fx.is_playing(), "the sequence ends")
	presence._process(2.0)
	check_eq(presence.level(), 0.0, "and the presence lifts")
	_close(view)


func test_super_boss_fits_a_phone_and_the_desktop() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for css: Vector2 in [Vector2.ZERO, Vector2(390, 844), Vector2(844, 390)]:
		if css != Vector2.ZERO:
			Layout.simulate(css)
		var view := _open()
		await tree.process_frame
		await tree.process_frame
		_emit(BattleEvent.BATTLE_START, BattleEvent.NONE, BattleEvent.NONE, 100, BattleEvent.FLAG_BOSS | BattleEvent.FLAG_SUPER)
		_emit(BattleEvent.SPAWN, 0, 0, 500, 0, &"juno_starshot")
		_emit(BattleEvent.SPAWN, balance.party_size, 0, 50000, BattleEvent.FLAG_ENEMY | BattleEvent.FLAG_BOSS | BattleEvent.FLAG_SUPER, _supers()[0].id)
		await tree.process_frame
		var slot: UnitSlotView = view.call("enemy_slots")[0]
		var art := slot.sprite.get_global_transform() * slot.sprite.art_rect()
		var screen := view.get_viewport_rect()
		check(screen.encloses(art), "%s: the super boss stays on screen (%s in %s)" % [css, art, screen])
		check(art.position.y >= screen.size.y * 0.05, "%s: its head clears the top edge (%.0f px)" % [css, art.position.y])
		_close(view)
		Layout.reset()
		await tree.process_frame
