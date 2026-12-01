extends "res://tests/test_case.gd"
## Unit mastery and awakenings (ARCHITECTURE.md section 21, change 83): seconds of active play
## in the squad raise a unit's mastery; each level adds health and damage, the second skill
## arrives at mastery_skill_level and fires in auto and by command, the top level awakens the
## unit; nothing is earned while away; ascension and transcendence leave it alone.

const FRAME: float = 1.0 / 60.0
const NOW: float = 1_800_000_000.0
const AWAY_S: float = 7200.0
const STAGE: int = 21
const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const PHONES: Array[Vector2] = [Vector2(360, 640), Vector2(390, 844), Vector2(844, 390)]

var _saved_state: GameState
var _saved_loop: StageLoop
var _saved_running: bool = false


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for _i: int in count:
		await _tree().process_frame


func _keep() -> void:
	_saved_state = Game.state
	_saved_loop = Game.loop
	_saved_running = Game.running
	ActivePlay.reset()


func _restore() -> void:
	Game.stop()
	Game.state = _saved_state
	Game.loop = _saved_loop
	Game.running = _saved_running
	Game.take_clock_note()
	ActivePlay.reset()
	UiNav.reset()
	Layout.reset()


## A fighter for `id` at level 30 with `mastery` levels.
func _fighter(id: StringName, mastery: int) -> Combatant:
	var def := catalog.find_unit(id)
	var c := CombatantFactory.from_unit(0, Unit.new(id, 30), def, 0, balance)
	MasteryRules.apply(c, def, mastery, balance)
	return c


## One unit (a full gauge every tick, `mastery` levels) against three sturdy rift hounds that
## never act.
func _battle(id: StringName, mastery: int, manual: bool) -> Battle:
	var unit := _fighter(id, mastery)
	unit.atb_fill = balance.atb_max
	unit.atb = 0
	unit.dodge_pct = 0
	var enemies: Array[Combatant] = []
	for slot: int in 3:
		var foe := CombatantFactory.from_enemy(slot, catalog.find_enemy(&"rift_hound"), STAGE, balance)
		foe.atb_fill = 0
		foe.atb = 0
		foe.dodge_pct = 0
		foe.max_hp *= 500
		foe.hp = foe.max_hp
		enemies.append(foe)
	var party: Array[Combatant] = [unit]
	var battle := Battle.new(STAGE, party, enemies, RngStreams.new(5), free_gauge(), catalog)
	if manual:
		battle.set_manual(true, false)
	return battle


func _until_ready(battle: Battle) -> void:
	var guard := 0
	while not battle.is_waiting() and not battle.is_over() and guard < 500:
		battle.step()
		guard += 1


func _foe(battle: Battle) -> Combatant:
	for c: Combatant in battle.combatants:
		if c.side == DefEnums.Side.ENEMY and c.is_alive():
			return c
	return null


## The skill ids announced from event `from` on, in order.
func _skills_used(battle: Battle, from: int = 0) -> Array[StringName]:
	var out: Array[StringName] = []
	for i: int in range(from, battle.events.size()):
		if battle.events[i][BattleEvent.KEY_KIND] == BattleEvent.SKILL:
			out.append(battle.events[i][BattleEvent.KEY_DEF])
	return out


func test_every_unit_has_a_second_skill_and_an_awakened_passive() -> void:
	check_eq(catalog.units.size(), 20, "twenty units")
	check_eq(MasteryRules.max_level(balance), 10, "ten mastery levels")
	check(balance.mastery_skill_level == 5, "the second skill comes at mastery 5")
	var seen: Dictionary[StringName, bool] = {}
	for def: UnitDef in catalog.units:
		var skill := def.mastery_skill
		var passive := def.awakened_passive
		check(skill != null and skill.is_active() and skill.channel == def.channel, "%s has a second active from its own channel" % def.id)
		check(passive != null and passive.kind == DefEnums.SkillKind.PASSIVE and not passive.effects.is_empty(), "%s has an awakened passive" % def.id)
		if skill == null or passive == null:
			continue
		check(not seen.has(skill.id) and not seen.has(passive.id), "%s shares neither with another unit" % def.id)
		seen[skill.id] = true
		seen[passive.id] = true
		check(catalog.find_skill(skill.id) == skill and catalog.find_skill(passive.id) == passive, "%s's pair is in the catalog" % def.id)
		check(not def.skills.has(skill), "%s's second skill is not one it starts with" % def.id)
		check(not skill.description.is_empty() and not passive.description.is_empty(), "%s's pair is described" % def.id)
	check_eq(seen.size(), 40, "forty new skills in all")
	check(catalog.validate().is_empty(), "the catalog is sound: %s" % ", ".join(catalog.validate()))
	check(balance.validate().is_empty(), "the balance is sound: %s" % ", ".join(balance.validate()))


func test_levels_come_from_seconds_in_the_squad() -> void:
	var marks := balance.mastery_xp
	check_eq(MasteryRules.level_for(0, balance), 0, "a new unit has no mastery")
	check_eq(MasteryRules.level_for(marks[0] - 1, balance), 0, "one second short of the first mark is still 0")
	check_eq(MasteryRules.level_for(marks[0], balance), 1, "the mark itself is level 1")
	check_eq(MasteryRules.level_for(marks[4], balance), 5, "the fifth mark is level 5")
	check_eq(MasteryRules.level_for(marks[9] * 3, balance), 10, "and nothing passes the top")
	var state := make_state(first_ids(balance.party_size + 1), 10, 5, 1)
	var fielded := MasteryRules.fielded(state)
	check_eq(fielded.size(), balance.party_size, "the active squad is fielded")
	var reserve := state.roster[balance.party_size].def_id
	check(not fielded.has(reserve), "the reserve unit is not")
	check(MasteryRules.grant(state, fielded, marks[0] - 1, balance).is_empty(), "short of the mark nobody rises")
	check_eq(MasteryRules.progress(state, fielded[0], balance), PackedInt32Array([marks[0] - 1, marks[0]]), "the bar shows the way to level 1")
	check_eq(MasteryRules.grant(state, fielded, 1, balance), fielded, "at the mark the whole squad rises")
	check_eq(MasteryRules.level(state, fielded[0], balance), 1, "to level 1")
	check_eq(MasteryRules.progress(state, fielded[0], balance), PackedInt32Array([0, marks[1] - marks[0]]), "and the bar starts again")
	check_eq(MasteryRules.xp(state, reserve), 0, "the reserve unit earned nothing")
	check(MasteryRules.grant(state, fielded, 0, balance).is_empty() and MasteryRules.grant(state, fielded, -5, balance).is_empty(), "no time earns nothing")
	MasteryRules.grant(state, fielded, marks[9] * 2, balance)
	check_eq(MasteryRules.xp(state, fielded[0]), marks[9], "mastery stops at the top mark")
	check(MasteryRules.is_awakened(MasteryRules.level(state, fielded[0], balance), balance), "where the unit is awakened")
	check(MasteryRules.grant(state, fielded, 100, balance).is_empty(), "and more time changes nothing")
	check_eq(MasteryRules.progress(state, fielded[0], balance), PackedInt32Array([1, 1]), "an awakened unit's bar is full")


func test_each_level_adds_health_and_damage_and_the_unlocks_come_on_time() -> void:
	var id: StringName = &"kael_voltguard"
	var def := catalog.find_unit(id)
	var plain := _fighter(id, 0)
	check(plain.mastery_skill == null and not plain.awakened, "no mastery, nothing extra")
	for mastery: int in range(1, MasteryRules.max_level(balance)):
		var c := _fighter(id, mastery)
		check_eq(c.max_hp, IntMath.apply_pct(plain.max_hp, IntMath.PERCENT + balance.mastery_hp_pct * mastery), "mastery %d: max HP" % mastery)
		check_eq(c.hp, c.max_hp, "mastery %d: it starts whole" % mastery)
		check_eq(c.damage_pct, plain.damage_pct + balance.mastery_damage_pct * mastery, "mastery %d: damage" % mastery)
		check_eq(c.mastery_skill, def.mastery_skill if mastery >= balance.mastery_skill_level else null, "mastery %d: the second skill" % mastery)
		check(not c.awakened and c.shield == plain.shield, "mastery %d: not awakened yet" % mastery)
	var top := MasteryRules.max_level(balance)
	var awake := _fighter(id, top)
	check(awake.awakened and awake.mastery_skill == def.mastery_skill, "the top level awakens the unit")
	# Standing Wave: +10% max HP on top of the levels, and a shield of 25% of it.
	var leveled := IntMath.apply_pct(plain.max_hp, IntMath.PERCENT + balance.mastery_hp_pct * top)
	check_eq(awake.max_hp, IntMath.apply_pct(leveled, 110), "its passive raises max HP")
	check_eq(awake.shield, IntMath.apply_pct(awake.max_hp, 25), "and it starts behind a shield")
	check_eq(_fighter(id, 99).max_hp, awake.max_hp, "a level past the top counts as the top")


func test_awakened_passives_of_every_kind_reach_the_fighter() -> void:
	var top := MasteryRules.max_level(balance)
	var levels := balance.mastery_damage_pct * top
	var sharp := _fighter(&"temperance_gauss", top)
	check_eq(sharp.crit_pct, 20, "True Calibration: critical chance")
	check(sharp.crit_damage_pct >= balance.crit_damage_pct, "and a critical hit is worth the usual")
	check_eq(sharp.damage_pct, _fighter(&"temperance_gauss", 0).damage_pct + levels + 10, "and damage")
	var quick := _fighter(&"wick_cogspark", top)
	check_eq(quick.atb_fill, maxi(balance.atb_min_fill, IntMath.apply_pct(_fighter(&"wick_cogspark", 0).atb_fill, 120)), "Zero Patience: faster turns")
	check_eq(_fighter(&"orin_coilheart", top).atb, IntMath.apply_pct(balance.atb_max, 50), "Bottled Lightning: half a gauge at the start")
	check_eq(_fighter(&"sable_quickhex", top).atb, IntMath.apply_pct(balance.atb_max, 90), "Before the Echo adds to Quickdraw's head start")
	check_eq(_fighter(&"vex_hollowpoint", top).damage_pct, _fighter(&"vex_hollowpoint", 0).damage_pct + levels + 20, "Carved Rounds: damage")
	var old := _fighter(&"brask_ironvane", top)
	check_eq(old.shield, IntMath.apply_pct(old.max_hp, 10), "Old Iron: a starting shield from the final max HP")
	for def: UnitDef in catalog.units:
		var c := _fighter(def.id, top)
		check(c.awakened and c.max_hp > 0 and c.hp == c.max_hp and c.atb <= balance.atb_max and c.crit_pct <= IntMath.PERCENT, "%s awakens whole" % def.id)


func test_the_squad_fights_with_its_mastery() -> void:
	var state := make_state(first_ids(balance.party_size), 40, STAGE, 77)
	var ids := MasteryRules.fielded(state)
	state.mastery[ids[0]] = MasteryRules.xp_for(MasteryRules.max_level(balance), balance)
	state.mastery[ids[1]] = MasteryRules.xp_for(balance.mastery_skill_level, balance)
	var fighters := StageLoop.party_fighters(state, catalog, balance)
	check(fighters[0].awakened and fighters[0].mastery_skill != null, "the awakened unit fights awakened")
	check(not fighters[1].awakened and fighters[1].mastery_skill == catalog.find_unit(ids[1]).mastery_skill, "the mastery 5 unit brings its second skill")
	check(fighters[2].mastery_skill == null, "a unit without mastery brings none")
	var loop := StageLoop.new(balance, catalog, state)
	var flagged: Array[int] = []
	for ev: Dictionary in loop.battle.events:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.SPAWN and BattleEvent.has_flag(ev, BattleEvent.FLAG_AWAKENED):
			flagged.append(int(ev[BattleEvent.KEY_SRC]))
	check_eq(flagged, [0], "and only its arrival is marked awakened for the views")


func test_a_mythic_is_sized_against_the_second_skills_it_meets() -> void:
	check_eq(MythicRules.skill_damage_pct(catalog.find_skill(&"steam_lance")), 260, "one heavy hit counts in full")
	check_eq(MythicRules.skill_damage_pct(catalog.find_skill(&"forty_bolts")), 360, "a volley counts every bolt")
	check_eq(MythicRules.skill_damage_pct(catalog.find_skill(&"volt_wall")), 50, "a sweep counts once against a lone foe")
	check_eq(MythicRules.skill_damage_pct(catalog.find_skill(&"null_field")), 0, "a skill that deals nothing counts nothing")
	var roster := catalog.mythic_roster
	const FLOOR_STAGE: int = 1 # Where the stage's own HP floor is far below what the squad's damage asks for.
	check(roster.mastery_skill_hp_pct > 0, "the roster answers second skills")
	var quiet: MythicRoster = roster.duplicate()
	quiet.mastery_skill_hp_pct = 0
	var mythic := roster.mythics[0]
	var ids := first_ids(balance.party_size)
	var trained: Array[Combatant] = []
	var unskilled: Array[Combatant] = []
	for slot: int in ids.size():
		for into: Array[Combatant] in [trained, unskilled]:
			var def := catalog.find_unit(ids[slot])
			var c := CombatantFactory.from_unit(slot, Unit.new(ids[slot], 300), def, 0, balance)
			MasteryRules.apply(c, def, balance.mastery_skill_level, balance)
			into.append(c)
	for c: Combatant in unskilled:
		c.mastery_skill = null # The same fighters, as the mythic would size them without their second skills.
	var bare := MythicRules.spawn(mythic, unskilled, FLOOR_STAGE, balance, 0, roster)
	var by_damage := MythicRules.spawn(mythic, trained, FLOOR_STAGE, balance, 0, quiet)
	var full := MythicRules.spawn(mythic, trained, FLOOR_STAGE, balance, 0, roster)
	check(by_damage.max_hp > bare.max_hp, "what the second skills deal is counted into its health (%d > %d)" % [by_damage.max_hp, bare.max_hp])
	check_eq(full.max_hp, IntMath.apply_pct(by_damage.max_hp, IntMath.PERCENT + roster.mastery_skill_hp_pct * ids.size()), "and each second skill adds the roster's share on top")
	check_eq(full.hp, full.max_hp, "it starts whole")
	check_eq(full.power, bare.power, "it hits no harder for them")
	check_eq(full.reduction, bare.reduction, "and is no better armored")
	check_eq(MythicRules.spawn(mythic, unskilled, FLOOR_STAGE, balance, 0, roster).max_hp, bare.max_hp, "a squad without second skills meets the mythic it always met")


func test_the_second_skill_fires_on_its_own_cadence_in_auto() -> void:
	var id: StringName = &"kael_voltguard" # Cleave every 3rd turn, Volt Wall every 5th.
	var def := catalog.find_unit(id)
	var first := def.skills[0]
	var second := def.mastery_skill
	check(first.every_turns == 3 and second.every_turns == 5, "the cadences this test counts on")
	var battle := _battle(id, balance.mastery_skill_level, false)
	for _n: int in 15:
		battle.step()
	var unit := battle.combatants[0]
	check_eq(unit.turns, 15, "fifteen turns taken")
	check_eq(_skills_used(battle), [first.id, second.id, first.id, first.id, second.id, first.id, second.id] as Array[StringName],
		"Cleave on 3, 6, 9, 12 and Volt Wall on 5, 10, 15: where both fall due, the second skill goes")
	check(unit.shield > 0, "Volt Wall raised its shield")
	var before := _battle(id, balance.mastery_skill_level - 1, false)
	for _n: int in 15:
		before.step()
	check(not _skills_used(before).has(second.id), "one level short, it is never used")


func test_the_second_skill_answers_a_manual_command() -> void:
	var id: StringName = &"kael_voltguard"
	var second := catalog.find_unit(id).mastery_skill
	var battle := _battle(id, balance.mastery_skill_level, true)
	var unit := battle.combatants[0]
	check_eq(battle.skills_of(unit), [unit.active_skill, second] as Array[SkillDef], "the command menu lists both skills")
	battle.step()
	check(battle.is_waiting(), "the unit waits for its command")
	check_eq(battle.skill_cooldown(unit, 1), second.every_turns - 1, "the second skill is first ready on its every_turns-th turn")
	check_eq(battle.command(0, Battle.Command.SKILL, _foe(battle).id, 1), Battle.Refusal.COOLDOWN, "and refused before it")
	for _n: int in second.every_turns - 1:
		battle.command(0, Battle.Command.ATTACK, _foe(battle).id)
		_until_ready(battle)
	check_eq(battle.skill_cooldown(unit, 1), 0, "ready on that turn")
	check_eq(battle.skill_cooldown(unit, 0), 0, "the first skill, unused, is ready too")
	var from := battle.events.size()
	check_eq(battle.command(0, Battle.Command.SKILL, _foe(battle).id, 1), Battle.Refusal.OK, "and usable by hand")
	check_eq(_skills_used(battle, from), [second.id] as Array[StringName], "it is the second skill that fires")
	_until_ready(battle)
	check_eq(battle.skill_cooldown(unit, 1), second.every_turns - 1, "then it cools down")
	check_eq(battle.skill_cooldown(unit, 0), 0, "without touching the first skill's rhythm")
	check_eq(battle.command(0, Battle.Command.SKILL, _foe(battle).id, 0), Battle.Refusal.OK, "which can be used on the next turn")
	check_eq(battle.command(0, Battle.Command.SKILL, _foe(battle).id, 2), Battle.Refusal.NOT_READY, "a turn is one command")
	_until_ready(battle)
	check_eq(battle.command(0, Battle.Command.SKILL, _foe(battle).id, 2), Battle.Refusal.NO_SKILL, "and there is no third skill")
	# AUTO in manual mode takes the turn as the unit would on its own.
	var auto := _battle(id, balance.mastery_skill_level, true)
	for _n: int in second.every_turns:
		_until_ready(auto)
		auto.command(0, Battle.Command.AUTO)
	check(_skills_used(auto).has(second.id), "left on AUTO, the unit uses it on its cadence")


func test_only_the_fielded_squad_earns_and_only_while_the_player_is_here() -> void:
	_keep()
	Game.state = make_state(first_ids(balance.party_size + 1), 20, 25, 99)
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	Game.running = true
	var state := Game.state
	var fielded := MasteryRules.fielded(state)
	var reserve := state.roster[balance.party_size].def_id
	for _n: int in 150:
		ActivePlay.advance(FRAME)
	check_eq(state.active_seconds, 2, "2.5 s of play is two whole seconds")
	for id: StringName in fielded:
		check_eq(MasteryRules.xp(state, id), 2, "%s earned both" % id)
	check_eq(MasteryRules.xp(state, reserve), 0, "the reserve unit earned nothing")
	var before := state.mastery.duplicate()
	Game.paused = true
	for _n: int in 120:
		ActivePlay.advance(FRAME)
	Game.paused = false
	check_eq(state.mastery, before, "the pause menu earns nothing")
	ActivePlay.set_focused(false)
	for _n: int in 120:
		ActivePlay.advance(FRAME)
		Game.loop.tick()
	ActivePlay.set_focused(true)
	check_eq(state.mastery, before, "nor does a window that lost focus, though the squad fights on")
	ActivePlay.clock.idle_s = float(balance.active_idle_grace_s) + 1.0
	for _n: int in 600:
		ActivePlay.advance(FRAME)
		Game.loop.tick()
	check_eq(state.mastery, before, "nor a game left open and untouched")
	ActivePlay.note_input()
	for _n: int in 60:
		ActivePlay.advance(FRAME)
	check_eq(MasteryRules.xp(state, fielded[0]), 3, "back and playing, it is earned again")
	_restore()


func test_time_away_earns_no_mastery() -> void:
	_keep()
	var state := make_state(first_ids(3), 20, 25, 99)
	state.mastery[state.roster[0].def_id] = balance.mastery_xp[0] - 1 # One second short of level 1.
	var loop := StageLoop.new(balance, catalog, state)
	for _n: int in 500:
		loop.tick()
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	data["version"] = SaveMigrations.CURRENT
	data["last_seen_unix"] = NOW - AWAY_S
	var ticks_before := int((data["records"] as Dictionary).get(Records.TICKS, 0))
	var reached: Array[StringName] = []
	var listen := func(id: StringName, _level: int) -> void: reached.append(id)
	Events.mastery_reached.connect(listen)
	Game.load_run(data, NOW)
	check(Game.is_catching_up(), "two hours away queues the catch-up")
	while Game.is_catching_up():
		ActivePlay.advance(FRAME)
		Game.call("_run_catch_up_chunk", balance.offline_chunk_ticks)
	check_eq(int(Game.state.records.get(Records.TICKS, 0)) - ticks_before, int(AWAY_S) * balance.ticks_per_second, "the squad fought the whole two hours")
	check_eq(Game.state.mastery, state.mastery, "and its mastery is where it was")
	check_eq(MasteryRules.level(Game.state, state.roster[0].def_id, balance), 0, "still one second short")
	check(reached.is_empty(), "nothing was announced")
	Events.mastery_reached.disconnect(listen)
	_restore()


func test_a_new_level_is_announced_once_and_saved() -> void:
	_keep()
	Game.state = make_state(first_ids(2), 20, 25, 99)
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	var first := Game.state.roster[0].def_id
	Game.state.mastery[first] = balance.mastery_xp[4] - 1
	var reached: Array = []
	var listen := func(id: StringName, level: int) -> void: reached.append([id, level])
	Events.mastery_reached.connect(listen)
	Game.gain_mastery(1)
	Game.gain_mastery(1)
	check_eq(reached, [[first, 5]], "only the unit that rose is announced, once, with its new level")
	Game.gain_mastery(0)
	check_eq(reached.size(), 1, "no time, no news")
	Events.mastery_reached.disconnect(listen)
	_restore()


func test_mastery_survives_ascension_and_transcendence() -> void:
	var state := make_state(first_ids(balance.party_size + 1), balance.ascension_min_level + 20, 640, 4242)
	state.ascension.count = balance.transcend_min_ascensions
	state.best_stage = 900
	state.run_start_stage = 1
	state.run_best_stage = 700
	state.transcend_best_stage = 850
	var ids := MasteryRules.fielded(state)
	var top := MasteryRules.max_level(balance)
	state.mastery[ids[0]] = MasteryRules.xp_for(top, balance)
	state.mastery[ids[1]] = MasteryRules.xp_for(balance.mastery_skill_level, balance) + 17
	var before := state.mastery.duplicate()
	check(AscensionRules.ascend(state, balance, catalog) >= 0, "the run ascends")
	check_eq(state.mastery, before, "ascension leaves mastery alone")
	var fighters := StageLoop.party_fighters(state, catalog, balance)
	check(fighters[0].awakened, "the awakened unit is still awakened in the new run")
	check(fighters[1].mastery_skill == catalog.find_unit(ids[1]).mastery_skill, "and the second skill is still learned")
	state.ascension.count = maxi(state.ascension.count, balance.transcend_min_ascensions)
	var transcends := state.transcends
	TranscendRules.transcend(state, balance, catalog)
	check_eq(state.transcends, transcends + 1, "the save transcends")
	check_eq(state.mastery, before, "transcendence leaves mastery alone")
	fighters = StageLoop.party_fighters(state, catalog, balance)
	check(fighters[0].awakened and fighters[0].mastery_skill != null, "the awakened unit is still awakened after it")
	check(MasteryRules.level(state, ids[1], balance) == balance.mastery_skill_level, "and nobody lost a level")


func test_mastery_is_saved_and_an_older_save_starts_without_it() -> void:
	var state := make_state(first_ids(3), 20, 25, 7)
	state.mastery[state.roster[0].def_id] = 4321
	state.mastery[&"wick_cogspark"] = 12 # A unit this run has not hired keeps what it earned.
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	check_eq(GameState.from_dict(data).mastery, state.mastery, "mastery round-trips through a save")
	check(SaveMigrations.CURRENT >= 15, "mastery arrived with save version 15")
	var old: Dictionary = data.duplicate(true)
	old.erase("mastery")
	old["version"] = 14
	var moved := SaveMigrations.migrate(old)
	check_eq(int(moved["version"]), SaveMigrations.CURRENT, "a version 14 save is brought up to date")
	check(moved.get("mastery") is Dictionary, "with a mastery block")
	var loaded := GameState.from_dict(moved)
	check(loaded.mastery.is_empty(), "and no mastery")
	check_eq(loaded.gold, state.gold, "the rest of the save is as it was")
	check_eq(MasteryRules.level(loaded, state.roster[0].def_id, balance), 0, "every unit starts at mastery 0")
	var odd: Dictionary = data.duplicate(true)
	odd["mastery"] = "nonsense"
	check(GameState.from_dict(odd).mastery.is_empty(), "a mangled mastery block reads as none")


func test_a_season_squad_earns_for_the_main_save_and_fights_without_it() -> void:
	_keep()
	var main := make_state(first_ids(3), 20, 25, 7)
	var season := SeasonRules.new_run(1, catalog, balance)
	var starter := season.roster[0].def_id
	main.mastery[starter] = MasteryRules.xp_for(MasteryRules.max_level(balance) - 1, balance)
	Game.state = season
	Game.loop = StageLoop.new(balance, catalog, season)
	Game.set("_season_main", main)
	Game.in_season = true
	var before := MasteryRules.xp(main, starter)
	Game.gain_mastery(30)
	check_eq(MasteryRules.xp(main, starter), before + 30, "the season squad's time lands in the main save")
	check(season.mastery.is_empty(), "the season run itself holds no mastery")
	var fighter := StageLoop.party_fighters(season, catalog, balance)[0]
	check(fighter.mastery_skill == null and not fighter.awakened, "and its squad fights without any, like every season run")
	Game.in_season = false
	Game.set("_season_main", null)
	_restore()


func test_the_text_names_the_next_unlock() -> void:
	var def := catalog.find_unit(&"kael_voltguard")
	check_eq(UnitText.mastery_title(0, balance), "MASTERY 0", "a new unit's title")
	check_eq(UnitText.mastery_title(10, balance), "AWAKENED", "an awakened unit's")
	check_eq(UnitText.mastery_next(def, 0, balance), "Next: Volt Wall at mastery 5", "first the second skill, by name")
	check_eq(UnitText.mastery_next(def, 5, balance), "Next: awakens at mastery 10 (Standing Wave)", "then the awakening, with its passive")
	check_eq(UnitText.mastery_next(def, 10, balance), "Passive: Standing Wave", "then what it awakened with")
	check_eq(UnitText.mastery_bonus(4, balance), "Mastery 4 of 10: +8% max HP, +8% damage.", "the bonus in plain numbers")
	var locked := UnitText.mastery_lines(def, 4, balance)
	check(locked[1].begins_with("Volt Wall (mastery 5): ") and locked[2].begins_with("Standing Wave (mastery 10): "), "locked unlocks say when they come")
	var open := UnitText.mastery_lines(def, 10, balance)
	check(open[1].begins_with("Volt Wall: ") and open[2].begins_with("Standing Wave: "), "unlocked ones do not")
	check(UnitText.unit_tooltip(def, 30, balance, 4).contains("Volt Wall (mastery 5)"), "the tooltip carries it")
	check(not UnitText.unit_tooltip(def, 30, balance).contains("Volt Wall"), "unless no mastery was asked for")


func _open_recruit(state: GameState) -> Array:
	_keep()
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	Game.stop()
	Game.state = state
	Game.loop = StageLoop.new(balance, catalog, state)
	var panel: OverlayPanel = view.get_node("Overlays/Recruit")
	panel.open()
	return [view, panel]


func _close_view(view: Control) -> void:
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	_restore()


## A run of five units: mastery 4 and half way to 5, mastery 5, awakened, and two with none;
## Wick (not hired) has mastery 7 from a season.
func _mastered_state() -> GameState:
	var state := make_state(first_ids(5), 40, 30, 11)
	state.gold = 10
	var marks := balance.mastery_xp
	state.mastery[state.roster[0].def_id] = marks[3] + (marks[4] - marks[3]) / 2
	state.mastery[state.roster[1].def_id] = marks[4]
	state.mastery[state.roster[2].def_id] = marks[9]
	state.mastery[&"wick_cogspark"] = marks[6]
	return state


func test_roster_tiles_and_recruit_rows_show_mastery_and_the_next_unlock() -> void:
	var state := _mastered_state()
	var opened := _open_recruit(state)
	var view: Control = opened[0]
	var panel: OverlayPanel = opened[1]
	await _frames()
	var defs: Array[UnitDef] = []
	for unit: Unit in state.roster:
		defs.append(catalog.find_unit(unit.def_id))
	var four: RosterTile = panel.call("roster_tile", 0)
	check_eq(four.mastery_label().text, "MASTERY 4", "the tile shows the level")
	check_eq(four.next_label().text, "Next: %s at mastery 5" % defs[0].mastery_skill.display_name, "and names the next unlock")
	check(absf(four.mastery_meter().fraction() - 0.5) < 0.01, "the bar is half way to the next level")
	var five: RosterTile = panel.call("roster_tile", 1)
	check_eq(five.mastery_label().text, "MASTERY 5", "mastery 5")
	check_eq(five.next_label().text, "Next: awakens at mastery 10 (%s)" % defs[1].awakened_passive.display_name, "next is the awakening")
	check(five.mastery_meter().fraction() < 0.01, "the bar starts the level empty")
	var awake: RosterTile = panel.call("roster_tile", 2)
	check_eq(awake.mastery_label().text, "AWAKENED", "an awakened unit says so")
	check_eq(awake.next_label().text, "Passive: %s" % defs[2].awakened_passive.display_name, "with its passive")
	check(awake.mastery_meter().fraction() > 0.99, "and a full bar")
	check_eq((panel.call("roster_tile", 3) as RosterTile).mastery_label().text, "MASTERY 0", "a unit with none shows 0")
	# Details open in place and name both unlocks, locked or not.
	check(not four.details_open(), "details start closed")
	four.details_button().set_pressed(true)
	await _frames()
	check(four.details_open(), "the toggle opens them")
	var lines := "\n".join(four.detail_lines())
	check(lines.contains("%s (mastery 5): %s" % [defs[0].mastery_skill.display_name, defs[0].mastery_skill.description]), "the locked second skill, with its level")
	check(lines.contains("%s (mastery 10): " % defs[0].awakened_passive.display_name), "the locked passive, with its level")
	check(lines.contains(defs[0].skills[0].description) and lines.contains(UnitText.MASTERY_HOW), "beside the skills it has and how mastery is earned")
	awake.details_button().set_pressed(true)
	await _frames()
	check("\n".join(awake.detail_lines()).contains("%s: %s" % [defs[2].awakened_passive.display_name, defs[2].awakened_passive.description]), "an unlocked passive carries no lock")
	# The recruit row of a unit not hired yet.
	var row: RecruitRow = panel.call("recruit_row", &"wick_cogspark")
	check(row != null, "Wick is for hire")
	var wick := catalog.find_unit(&"wick_cogspark")
	check_eq(row.mastery_label().text, "MASTERY 7%sNext: awakens at mastery 10 (%s)" % [UnitText.SEPARATOR, wick.awakened_passive.display_name], "the recruit row shows mastery and the next unlock")
	check("\n".join(row.mastery_detail_lines()).contains("%s: %s" % [wick.mastery_skill.display_name, wick.mastery_skill.description]), "and its details the skill it has learned")
	# A second of play moves the bar in place; a new level changes the words.
	state.mastery[state.roster[0].def_id] = balance.mastery_xp[4] - 1
	panel.call("refresh_light")
	check(four.mastery_meter().fraction() > 0.99 and four.mastery_label().text == "MASTERY 4", "the bar fills as time passes")
	check(four.details_open(), "and the open details stay open")
	Game.gain_mastery(1)
	await _frames()
	check_eq((panel.call("roster_tile", 0) as RosterTile).mastery_label().text, "MASTERY 5", "a new level shows at once")
	check(not "\n".join((panel.call("roster_tile", 0) as RosterTile).detail_lines()).contains("(mastery 5)"), "and the skill is no longer marked locked")
	_close_view(view)


func test_mastery_fits_the_tiles_on_phones() -> void:
	for css: Vector2 in PHONES:
		var opened := _open_recruit(_mastered_state())
		var view: Control = opened[0]
		var panel: OverlayPanel = opened[1]
		Layout.simulate(css, true)
		await _frames(4)
		var where := "%d x %d" % [int(css.x), int(css.y)]
		for index: int in 3:
			var tile: RosterTile = panel.call("roster_tile", index)
			tile.details_button().set_pressed(true)
		await _frames(4)
		for index: int in 3:
			var tile: RosterTile = panel.call("roster_tile", index)
			var box := tile.get_global_rect().grow(1.0)
			for control: Control in [tile.mastery_label(), tile.mastery_meter(), tile.next_label(), tile.details_button(), tile.party_button()]:
				check(box.encloses(control.get_global_rect()), "%s: tile %d holds its %s" % [where, index, control.name])
			check(tile.details_button().size.y >= 40.0 and tile.details_button().size.x >= 40.0, "%s: the details toggle is thumb sized" % where)
			check(tile.party_button().size.y >= 48.0, "%s: so is the party button" % where)
			check(tile.mastery_meter().size.x >= 40.0, "%s: the bar has room (%d px)" % [where, int(tile.mastery_meter().size.x)])
			check(tile.get_global_rect().size.x <= get_width(panel) + 1.0, "%s: tile %d is no wider than the screen" % [where, index])
		var row: RecruitRow = panel.call("recruit_row", &"wick_cogspark")
		check(row.get_global_rect().grow(1.0).encloses(row.mastery_label().get_global_rect()), "%s: the recruit row holds its mastery line" % where)
		_close_view(view)


func get_width(panel: Control) -> float:
	return panel.get_viewport_rect().size.x


func test_an_awakened_unit_glows_on_the_field_and_a_new_level_is_announced() -> void:
	_keep()
	UiNav.reset()
	Game.state = make_state(first_ids(3), 200, STAGE, 5)
	var ids := MasteryRules.fielded(Game.state)
	Game.state.mastery[ids[0]] = MasteryRules.xp_for(MasteryRules.max_level(balance), balance)
	Game.state.mastery[ids[1]] = balance.mastery_xp[4] - 1
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	Game.stop()
	Game.call("_flush")
	await _frames()
	var slots: Array[UnitSlotView] = view.call("party_slots")
	check(slots[0].sprite.awakened, "the awakened unit's sprite is marked")
	check(not slots[1].sprite.awakened and not slots[2].sprite.awakened, "the others are not")
	check(slots[0].sprite.is_processing(), "its motes keep moving")
	var reduce := Settings.get_bool(Settings.REDUCE_MOTION)
	Settings.set_value(Settings.REDUCE_MOTION, true)
	slots[0].sprite.set_awakened(false)
	slots[0].sprite.set_awakened(true)
	check(not slots[0].sprite.is_processing(), "but stand still under reduce motion")
	Settings.set_value(Settings.REDUCE_MOTION, reduce)
	for enemy: UnitSlotView in view.call("enemy_slots"):
		check(not enemy.sprite.awakened, "no enemy is ever awakened")
	var log: BattleLog = view.get_node("LogPanel/BattleLog")
	var second := catalog.find_unit(ids[1])
	Game.gain_mastery(1)
	check(log.get_parsed_text().contains("%s reaches mastery 5 and learns %s." % [second.display_name, second.mastery_skill.display_name]), "the log names the skill a unit learns")
	Events.mastery_reached.emit(ids[2], 3)
	check(log.get_parsed_text().contains("%s reaches mastery 3." % catalog.find_unit(ids[2]).display_name), "an ordinary level is one plain line")
	Events.mastery_reached.emit(ids[2], MasteryRules.max_level(balance))
	var third := catalog.find_unit(ids[2])
	check(log.get_parsed_text().contains("%s awakens: %s." % [third.display_name, third.awakened_passive.display_name]), "and an awakening names its passive")
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	_restore()
