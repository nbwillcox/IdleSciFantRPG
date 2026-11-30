extends "res://tests/test_case.gd"
## Enemy power that keeps up (ARCHITECTURE.md section 21, change 67): the stage curve, Rift
## Pressure, the boss hit cap, the turn-gauge ceiling, and where a run from before them stands.

const DEEP_STAGE: int = 100_000
const NOW: float = 1_800_000_000.0


func _hound() -> EnemyDef:
	return catalog.find_enemy(&"rift_hound")


func _boss() -> EnemyDef:
	return catalog.boss_enemies()[0]


func _super() -> EnemyDef:
	return catalog.super_boss_enemies()[0]


func test_the_curve_is_linear_through_its_band_and_compounds_past_it() -> void:
	var b := balance
	var hound := _hound()
	for stage: int in [6, 30, b.enemy_growth_linear_stages]:
		check_eq(EnemyScaling.hp(stage, hound, b), b.enemy_hp_base + b.enemy_hp_per_stage_x100 * stage / IntMath.PERCENT, "stage %d HP is the linear formula" % stage)
		check_eq(EnemyScaling.attack(stage, hound, b), b.enemy_atk_base + b.enemy_atk_per_stage_x100 * stage / IntMath.PERCENT, "stage %d attack is the linear formula" % stage)
	var band := b.enemy_growth_band_stages
	var first := b.enemy_growth_linear_stages + band
	var linear_hp := EnemyScaling.linear_hp(first, b)
	check_eq(EnemyScaling.hp(first, hound, b), IntMath.apply_pct(linear_hp, IntMath.PERCENT + b.enemy_hp_growth_pct), "one band past: HP x the growth percent")
	check_eq(EnemyScaling.grown(1000, first + band, b.enemy_hp_growth_pct, b),
		IntMath.apply_pct(IntMath.apply_pct(1000, IntMath.PERCENT + b.enemy_hp_growth_pct), IntMath.PERCENT + b.enemy_hp_growth_pct), "two bands compound")
	var half := EnemyScaling.grown(1000, b.enemy_growth_linear_stages + band / 2, b.enemy_hp_growth_pct, b)
	check(half > 1000 and half < IntMath.apply_pct(1000, IntMath.PERCENT + b.enemy_hp_growth_pct), "half a band is between (no step): %d" % half)
	var last := 0
	for stage: int in range(b.enemy_growth_linear_stages, b.enemy_growth_linear_stages + 4 * band):
		var hp := EnemyScaling.hp(stage, hound, b)
		check(hp >= last, "HP never falls from one stage to the next (stage %d)" % stage)
		last = hp
	check(EnemyScaling.attack(3000, hound, b) * EnemyScaling.linear_hp(3000, b) > EnemyScaling.hp(3000, hound, b) * (b.enemy_atk_base + b.enemy_atk_per_stage_x100 * 30),
		"attack grows faster than HP")
	check_eq(EnemyScaling.defense(3000, hound, b), IntMath.apply_pct(IntMath.linear_x100(b.enemy_def_base, b.enemy_def_per_stage_x100, 3000), hound.defense_pct), "defense stays linear")


func test_the_curve_cannot_overflow() -> void:
	var b := balance
	for def: EnemyDef in [_hound(), _boss(), _super()]:
		for asc: int in [0, 50, 5000]:
			var hp := EnemyScaling.hp(DEEP_STAGE, def, b, asc)
			var attack := EnemyScaling.attack(DEEP_STAGE, def, b, asc)
			check(hp > 0 and hp <= b.enemy_stat_max, "%s HP at stage %d, %d ascensions, is inside the clamp (%d)" % [def.id, DEEP_STAGE, asc, hp])
			check(attack > 0 and attack <= b.enemy_stat_max, "%s attack is inside the clamp (%d)" % [def.id, attack])
	check(b.enemy_stat_max < (1 << 62) / 1_000_000, "the clamp leaves six digits of headroom under int64")
	# The healer's "most hurt ally" compares HP shares: the first place a product could wrap.
	var leech := catalog.find_enemy(&"rift_leech")
	var enemies: Array[Combatant] = [CombatantFactory.from_enemy(0, leech, DEEP_STAGE, b), CombatantFactory.from_enemy(1, leech, DEEP_STAGE, b)]
	enemies[0].hp = enemies[0].max_hp / 3
	enemies[1].hp = enemies[1].max_hp / 2
	var party := make_party(first_ids(2), 50)
	for c: Combatant in party:
		c.dodge_pct = IntMath.PERCENT # Out of the leeches' reach, so the fight lasts to their heal.
	var battle := Battle.new(DEEP_STAGE, party, enemies, RngStreams.new(4), b, catalog)
	battle.run(400)
	var healed := -1
	for ev: Dictionary in battle.events:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.HEAL and healed < 0:
			healed = int(ev[BattleEvent.KEY_DST])
	check_eq(healed, enemies[0].id, "at a trillion HP the leech still heals the more hurt ally")
	for ev: Dictionary in battle.events:
		check(int(ev[BattleEvent.KEY_VALUE]) >= 0, "no event value wrapped negative")


func test_rift_pressure_grows_and_ascending_stays_a_gain() -> void:
	var b := balance
	check_eq(EnemyScaling.pressure_pct(0, b), IntMath.PERCENT, "no pressure before the first ascension")
	check_eq(EnemyScaling.pressure_pct(3, b), IntMath.PERCENT + 3 * b.pressure_pct_per_ascension, "a step per ascension")
	var cap := b.pressure_soft_cap_ascensions
	check_eq(EnemyScaling.pressure_pct(cap + 4, b), IntMath.PERCENT + cap * b.pressure_pct_per_ascension + 4 * b.pressure_pct_after_cap, "smaller steps past the soft cap")
	for n: int in 200:
		var now := EnemyScaling.pressure_pct(n, b)
		var next := EnemyScaling.pressure_pct(n + 1, b)
		check(next > now, "ascension %d leaves the next run's enemies stronger" % (n + 1))
		check(next * AscensionRules.stat_pct(n, b) < now * AscensionRules.stat_pct(n + 1, b), "and the party's own bonus grows faster (ascension %d)" % (n + 1))
	var hound := _hound()
	check(EnemyScaling.hp(100, hound, b, 1) > EnemyScaling.hp(100, hound, b, 0), "one ascension: measurably more HP at stage 100")
	check(EnemyScaling.attack(100, hound, b, 1) > EnemyScaling.attack(100, hound, b, 0), "and more attack")
	check_eq(EnemyScaling.defense(100, hound, b), EnemyScaling.defense(100, hound, b), "defense takes no pressure")
	var wave := StageSpawner.spawn(101, catalog, RngStreams.new(2), b, 10)
	var plain := StageSpawner.spawn(101, catalog, RngStreams.new(2), b, 0)
	check(wave[0].max_hp > plain[0].max_hp, "a spawned wave carries the run's pressure")
	var bad := balance_copy()
	bad.pressure_pct_per_ascension = bad.ascension_bonus_pct
	check(not bad.validate().is_empty(), "pressure as large as the ascension bonus is refused")
	var plan := AscensionRules.plan(make_state(first_ids(4), 60, 30, 5), b, catalog)
	check_eq(plan.pressure_pct_from, EnemyScaling.pressure_pct(0, b), "the plan states the pressure now")
	check_eq(plan.pressure_pct_to, EnemyScaling.pressure_pct(1, b), "and after")


func _one_blow(target: Combatant, power: int, shield: int = 0) -> Battle:
	var party := make_party(first_ids(1), 10)
	party[0].atb_fill = balance.atb_max
	party[0].active_skill = null
	party[0].power = power
	target.dodge_pct = 0
	target.atb_fill = 0
	target.reactions.clear()
	target.shield = shield
	var enemies: Array[Combatant] = [target]
	var battle := Battle.new(20, party, enemies, RngStreams.new(6), free_gauge(), catalog)
	battle.step()
	return battle


func _first(battle: Battle, kind: StringName) -> Dictionary:
	for ev: Dictionary in battle.events:
		if ev[BattleEvent.KEY_KIND] == kind:
			return ev
	return {}


func test_no_hit_takes_more_than_a_boss_hit_cap() -> void:
	var b := balance
	var cases: Array[Array] = [[_boss(), b.boss_hit_cap_pct, "boss"], [_super(), b.super_hit_cap_pct, "super boss"]]
	for case: Array in cases:
		var foe := CombatantFactory.from_enemy(0, case[0], 20, b)
		check_eq(foe.hit_cap_pct, int(case[1]), "a %s carries its cap" % case[2])
		var cap := IntMath.apply_pct(foe.max_hp, foe.hit_cap_pct)
		var battle := _one_blow(foe, foe.max_hp * 50)
		check_eq(foe.max_hp - foe.hp, cap, "a blow worth fifty of it takes exactly the cap from a %s" % case[2])
		var hit := _first(battle, BattleEvent.HIT)
		check(BattleEvent.has_flag(hit, BattleEvent.FLAG_CAPPED), "and the hit says CAPPED")
		check_eq(int(hit[BattleEvent.KEY_VALUE]), cap, "with the capped figure")
		check(IntMath.PERCENT / foe.hit_cap_pct >= 5, "so a %s takes at least five hits" % case[2])
	var small := CombatantFactory.from_enemy(0, _boss(), 20, b)
	var light := _one_blow(small, 1)
	check(not BattleEvent.has_flag(_first(light, BattleEvent.HIT), BattleEvent.FLAG_CAPPED), "an ordinary hit is not marked")
	var shielded := CombatantFactory.from_enemy(0, _boss(), 20, b)
	var soak := _one_blow(shielded, shielded.max_hp * 50, shielded.max_hp)
	check_eq(shielded.hp, shielded.max_hp, "the cap comes before a shield: a capped blow cannot strip a full shield and wound")
	check(BattleEvent.has_flag(_first(soak, BattleEvent.ABSORB), BattleEvent.FLAG_CAPPED), "the absorb says CAPPED too")
	var hound := CombatantFactory.from_enemy(0, _hound(), 20, b)
	check_eq(hound.hit_cap_pct, 0, "ordinary enemies have no cap")
	_one_blow(hound, hound.max_hp * 50)
	check_eq(hound.hp, 0, "and fall to one great blow")
	var mythic: MythicDef = catalog.mythic_roster.mythics[0]
	var met := MythicRules.spawn(mythic, make_party(first_ids(4), 300), 300, b, 0, catalog.mythic_roster)
	check_eq(met.hit_cap_pct, b.mythic_hit_cap_pct, "a mythic carries the mythic cap")
	var deep := MythicRules.spawn(mythic, make_party(first_ids(1), 1), 3000, b, 0, catalog.mythic_roster)
	check_eq(deep.max_hp, CombatantFactory.with_hp_passives(EnemyScaling.linear_hp_of(3000, mythic.enemy, b), mythic.enemy.skills),
		"a mythic's HP floor is the stage formula from before the curve")


func test_the_turn_gauge_ceiling_stretches_deep_fights_and_leaves_early_ones() -> void:
	var b := balance
	var party := make_party(first_ids(2), 10)
	party[0].atb_fill = b.atb_max * 5 # Past a turn a tick: read as a turn a tick.
	party[1].atb_fill = b.atb_max / 2
	var foe := CombatantFactory.from_enemy(0, _hound(), 20, b)
	foe.atb_fill = b.atb_max / 4
	var enemies: Array[Combatant] = [foe]
	Battle.new(20, party, enemies, RngStreams.new(1), b, catalog)
	check_eq(party[0].atb_fill, b.atb_fill_ceiling, "the fastest fills at the ceiling")
	check_eq(party[1].atb_fill, b.atb_fill_ceiling / 2, "half as fast stays half as fast")
	check_eq(foe.atb_fill, b.atb_fill_ceiling / 4, "enemies are scaled alike")
	var early := make_party(first_ids(2), 10)
	var fills: Array[int] = [early[0].atb_fill, early[1].atb_fill]
	check(fills[0] < b.atb_fill_ceiling, "a level-10 unit is under the ceiling")
	var early_foes: Array[Combatant] = [CombatantFactory.from_enemy(0, _hound(), 5, b)]
	Battle.new(5, early, early_foes, RngStreams.new(1), b, catalog)
	check_eq([early[0].atb_fill, early[1].atb_fill], fills, "an early battle is untouched")
	var off := free_gauge()
	var fast := make_party(first_ids(1), 10)
	fast[0].atb_fill = b.atb_max
	var off_foes: Array[Combatant] = [CombatantFactory.from_enemy(0, _hound(), 5, b)]
	Battle.new(5, fast, off_foes, RngStreams.new(1), off, catalog)
	check_eq(fast[0].atb_fill, b.atb_max, "a ceiling of 0 turns it off")


func test_a_run_from_before_the_curve_regroups_once_and_keeps_everything() -> void:
	var b := balance
	var old := make_state(first_ids(4), 40, 3000, 9).to_dict()
	old.erase("rebalance_pending")
	old["version"] = 6
	var data := SaveMigrations.migrate(old)
	check_eq(int(data["version"]), SaveMigrations.CURRENT, "a version 6 save migrates to the current version")
	check_eq(bool(data["rebalance_pending"]), true, "and is marked to be checked against the curve")
	check_eq(make_state(first_ids(1), 1, 1, 1).rebalance_pending, false, "a new run is not marked")
	var state := GameState.from_dict(data)
	state.best_stage = 3000
	state.gold = 123_456
	var levels: Array[int] = []
	for unit: Unit in state.roster:
		levels.append(unit.level)
	check(not Rebalance.can_clear(state, catalog, b, 3000), "level-40 units cannot hold stage 3000 any more")
	var before := JSON.stringify(state.to_dict())
	var fitted := Rebalance.fit(state, catalog, b)
	check_eq(JSON.stringify(state.to_dict()), before, "looking for the stage changes nothing")
	check(fitted >= b.stage_floor and fitted < 3000, "the deepest clearable stage is shallower (%d)" % fitted)
	check(Rebalance.can_clear(state, catalog, b, fitted) or fitted == b.stage_floor, "and the squad does clear it")
	check_eq(Rebalance.settle(state, catalog, b), fitted, "settling moves the run there")
	check_eq(state.stage.stage, fitted, "the stage moved")
	check_eq(state.rebalance_pending, false, "the mark is cleared")
	check_eq(state.best_stage, 3000, "best stage is kept for the records")
	check_eq(state.gold, 123_456, "gold is kept")
	for i: int in state.roster.size():
		check_eq(state.roster[i].level, levels[i], "levels are kept")
	check_eq(Rebalance.settle(state, catalog, b), fitted, "settling again moves nothing")
	var strong := make_state(first_ids(4), 400, 30, 9)
	strong.rebalance_pending = true
	check_eq(Rebalance.settle(strong, catalog, b), 30, "a run that holds its stage stays where it is")


func test_loading_a_marked_run_says_so_once() -> void:
	var saved_state: GameState = Game.state
	var saved_loop: StageLoop = Game.loop
	var data := make_state(first_ids(4), 40, 3000, 9).to_dict()
	data["rebalance_pending"] = true
	data["version"] = SaveMigrations.CURRENT
	data["last_seen_unix"] = NOW
	Game.load_run(data, NOW)
	var stage := Game.state.stage.stage
	check(stage < 3000, "the loaded run was moved back (%d)" % stage)
	check_eq(Game.rebalance_note(), Game.REBALANCE_NOTE % stage, "the note names the stage")
	check_eq(Game.loop.battle.stage, stage, "and the first battle is fought there")
	Game.rebalance_note_shown()
	check_eq(Game.rebalance_note(), "", "it is said once")
	var again := Game.state.to_dict()
	again["last_seen_unix"] = NOW
	Game.load_run(again, NOW)
	check_eq(Game.rebalance_note(), "", "a second load has nothing to say")
	check_eq(Game.state.stage.stage, stage, "and moves nothing")
	Game.stop()
	Game.state = saved_state
	Game.loop = saved_loop
