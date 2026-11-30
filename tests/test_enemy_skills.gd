extends "res://tests/test_case.gd"
## Enemy skills and boss mechanics: passives, cadence actives, and the Null Warden's
## reactive summon and enrage. Deterministic and data-driven.

const STAGE: int = 30
const PARTY_LEVEL: int = 80


func _kinds(events: Array[Dictionary]) -> Array[StringName]:
	var out: Array[StringName] = []
	for ev: Dictionary in events:
		out.append(ev[BattleEvent.KEY_KIND])
	return out


## A party that cannot act (atb_fill 0) and cannot be hurt much, so tests drive the enemies.
func _idle_party() -> Array[Combatant]:
	var party := make_party(first_ids(balance.party_size), PARTY_LEVEL)
	for c: Combatant in party:
		c.atb_fill = 0
		c.atb = 0
		c.max_hp = 1_000_000
		c.hp = c.max_hp
	return party


func test_every_enemy_has_its_skills_and_catalog_validates() -> void:
	for def: EnemyDef in catalog.enemies:
		check(not def.skills.is_empty(), "%s has a skill" % def.id)
	var warden := catalog.find_enemy(&"null_warden")
	var reactive: int = 0
	for skill: SkillDef in warden.skills:
		if skill.is_reactive():
			reactive += 1
	check_eq(reactive, 2, "the boss has two reactive mechanics")
	check(catalog.validate().is_empty(), "catalog validates: %s" % ", ".join(catalog.validate()))
	check(catalog.find_skill(&"rift_call") != null, "enemy skills are findable for the log")


func test_enemy_passives_apply() -> void:
	var golem := catalog.find_enemy(&"brass_golem")
	var bare := golem.duplicate() as EnemyDef
	bare.skills = []
	var plain := CombatantFactory.from_enemy(0, bare, STAGE, balance)
	var plated := CombatantFactory.from_enemy(0, golem, STAGE, balance)
	check_eq(plated.max_hp, IntMath.apply_pct(plain.max_hp, 125), "Riveted Plating: +25% HP")
	check_eq(plated.hp, plated.max_hp, "spawns at full HP")
	var hound := CombatantFactory.from_enemy(0, catalog.find_enemy(&"rift_hound"), STAGE, balance)
	check_eq(hound.atb, IntMath.apply_pct(balance.atb_max, 40), "Pounce: 40% head start")


func test_hex_burst_hits_the_whole_party() -> void:
	var turret := CombatantFactory.from_enemy(0, catalog.find_enemy(&"hex_turret"), STAGE, balance)
	turret.dodge_pct = 0
	var enemies: Array[Combatant] = [turret]
	var party := _idle_party()
	for c: Combatant in party:
		c.dodge_pct = 0
	var battle := Battle.new(STAGE, party, enemies, RngStreams.new(4), balance, catalog)
	while turret.turns < turret.active_skill.every_turns:
		battle.step()
	var kinds := _kinds(battle.events)
	var at := kinds.rfind(BattleEvent.SKILL)
	check(at >= 0, "Hex Burst fired")
	var hit: Array[int] = []
	for ev: Dictionary in battle.events.slice(at + 1):
		if ev[BattleEvent.KEY_KIND] == BattleEvent.HIT:
			hit.append(ev[BattleEvent.KEY_DST])
	check_eq(hit.size(), balance.party_size, "one hit per party member")


func test_boss_calls_help_below_60_and_enrages_below_30_once_each() -> void:
	var warden := CombatantFactory.from_enemy(0, catalog.find_enemy(&"null_warden"), STAGE, balance)
	warden.atb_fill = 0
	warden.hit_cap_pct = 0 # The reactions are under test, not the boss hit cap.
	var enemies: Array[Combatant] = [warden]
	var party := _idle_party()
	party[0].atb_fill = balance.atb_max
	party[0].dodge_pct = 0
	warden.dodge_pct = 0
	var battle := Battle.new(STAGE, party, enemies, RngStreams.new(8), free_gauge(), catalog)
	var base_damage := warden.damage_pct
	# Bring the boss just above 60%, then let one hit carry it below.
	warden.hp = warden.max_hp * 61 / IntMath.PERCENT
	party[0].power = warden.max_hp * 5 / IntMath.PERCENT
	battle.step()
	var spawns: Array[Dictionary] = []
	for ev: Dictionary in battle.events:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.SPAWN and int(ev[BattleEvent.KEY_TICK]) > 0:
			spawns.append(ev)
	check_eq(spawns.size(), 2, "two drones called")
	var ids: Array[int] = []
	for ev: Dictionary in spawns:
		check_eq(ev[BattleEvent.KEY_DEF], &"scrap_drone", "they are Scrap Drones")
		check(not ids.has(ev[BattleEvent.KEY_SRC]), "summons get their own ids")
		ids.append(ev[BattleEvent.KEY_SRC])
		check(int(ev[BattleEvent.KEY_SRC]) != warden.id, "not the boss's id")
	check_eq(battle.combatants.size(), balance.party_size + 3, "summons join the field after the tick")
	check(not battle.is_over(), "the fight goes on")
	# Push below 30% and check the enrage fires once.
	warden.hp = warden.max_hp * 31 / IntMath.PERCENT
	var guard: int = 0
	while warden.hp * IntMath.PERCENT >= warden.max_hp * 30 and guard < 200 and not battle.is_over():
		battle.step()
		guard += 1
	check_eq(warden.damage_pct, base_damage + 40, "Null Fury: +40% damage")
	warden.hp = maxi(1, warden.max_hp * 10 / IntMath.PERCENT)
	for _i: int in 3:
		battle.step()
	check_eq(warden.damage_pct, base_damage + 40, "reactions fire once")
	var calls: int = 0
	for ev: Dictionary in battle.events:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.SKILL and ev[BattleEvent.KEY_DEF] == &"rift_call":
			calls += 1
	check_eq(calls, 1, "Rift Call fires once")


func test_summons_must_fall_for_victory() -> void:
	var warden := CombatantFactory.from_enemy(0, catalog.find_enemy(&"null_warden"), STAGE, balance)
	var enemies: Array[Combatant] = [warden]
	var party := make_party(first_ids(balance.party_size), 400)
	var battle := Battle.new(STAGE, party, enemies, RngStreams.new(12), balance, catalog)
	battle.run(balance.battle_max_ticks)
	check_eq(battle.outcome, Battle.Outcome.VICTORY, "a strong party wins")
	var spawned: int = 0
	var fallen: int = 0
	for ev: Dictionary in battle.events:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.SPAWN and BattleEvent.has_flag(ev, BattleEvent.FLAG_ENEMY):
			spawned += 1
		if ev[BattleEvent.KEY_KIND] == BattleEvent.KO and BattleEvent.has_flag(ev, BattleEvent.FLAG_ENEMY):
			fallen += 1
	check_eq(fallen, spawned, "every enemy on the field fell, summons included")


func test_boss_battles_stay_deterministic() -> void:
	var logs: Array[String] = []
	for _run: int in 2:
		var rng := RngStreams.new(2468)
		var party := make_party(first_ids(balance.party_size), 60)
		var battle := Battle.new(40, party, StageSpawner.spawn(40, catalog, rng, balance), rng, balance, catalog)
		battle.run(balance.battle_max_ticks)
		logs.append(var_to_str(battle.events).md5_text())
	check_eq(logs[0], logs[1], "same seed, same boss fight")
