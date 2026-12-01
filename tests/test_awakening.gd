extends "res://tests/test_case.gd"
## Relic awakening and the codex's numbers (ARCHITECTURE.md section 21, change 81): five tiers a
## relic, paid in Void Cores and Mythic Echoes; each strengthens the power and tiers 3 and 5
## change how it works; kills and the fastest kill are written down; an Echo needs a repeat kill.

const SCALED: Array[SkillEffect.Kind] = [SkillEffect.Kind.DAMAGE_ALL, SkillEffect.Kind.MULTI_HIT, SkillEffect.Kind.HEAL_LOWEST, SkillEffect.Kind.HEAL_ALL]


func _roster() -> MythicRoster:
	return catalog.mythic_roster


func _state_with(relic: RelicDef) -> GameState:
	var state := make_state(first_ids(4), 60, 40, 5)
	state.best_stage = 40
	state.inventory.items.append(MythicRules.make_relic(relic, 40, state.next_item_uid, catalog, balance))
	state.next_item_uid += 1
	return state


func _blows(skill: SkillDef) -> int:
	var total: int = 0
	for effect: SkillEffect in skill.effects:
		if effect.kind in SCALED:
			total += effect.pct * maxi(1, effect.hits)
	return total


func _shape(skill: SkillDef) -> String:
	var parts := PackedStringArray([str(skill.every_turns)])
	for effect: SkillEffect in skill.effects:
		parts.append("%d:%d" % [effect.kind, effect.hits])
	return ",".join(parts)


func _has(skill: SkillDef, kind: SkillEffect.Kind) -> bool:
	for effect: SkillEffect in skill.effects:
		if effect.kind == kind:
			return true
	return false


func test_every_power_has_five_tiers_in_the_data() -> void:
	var roster := _roster()
	check_eq(roster.max_tier(), 5, "five tiers")
	check_eq(roster.awaken_cores.size(), roster.awaken_echoes.size(), "every tier has both prices")
	check(roster.awaken_stat_pct > 0 and roster.echoes_per_kill > 0 and roster.echoes_full_set >= roster.echoes_per_kill, "the roster's awakening numbers are set")
	for tier: int in roster.max_tier():
		check(roster.awaken_cores[tier] > 0 and roster.awaken_echoes[tier] > 0, "tier %d costs Void Cores and Echoes" % (tier + 1))
		if tier > 0:
			check(roster.awaken_cores[tier] > roster.awaken_cores[tier - 1], "tier %d costs more cores" % (tier + 1))
	for mythic: MythicDef in roster.mythics:
		check_eq(mythic.powers.size(), roster.max_tier() + 1, "%s has a power for every tier" % mythic.id)
		check_eq(mythic.awaken_text.size(), roster.max_tier(), "%s says what each tier changes" % mythic.id)
		for relic: RelicDef in mythic.relics:
			check_eq(relic.power, mythic.powers[0], "%s drops with the tier-0 power" % relic.id)
		for tier: int in range(1, mythic.powers.size()):
			var power := mythic.powers[tier]
			var before := mythic.powers[tier - 1]
			check(power.is_active() and power.id == mythic.powers[0].id, "%s tier %d is the same power, awake" % [mythic.id, tier])
			check(_blows(power) > _blows(before), "%s tier %d hits harder (%d > %d)" % [mythic.id, tier, _blows(power), _blows(before)])
			var changes := tier == 3 or tier == 5
			check_eq(_shape(power) != _shape(before), changes, "%s tier %d %s how it works" % [mythic.id, tier, "changes" if changes else "keeps"])
			check_eq(mythic.awaken_text[tier - 1] != "", changes, "%s tier %d %s a sentence" % [mythic.id, tier, "has" if changes else "needs no"])
			check(power.description != before.description, "%s tier %d reads differently" % [mythic.id, tier])


func test_awakening_spends_cores_and_echoes_once() -> void:
	var relic: RelicDef = _roster().mythics[0].relics[0]
	var other: RelicDef = _roster().mythics[1].relics[0]
	var state := _state_with(relic)
	check_eq(MythicRules.awaken(state, &"no_such_relic", catalog), MythicRules.Awaken.UNKNOWN, "an unknown relic is refused")
	check_eq(MythicRules.awaken(state, other.id, catalog), MythicRules.Awaken.NOT_OWNED, "a relic not held is refused")
	check_eq(MythicRules.awaken(state, relic.id, catalog), MythicRules.Awaken.NOT_ENOUGH, "no cores, no echoes: refused")
	state.void_cores = _roster().awaken_cores[0]
	check_eq(MythicRules.awaken(state, relic.id, catalog), MythicRules.Awaken.NOT_ENOUGH, "cores alone are not enough")
	check_eq(state.void_cores, _roster().awaken_cores[0], "a refusal spends nothing")
	state.echoes = _roster().awaken_echoes[0]
	check_eq(MythicRules.awaken_cost(state, relic.id, catalog), [_roster().awaken_cores[0], _roster().awaken_echoes[0]] as Array[int], "the price of tier 1")
	check_eq(MythicRules.awaken(state, relic.id, catalog), MythicRules.Awaken.OK, "tier 1 is bought")
	check_eq(MythicRules.tier(state, relic.id), 1, "tier 1")
	check_eq([state.void_cores, state.echoes], [0, 0], "its price is spent")
	check_eq(MythicRules.awaken(state, relic.id, catalog), MythicRules.Awaken.NOT_ENOUGH, "a second press buys nothing")
	check_eq(MythicRules.tier(state, relic.id), 1, "still tier 1")
	state.void_cores = 100000
	state.echoes = 1000
	for tier: int in range(2, _roster().max_tier() + 1):
		check_eq(MythicRules.awaken(state, relic.id, catalog), MythicRules.Awaken.OK, "tier %d is bought" % tier)
	var cores := state.void_cores
	check_eq(MythicRules.awaken(state, relic.id, catalog), MythicRules.Awaken.MAXED, "the fifth tier is the last")
	check_eq(MythicRules.awaken_cost(state, relic.id, catalog), [0, 0] as Array[int], "nothing is left to buy")
	check_eq(state.void_cores, cores, "and nothing more is spent")
	var spent: int = 0
	for cost: int in _roster().awaken_cores:
		spent += cost
	check_eq(100000 - state.void_cores, spent - _roster().awaken_cores[0], "tiers 2 to 5 cost what the data says")


func test_an_awakened_relic_gives_more_and_a_stronger_power() -> void:
	var mythic: MythicDef = _roster().mythics[0]
	var relic: RelicDef = mythic.relics[0]
	var unit := Unit.new(first_ids(1)[0], 100)
	var def := catalog.find_unit(unit.def_id)
	unit.gear[relic.slot] = MythicRules.make_relic(relic, 100, 5, catalog, balance)
	var plain := CombatantFactory.from_unit(0, unit, def, 0, balance)
	MythicRules.apply_relics(plain, unit, catalog, {})
	check_eq(plain.relic_powers, [mythic.powers[0]] as Array[SkillDef], "tier 0 wields the power as it dropped")
	var last := plain
	for tier: int in range(1, _roster().max_tier() + 1):
		var awake := CombatantFactory.from_unit(0, unit, def, 0, balance)
		MythicRules.apply_relics(awake, unit, catalog, {relic.id: tier})
		check_eq(awake.relic_powers, [mythic.powers[tier]] as Array[SkillDef], "tier %d wields that tier's power" % tier)
		check(awake.damage_pct > last.damage_pct, "tier %d adds damage (%d > %d)" % [tier, awake.damage_pct, last.damage_pct])
		check(awake.atb_fill >= last.atb_fill, "tier %d never slows the wearer" % tier)
		last = awake
	check_eq(last.damage_pct - (plain.damage_pct - relic.damage_pct), IntMath.apply_pct(relic.damage_pct, 100 + _roster().awaken_stat_pct * _roster().max_tier()), "the top tier adds the data's share of the relic's own bonus")
	# Two pieces of one mythic: one power, at the higher tier.
	var second: RelicDef = mythic.relics[1]
	unit.gear[second.slot] = MythicRules.make_relic(second, 100, 6, catalog, balance)
	var both := CombatantFactory.from_unit(0, unit, def, 0, balance)
	MythicRules.apply_relics(both, unit, catalog, {relic.id: 2, second.id: 4})
	check_eq(both.relic_powers, [mythic.powers[4]] as Array[SkillDef], "two pieces wield one power, at the higher tier")


func test_tiers_three_and_five_change_the_power_in_battle() -> void:
	var varkhul := MythicRules.roster_find(catalog, &"varkhul")
	var pyrathrax := MythicRules.roster_find(catalog, &"pyrathrax")
	check(not _has(varkhul.powers[2], SkillEffect.Kind.SHRED) and _has(varkhul.powers[3], SkillEffect.Kind.SHRED), "Hurricane Quake breaks armor from tier 3")
	check(not _has(varkhul.powers[4], SkillEffect.Kind.ATB_GAIN) and _has(varkhul.powers[5], SkillEffect.Kind.ATB_GAIN), "and hurries the squad at tier 5")
	check(not _has(pyrathrax.powers[2], SkillEffect.Kind.SELF_DAMAGE_PCT) and _has(pyrathrax.powers[3], SkillEffect.Kind.SELF_DAMAGE_PCT), "Skyfire Cataclysm stokes its wielder from tier 3")
	check(not _has(pyrathrax.powers[4], SkillEffect.Kind.ATB_DRAIN) and _has(pyrathrax.powers[5], SkillEffect.Kind.ATB_DRAIN), "and staggers its foes at tier 5")
	var party := make_party(first_ids(3), 50)
	var foe := CombatantFactory.from_enemy(0, catalog.regular_enemies()[0], 50, balance)
	foe.max_hp = 100000000
	foe.hp = foe.max_hp
	foe.dodge_pct = 0
	foe.reduction = 100
	var foes: Array[Combatant] = [foe]
	var battle := Battle.new(50, party, foes, RngStreams.new(1), balance, catalog)
	for c: Combatant in party:
		c.atb = 0
	battle._use_skill(party[0], varkhul.powers[2])
	check_eq(foe.reduction, 100, "below tier 3 the quake leaves armor alone")
	battle._use_skill(party[0], varkhul.powers[3])
	check_eq(foe.reduction, 85, "at tier 3 it breaks 15% of it")
	check_eq(party[1].atb, 0, "below tier 5 nobody is hurried")
	battle._use_skill(party[0], varkhul.powers[5])
	check_eq(party[1].atb, IntMath.apply_pct(balance.atb_max, 15), "at tier 5 an ally's gauge fills by 15%")
	check_eq(party[0].atb, 0, "the wielder's own does not")
	var damage := party[0].damage_pct
	battle._use_skill(party[0], pyrathrax.powers[2])
	check_eq(party[0].damage_pct, damage, "below tier 3 the cataclysm leaves its wielder as they were")
	battle._use_skill(party[0], pyrathrax.powers[3])
	check_eq(party[0].damage_pct, damage + 10, "at tier 3 every casting adds 10% damage")
	foe.atb = balance.atb_max
	battle._use_skill(party[0], pyrathrax.powers[4])
	check_eq(foe.atb, balance.atb_max, "below tier 5 the foe keeps its gauge")
	battle._use_skill(party[0], pyrathrax.powers[5])
	check_eq(foe.atb, balance.atb_max - IntMath.apply_pct(balance.atb_max, 20), "at tier 5 it loses 20% of it")


func test_heal_all_and_atb_gain() -> void:
	var party := make_party(first_ids(3), 50)
	var foes: Array[Combatant] = [CombatantFactory.from_enemy(0, catalog.regular_enemies()[0], 50, balance)]
	var battle := Battle.new(50, party, foes, RngStreams.new(1), balance, catalog)
	var skill := SkillDef.new()
	skill.id = &"test_tide"
	var heal := SkillEffect.new()
	heal.kind = SkillEffect.Kind.HEAL_ALL
	heal.pct = 100
	var haste := SkillEffect.new()
	haste.kind = SkillEffect.Kind.ATB_GAIN
	haste.pct = 30
	skill.effects = [heal, haste]
	check(heal.is_active_effect() and haste.is_active_effect(), "both are active effects")
	party[0].hp = 1
	party[1].hp = party[1].max_hp
	party[2].hp = 0 # Down: neither healed nor hurried.
	for c: Combatant in party:
		c.atb = 0
	battle._use_skill(party[0], skill)
	check_eq(party[0].hp, mini(party[0].max_hp, 1 + HitResolver.raw_attack(party[0])), "the hurt are healed by the user's attack")
	check_eq(party[1].hp, party[1].max_hp, "nobody is healed past full")
	check_eq(party[2].hp, 0, "the fallen stay down")
	check_eq(party[1].atb, IntMath.apply_pct(balance.atb_max, 30), "an ally's gauge fills")
	check_eq(party[0].atb, 0, "the user's own gauge does not")
	check_eq(party[2].atb, 0, "nor a fallen ally's")
	check_eq(foes[0].atb, 0, "nor the enemy's")
	party[1].atb = balance.atb_max - 1
	battle._use_skill(party[0], skill)
	check_eq(party[1].atb, balance.atb_max, "a gauge never passes full")


func test_kills_the_fastest_kill_and_echoes() -> void:
	var mythic: MythicDef = _roster().mythics[0]
	var state := make_state(first_ids(4), 60, 40, 5)
	check_eq(MythicRules.kills(state, mythic), 0, "never met")
	check(not MythicRules.note_kill(state, mythic, 300), "the first kill is not a repeat")
	check_eq(MythicRules.kills(state, mythic), 1, "one kill")
	check_eq(state.mythic_fastest[mythic.id], 300, "its time is the fastest")
	check(MythicRules.note_kill(state, mythic, 420), "the second is a repeat")
	check_eq(state.mythic_fastest[mythic.id], 300, "a slower kill leaves the mark")
	MythicRules.note_kill(state, mythic, 180)
	check_eq(state.mythic_fastest[mythic.id], 180, "a faster one takes it")
	check_eq(MythicRules.kills(state, mythic), 3, "three kills")
	check_eq(MythicRules.kills(state, _roster().mythics[1]), 0, "the other mythic is still unmet")
	check_eq(MythicRules.grant_echoes(state, mythic, catalog), _roster().echoes_per_kill, "a repeat kill leaves an Echo")
	for relic: RelicDef in mythic.relics:
		state.inventory.items.append(MythicRules.make_relic(relic, 40, state.next_item_uid, catalog, balance))
		state.next_item_uid += 1
	check_eq(MythicRules.grant_echoes(state, mythic, catalog), _roster().echoes_full_set, "with the whole set owned it leaves more")
	check_eq(state.echoes, _roster().echoes_per_kill + _roster().echoes_full_set, "they are banked")
	check_eq(state.echoes_earned, state.echoes, "and counted")
	# A save from before kills were written down: a held relic means its mythic was killed.
	var old := _state_with(_roster().mythics[1].relics[0])
	check_eq(MythicRules.kills(old, _roster().mythics[1]), 1, "a held relic counts as a kill")
	check(MythicRules.note_kill(old, _roster().mythics[1], 200), "so the next kill is a repeat")


func _kill_forced(state: GameState, id: StringName) -> Dictionary:
	MythicRules.forced = id
	var loop := StageLoop.new(balance, catalog, state)
	for c: Combatant in loop.battle.combatants:
		if c.side == DefEnums.Side.ENEMY:
			c.hp = 1
			c.dodge_pct = 0
	var guard := 0
	while loop.phase == StageLoop.Phase.BATTLE and guard < 5000:
		loop.tick()
		guard += 1
	for ev: Dictionary in loop.outbox:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.MYTHIC_SHARDS:
			return ev
	return {}


func test_the_loop_writes_a_kill_down_and_marks_a_repeat() -> void:
	var state := make_state(first_ids(4), 40, 31, 11)
	state.ascension.count = 10
	state.best_stage = 31
	var first := _kill_forced(state, &"varkhul")
	check(not first.is_empty() and not BattleEvent.has_flag(first, BattleEvent.FLAG_REPEAT), "the first kill is not marked a repeat")
	check_eq(state.mythic_kills.get(&"varkhul", 0), 1, "the kill is written down")
	check(int(state.mythic_fastest.get(&"varkhul", 0)) > 0, "with its time")
	check_eq(state.echoes, 0, "the simulation banks no Echo by itself (Game does, in active play)")
	var second := _kill_forced(state, &"varkhul")
	check(BattleEvent.has_flag(second, BattleEvent.FLAG_REPEAT), "the second kill is marked a repeat")
	check_eq(second.get(BattleEvent.KEY_DEF, &""), &"varkhul", "and names its mythic")
	check_eq(state.mythic_kills.get(&"varkhul", 0), 2, "two kills")
	check_eq(state.echoes, 0, "still no Echo from the simulation")


func test_an_awakened_save_round_trips_and_an_old_one_migrates() -> void:
	var relic: RelicDef = _roster().mythics[0].relics[0]
	var state := _state_with(relic)
	state.relic_tiers[relic.id] = 3
	state.echoes = 4
	state.echoes_earned = 9
	state.mythic_kills[&"varkhul"] = 6
	state.mythic_fastest[&"varkhul"] = 212
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	var again := GameState.from_dict(saved)
	check_eq(JSON.stringify(again.to_dict()), JSON.stringify(state.to_dict()), "an awakened save round-trips")
	check_eq(MythicRules.tier(again, relic.id), 3, "the tier comes back")
	check_eq([again.echoes, again.echoes_earned], [4, 9], "the Echoes come back")
	check_eq([again.mythic_kills[&"varkhul"], again.mythic_fastest[&"varkhul"]], [6, 212], "the codex's numbers come back")
	var old: Dictionary = saved.duplicate(true)
	for key: String in ["awakening", "mythic_kills", "mythic_fastest"]:
		old.erase(key)
	old["version"] = 13
	var text := JSON.stringify(old)
	var data := SaveMigrations.migrate(old)
	check_eq(JSON.stringify(old), text, "migrating leaves the old dictionary alone")
	check_eq(int(data["version"]), SaveMigrations.CURRENT, "it is brought to the current version")
	check(SaveMigrations.CURRENT >= 14, "awakening arrived with version 14")
	var loaded := GameState.from_dict(data)
	check_eq([loaded.echoes, loaded.relic_tiers.size(), loaded.mythic_kills.size()], [0, 0, 0], "an older save has no tiers, Echoes, or kills")
	check_eq(MythicRules.owned_relics(loaded).size(), 1, "and keeps its relic")
	check_eq(MythicRules.kills(loaded, _roster().mythics[0]), 1, "which the codex counts as a kill")


func test_a_transcendence_keeps_awakening() -> void:
	var relic: RelicDef = _roster().mythics[0].relics[0]
	var state := _state_with(relic)
	state.ascension.count = balance.transcend_min_ascensions
	state.transcend_best_stage = balance.transcend_min_stage
	state.relic_tiers[relic.id] = 2
	state.echoes = 3
	state.mythic_kills[&"varkhul"] = 4
	TranscendRules.transcend(state, balance, catalog)
	check_eq(state.transcends, 1, "the save transcends")
	check_eq([MythicRules.tier(state, relic.id), state.echoes, state.mythic_kills[&"varkhul"]], [2, 3, 4], "tiers, Echoes, and kills are kept")
	check(MythicRules.owns(state, relic.id), "and so is the relic")
