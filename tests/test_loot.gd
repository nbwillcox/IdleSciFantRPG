extends "res://tests/test_case.gd"
## Gold formula, drop ramp, rarity tiers, item level scaling, inventory, and equipping.

const ROLLS: int = 20000


func test_gold_formula_linear_in_stage_and_ascensions() -> void:
	# gold = base + per_stage x stage + per_ascension x ascensions
	for stage: int in [1, 10, 57, 400]:
		for asc: int in [0, 1, 5]:
			var expected: int = balance.gold_base + balance.gold_per_stage_x100 * stage / IntMath.PERCENT + balance.gold_per_ascension * asc
			check_eq(Economy.gold_per_kill(stage, asc, false, balance), expected, "gold at stage %d asc %d" % [stage, asc])
	check(Economy.gold_per_kill(100, 0, false, balance) > Economy.gold_per_kill(10, 0, false, balance), "rises with stage")
	check(Economy.gold_per_kill(10, 3, false, balance) > Economy.gold_per_kill(10, 0, false, balance), "rises with ascensions")
	check_eq(Economy.gold_per_kill(10, 0, true, balance), IntMath.apply_pct(Economy.gold_per_kill(10, 0, false, balance), balance.boss_gold_pct), "boss bonus")


func test_drop_ramp_25_per_20_stages_capped() -> void:
	var cases: Dictionary[int, int] = {1: 0, 19: 0, 20: 25, 39: 25, 40: 50, 60: 75, 80: 100, 99: 100, 500: 100}
	for stage: int in cases:
		check_eq(LootRoller.upgrade_chance_pct(stage, false, balance), cases[stage], "above-common chance at stage %d" % stage)
	check_eq(LootRoller.upgrade_chance_pct(20, true, balance), 50, "boss bonus")
	check_eq(LootRoller.upgrade_chance_pct(90, true, balance), 100, "boss still capped")


func test_ramp_follows_stage_not_ascension() -> void:
	check_eq(LootRoller.upgrade_chance_pct(1, false, balance), 0, "back at stage 1 the ramp is back at 0")


func _tier_counts(stage: int, boss: bool, ascensions: int) -> Dictionary[int, int]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var counts: Dictionary[int, int] = {}
	for _i: int in ROLLS:
		var tier := LootRoller.roll_tier(stage, boss, ascensions, catalog, rng, balance)
		counts[tier] = counts.get(tier, 0) + 1
	return counts


func test_simulated_drop_rates_match_design() -> void:
	var opening := _tier_counts(balance.opening_stages, false, 0)
	check_eq(opening.get(LootRoller.NO_DROP, 0), 0, "the opening's battles always drop")
	var early := _tier_counts(balance.opening_stages + 1, false, 0)
	var drops: int = ROLLS - early.get(LootRoller.NO_DROP, 0)
	check(abs(drops * IntMath.PERCENT / ROLLS - balance.drop_pct) <= 2, "drop chance near %d%% from the stage after the opening" % balance.drop_pct)
	check_eq(early.get(catalog.common_tier(), 0), drops, "stages 1-19: commons only")
	var mid := _tier_counts(40, false, 0)
	var mid_drops: int = ROLLS - mid.get(LootRoller.NO_DROP, 0)
	var above: int = mid_drops - mid.get(catalog.common_tier(), 0)
	check(abs(above * IntMath.PERCENT / mid_drops - 50) <= 2, "stage 40: about half above common")
	var late := _tier_counts(100, false, 0)
	check_eq(late.get(catalog.common_tier(), 0), 0, "stage 100: never common")
	check_eq(late.get(6, 0), 0, "no artifacts before the third ascension")
	var asc3 := _tier_counts(100, false, 3)
	check(asc3.get(6, 0) > 0, "artifacts from the third ascension")
	var boss := _tier_counts(100, true, 0)
	check(boss.get(LootRoller.NO_DROP, 0) == 0, "bosses always drop")
	check(boss.get(5, 0) > late.get(5, 0), "bosses roll higher tiers")


func test_rarity_tiers_and_bonus_counts() -> void:
	var names: Array[String] = []
	var bonus: Array[int] = []
	for r: RarityDef in catalog.rarities:
		names.append(r.display_name)
		bonus.append(r.bonus_stats)
	check_eq(names, ["Common", "Good", "Rare", "Majestic", "Legendary", "Glowing"] as Array[String], "six tiers")
	check_eq(bonus, [0, 1, 2, 3, 4, 5] as Array[int], "bonus stats per tier")
	check(catalog.rarity(6).has_special_effect and catalog.rarity(6).min_ascensions == 3, "red artifacts")


func test_item_level_scaling_is_linear() -> void:
	var def := catalog.find_gear(&"arc_blade")
	var common := catalog.rarity(1)
	var rng := RandomNumberGenerator.new()
	for ilvl: int in [1, 20, 100, 400]:
		var item := LootRoller.make_item(def, common, ilvl, 1, rng, balance)
		check_eq(item.item_level, ilvl, "item level kept")
		check_eq(item.main_value, def.base_stat + def.stat_per_item_level_x100 * ilvl / IntMath.PERCENT, "main stat at ilvl %d" % ilvl)
	var legendary := LootRoller.make_item(def, catalog.rarity(5), 100, 2, rng, balance)
	check_eq(legendary.affix_abilities.size(), 4, "legendary rolls 4 bonus stats")
	var distinct := {}
	for a: int in legendary.affix_abilities:
		distinct[a] = true
	check_eq(distinct.size(), 4, "bonus stats are distinct")
	check_eq(legendary.affix_values[0], IntMath.linear_x100(balance.affix_base, balance.affix_per_ilvl_x100, 100), "affix scales with ilvl")


func test_gear_raises_combat_stats() -> void:
	var def := catalog.find_unit(&"orin_coilheart")
	var unit := Unit.new(def.id, 10)
	var bare := CombatantFactory.from_unit(0, unit, def, 0, balance)
	var rng := RandomNumberGenerator.new()
	unit.gear[DefEnums.GearSlot.WEAPON] = LootRoller.make_item(catalog.find_gear(&"arc_blade"), catalog.rarity(1), 50, 1, rng, balance)
	unit.gear[DefEnums.GearSlot.ARMOR] = LootRoller.make_item(catalog.find_gear(&"plated_coat"), catalog.rarity(1), 50, 2, rng, balance)
	unit.gear[DefEnums.GearSlot.ACCESSORY] = LootRoller.make_item(catalog.find_gear(&"ember_sigil"), catalog.rarity(1), 50, 3, rng, balance)
	var geared := CombatantFactory.from_unit(0, unit, def, 0, balance)
	check_eq(geared.gear_power, unit.gear[0].main_value, "weapon power")
	check(geared.max_hp > bare.max_hp + unit.gear[1].main_value - 1, "armor HP plus STR HP")
	check(geared.channel_mod > bare.channel_mod, "STR accessory raises melee mod")
	unit.gear[DefEnums.GearSlot.WEAPON] = LootRoller.make_item(catalog.find_gear(&"arc_blade"), catalog.rarity(6), 50, 4, rng, balance)
	check_eq(CombatantFactory.from_unit(0, unit, def, 0, balance).damage_pct, IntMath.PERCENT + balance.artifact_damage_pct, "artifact effect")


func test_equip_swaps_with_bag() -> void:
	var ids: Array[StringName] = [&"orin_coilheart"]
	var state := make_state(ids, 5, 1, 3)
	var rng := RandomNumberGenerator.new()
	var first := LootRoller.make_item(catalog.find_gear(&"arc_blade"), catalog.rarity(1), 10, 1, rng, balance)
	var second := LootRoller.make_item(catalog.find_gear(&"rivet_maul"), catalog.rarity(2), 20, 2, rng, balance)
	state.inventory.items.append_array([first, second] as Array[GearItem])
	check(EquipRules.equip(state, 0, 1), "equip first")
	check(EquipRules.equip(state, 0, 2), "equip second")
	check_eq(state.roster[0].gear[DefEnums.GearSlot.WEAPON].uid, 2, "second worn")
	check(state.inventory.find(1) != null, "first back in bag")
	check(not EquipRules.equip(state, 0, 999), "unknown uid refused")


func test_auto_equip_takes_upgrades_only() -> void:
	var ids: Array[StringName] = [&"vex_hollowpoint"]
	var state := make_state(ids, 5, 1, 3)
	var rng := RandomNumberGenerator.new()
	state.inventory.items.append(LootRoller.make_item(catalog.find_gear(&"sigil_revolver"), catalog.rarity(3), 40, 1, rng, balance))
	state.inventory.items.append(LootRoller.make_item(catalog.find_gear(&"arc_blade"), catalog.rarity(1), 10, 2, rng, balance))
	var changes := EquipRules.auto_equip(state, catalog, balance)
	check_eq(changes.size(), 1, "one upgrade")
	check_eq(state.roster[0].gear[DefEnums.GearSlot.WEAPON].uid, 1, "the better weapon")
	check_eq(EquipRules.auto_equip(state, catalog, balance).size(), 0, "nothing left to upgrade")


func test_full_bag_discards_lowest() -> void:
	var inv := Inventory.new()
	var rng := RandomNumberGenerator.new()
	var b := balance_copy()
	for i: int in 3:
		inv.add(LootRoller.make_item(catalog.find_gear(&"arc_blade"), catalog.rarity(1), 50 + i, i + 1, rng, b), 3, b)
	var dropped := inv.add(LootRoller.make_item(catalog.find_gear(&"arc_blade"), catalog.rarity(1), 5, 9, rng, b), 3, b)
	check(dropped != null and dropped.uid == 9, "the weakest piece goes")
	check_eq(inv.items.size(), 3, "bag stays at capacity")


func test_first_artifact_flagged_once() -> void:
	var state := make_state(first_ids(balance.party_size), 200, 100, 5)
	state.ascension.count = 3
	var loop := StageLoop.new(balance, catalog, state)
	var firsts: int = 0
	var artifacts: int = 0
	for _i: int in 60000:
		loop.tick()
		for ev: Dictionary in loop.outbox:
			if ev[BattleEvent.KEY_KIND] == BattleEvent.DROP and BattleEvent.has_flag(ev, BattleEvent.FLAG_ARTIFACT):
				artifacts += 1
				if BattleEvent.has_flag(ev, BattleEvent.FLAG_FIRST):
					firsts += 1
		loop.outbox.clear()
	check(artifacts > 0, "artifacts dropped (%d)" % artifacts)
	check_eq(firsts, 1, "only the first is flagged")
	check(state.artifacts_seen, "state remembers")
