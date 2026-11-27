extends "res://tests/test_case.gd"
## Hit feedback (ARCHITECTURE.md section 12): sparks shaped by the attacker's channel, the
## boss intro card, and the opt-in battlefield shake on heavy hits.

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
	_battle(10, &"null_warden", BattleEvent.FLAG_BOSS)
	_emit(BattleEvent.HIT, foe, 1, 1, 0)
	check_eq(sparks.last_kind(), HitSparkPool.Kind.SLAM, "a boss slams")
	_close(view)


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
