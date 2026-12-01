extends "res://tests/test_case.gd"
## Skills: one passive and one active per channel, data-driven and deterministic.

const DUMMY_HP: int = 1_000_000
const LEVEL: int = 40


## A party combatant for `def_id` at LEVEL.
func _fighter(def_id: StringName, slot: int = 0) -> Combatant:
	var unit := Unit.new(def_id, LEVEL)
	return CombatantFactory.from_unit(slot, unit, catalog.find_unit(def_id), 0, balance)


## Enemies that cannot hurt anyone and do not fall: they only soak hits.
func _dummies(count: int) -> Array[Combatant]:
	var out: Array[Combatant] = []
	for slot: int in count:
		var c := CombatantFactory.from_enemy(slot, catalog.find_enemy(&"rift_hound"), 1, balance)
		c.max_hp = DUMMY_HP
		c.hp = DUMMY_HP
		c.power = 0
		c.channel_mod = 0
		c.dodge_pct = 0
		c.atb_fill = 0
		out.append(c)
	return out


func _kinds(events: Array[Dictionary]) -> Array[StringName]:
	var out: Array[StringName] = []
	for ev: Dictionary in events:
		out.append(ev[BattleEvent.KEY_KIND])
	return out


func test_every_unit_has_its_channels_passive_and_active() -> void:
	# The skills units start with: two a channel. (Each unit's mastery pair is in the catalog
	# too; tests/test_mastery.gd covers those.)
	var mastery: Array[SkillDef] = []
	for def: UnitDef in catalog.units:
		mastery.append(def.mastery_skill)
		mastery.append(def.awakened_passive)
	var by_channel: Dictionary[int, int] = {}
	for skill: SkillDef in catalog.skills:
		if not mastery.has(skill):
			by_channel[skill.channel] = by_channel.get(skill.channel, 0) + 1
	for channel: int in DefEnums.Channel.values():
		check_eq(by_channel.get(channel, 0), 2, "two starting skills for channel %d" % channel)
	for def: UnitDef in catalog.units:
		var actives: int = 0
		var passives: int = 0
		for skill: SkillDef in def.skills:
			check_eq(skill.channel, def.channel, "%s skill matches its channel" % def.id)
			if skill.kind == DefEnums.SkillKind.ACTIVE:
				actives += 1
			else:
				passives += 1
		check(actives == 1 and passives == 1, "%s has one active and one passive" % def.id)
	check(catalog.validate().is_empty(), "catalog validates: %s" % ", ".join(catalog.validate()))


func test_passives_shape_the_combatant() -> void:
	for def_id: StringName in [&"orin_coilheart", &"vex_hollowpoint", &"tamsin_gearwright"]:
		var def := catalog.find_unit(def_id)
		var bare := def.duplicate() as UnitDef
		bare.skills = []
		var unit := Unit.new(def_id, LEVEL)
		var plain := CombatantFactory.from_unit(0, unit, bare, 0, balance)
		var skilled := CombatantFactory.from_unit(0, unit, def, 0, balance)
		var passive: SkillDef = def.skills[1]
		var effect: SkillEffect = passive.effects[0]
		match effect.kind:
			SkillEffect.Kind.MAX_HP_PCT:
				check_eq(skilled.max_hp, IntMath.apply_pct(plain.max_hp, IntMath.PERCENT + effect.pct), "%s max HP" % def_id)
			SkillEffect.Kind.ATB_START_PCT:
				check_eq(skilled.atb, IntMath.apply_pct(balance.atb_max, effect.pct), "%s ATB head start" % def_id)
				check_eq(plain.atb, 0, "no head start without the passive")
			SkillEffect.Kind.DAMAGE_PCT:
				check_eq(skilled.damage_pct, plain.damage_pct + effect.pct, "%s damage" % def_id)
		check(skilled.active_skill != null and skilled.active_skill == def.skills[0], "%s active wired" % def_id)


func test_active_fires_on_every_nth_turn() -> void:
	var c := _fighter(&"orin_coilheart")
	var party: Array[Combatant] = [c]
	var battle := Battle.new(1, party, _dummies(2), RngStreams.new(5), balance)
	var every := c.active_skill.every_turns
	while c.turns < every * 4:
		battle.step()
	var skills: int = 0
	for ev: Dictionary in battle.events:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.SKILL:
			skills += 1
			check_eq(ev[BattleEvent.KEY_DEF], c.active_skill.id, "skill event names the skill")
	check_eq(skills, 4, "fired on turns %d, %d, %d, %d" % [every, every * 2, every * 3, every * 4])


func test_cleave_hits_every_foe_once() -> void:
	var c := _fighter(&"orin_coilheart")
	var party: Array[Combatant] = [c]
	var battle := Battle.new(1, party, _dummies(3), RngStreams.new(5), balance)
	while c.turns < c.active_skill.every_turns:
		battle.step()
	var kinds := _kinds(battle.events)
	var at := kinds.rfind(BattleEvent.SKILL)
	check(at >= 0, "cleave fired")
	var targets: Array[int] = []
	for ev: Dictionary in battle.events.slice(at + 1):
		check_eq(ev[BattleEvent.KEY_KIND], BattleEvent.HIT, "only hits follow (no dodges on dummies)")
		targets.append(ev[BattleEvent.KEY_DST])
	var first: int = balance.party_size
	check_eq(targets, [first, first + 1, first + 2] as Array[int], "each dummy hit once, in id order")


func test_twin_shot_hits_twice() -> void:
	var c := _fighter(&"vex_hollowpoint")
	var party: Array[Combatant] = [c]
	var battle := Battle.new(1, party, _dummies(2), RngStreams.new(9), balance)
	while c.turns < c.active_skill.every_turns:
		battle.step()
	var kinds := _kinds(battle.events)
	var at := kinds.rfind(BattleEvent.SKILL)
	check_eq(kinds.size() - at - 1, c.active_skill.effects[0].hits, "two hits follow")


func test_mending_pulse_heals_the_most_hurt_ally_and_waits_when_all_are_full() -> void:
	var healer := _fighter(&"tamsin_gearwright", 0)
	var tank := _fighter(&"orin_coilheart", 1)
	var scout := _fighter(&"vex_hollowpoint", 2)
	healer.atb = 0
	scout.atb = 0
	var party: Array[Combatant] = [healer, tank, scout]
	for p: Combatant in party:
		if p != healer:
			p.atb_fill = 0
	var battle := Battle.new(1, party, _dummies(1), RngStreams.new(3), balance)
	var every := healer.active_skill.every_turns
	while healer.turns < every:
		battle.step()
	check(not _kinds(battle.events).has(BattleEvent.SKILL), "no heal while everyone is full")
	tank.hp = tank.max_hp / 2
	scout.hp = scout.max_hp - 1
	while healer.turns < every * 2:
		battle.step()
	var heals: Array[Dictionary] = []
	for ev: Dictionary in battle.events:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.HEAL:
			heals.append(ev)
	check_eq(heals.size(), 1, "one heal")
	check_eq(heals[0][BattleEvent.KEY_DST], tank.id, "the most-hurt ally (by HP share) is healed")
	var expected := mini(tank.max_hp - tank.max_hp / 2, IntMath.apply_pct(HitResolver.raw_attack(healer), healer.active_skill.effects[0].pct))
	check_eq(heals[0][BattleEvent.KEY_VALUE], expected, "heal amount from raw attack, capped at missing HP")
	check(tank.hp <= tank.max_hp, "never above max HP")


func test_skill_battles_are_deterministic() -> void:
	var logs: Array[String] = []
	for _run: int in 2:
		var party := make_party(first_ids(balance.party_size), LEVEL)
		var rng := RngStreams.new(31337)
		var battle := Battle.new(30, party, StageSpawner.spawn(30, catalog, rng, balance), rng, balance)
		battle.run(balance.battle_max_ticks)
		logs.append(var_to_str(battle.events).md5_text())
		check(_kinds(battle.events).has(BattleEvent.SKILL), "skills fired")
	check_eq(logs[0], logs[1], "same seed, same log with skills")
