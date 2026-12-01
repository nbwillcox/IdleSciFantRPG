extends "res://tests/test_case.gd"
## The endgame pass against a save from before it (ARCHITECTURE.md section 21, change 92): a
## version 6 save, shaped like the live game's, comes through every migration with its gear,
## levels, relics, artifacts, ascensions, perks, doctrine and achievements intact, and with
## every new system at its beginning.

## Every top-level key the pass added to a save (versions 7 to 18).
const ADDED: Array[String] = ["rebalance_pending", "active_seconds", "supplies", "supply_rolls", "void_cores", "void_cores_earned", "rift",
	"cosmetics", "boss_kills", "gauntlet", "season", "mutators", "banned", "transcend", "transcend_best_stage", "awakening", "mythic_kills",
	"mythic_fastest", "mythic_seen", "mastery", "materials", "expeditions", "lore"]


func _base(slot: int) -> GearDef:
	for def: GearDef in catalog.gear:
		if int(def.slot) == slot:
			return def
	return null


## A veteran's run as version 6 wrote it: six units in gear, a relic worn, artifacts in the
## bag (one protected), twelve ascensions, perks, upgrades, a doctrine, achievements.
func _v6() -> Dictionary:
	var state := make_state(first_ids(6), 180, 420, 606)
	state.best_stage = 900
	state.run_best_stage = 430
	state.gold = 123456
	state.shards = 77
	state.ascension.count = 12
	state.perks[catalog.perks[0].id] = 3
	state.upgrades[catalog.upgrades[0].id] = 9
	state.doctrine = catalog.doctrines[0].id
	state.achievements[catalog.achievements[0].id] = 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for unit: Unit in state.roster:
		for slot: int in DefEnums.GearSlot.size():
			unit.gear[slot] = LootRoller.make_item(_base(slot), catalog.rarity(5), 400, state.next_item_uid, rng, balance)
			state.next_item_uid += 1
	var relic_def: RelicDef = catalog.mythic_roster.mythics[0].relics[0]
	var relic := MythicRules.make_relic(relic_def, 400, state.next_item_uid, catalog, balance)
	state.next_item_uid += 1
	state.roster[0].gear[relic.slot] = relic
	for n: int in 3:
		var artifact := LootRoller.make_item(_base(0), catalog.rarity(6), 410, state.next_item_uid, rng, balance)
		artifact.effect = catalog.artifact_effects[n % catalog.artifact_effects.size()].id
		artifact.protected = n == 0
		state.next_item_uid += 1
		state.inventory.items.append(artifact)
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	for key: String in ADDED:
		data.erase(key)
	data["version"] = 6
	return data


func test_a_version_6_save_comes_through_whole() -> void:
	var old := _v6()
	check(SaveCheck.is_loadable(old), "the version 6 save is a sound save")
	check(SaveMigrations.needs_migration(old), "and needs migrating")
	var text := JSON.stringify(old)
	var data := SaveMigrations.migrate(old)
	check_eq(JSON.stringify(old), text, "migrating leaves the old save untouched (it is what the backup keeps)")
	check_eq(int(data["version"]), SaveMigrations.CURRENT, "it is brought to the current version")
	check(SaveMigrations.CURRENT >= 18, "which is at least 18")
	check(SaveCheck.problems(data).is_empty(), "the migrated save is sound: %s" % ", ".join(SaveCheck.problems(data)))
	for key: String in ADDED:
		check(data.has(key), "the migration adds \"%s\"" % key)
	var before := GameState.from_dict(_with_defaults(old))
	var state := GameState.from_dict(data)
	check_eq([state.gold, state.shards, state.ascension.count, state.best_stage, state.stage.stage], [123456, 77, 12, 900, int(old["stage"])], "gold, shards, ascensions and stages are as they were")
	check_eq(state.perks, before.perks, "perks")
	check_eq(state.upgrades, before.upgrades, "upgrades")
	check_eq(state.doctrine, catalog.doctrines[0].id, "the doctrine")
	check_eq(state.achievements, before.achievements, "achievements")
	check_eq(state.roster.size(), 6, "the roster")
	for i: int in state.roster.size():
		check_eq([state.roster[i].def_id, state.roster[i].level, state.roster[i].xp], [before.roster[i].def_id, 180, before.roster[i].xp], "unit %d keeps its level" % i)
		for slot: int in DefEnums.GearSlot.size():
			check_eq(state.roster[i].gear[slot].to_dict(), before.roster[i].gear[slot].to_dict(), "unit %d keeps slot %d" % [i, slot])
	check_eq(MythicRules.owned_relics(state).size(), 1, "the relic is still owned")
	check(state.roster[0].gear[MythicRules.owned_relics(state)[0].slot].relic, "and still worn")
	check_eq(state.inventory.items.size(), 3, "the bag's artifacts are there")
	check(state.inventory.items[0].protected and state.inventory.items[0].is_artifact(), "the protected one still protected")
	check_eq(state.inventory.items[1].effect, before.inventory.items[1].effect, "with their effects")
	# Every new system starts at its beginning.
	check_eq([state.active_seconds, state.void_cores, state.rift_tier, state.transcends, state.star_fragments, state.echoes], [0, 0, 0, 0, 0, 0], "no clock, cores, rift tier, transcendence, fragments or Echoes yet")
	check(state.supplies.is_empty() and state.constellation.is_empty() and state.relic_tiers.is_empty() and state.mastery.is_empty(), "no supplies, stars, awakened relics or mastery")
	check(state.expeditions.is_empty() and Array(state.materials) == [0, 0, 0] and state.lore.is_empty(), "no expeditions, materials or lore")
	check(state.gauntlet_run.is_empty() and state.season_run.is_empty() and state.mutators.is_empty(), "no gauntlet or season run")
	check(state.rebalance_pending, "its stage is to be checked once against the new enemies")
	for item: GearItem in Artifacts.all_pieces(state):
		check(item.rerolls == 0 and item.tier_ups == 0, "piece %d has never been forged" % item.uid)
	# It plays: the squad fights with what it has, and the first sync finds the lore it earned.
	var loop := StageLoop.new(balance, catalog, state)
	for _n: int in 300:
		loop.tick()
	check(loop.total_ticks == 300, "the migrated run fights on")
	check(LoreRules.sync(state, catalog, balance).has(&"first_watch"), "and what it had already earned unlocks")
	var again := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check_eq(again.roster[0].gear[0].to_dict(), state.roster[0].gear[0].to_dict(), "and it saves and loads at the new version")


## The old save with the migration's defaults, for reading "before" with today's reader.
func _with_defaults(old: Dictionary) -> Dictionary:
	return SaveMigrations.migrate(old)


func test_a_save_from_a_newer_build_is_not_migrated_down() -> void:
	var data := _v6()
	data["version"] = SaveMigrations.CURRENT + 1
	check(SaveMigrations.is_newer(data), "a save from a later build is recognised")
	check(not SaveMigrations.needs_migration(data), "and is not run through the migrations")


func test_the_first_transcendence_needs_depth_as_well_as_ascensions() -> void:
	var state := make_state(first_ids(4), 60, 90, 8)
	state.ascension.count = balance.transcend_min_ascensions
	state.transcend_best_stage = balance.transcend_min_stage - 1
	check(balance.transcend_min_stage >= 500, "the gate is deep: stage 500 or more")
	check(not TranscendRules.can_transcend(state, balance), "25 quick ascensions at shallow stages do not open it")
	check(not TranscendRules.plan(state, balance, catalog).allowed, "and the plan says so")
	state.transcend_best_stage = balance.transcend_min_stage
	check(TranscendRules.can_transcend(state, balance), "a run that reached the mark does")
	state.ascension.count -= 1
	check(not TranscendRules.can_transcend(state, balance), "but still not without the ascensions")
