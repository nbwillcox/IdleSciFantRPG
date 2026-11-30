extends "res://tests/test_case.gd"
## v0.7 bestiary: stage-gated spawn tables, the random boss roster, and shields.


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


func test_boss_roster_is_large_and_painted() -> void:
	var bosses := catalog.boss_enemies()
	check(bosses.size() >= 60, "the full boss roster is in the catalog (%d)" % bosses.size())
	for def: EnemyDef in bosses:
		check(def.sprite != null, "%s has art" % def.id)
		check(not def.flavor_text.is_empty(), "%s has a flavor line" % def.id)
		var cadence := 0
		for skill: SkillDef in def.skills:
			if skill.is_active():
				cadence += 1
		check(cadence <= 1, "%s has at most one cadence skill" % def.id)


func test_bosses_are_random_without_repeats() -> void:
	var bosses := catalog.boss_enemies()
	var seen: Array[StringName] = []
	for n: int in bosses.size():
		var stage := (n + 1) * balance.boss_every
		var spawned := StageSpawner.spawn(stage, catalog, RngStreams.new(7), balance, 0)
		check(spawned[0].is_boss, "a boss leads stage %d" % stage)
		check(not seen.has(spawned[0].def_id), "%s not repeated before the roster is used up" % spawned[0].def_id)
		seen.append(spawned[0].def_id)
	check_eq(seen.size(), bosses.size(), "every boss met once per lap")
	var first := StageSpawner.spawn(10, catalog, RngStreams.new(7), balance, 0)[0].def_id
	check_eq(StageSpawner.spawn(10, catalog, RngStreams.new(7), balance, 0)[0].def_id, first, "same run, same boss (regroups, reloads)")
	var firsts := {}
	for seed_number: int in 20:
		firsts[StageSpawner.spawn(10, catalog, RngStreams.new(seed_number), balance, 0)[0].def_id] = true
	check(firsts.size() >= 8, "different runs meet different first bosses (%d)" % firsts.size())
	var orders := {}
	for ascension: int in 5:
		orders[StageSpawner.boss_order(7, ascension, bosses.size())] = true
	check_eq(orders.size(), 5, "each ascension reshuffles")


func test_boss_pick_moves_no_spawn_roll() -> void:
	var a := RngStreams.new(11)
	var b := RngStreams.new(11)
	StageSpawner.spawn(10, catalog, a, balance, 0)
	StageSpawner.spawn(10, catalog, b, balance, 3)
	check_eq(a.get_states(), b.get_states(), "which boss is picked never shifts the spawn stream")


func test_shield_absorbs_before_hp() -> void:
	var colossus := CombatantFactory.from_enemy(0, catalog.find_enemy(&"clockwork_colossus"), 20, balance)
	colossus.dodge_pct = 0
	colossus.atb_fill = 0
	colossus.hit_cap_pct = 0 # The shield is under test, not the boss hit cap.
	var enemies: Array[Combatant] = [colossus]
	var party := make_party(first_ids(1), 60)
	party[0].atb_fill = balance.atb_max
	party[0].active_skill = null
	var battle := Battle.new(20, party, enemies, RngStreams.new(3), free_gauge(), catalog)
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
