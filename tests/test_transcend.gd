extends "res://tests/test_case.gd"
## Transcendence and the Constellation's rules (ARCHITECTURE.md section 21, change 79): the
## plan is what happens, what is kept and what is reset, unlocks that do not re-lock, Rift
## Pressure, the stars' prerequisites and effects, and the save.

const ARTIFACT_TIER: int = 6
const WEAPON: int = DefEnums.GearSlot.WEAPON
const ARMOR: int = DefEnums.GearSlot.ARMOR
const RELIC_UID: int = 206
const WORN_RELIC_UID: int = 207


func _item(gear_id: StringName, tier: int, item_level: int, uid: int) -> GearItem:
	var rng := RandomNumberGenerator.new()
	rng.seed = uid
	return LootRoller.make_item(catalog.find_gear(gear_id), catalog.rarity(tier), item_level, uid, rng, balance)


## A save ready to transcend: `ascensions` made, shards and perks held, every unit geared, unit
## 0 wearing a protected artifact and a relic, a bag with an artifact, junk, and a relic, and
## everything a transcendence must leave alone filled in.
func _ready_state(ascensions: int) -> GameState:
	var state := make_state(first_ids(balance.party_size + 1), balance.ascension_min_level + 20, 640, 4242)
	state.ascension.count = ascensions
	state.best_stage = 900
	state.run_start_stage = 1
	state.run_best_stage = 700
	state.transcend_best_stage = 850
	state.gold = 5000
	state.shards = 37
	state.perks[catalog.perks[0].id] = 3
	state.perks[catalog.perks[1].id] = 1
	state.upgrades[catalog.upgrades[0].id] = 7
	state.doctrine = catalog.doctrines[0].id
	state.void_cores = 12
	state.void_cores_earned = 40
	state.cosmetics = [&"VOID"]
	state.supplies[catalog.consumables[0].id] = 2
	state.achievements[catalog.achievements[0].id] = 99
	state.records[Records.KILLS] = 1234
	state.journal_bases[&"arc_blade"] = 3
	state.boss_kills[&"some_boss"] = 2
	state.unlocked_envs = [&"env_a", &"env_b"]
	state.hints_seen[Guide.HINT_BOSS] = true
	state.season_badges = 1
	state.rift_tier = 4
	state.gauntlet_best_wave = 9
	var uid := 100
	for unit: Unit in state.roster:
		unit.gear[WEAPON] = _item(&"arc_blade", 4, 300, uid)
		unit.gear[ARMOR] = _item(&"plated_coat", 4, 300, uid + 1)
		uid += 2
	state.roster[0].gear[WEAPON] = _item(&"rivet_maul", ARTIFACT_TIER, 300, 200)
	state.roster[0].gear[WEAPON].protected = true
	var relics := catalog.mythic_roster.mythics[0].relics
	var worn_relic := MythicRules.make_relic(relics[1], 50, WORN_RELIC_UID, catalog, balance)
	state.roster[0].gear[worn_relic_slot(worn_relic)] = worn_relic
	state.inventory.items.append(_item(&"arc_blade", ARTIFACT_TIER, 5, 201))
	state.inventory.items.append(_item(&"arc_blade", 1, 5, 203))
	state.inventory.items.append(MythicRules.make_relic(relics[0], 50, RELIC_UID, catalog, balance))
	return state


func worn_relic_slot(item: GearItem) -> int:
	return item.slot


func _json(state: GameState) -> String:
	return JSON.stringify(state.to_dict())


func _all_uids(state: GameState) -> Array[int]:
	var out: Array[int] = []
	for unit: Unit in state.roster:
		for item: GearItem in unit.gear:
			if item != null:
				out.append(item.uid)
	for item: GearItem in state.inventory.items:
		out.append(item.uid)
	out.sort()
	return out


func _sorted(values: PackedInt32Array) -> Array[int]:
	var out: Array[int] = []
	out.assign(values)
	out.sort()
	return out


## The parts of a save a transcendence must not touch, as one string.
func _kept_text(state: GameState) -> String:
	var d := state.to_dict()
	var out := {}
	for key: String in ["upgrades", "unlocked_envs", "doctrine", "achievements", "records", "journal", "void_cores", "void_cores_earned",
			"cosmetics", "supplies", "boss_kills", "hints_seen", "season", "rift", "gauntlet", "best_stage", "hires", "party", "seed",
			"active_seconds", "auto_equip", "auto_sell_junk", "auto_sell_artifacts"]:
		out[key] = d[key]
	var names: Array = []
	for unit: Unit in state.roster:
		names.append(String(unit.def_id))
	out["roster"] = names
	return JSON.stringify(out)


func test_the_plan_states_the_reset_and_apply_does_exactly_that() -> void:
	var spent := balance.transcend_min_ascensions + 2
	var state := _ready_state(spent)
	var before := _json(state)
	var kept_before := _kept_text(state)
	var plan := TranscendRules.plan(state, balance, catalog)
	check_eq(_json(state), before, "planning changes nothing")
	check(plan.allowed, "the save may transcend")
	check_eq(plan.from_count, 0, "from none")
	check_eq(plan.to_count, 1, "to one")
	check_eq(plan.ascensions_spent, spent, "it spends the whole ascension count")
	check_eq(plan.fragments, spent * balance.transcend_fragments_per_ascension + 850 / balance.transcend_fragments_stage_step,
		"Star Fragments: one per ascension spent and one per %d stages of the deepest stage" % balance.transcend_fragments_stage_step)
	check_eq(plan.fragments, TranscendRules.fragments_for(state, balance), "which is the rule's figure")
	check_eq(plan.fragments_after, plan.fragments, "on hand afterwards")
	check_eq(plan.shards_lost, 37, "the shards go")
	check_eq(plan.perk_ranks_lost, 4, "and every perk rank")
	check_eq(plan.stat_pct_from, AscensionRules.stat_pct(spent, balance), "the ascension bonus now")
	check_eq(plan.stat_pct_to, IntMath.PERCENT, "and none afterwards")
	check_eq(plan.start_level, balance.start_level, "units restart at the first level: no perk is left to raise it")
	check_eq(plan.start_stage, balance.start_stage, "and the run at the first stage")
	check_eq(plan.stage_from, 640, "from the stage it stands on")
	var levels := 0
	for unit: Unit in state.roster:
		levels += unit.level - balance.start_level
	check_eq(plan.levels_lost, levels, "levels lost in all")
	check_eq(_sorted(plan.kept), [RELIC_UID, WORN_RELIC_UID] as Array[int], "the relics stay, worn or in the bag")
	var all := _all_uids(state)
	check_eq(plan.sold.size(), all.size() - 2, "every other piece is sold")
	check_eq(plan.artifacts_sold, 2, "two artifacts among them")
	check_eq(plan.protected_sold, 1, "protected or not")
	check(plan.sale_gold > 0 and plan.gold_after == 5000 + plan.sale_gold, "for gold the save keeps")
	check_eq(plan.pressure_pct_from, EnemyScaling.pressure_pct(spent, balance), "Rift Pressure now")
	check_eq(plan.pressure_pct_to, EnemyScaling.pressure_pct(balance.transcend_pressure_ascensions, balance), "and at the start of the next run")
	check_eq(plan.upgrade_levels, 7, "upgrade levels kept")
	check_eq(plan.doctrine, catalog.doctrines[0].id, "the doctrine kept")
	# Now it happens, through the same plan.
	check_eq(TranscendRules.transcend(state, balance, catalog), plan.fragments, "transcending pays the planned fragments")
	check_eq(state.transcends, 1, "the count")
	check_eq(state.ascension.count, 0, "ascensions back to none")
	check_eq(state.ascensions_banked, spent, "but remembered")
	check_eq(state.lifetime_ascensions(), spent, "as the lifetime count")
	check_eq(state.star_fragments, plan.fragments_after, "the fragments")
	check_eq(state.star_fragments_earned, plan.fragments, "and the lifetime tally")
	check(state.shards == 0 and state.perks.is_empty(), "no shards, no perks")
	check_eq(state.gold, plan.gold_after, "the gold")
	check_eq(state.stage.stage, plan.start_stage, "the stage")
	check(state.run_start_stage == plan.start_stage and state.run_best_stage == plan.start_stage and state.transcend_best_stage == plan.start_stage,
		"the run's and the transcendence's marks start again")
	for unit: Unit in state.roster:
		check(unit.level == plan.start_level and unit.xp == 0, "every unit restarts at level %d" % plan.start_level)
	check_eq(_all_uids(state), _sorted(plan.kept), "exactly the relics are left")
	check_eq(_kept_text(state), kept_before, "upgrades, roster, environments, doctrine, achievements, records, journal, Void Cores, cosmetics, supplies, and the modes are untouched")
	# Not yet allowed: the plan says so and nothing happens.
	var early := _ready_state(balance.transcend_min_ascensions - 1)
	var text := _json(early)
	check(not TranscendRules.plan(early, balance, catalog).allowed, "one ascension short, the plan is not allowed")
	check_eq(TranscendRules.transcend(early, balance, catalog), -1, "and transcending is refused")
	check_eq(_json(early), text, "changing nothing")


func test_one_confirmation_transcends_at_most_once() -> void:
	var state := _ready_state(balance.transcend_min_ascensions)
	var keep_state := Game.state
	var keep_loop := Game.loop
	Game.stop()
	Game.state = state
	Game.loop = StageLoop.new(balance, catalog, state)
	var events: Array[int] = [0]
	var listen := func(ev: Dictionary) -> void:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.TRANSCEND:
			events[0] += 1
	Events.sim_event.connect(listen)
	var plan := Game.transcend_plan()
	var signature := plan.signature()
	check_eq(Game.transcend_plan().signature(), signature, "the same save gives the same signature")
	state.gold += 999
	check_eq(Game.transcend_plan().signature(), signature, "gold from kills does not change what the transcendence does")
	state.inventory.items.append(_item(&"arc_blade", 1, 5, 300))
	check(Game.transcend_plan().signature() != signature, "a new bag piece does")
	check(not Game.transcend(signature), "so a confirmation drawn before it landed is refused")
	check_eq(state.transcends, 0, "and nothing happens")
	signature = Game.transcend_plan().signature()
	var paid := Game.transcend_plan().fragments
	check(Game.transcend(signature), "the fresh figures, confirmed, transcend")
	check_eq(state.transcends, 1, "once")
	var after := _json(state)
	check(not Game.transcend(signature), "the same confirmation again does nothing")
	check_eq(_json(state), after, "and changes nothing")
	check(not Game.transcend(), "nor does a save that has no ascensions to spend")
	check_eq(events[0], 1, "one transcendence was reported")
	check_eq(state.star_fragments, paid, "the fragments were paid once")
	check_eq(Game.loop.battle.stage, balance.start_stage, "the battle under way is the new run's first")
	Events.sim_event.disconnect(listen)
	Game.stop()
	Game.state = keep_state
	Game.loop = keep_loop


func test_unlocks_read_the_lifetime_count_and_bonuses_the_current_one() -> void:
	var spent := balance.transcend_min_ascensions
	var state := _ready_state(spent)
	TranscendRules.transcend(state, balance, catalog)
	check_eq(state.ascension.count, 0, "after a transcendence the count is 0")
	check(Blitz.is_unlocked(state, balance) and Blitz.is_auto_unlocked(state, balance), "blitz and auto blitz stay unlocked")
	check(Selling.auto_sell_unlocked(state, balance) and Selling.keeps_artifacts(state, balance), "so do auto-sell and artifact keeping")
	check(Doctrines.is_unlocked(state, balance), "and the doctrine")
	check(GauntletRules.is_unlocked(state, catalog, balance), "and the Gauntlet")
	check_eq(SpeedRules.fastest(state.lifetime_ascensions(), balance), SpeedRules.fastest(spent, balance), "and every speed")
	for def: AchievementDef in catalog.achievements:
		if def.kind == AchievementDef.Kind.ASCENSIONS:
			check_eq(Achievements.progress(state, def, balance), spent, "ascension achievements count every ascension ever made")
			break
	# The numbers ascending built are gone, on purpose.
	var fighter := StageLoop.party_fighters(state, catalog, balance)[0]
	var same := _ready_state(0)
	TranscendRules.apply(same, TranscendRules.plan(same, balance, catalog))
	check_eq(fighter.max_hp, StageLoop.party_fighters(same, catalog, balance)[0].max_hp, "a unit is as strong as with no ascensions")
	check_eq(Economy.gold_per_kill(50, state.ascension.count, false, balance), Economy.gold_per_kill(50, 0, false, balance), "and kills pay as with none")
	# Rift Pressure: each transcendence counts for good, and ascensions add to it as before.
	check_eq(TranscendRules.pressure_ascensions(state, balance), balance.transcend_pressure_ascensions, "one transcendence of pressure")
	state.ascension.count = 3
	check_eq(TranscendRules.pressure_ascensions(state, balance), balance.transcend_pressure_ascensions + 3, "plus the run's ascensions")
	check_eq(TranscendRules.pressure_for(0, balance.transcend_pressure_cap + 4, balance), TranscendRules.pressure_for(0, balance.transcend_pressure_cap, balance),
		"past transcend_pressure_cap transcendences another adds no pressure")
	state.stage.stage = 303
	var loop := StageLoop.new(balance, catalog, state)
	var enemy: Combatant = null
	for c: Combatant in loop.battle.combatants:
		if c.side == DefEnums.Side.ENEMY and enemy == null:
			enemy = c
	var def := catalog.find_enemy(enemy.def_id)
	check_eq(enemy.max_hp, CombatantFactory.from_enemy(0, def, 303, balance, balance.transcend_pressure_ascensions + 3).max_hp,
		"and the stage's enemies are sized on it")
	check(enemy.max_hp > CombatantFactory.from_enemy(0, def, 303, balance, 3).max_hp, "which is more than the ascensions alone")


func test_the_constellation_is_five_realms_of_paths() -> void:
	var all := catalog.constellation
	check(all != null and all.problems().is_empty(), "the data is sound (%s)" % ", ".join(all.problems()))
	check(all.nodes.size() >= 40 and all.nodes.size() <= 60, "40 to 60 stars (%d)" % all.nodes.size())
	var keystones := {}
	for realm: int in StarNodeDef.Realm.size():
		var stars := all.of_realm(realm)
		check(stars.size() >= 8, "%s has its stars (%d)" % [Constellation.realm_name(realm), stars.size()])
		var spots := {}
		for def: StarNodeDef in stars:
			check(not spots.has(def.at), "%s: no two stars share a place" % def.id)
			spots[def.at] = true
			check(not Constellation.effect_text(def, balance).is_empty(), "%s says what it does" % def.id)
			if def.keystone:
				keystones[def.kind] = true
	for kind: StarNodeDef.Kind in [StarNodeDef.Kind.FIFTH_SLOT, StarNodeDef.Kind.START_STAGE, StarNodeDef.Kind.DOCTRINE_RESPEC,
			StarNodeDef.Kind.FREE_COMMAND, StarNodeDef.Kind.RIFT_CHOICE]:
		check(keystones.has(kind), "keystone %d is on the map" % kind)
	# Buying: the first star, then along a path, never out of order, never twice, never unpaid.
	var state := make_state(first_ids(2), 10, 5, 77)
	var first := all.of_realm(StarNodeDef.Realm.VANGUARD)[0]
	var second: StarNodeDef = null
	var third: StarNodeDef = null
	for def: StarNodeDef in all.nodes:
		if def.requires == first.id and second == null:
			second = def
	for def: StarNodeDef in all.nodes:
		if def.requires == second.id:
			third = def
	check(first.requires == &"" and second != null and third != null, "a path of three stars")
	check_eq(Constellation.check_buy(state, &"no_such_star", catalog), Constellation.Result.UNKNOWN, "an unknown star")
	check_eq(Constellation.check_buy(state, first.id, catalog), Constellation.Result.NOT_ENOUGH, "no fragments: not enough")
	state.star_fragments = first.cost + second.cost + third.cost + 1
	check_eq(Constellation.check_buy(state, third.id, catalog), Constellation.Result.LOCKED, "the third star before the second is locked")
	check_eq(Constellation.buy(state, second.id, catalog), Constellation.Result.LOCKED, "the second before the first is locked")
	check(state.constellation.is_empty() and state.star_fragments == first.cost + second.cost + third.cost + 1, "a refusal costs nothing")
	check_eq(Constellation.buy(state, first.id, catalog), Constellation.Result.OK, "the first star is bought")
	check_eq(Constellation.buy(state, first.id, catalog), Constellation.Result.OWNED, "once")
	check_eq(Constellation.buy(state, second.id, catalog), Constellation.Result.OK, "then the second")
	check_eq(Constellation.buy(state, third.id, catalog), Constellation.Result.OK, "then the third")
	check_eq(state.star_fragments, 1, "each for its price")
	check_eq(Constellation.spent(state, catalog), first.cost + second.cost + third.cost, "which is what was spent")
	check_eq(state.constellation, [first.id, second.id, third.id] as Array[StringName], "in the order bought")
	# A transcendence and an ascension leave the stars alone.
	var veteran := _ready_state(balance.transcend_min_ascensions)
	veteran.constellation = [first.id]
	veteran.star_fragments = 5
	AscensionRules.ascend(veteran, balance, catalog)
	var owed := TranscendRules.fragments_for(veteran, balance)
	TranscendRules.transcend(veteran, balance, catalog)
	check_eq(veteran.constellation, [first.id] as Array[StringName], "stars survive ascending and transcending")
	check_eq(veteran.star_fragments, 5 + owed, "and unspent fragments are added to")


func _with_stars(ids: Array[StringName]) -> GameState:
	var state := make_state(first_ids(balance.party_size), 40, 30, 505)
	state.constellation = ids
	return state


func test_stars_reach_the_squad_the_purse_and_the_run() -> void:
	var plain := StageLoop.party_fighters(_with_stars([]), catalog, balance)[0]
	var hp := StageLoop.party_fighters(_with_stars([&"v_bulwark_1", &"v_bulwark_2"]), catalog, balance)[0]
	check(hp.max_hp > plain.max_hp, "Bulwark raises max HP (%d > %d)" % [hp.max_hp, plain.max_hp])
	var shield := StageLoop.party_fighters(_with_stars([&"v_aegis_1"]), catalog, balance)[0]
	check_eq(shield.shield - plain.shield, IntMath.apply_pct(shield.max_hp, 5), "Aegis starts the battle with a shield")
	var quick := StageLoop.party_fighters(_with_stars([&"t_quickening_1", &"t_running_start_1"]), catalog, balance)[0]
	check(quick.atb_fill > plain.atb_fill and quick.atb > plain.atb, "Tempest stars fill the gauge faster and start it ahead")
	var sharp := StageLoop.party_fighters(_with_stars([&"f_keen_edge_1", &"f_deep_cut_1", &"f_shatter"]), catalog, balance)[0]
	check_eq(sharp.crit_pct - plain.crit_pct, 2, "Keen Edge adds critical chance")
	check_eq(sharp.crit_damage_pct - plain.crit_damage_pct, 10, "Deep Cut adds critical damage")
	check_eq(sharp.triggers.size(), plain.triggers.size() + 1, "Shatter gives every unit a chain on critical hits")
	var chain: TriggerDef = sharp.triggers[sharp.triggers.size() - 1]
	check(chain.when == TriggerDef.When.CRIT and chain.does == TriggerDef.Does.CHAIN and chain.pct == 35 and chain.is_valid(), "at 35% of the hit")
	var bloody := StageLoop.party_fighters(_with_stars([&"h_serrated_1", &"h_bloodletting_1", &"h_open_veins"]), catalog, balance)[0]
	check_eq(bloody.bleed_pct, 10, "Serrated strengthens the Bleed a unit applies")
	check_eq(bloody.damage_pct - plain.damage_pct, 3, "Bloodletting adds damage")
	var bleed: TriggerDef = bloody.triggers[bloody.triggers.size() - 1]
	check(bleed.when == TriggerDef.When.HIT and bleed.does == TriggerDef.Does.BLEED and bleed.pct == 6, "Open Veins makes every hit bleed")
	# Bleed the squad applies is stronger by the percent; an enemy's is not.
	var b := free_gauge()
	var party := make_party(first_ids(1), 30)
	party[0].bleed_pct = 50
	var foe := CombatantFactory.from_enemy(0, catalog.enemies[0], 40, b)
	foe.max_hp = 1_000_000
	foe.hp = foe.max_hp
	var battle := Battle.new(40, party, [foe] as Array[Combatant], RngStreams.new(9), b, catalog)
	var trigger := TriggerDef.new()
	trigger.does = TriggerDef.Does.BLEED
	trigger.pct = 10
	battle.call("_apply_bleed", party[0], foe, 1000, trigger)
	check_eq(foe.bleed_damage, 150, "1000 x 10% x 150%")
	battle.call("_apply_bleed", foe, party[0], 1000, trigger)
	check_eq(party[0].bleed_damage, 100, "the enemy's own Bleed is unchanged")
	# The purse: the same fights pay more gold and XP.
	var poor := _with_stars([])
	var rich := _with_stars([&"o_prospector", &"o_scholar"])
	var poor_loop := StageLoop.new(balance, catalog, poor)
	var rich_loop := StageLoop.new(balance, catalog, rich)
	for _n: int in 4000:
		poor_loop.tick()
		rich_loop.tick()
	check_eq(rich.records.get(Records.KILLS, 0), poor.records.get(Records.KILLS, 0), "gold and XP stars do not change the fights")
	check(poor.gold > 0 and rich.gold > poor.gold, "Prospector: more gold from the same kills (%d > %d)" % [rich.gold, poor.gold])
	check_eq(Constellation.amount(rich, catalog, StarNodeDef.Kind.XP_PCT), 5, "Scholar: +5% XP")
	# The run: a head start, never past the best stage less the knock-back; more time away.
	var runner := _with_stars([&"o_head_start"])
	runner.best_stage = 400
	check_eq(RiftPerks.run_start_stage(runner, catalog, balance), balance.start_stage + 49, "Head Start: runs begin at stage 50")
	runner.best_stage = 20
	check_eq(RiftPerks.run_start_stage(runner, catalog, balance), maxi(balance.start_stage, 20 - balance.wipe_knockback), "but never past what the save has reached")
	runner.best_stage = 400
	runner.ascension.count = balance.transcend_min_ascensions
	check_eq(TranscendRules.plan(runner, balance, catalog).start_stage, balance.start_stage + 49, "and a transcendence lands there too")
	check_eq(Constellation.amount(_with_stars([&"o_long_watch_1", &"o_long_watch_2"]), catalog, StarNodeDef.Kind.OFFLINE_HOURS), 6, "Long Watch: six more hours away")
	check_eq(Constellation.party_cap(_with_stars([]), catalog, balance), balance.party_size, "four fight at once")
	check_eq(Constellation.party_cap(_with_stars([&"v_fifth_seat"]), catalog, balance), balance.party_size + 1, "five with the Fifth Seat")


func test_transcend_state_is_saved_and_older_saves_start_clean() -> void:
	var state := _ready_state(balance.transcend_min_ascensions)
	TranscendRules.transcend(state, balance, catalog)
	state.constellation = [&"v_bulwark_1", &"v_bulwark_2"]
	state.star_fragments -= 3
	state.doctrine_respec_used = true
	state.transcend_best_stage = 77
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	var again := GameState.from_dict(saved)
	check_eq(JSON.stringify(again.to_dict()), JSON.stringify(state.to_dict()), "a transcended save round-trips")
	check(again.transcends == 1 and again.ascensions_banked == balance.transcend_min_ascensions and again.star_fragments == state.star_fragments
		and again.star_fragments_earned == state.star_fragments_earned and again.transcend_best_stage == 77
		and again.constellation == state.constellation and again.doctrine_respec_used, "with every field")
	var old: Dictionary = JSON.parse_string(JSON.stringify(_ready_state(3).to_dict()))
	old["version"] = 12
	old.erase("transcend")
	old.erase("transcend_best_stage")
	var text := JSON.stringify(old)
	var data := SaveMigrations.migrate(old)
	check_eq(JSON.stringify(old), text, "migrating leaves the old dictionary alone")
	check_eq(int(data["version"]), SaveMigrations.CURRENT, "a version 12 save migrates")
	check(SaveMigrations.CURRENT >= 13, "to at least version 13")
	var loaded := GameState.from_dict(data)
	check(loaded.transcends == 0 and loaded.ascensions_banked == 0 and loaded.star_fragments == 0 and loaded.constellation.is_empty()
		and loaded.transcend_best_stage == 0, "never transcended, no fragments, no stars")
	check(loaded.ascension.count == 3 and loaded.gold == int(old["gold"]) and loaded.lifetime_ascensions() == 3, "and everything else as it was")
	check_eq(JSON.stringify(SaveMigrations.migrate(data)), JSON.stringify(data), "migrating again changes nothing")
	check(SaveCheck.is_loadable(data), "and the result loads")
