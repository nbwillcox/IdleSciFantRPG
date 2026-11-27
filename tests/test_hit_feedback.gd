extends "res://tests/test_case.gd"
## Hit feedback (ARCHITECTURE.md section 12): sparks shaped by the attacker's channel, falls,
## skill and status effects, enemies warping in, popping damage numbers, the boss intro card,
## and the opt-in battlefield shake on heavy hits.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const LONG_DELTA: float = 1.0


func _open() -> Control:
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	Game.stop()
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


## A battle with a ranged, a melee, and a caster unit against `enemy` (id party_size).
func _battle(stage: int, enemy: StringName, enemy_flags: int) -> void:
	var boss := enemy_flags & BattleEvent.FLAG_BOSS
	_emit(BattleEvent.BATTLE_START, BattleEvent.NONE, BattleEvent.NONE, stage, boss)
	_emit(BattleEvent.SPAWN, 0, 0, 500, 0, &"juno_starshot")
	_emit(BattleEvent.SPAWN, 1, 1, 500, 0, &"brask_ironvane")
	_emit(BattleEvent.SPAWN, 2, 2, 500, 0, &"lyra_prismcore")
	_emit(BattleEvent.SPAWN, balance.party_size, 0, 5000, BattleEvent.FLAG_ENEMY | enemy_flags, enemy)


func test_sparks_follow_the_attacker() -> void:
	var view := _open()
	var sparks: HitSparkPool = view.get_node("HitSparks")
	check_eq(sparks.pool_size(), balance.hit_spark_pool, "spark pool size")
	check(sparks.get_index() < view.get_node("DamageNumbers").get_index(), "numbers draw over sparks")
	var foe: int = balance.party_size
	_battle(3, &"scrap_drone", 0)
	var cases: Array[Array] = [[0, foe, HitSparkPool.Kind.SHOT], [1, foe, HitSparkPool.Kind.SLASH],
		[2, foe, HitSparkPool.Kind.SPELL], [foe, 0, HitSparkPool.Kind.SHOT]]
	for c: Array in cases:
		_emit(BattleEvent.HIT, c[0], c[1], 1, 0)
		check_eq(sparks.last_kind(), c[2], "attacker %d sparks kind %d" % [c[0], c[2]])
	check_eq(sparks.active_count(), cases.size(), "one spark per hit")
	_emit(BattleEvent.ABSORB, 0, foe, 3, 0)
	check_eq(sparks.last_kind(), HitSparkPool.Kind.GUARD, "a shield soak flashes a hexagon")
	sparks._process(LONG_DELTA)
	check_eq(sparks.active_count(), 0, "sparks fade out")
	for _i: int in sparks.pool_size() + 5:
		_emit(BattleEvent.HIT, 0, foe, 1, 0)
	check_eq(sparks.active_count(), sparks.pool_size(), "a full pool reuses the oldest spark")
	sparks._process(LONG_DELTA)
	_emit(BattleEvent.KO, 0, foe, 0, BattleEvent.FLAG_ENEMY)
	check_eq(sparks.last_kind(), HitSparkPool.Kind.KO, "a fall bursts")
	_battle(10, &"null_warden", BattleEvent.FLAG_BOSS)
	_emit(BattleEvent.HIT, foe, 1, 1, 0)
	check_eq(sparks.last_kind(), HitSparkPool.Kind.SLAM, "a boss slams")
	var before := sparks.active_count()
	_emit(BattleEvent.KO, 0, foe, 0, BattleEvent.FLAG_ENEMY | BattleEvent.FLAG_BOSS)
	check_eq(sparks.active_count(), before, "a boss's fall is the defeat sequence's, not a burst")
	_battle(11, &"rift_hound", 0)
	_close(view)


func test_effects_scale_with_the_target() -> void:
	var view := _open()
	var foe: int = balance.party_size
	_battle(9, &"rift_hound", 0)
	var regular: float = view.call("_fx_size", view.call("enemy_slots")[0])
	_battle(10, &"null_warden", BattleEvent.FLAG_BOSS)
	var boss: float = view.call("_fx_size", view.call("enemy_slots")[0])
	check(boss > regular, "sparks on a boss are bigger (%.2f vs %.2f)" % [boss, regular])
	check(boss <= 1.5 and regular >= 0.7, "and stay within bounds")
	_emit(BattleEvent.HIT, 0, foe, 1, 0)
	_close(view)


func test_skills_and_status_have_effects() -> void:
	var view := _open()
	var fx: SkillFxPool = view.get_node("SkillFx")
	check(fx.get_index() < view.get_node("HitSparks").get_index(), "hit sparks draw over skill effects")
	check_eq(fx.mouse_filter, Control.MOUSE_FILTER_IGNORE, "effects never block clicks")
	var foe: int = balance.party_size
	_battle(3, &"hex_turret", 0)
	var cases: Array[Array] = [
		[BattleEvent.SKILL, 1, BattleEvent.NONE, &"cleave", SkillFxPool.Kind.CAST, "a skill lights a sigil"],
		[BattleEvent.HEAL, 2, 0, &"", SkillFxPool.Kind.HEAL, "a heal blooms"],
		[BattleEvent.SHIELD, 1, 1, &"", SkillFxPool.Kind.SHIELD, "a shield goes up"],
		[BattleEvent.SKILL, foe, BattleEvent.NONE, &"overclock", SkillFxPool.Kind.ENRAGE, "an enrage flares"],
		[BattleEvent.GOLD, 0, foe, &"", SkillFxPool.Kind.COIN, "gold glints"],
		[BattleEvent.LEVEL_UP, 0, 0, &"", SkillFxPool.Kind.LEVEL_UP, "a level-up raises a pillar"],
	]
	for c: Array in cases:
		_emit(c[0], c[1], c[2], 10, 0, c[3])
		check_eq(fx.last_kind(), c[4], c[5])
	var summoned := BattleEvent.make(BattleEvent.SPAWN, 5, foe + 1, 1, 100, BattleEvent.FLAG_ENEMY)
	summoned[BattleEvent.KEY_DEF] = &"scrap_drone"
	Events.sim_event.emit(summoned)
	check_eq(fx.last_kind(), SkillFxPool.Kind.PORTAL, "a summoned enemy steps out of a portal")
	check_eq(fx.active_count(), cases.size() + 1, "one effect each")
	fx._process(LONG_DELTA * 2.0)
	check_eq(fx.active_count(), 0, "they all fade")
	_close(view)


func test_enemies_warp_in_and_fallen_units_fade() -> void:
	Settings.set_value(Settings.REDUCE_MOTION, false)
	var view := _open()
	var foe: int = balance.party_size
	_battle(3, &"rift_hound", 0)
	var enemy: UnitSlotView = view.call("enemy_slots")[0]
	var unit: UnitSlotView = view.call("party_slots")[1]
	check(enemy.sprite.is_materializing(), "an enemy warps in")
	check(not unit.sprite.is_materializing(), "the party is already there")
	enemy.sprite._process(LONG_DELTA)
	check(not enemy.sprite.is_materializing(), "the warp-in ends")
	check(not enemy.sprite.is_processing(), "and the sprite rests")
	_emit(BattleEvent.KO, 0, foe, 0, BattleEvent.FLAG_ENEMY)
	check(enemy.sprite.is_fading_out(), "a fallen enemy flashes and fades")
	enemy.sprite._process(LONG_DELTA)
	check(not enemy.sprite.is_fading_out() and enemy.sprite.knocked_out, "then stays a ghost")
	Settings.set_value(Settings.REDUCE_MOTION, true)
	_battle(4, &"rift_hound", 0)
	check(not enemy.sprite.is_materializing(), "reduce motion shows enemies at once")
	Settings.set_value(Settings.REDUCE_MOTION, false)
	_close(view)


func test_damage_numbers_pop() -> void:
	Settings.set_value(Settings.REDUCE_MOTION, false)
	var numbers := DamageNumberPool.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(numbers)
	numbers.setup(2, 1.0, 50.0)
	numbers.spawn("25", Vector2(100.0, 100.0), Palette.MAGENTA)
	var label: Label = numbers.get_child(0)
	check(label.scale.x > 1.2, "a number pops in large")
	numbers._process(0.3)
	check(is_equal_approx(label.scale.x, 1.0), "then settles")
	Settings.set_value(Settings.REDUCE_MOTION, true)
	numbers.spawn("25", Vector2(100.0, 100.0), Palette.MAGENTA)
	check(is_equal_approx((numbers.get_child(1) as Label).scale.x, 1.0), "reduce motion skips the pop")
	Settings.set_value(Settings.REDUCE_MOTION, false)
	numbers.get_parent().remove_child(numbers)
	numbers.free()


func test_boss_intro_card() -> void:
	var view := _open()
	var card: BossCard = view.get_node("BossCard")
	check(card.get_index() < view.get_node("Overlays").get_index(), "menus stay above the card")
	check_eq(card.mouse_filter, Control.MOUSE_FILTER_IGNORE, "the card never blocks clicks")
	_battle(9, &"scrap_drone", 0)
	check(not card.is_showing(), "no card for a regular stage")
	_battle(20, &"clockwork_colossus", BattleEvent.FLAG_BOSS)
	check(card.is_showing(), "a boss stage shows the card")
	check_eq(card.boss_name(), "CLOCKWORK COLOSSUS", "card names the boss")
	_battle(21, &"scrap_drone", 0)
	check(not card.is_showing(), "the next battle clears it")
	_close(view)


func test_screen_shake_is_opt_in() -> void:
	check_eq(Settings.defaults()[Settings.SCREEN_SHAKE], false, "heavy-hit shake is off by default")
	var view := _open()
	var field: Control = view.get_node("Field")
	var home := field.position
	var foe: int = balance.party_size
	_battle(10, &"null_warden", BattleEvent.FLAG_BOSS)
	_emit(BattleEvent.HIT, foe, 0, 1, 0)
	check(not view.call("is_shaking"), "no shake while the setting is off")
	Settings.set_value(Settings.SCREEN_SHAKE, true)
	_emit(BattleEvent.HIT, 0, foe, 1, 0)
	check(not view.call("is_shaking"), "party hits on a boss do not shake")
	_emit(BattleEvent.HIT, foe, 0, 1, 0)
	check(view.call("is_shaking"), "a boss blow shakes the field")
	view._process(0.01)
	check(field.position.distance_to(home) <= balance.screen_shake_px * sqrt(2.0), "shake stays light")
	view._process(LONG_DELTA)
	check(not view.call("is_shaking"), "shake ends")
	check_eq(field.position, home, "the field returns home exactly")
	_emit(BattleEvent.KO, 0, foe, 0, BattleEvent.FLAG_ENEMY | BattleEvent.FLAG_BOSS)
	check(view.call("is_shaking"), "the boss falling shakes the field")
	view._process(LONG_DELTA)
	Settings.set_value(Settings.REDUCE_MOTION, true)
	_battle(20, &"clockwork_colossus", BattleEvent.FLAG_BOSS)
	_emit(BattleEvent.HIT, foe, 0, 1, 0)
	check(not view.call("is_shaking"), "reduce motion turns the shake off")
	Settings.set_value(Settings.REDUCE_MOTION, false)
	Settings.set_value(Settings.SCREEN_SHAKE, false)
	_close(view)
