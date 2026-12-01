extends "res://tests/test_case.gd"
## Mythic bosses: six of them, ever. From 10 ascensions one may break into an ordinary battle
## (1 in 1000), sized against the party it meets; a kill drops a permanent relic that carries
## its power.


func _roster() -> MythicRoster:
	return catalog.mythic_roster


func _ascended_state(ascensions: int, stage: int = 25) -> GameState:
	var state := make_state(first_ids(4), 40, stage, 11)
	state.ascension.count = ascensions
	state.best_stage = stage
	return state


func test_six_mythics_each_with_relics() -> void:
	check_eq(_roster().mythics.size(), 6, "only six mythics exist")
	check_eq(_roster().min_ascensions, 10, "from 10 ascensions")
	check_eq(_roster().odds_per_mille, 1, "1 battle in 1000")
	for mythic: MythicDef in _roster().mythics:
		var def := mythic.enemy
		check(def.is_boss and def.is_super, "%s is a boss and a super" % mythic.id)
		check(def.sprite != null, "%s has its painting" % mythic.id)
		check(not catalog.boss_enemies().has(def) and not catalog.super_boss_enemies().has(def), "%s never guards a stage" % mythic.id)
		check_eq(catalog.find_enemy(def.id), def, "the views can find %s" % mythic.id)
		var painted := mythic.id in [&"varkhul", &"pyrathrax"] # The first two drop a set of three; the later four, one relic each.
		check_eq(mythic.relics.size(), 3 if painted else 1, "%s drops %s" % [mythic.id, "three relics" if painted else "one relic"])
		var slots := {}
		for relic: RelicDef in mythic.relics:
			slots[relic.slot] = true
			check(relic.power != null and relic.power.is_active(), "%s carries a power" % relic.id)
			check_eq(catalog.find_gear(relic.id), relic, "the gear screen can find %s" % relic.id)
			check_eq(catalog.find_skill(relic.power.id), relic.power, "the battle log can name %s" % relic.power.id)
			check(GearArt.has_art(relic.id), "%s has an icon" % relic.id)
			check(not catalog.gear.has(relic), "%s is never a random drop" % relic.id)
		check_eq(slots.size(), mythic.relics.size(), "%s: every relic has its own slot" % mythic.id)
		for skill: SkillDef in def.skills:
			check_eq(catalog.find_skill(skill.id), skill, "%s's skill %s is findable" % [mythic.id, skill.id])
	check(catalog.validate().is_empty(), "catalog still validates")


func test_never_before_ten_ascensions_and_rare_after() -> void:
	var state := _ascended_state(9)
	var met := 0
	for battles: int in 4000:
		state.records[Records.VICTORIES] = battles
		if MythicRules.roll(state, catalog, balance) != null:
			met += 1
	check_eq(met, 0, "no mythic before 10 ascensions")
	state.ascension.count = 10
	var by_id := {}
	for battles: int in 40000:
		state.records[Records.VICTORIES] = battles
		var mythic := MythicRules.roll(state, catalog, balance)
		if mythic != null:
			met += 1
			by_id[mythic.id] = true
	check(met >= 20 and met <= 65, "about 1 in 1000 battles (%d in 40000)" % met)
	for battles: int in range(40000, 120000): # Every one of the six, given time.
		state.records[Records.VICTORIES] = battles
		var late := MythicRules.roll(state, catalog, balance)
		if late != null:
			by_id[late.id] = true
	check_eq(by_id.size(), _roster().mythics.size(), "every mythic turns up")
	state.stage.stage = balance.boss_every
	for battles: int in 4000:
		state.records[Records.VICTORIES] = battles
		check(MythicRules.roll(state, catalog, balance) == null, "never on a boss stage")


func test_the_roll_is_fixed_per_battle() -> void:
	var state := _ascended_state(10)
	for battles: int in 3000:
		state.records[Records.VICTORIES] = battles
		check_eq(MythicRules.roll(state, catalog, balance), MythicRules.roll(state, catalog, balance), "same battle, same answer")


func test_sized_against_the_party_at_any_level() -> void:
	for level: int in [20, 400]:
		var party := make_party(first_ids(4), level)
		for mythic: MythicDef in _roster().mythics:
			var foe := MythicRules.spawn(mythic, party, level, balance)
			var per_round := 0
			var avg_hp := 0
			for p: Combatant in party:
				per_round += maxi(balance.min_damage, HitResolver.raw_attack(p) - foe.reduction)
				avg_hp += p.max_hp
				check(foe.atb_fill >= mini(p.atb_fill, balance.atb_max), "%s is at least as fast as %s" % [mythic.id, p.def_id])
			avg_hp /= party.size()
			check(foe.is_mythic and foe.is_boss and foe.is_super, "flags")
			check(foe.max_hp / per_round >= mythic.fight_turns, "%s at level %d lasts its fight turns (or its stage's super HP)" % [mythic.id, level])
			check(HitResolver.raw_attack(foe) > avg_hp * mythic.hit_hp_pct / 100, "%s hits hard at level %d" % [mythic.id, level])
	var bare := MythicRules.spawn(_roster().mythics[0], make_party(first_ids(4), 100), 100, balance)
	var vengeful := MythicRules.spawn(_roster().mythics[0], make_party(first_ids(4), 100), 100, balance, 2, _roster())
	check_eq(vengeful.max_hp, IntMath.apply_pct(bare.max_hp, 100 + 2 * _roster().vengeance_hp_pct), "owned relics feed its vengeance")


func test_a_kill_drops_a_missing_relic_then_nothing() -> void:
	var state := _ascended_state(10, 120)
	var mythic := _roster().mythics[0]
	var got := {}
	for _i: int in 3:
		var relic := MythicRules.drop(state, mythic, catalog, balance)
		check(relic != null and relic.relic and relic.special, "a relic drops")
		check(not got.has(relic.def_id), "never one already owned")
		got[relic.def_id] = true
		state.inventory.items.append(relic)
		check_eq(relic.item_level, 120, "built at the deepest stage reached")
	check(MythicRules.drop(state, mythic, catalog, balance) == null, "the set is complete")
	var relic_def: RelicDef = mythic.relics[0]
	var plain := LootRoller.make_item(relic_def, catalog.rarities[catalog.rarities.size() - 1], 120, 1, RandomNumberGenerator.new(), balance)
	var relic := MythicRules.make_relic(relic_def, 120, 1, catalog, balance)
	check(relic.main_value >= plain.main_value * 3, "relic main stat is three glowing pieces' (%d vs %d)" % [relic.main_value, plain.main_value])


func test_relics_are_permanent() -> void:
	var state := _ascended_state(10, 200)
	var worn := MythicRules.make_relic(_roster().mythics[0].relics[0], 200, 900, catalog, balance)
	var bagged := MythicRules.make_relic(_roster().mythics[1].relics[1], 200, 901, catalog, balance)
	state.roster[0].gear[worn.slot] = worn
	state.inventory.items.append(bagged)
	check(Selling.artifacts(state).is_empty(), "the artifact sale skips relics")
	check(not Selling.ascension_sale(state, catalog, balance).has(bagged), "ascending never sells one")
	for i: int in balance.inventory_max + 5:
		var filler := LootRoller.make_item(catalog.gear[i % catalog.gear.size()], catalog.rarity(1), 1, 1000 + i, RandomNumberGenerator.new(), balance)
		state.inventory.add(filler, balance.inventory_max, balance)
	check(state.inventory.find(901) != null, "a full bag never discards a relic")
	for unit: Unit in state.roster:
		unit.level = balance.ascension_min_level
	check(AscensionRules.ascend(state, balance, catalog) >= 0, "ascends")
	check_eq(state.roster[0].gear[worn.slot], worn, "the worn relic stays on")
	check(state.inventory.find(901) != null, "the bag relic stays")
	state.best_stage = 350
	var abilities := worn.affix_abilities.duplicate()
	check_eq(MythicRules.relevel(state, catalog, balance), 2, "both relics re-level")
	check_eq(worn.item_level, 350, "to the deepest stage reached")
	check_eq(worn.affix_abilities, abilities, "keeping their bonus stats")
	var loaded := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check(loaded.roster[0].gear[worn.slot].relic and loaded.inventory.find(901).relic, "saves keep relics")


func test_relics_grant_bonuses_and_the_power() -> void:
	var unit := Unit.new(first_ids(1)[0], 100)
	var def := catalog.find_unit(unit.def_id)
	var bare := CombatantFactory.from_unit(0, unit, def, 0, balance)
	var relic_def: RelicDef = _roster().mythics[0].relics[1]
	unit.gear[relic_def.slot] = MythicRules.make_relic(relic_def, 100, 5, catalog, balance)
	var armed := CombatantFactory.from_unit(0, unit, def, 0, balance)
	MythicRules.apply_relics(armed, unit, catalog)
	check(armed.max_hp > IntMath.apply_pct(bare.max_hp, 100 + relic_def.hp_pct), "massive HP")
	check_eq(armed.relic_powers, [relic_def.power] as Array[SkillDef], "wields the power")
	var party: Array[Combatant] = [armed]
	var foes: Array[Combatant] = []
	for slot: int in 3:
		foes.append(CombatantFactory.from_enemy(slot, catalog.regular_enemies()[0], 100, balance))
	var battle := Battle.new(100, party, foes, RngStreams.new(3), balance, catalog)
	var cast := false
	while not battle.is_over() and not cast:
		battle.step()
		for ev: Dictionary in battle.events:
			if ev[BattleEvent.KEY_KIND] == BattleEvent.SKILL and ev.get(BattleEvent.KEY_DEF, &"") == relic_def.power.id:
				cast = true
	check(cast, "the power fires in battle")


func test_power_effects_drain_and_shred() -> void:
	var party := make_party(first_ids(1), 50)
	var foe := CombatantFactory.from_enemy(0, catalog.regular_enemies()[0], 50, balance)
	foe.max_hp = 1000000
	foe.hp = foe.max_hp
	foe.atb = 900
	foe.reduction = 100
	var foes: Array[Combatant] = [foe]
	var battle := Battle.new(50, party, foes, RngStreams.new(1), balance, catalog)
	var power := MythicRules.find_relic(catalog, &"cataclysm_talon").power
	battle._use_skill(party[0], power)
	check_eq(foe.reduction, 100 - 35, "the volcano melts armor")
	battle._use_skill(party[0], MythicRules.find_relic(catalog, &"stormantler_glaive").power)
	check_eq(foe.atb, maxi(0, 900 - balance.atb_max / 2), "the quake knocks the gauge back")


func test_a_mythic_battle_in_the_loop_pays_a_relic() -> void:
	var state := _ascended_state(10, 31)
	MythicRules.forced = &"pyrathrax"
	var loop := StageLoop.new(balance, catalog, state)
	check(loop.battle.is_mythic, "the forced mythic broke in")
	check(BattleEvent.has_flag(loop.battle.events[0], BattleEvent.FLAG_MYTHIC), "battle start carries MYTHIC")
	check_eq(loop.battle.combatants.size(), state.party.size() + 1, "it stands alone")
	for c: Combatant in loop.battle.combatants:
		if c.side == DefEnums.Side.ENEMY:
			c.hp = 1
			c.dodge_pct = 0
	var shards := state.shards
	var guard := 0
	while loop.phase == StageLoop.Phase.BATTLE and guard < 5000:
		loop.tick()
		guard += 1
	check_eq(loop.battle.outcome, Battle.Outcome.VICTORY, "won")
	check_eq(state.shards, shards + _roster().mythics[1].shards, "paid its shards")
	check_eq(MythicRules.owned_relics(state).size(), 1, "dropped one relic")
	var paid := false
	for ev: Dictionary in loop.outbox:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.DROP and BattleEvent.has_flag(ev, BattleEvent.FLAG_MYTHIC):
			paid = true
	check(paid, "the relic drop is announced")
	check(MythicRules.forced == &"", "the dev force is used up")


func test_the_victory_screen_names_the_mythic_and_reveals_the_relic() -> void:
	var screen := MythicVictory.new()
	Engine.get_main_loop().root.add_child(screen)
	var mythic := _roster().mythics[0]
	var relic := MythicRules.make_relic(mythic.relics[0], 200, 77, catalog, balance)
	var cues: Array[StringName] = []
	screen.cue.connect(func(sfx: StringName) -> void: cues.append(sfx))
	screen.show_mythic(mythic, relic, mythic.shards)
	check(screen.is_showing(), "it shows")
	check(screen.title_text().contains("VARKHUL"), "names the fallen mythic")
	check(screen.relic_shown() and screen.relic_text() == mythic.relics[0].display_name, "reveals the relic")
	check(MythicVictory.duration() > Audio.fanfare_length(), "outlasts the fanfare")
	for _i: int in 30:
		screen._process(0.1)
	if not Settings.get_bool(Settings.REDUCE_MOTION):
		check(screen.active_sparks() > 0 and screen.active_confetti() > 0, "fireworks and confetti")
		check(cues.has(&"boss_burst"), "fireworks pop")
	screen.set_relic(null)
	check(not screen.relic_shown(), "a complete set shows no relic")
	screen.dismiss()
	check(not screen.is_showing(), "dismisses")
	screen.free()


func test_the_four_later_mythics_each_bring_one_relic_and_a_power() -> void:
	var names := {}
	var powers := {}
	var titles := {}
	for mythic: MythicDef in _roster().mythics:
		names[mythic.enemy.display_name] = true
		titles[mythic.title] = true
		powers[mythic.powers[0].id] = true
		check(mythic.title != "" and mythic.lore != "" and mythic.enemy.flavor_text != "", "%s has an epithet, lore, and flavor" % mythic.id)
		check_eq(mythic.enemy.skills.size(), 3, "%s has its presence, a cadence skill, and a last stand" % mythic.id)
	check_eq([names.size(), titles.size(), powers.size()], [6, 6, 6], "six names, six epithets, six powers")
	for id: StringName in [&"thalassor", &"horolyth", &"myxara", &"syzygy"]:
		var mythic := MythicRules.roster_find(catalog, id)
		check(mythic != null, "%s is in the roster" % id)
		var state := _ascended_state(10, 31)
		MythicRules.forced = id
		var loop := StageLoop.new(balance, catalog, state)
		check(loop.battle.is_mythic and loop.battle.combatants.size() == state.party.size() + 1, "%s breaks in and stands alone" % id)
		for c: Combatant in loop.battle.combatants:
			if c.side == DefEnums.Side.ENEMY:
				check_eq(c.def_id, mythic.enemy.id, "%s is the one that came" % id)
				c.hp = 1
				c.dodge_pct = 0
		var guard := 0
		while loop.phase == StageLoop.Phase.BATTLE and guard < 5000:
			loop.tick()
			guard += 1
		check_eq(loop.battle.outcome, Battle.Outcome.VICTORY, "%s can be slain" % id)
		var relics := MythicRules.owned_relics(state)
		check(relics.size() == 1 and relics[0].def_id == mythic.relics[0].id, "%s drops its relic" % id)
		check(MythicRules.drop(state, mythic, catalog, balance) == null, "%s has no second relic" % id)
		var unit := state.roster[0]
		unit.gear[relics[0].slot] = relics[0]
		var armed := CombatantFactory.from_unit(0, unit, catalog.find_unit(unit.def_id), 0, balance)
		MythicRules.apply_relics(armed, unit, catalog, state.relic_tiers)
		check_eq(armed.relic_powers, [mythic.powers[0]] as Array[SkillDef], "%s's relic carries its power" % id)
	check_eq(MythicVictory.count_word(_roster().mythics.size()), "SIX", "the banners say one of six")


func test_vengeance_stops_counting_relics_but_not_what_was_awakened() -> void:
	var roster := _roster()
	var mythic: MythicDef = roster.mythics[0]
	var cap := roster.vengeance_relics_max
	check(cap > 0 and cap < 10, "vengeance counts some of the ten relics, not all (%d)" % cap)
	var bare := MythicRules.spawn(mythic, make_party(first_ids(4), 100), 100, balance)
	var at_cap := MythicRules.spawn(mythic, make_party(first_ids(4), 100), 100, balance, cap, roster)
	var past := MythicRules.spawn(mythic, make_party(first_ids(4), 100), 100, balance, 10, roster)
	check_eq(at_cap.max_hp, IntMath.apply_pct(bare.max_hp, 100 + cap * roster.vengeance_hp_pct), "each relic up to the cap feeds it")
	check_eq(past.max_hp, at_cap.max_hp, "relics past the cap do not")
	check_eq(past.power, at_cap.power, "in HP or in damage")
	var woken := MythicRules.spawn(mythic, make_party(first_ids(4), 100), 100, balance, 10, roster, 50)
	check_eq(woken.max_hp, IntMath.apply_pct(bare.max_hp, 100 + cap * roster.vengeance_hp_pct + 50 * roster.vengeance_tier_hp_pct), "every awakening tier owned adds its share")
	check(woken.power > past.power, "and it hits harder")
	var state := _ascended_state(10)
	for relic: RelicDef in mythic.relics:
		state.inventory.items.append(MythicRules.make_relic(relic, 25, state.next_item_uid, catalog, balance))
		state.next_item_uid += 1
	state.relic_tiers[mythic.relics[0].id] = 2
	state.relic_tiers[mythic.relics[2].id] = 5
	state.relic_tiers[&"armada_keel"] = 4 # Not owned: it does not count.
	check_eq(MythicRules.tiers_owned(state), 7, "the tiers of the relics held are summed")
