extends "res://tests/test_case.gd"
## v0.7 bestiary: stage-gated spawn tables, alternating bosses, and shields.


func test_spawn_tables_follow_min_stage() -> void:
	var at_one := catalog.regular_enemies_at(1)
	check(not at_one.is_empty(), "something spawns at stage 1")
	for def: EnemyDef in at_one:
		check_eq(def.min_stage <= 1, true, "%s allowed at stage 1" % def.id)
	check(not _ids(catalog.regular_enemies_at(5)).has(&"spark_wisp"), "no wisps before stage 6")
	check(_ids(catalog.regular_enemies_at(6)).has(&"spark_wisp"), "wisps from stage 6")
	check_eq(catalog.regular_enemies_at(1000).size(), catalog.regular_enemies().size(), "everything late")
	for stage: int in [3, 12, 17, 27, 37, 55]:
		for seed_number: int in 25:
			var rng := RngStreams.new(seed_number)
			for c: Combatant in StageSpawner.spawn(stage, catalog, rng, balance):
				var def := catalog.find_enemy(c.def_id)
				check(def.is_boss or def.min_stage <= stage, "%s not spawned early at %d" % [def.id, stage])


func test_bosses_alternate_by_stage() -> void:
	var bosses := catalog.boss_enemies()
	check_eq(bosses.size(), 2, "two bosses")
	var seen: Array[StringName] = []
	for stage: int in [10, 20, 30, 40]:
		var spawned := StageSpawner.spawn(stage, catalog, RngStreams.new(1), balance)
		check(spawned[0].is_boss, "a boss leads stage %d" % stage)
		seen.append(spawned[0].def_id)
	check_eq(seen, [bosses[0].id, bosses[1].id, bosses[0].id, bosses[1].id] as Array[StringName], "they take turns")


func test_shield_absorbs_before_hp() -> void:
	var colossus := CombatantFactory.from_enemy(0, catalog.find_enemy(&"clockwork_colossus"), 20, balance)
	colossus.dodge_pct = 0
	colossus.atb_fill = 0
	var enemies: Array[Combatant] = [colossus]
	var party := make_party(first_ids(1), 60)
	party[0].atb_fill = balance.atb_max
	party[0].active_skill = null
	var battle := Battle.new(20, party, enemies, RngStreams.new(3), balance, catalog)
	colossus.shield = 1_000_000
	var hp_before := colossus.hp
	battle.step()
	check_eq(colossus.hp, hp_before, "a big shield takes the whole hit")
	var kinds: Array[StringName] = []
	for ev: Dictionary in battle.events:
		kinds.append(ev[BattleEvent.KEY_KIND])
	check(kinds.has(BattleEvent.ABSORB), "absorb event")
	check(not kinds.has(BattleEvent.HIT), "no hit event when nothing gets through")
	colossus.shield = 1
	battle.step()
	check(colossus.hp < hp_before, "overflow reaches HP")
	check_eq(colossus.shield, 0, "shield spent")


func test_colossus_raises_shields_and_overclocks() -> void:
	var colossus := CombatantFactory.from_enemy(0, catalog.find_enemy(&"clockwork_colossus"), 20, balance)
	colossus.dodge_pct = 0
	colossus.atb_fill = 0
	var enemies: Array[Combatant] = [colossus]
	var party := make_party(first_ids(1), 60)
	party[0].atb_fill = balance.atb_max
	party[0].active_skill = null
	party[0].power = colossus.max_hp / 50
	var battle := Battle.new(20, party, enemies, RngStreams.new(5), balance, catalog)
	var base_damage := colossus.damage_pct
	colossus.hp = colossus.max_hp * 71 / IntMath.PERCENT
	var guard: int = 0
	while colossus.shield == 0 and guard < 50:
		battle.step()
		guard += 1
	check_eq(colossus.shield, IntMath.apply_pct(colossus.max_hp, 30), "Bulwark Protocol: 30% shield")
	colossus.shield = 0
	colossus.hp = colossus.max_hp * 36 / IntMath.PERCENT
	guard = 0
	while colossus.damage_pct == base_damage and guard < 50:
		battle.step()
		guard += 1
	check_eq(colossus.damage_pct, base_damage + 30, "Overclock: +30% damage")
	check_eq(colossus.shield, IntMath.apply_pct(colossus.max_hp, 15), "Overclock: 15% shield")


func test_every_enemy_has_art() -> void:
	for def: EnemyDef in catalog.enemies:
		check(def.sprite != null, "%s has a sprite" % def.id)


func _ids(defs: Array[EnemyDef]) -> Array[StringName]:
	var out: Array[StringName] = []
	for def: EnemyDef in defs:
		out.append(def.id)
	return out
