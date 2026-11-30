extends "res://tests/test_case.gd"
## Shipped data loads, validates, and matches the design numbers in ARCHITECTURE.md.


func test_balance_and_catalog_validate() -> void:
	check_eq(balance.validate(), PackedStringArray(), "balance problems")
	check_eq(catalog.validate(), PackedStringArray(), "catalog problems")
	check(catalog.find_unit(balance.starting_unit_id) != null, "starting unit exists")


func test_design_numbers() -> void:
	check_eq(balance.atb_base_fill, 40, "base fill 40 (section 6)")
	check_eq(balance.atb_max, 1000, "gauge 0-1000")
	check_eq(balance.ticks_per_second, 10, "10 ticks per second at 1x")
	check_eq(balance.speed_options, PackedInt32Array([1, 2, 4]), "1x, 2x, 4x")
	check_eq(balance.speed_unlock_ascensions, PackedInt32Array([0, 1, 2]), "1x always, 2x at ascension 1, 4x at ascension 2")
	check_eq(balance.boss_every, 10, "boss every tenth stage")
	check_eq(balance.wipe_knockback, 3, "wipe drops 3")
	check_eq(balance.stage_floor, 1, "floor stage 1")
	check_eq(balance.party_size, 4, "4 active")
	check_eq(balance.roster_max, 10, "roster 10")
	check_eq([balance.enemy_count_min, balance.enemy_count_max], [1, 5], "1 to 5 enemies")
	check_eq([balance.variance_min_pct, balance.variance_max_pct], [90, 110], "90-110% variance")
	check_eq(balance.reserve_xp_pct, 50, "reserves earn 50%")
	check_eq(balance.damage_number_pool, 64, "damage number pool of 64")


func test_units_cover_channels_and_flavors() -> void:
	var channels := {}
	var flavors := {}
	for def: UnitDef in catalog.units:
		channels[def.channel] = true
		flavors[def.flavor] = true
		check(not def.flavor_text.is_empty(), "%s has flavor text" % def.id)
	check_eq(channels.size(), DefEnums.Channel.size(), "every channel represented")
	check_eq(flavors.size(), DefEnums.Flavor.size(), "every flavor represented")
	check(catalog.basic_attack != null and catalog.basic_attack.effects.is_empty(), "basic attack has no effects yet")
