extends "res://tests/test_case.gd"
## Manual command (ARCHITECTURE.md section 21, change 69): the player's commands are inputs to
## the same Battle. These cover the sim and the driver; the command menu has its own tests.

const STAGE: int = 21 # A normal wave.
const BOSS_STAGE: int = 20

var _saved_state: GameState
var _saved_loop: StageLoop
var _saved_running: bool = false


## A manual battle: `units` party members that fill a full gauge every tick against `foes`
## rift hounds that fill `foe_fill` a tick.
func _battle(units: int, foes: int, foe_fill: int = 0, stage: int = STAGE, active_style: bool = false, seed_number: int = 5) -> Battle:
	var party := make_party(first_ids(units), 30)
	for c: Combatant in party:
		c.atb_fill = balance.atb_max
		c.atb = 0
		c.dodge_pct = 0
	var enemies: Array[Combatant] = []
	for slot: int in foes:
		var foe := CombatantFactory.from_enemy(slot, catalog.find_enemy(&"rift_hound"), stage, balance)
		foe.atb_fill = foe_fill
		foe.atb = 0
		foe.dodge_pct = 0
		foe.max_hp *= 50
		foe.hp = foe.max_hp
		enemies.append(foe)
	var battle := Battle.new(stage, party, enemies, RngStreams.new(seed_number), free_gauge(), catalog)
	battle.set_manual(true, active_style)
	return battle


## Steps until a unit waits for its command (or the battle ends).
func _until_ready(battle: Battle) -> void:
	var guard := 0
	while not battle.is_waiting() and not battle.is_over() and guard < 500:
		battle.step()
		guard += 1


func _foe(battle: Battle, slot: int) -> Combatant:
	return battle.combatants[battle.combatants.size() - 1 - slot] if slot < 0 else _by_side(battle, DefEnums.Side.ENEMY)[slot]


func _by_side(battle: Battle, side: DefEnums.Side) -> Array[Combatant]:
	var out: Array[Combatant] = []
	for c: Combatant in battle.combatants:
		if c.side == side:
			out.append(c)
	return out


func _kinds(battle: Battle, from: int = 0) -> Array[StringName]:
	var out: Array[StringName] = []
	for i: int in range(from, battle.events.size()):
		out.append(battle.events[i][BattleEvent.KEY_KIND])
	return out


func _last(battle: Battle, kind: StringName) -> Dictionary:
	for i: int in range(battle.events.size() - 1, -1, -1):
		if battle.events[i][BattleEvent.KEY_KIND] == kind:
			return battle.events[i]
	return {}


func _log_hash(battle: Battle) -> String:
	return JSON.stringify(battle.events).md5_text()


func test_a_ready_unit_waits_for_its_command_and_the_fight_stands_still() -> void:
	var battle := _battle(2, 2, 100)
	battle.step()
	check_eq(battle.ready.size(), 1, "the first unit to fill its gauge waits")
	check_eq(battle.ready[0].id, 0, "it is the first party member")
	check(battle.is_waiting(), "the battle is waiting")
	check_eq(_last(battle, BattleEvent.READY)[BattleEvent.KEY_SRC], 0, "and says who is ready")
	check_eq(battle.ready[0].atb, balance.atb_max, "its gauge stays full")
	var events := battle.events.size()
	for _n: int in 20:
		battle.step()
	check_eq(battle.tick, 1, "no tick passes while it waits")
	check_eq(battle.events.size(), events, "and nothing happens")
	check_eq(_foe(battle, 0).atb, 0, "the enemies after it in the tick have not moved")
	check_eq(battle.command(1, Battle.Command.ATTACK, _foe(battle, 0).id), Battle.Refusal.NOT_READY, "a unit that is not ready cannot be commanded")
	check_eq(battle.command(0, Battle.Command.ATTACK, _foe(battle, 1).id), Battle.Refusal.OK, "the ready unit attacks the chosen enemy")
	check_eq(_last(battle, BattleEvent.HIT)[BattleEvent.KEY_DST], _foe(battle, 1).id, "the hit lands on that enemy")
	check_eq(battle.combatants[0].turns, 1, "it was the unit's turn")
	check_eq(battle.combatants[0].atb, 0, "and its gauge starts over")
	battle.step()
	check_eq(battle.ready[0].id, 1, "the same tick resumes with the next unit")
	check_eq(battle.tick, 1, "still the same tick")
	battle.command(1, Battle.Command.ATTACK, _foe(battle, 0).id)
	battle.step()
	check_eq(_foe(battle, 0).atb, 100, "then the enemies fill their gauges")


func test_commands_refuse_what_cannot_be_done() -> void:
	var battle := _battle(2, 2)
	battle.step()
	var foes := _by_side(battle, DefEnums.Side.ENEMY)
	check_eq(battle.command(0, Battle.Command.ATTACK), Battle.Refusal.BAD_TARGET, "an attack needs a target")
	check_eq(battle.command(0, Battle.Command.ATTACK, 1), Battle.Refusal.BAD_TARGET, "not an ally")
	foes[0].hp = 0
	check_eq(battle.command(0, Battle.Command.ATTACK, foes[0].id), Battle.Refusal.BAD_TARGET, "not a fallen enemy")
	check_eq(battle.command(0, Battle.Command.SKILL, foes[1].id, 7), Battle.Refusal.NO_SKILL, "not a skill it does not have")
	check(battle.is_waiting() and battle.combatants[0].turns == 0, "a refused command changes nothing")


func test_skills_keep_their_rhythm_and_take_the_chosen_target() -> void:
	var battle := _battle(1, 3)
	var unit := battle.combatants[0]
	var skill := unit.active_skill
	check(skill != null, "the unit has an active skill")
	battle.step()
	check_eq(battle.skill_cooldown(unit, 0), skill.every_turns - 1, "the skill is first ready on its every_turns-th turn")
	check_eq(battle.command(0, Battle.Command.SKILL, _foe(battle, 0).id), Battle.Refusal.COOLDOWN, "and refused before it")
	for _n: int in skill.every_turns - 1:
		battle.command(0, Battle.Command.ATTACK, _foe(battle, 0).id)
		_until_ready(battle)
	check_eq(battle.skill_cooldown(unit, 0), 0, "ready on that turn")
	var from := battle.events.size()
	check_eq(battle.command(0, Battle.Command.SKILL, _foe(battle, 2).id), Battle.Refusal.OK, "and usable")
	check_eq(_kinds(battle, from)[0], BattleEvent.SKILL, "the skill is announced before its hits")
	check(_kinds(battle, from).has(BattleEvent.HIT), "and it hits")
	_until_ready(battle)
	check_eq(battle.skill_cooldown(unit, 0), skill.every_turns - 1, "then it cools down again")
	# A held skill stays ready: the player may wait for a better moment.
	for _n: int in skill.every_turns + 2:
		battle.command(0, Battle.Command.ATTACK, _foe(battle, 0).id)
		_until_ready(battle)
	check_eq(battle.skill_cooldown(unit, 0), 0, "a skill that is ready stays ready until it is used")
	# The healer: refused while nobody is hurt, and it heals the ally the player picks.
	var healers: Array[StringName] = []
	for def: UnitDef in catalog.units:
		if def.channel == DefEnums.Channel.CASTER and healers.is_empty():
			healers.append(def.id)
	healers.append(first_ids(1)[0])
	var party := make_party(healers, 30)
	for c: Combatant in party:
		c.atb_fill = balance.atb_max
	party[1].atb_fill = 0
	var foe := CombatantFactory.from_enemy(0, catalog.find_enemy(&"rift_hound"), STAGE, balance)
	foe.atb_fill = 0
	foe.max_hp *= 50
	foe.hp = foe.max_hp
	var enemies: Array[Combatant] = [foe]
	var ward := Battle.new(STAGE, party, enemies, RngStreams.new(2), free_gauge(), catalog)
	ward.set_manual(true)
	ward.step()
	for _n: int in party[0].active_skill.every_turns - 1:
		ward.command(0, Battle.Command.ATTACK, foe.id)
		_until_ready(ward)
	check(party[0].active_skill.heals(), "the caster's skill heals")
	check_eq(ward.command(0, Battle.Command.SKILL, 1), Battle.Refusal.NO_EFFECT, "a heal is refused while nobody is hurt")
	party[0].hp = party[0].max_hp / 4
	party[1].hp = party[1].max_hp / 2
	check_eq(ward.command(0, Battle.Command.SKILL, 1), Battle.Refusal.OK, "with someone hurt it goes through")
	check_eq(_last(ward, BattleEvent.HEAL)[BattleEvent.KEY_DST], 1, "and heals the chosen ally, not the most hurt one")


func test_defend_halves_damage_until_the_next_turn_and_starts_the_gauge() -> void:
	var battle := _battle(1, 1)
	var unit := battle.combatants[0]
	var foe := _foe(battle, 0)
	unit.max_hp = 1_000_000 # It must outlast the blows that are measured.
	unit.hp = unit.max_hp
	unit.atb = balance.atb_max - 1
	unit.atb_fill = 1
	battle.step()
	check_eq(battle.command(0, Battle.Command.DEFEND), Battle.Refusal.OK, "a ready unit can defend")
	check(unit.defending, "it is defending")
	check_eq(unit.atb, IntMath.apply_pct(balance.atb_max, balance.defend_atb_pct), "its next gauge starts part full")
	check_eq(_last(battle, BattleEvent.DEFEND)[BattleEvent.KEY_SRC], 0, "and the log is told")
	unit.atb_fill = 0
	unit.shield = 0
	unit.reduction = 0
	foe.power = 1000
	foe.channel_mod = 0
	foe.atb_fill = balance.atb_max
	var hp := unit.hp
	battle.step()
	var taken := hp - unit.hp
	check(taken >= 450 and taken <= 550, "a blow of about 1000 takes about half (%d)" % taken)
	unit.defending = false
	hp = unit.hp
	battle.step()
	taken = hp - unit.hp
	check(taken >= 900 and taken <= 1100, "without the guard it takes it all (%d)" % taken)
	var bad := balance_copy()
	bad.defend_damage_pct = 0
	check(not bad.validate().is_empty(), "a guard that takes no damage at all is refused")


func test_flee_leaves_a_normal_wave_and_never_a_boss() -> void:
	var boss := _battle(1, 1, 0, BOSS_STAGE)
	boss.step()
	check(boss.is_boss and not boss.can_flee(), "a boss stage cannot be fled")
	check_eq(boss.command(0, Battle.Command.FLEE), Battle.Refusal.NO_FLEE, "the command is refused")
	check(boss.is_waiting(), "and the unit still waits")
	for flag: String in ["is_super", "is_mythic"]:
		var guarded := _battle(1, 1)
		guarded.set(flag, true)
		guarded.step()
		check_eq(guarded.command(0, Battle.Command.FLEE), Battle.Refusal.NO_FLEE, "nor a fight with %s set" % flag)
	var barred := _battle(1, 1)
	barred.flee_allowed = false
	barred.step()
	check_eq(barred.command(0, Battle.Command.FLEE), Battle.Refusal.NO_FLEE, "nor one a mode has barred")
	var state := make_state(first_ids(2), 30, STAGE, 4)
	var loop := StageLoop.new(balance, catalog, state)
	loop.set_manual(true)
	var guard := 0
	while loop.battle.ready.is_empty() and guard < 500:
		loop.tick()
		guard += 1
	var wins := int(state.records.get(Records.VICTORIES, 0))
	var wipes := int(state.records.get(Records.WIPES, 0))
	check_eq(loop.command(loop.battle.ready[0].id, Battle.Command.FLEE), Battle.Refusal.OK, "a normal wave can be fled")
	check_eq(loop.battle.outcome, Battle.Outcome.FLED, "the battle ends as fled")
	check_eq(state.stage.stage, STAGE - 1, "the party falls back one stage")
	check_eq(int(state.records.get(Records.VICTORIES, 0)), wins, "no victory is counted")
	check_eq(int(state.records.get(Records.WIPES, 0)), wipes, "and no wipe")
	check(not state.stage.is_regrouping(), "no regroup is owed")
	check_eq(loop.phase, StageLoop.Phase.INTERMISSION, "the intermission follows")
	var floor_state := StageState.new(balance.stage_floor)
	check_eq(floor_state.on_flee(balance), balance.stage_floor, "fleeing never goes below the first stage")


func test_the_active_style_lets_enemies_act_while_a_unit_waits() -> void:
	var battle := _battle(1, 1, 400, STAGE, true)
	battle.step()
	check_eq(battle.ready.size(), 1, "the unit is ready")
	check(not battle.is_waiting(), "but the active style does not stop the fight")
	var hp := battle.combatants[0].hp
	for _n: int in 6:
		battle.step()
	check_eq(battle.tick, 7, "ticks go on")
	check(battle.combatants[0].hp < hp, "and the enemy keeps hitting")
	check_eq(battle.ready.size(), 1, "the unit waits once, not once a tick")
	check_eq(battle.command(0, Battle.Command.ATTACK, _foe(battle, 0).id), Battle.Refusal.OK, "its command is taken whenever it comes")


func test_turning_manual_off_lets_waiting_units_act_on_their_own() -> void:
	var battle := _battle(2, 1)
	battle.step()
	check(battle.is_waiting(), "a unit waits")
	battle.set_manual(false)
	check(battle.ready.is_empty() and not battle.is_waiting(), "nobody waits any more")
	check_eq(battle.combatants[0].turns, 1, "the waiting unit took its turn by itself")
	battle.step()
	check_eq(battle.combatants[1].turns, 1, "and the tick carries on in AUTO")
	check_eq(battle.tick, 1, "from where it stood")


func _scripted(commands: Array[int], seed_number: int) -> Battle:
	var battle := _battle(3, 4, 300, STAGE, false, seed_number)
	var next := 0
	var guard := 0
	while not battle.is_over() and guard < 4000:
		guard += 1
		battle.step()
		while battle.is_waiting():
			var unit := battle.ready[0]
			var kind: int = commands[next % commands.size()]
			next += 1
			var foes: Array[Combatant] = []
			for c: Combatant in battle.combatants:
				if c.side == DefEnums.Side.ENEMY and c.is_alive():
					foes.append(c)
			var result := battle.command(unit.id, kind as Battle.Command, foes[next % foes.size()].id if not foes.is_empty() else BattleEvent.NONE)
			if result != Battle.Refusal.OK:
				battle.command(unit.id, Battle.Command.AUTO)
	return battle


func test_a_recorded_command_list_replays_the_same_battle() -> void:
	var script: Array[int] = [Battle.Command.ATTACK, Battle.Command.ATTACK, Battle.Command.SKILL, Battle.Command.DEFEND, Battle.Command.ATTACK, Battle.Command.AUTO]
	var first := _scripted(script, 11)
	var again := _scripted(script, 11)
	check(first.is_over(), "the scripted battle ends")
	check_eq(_log_hash(again), _log_hash(first), "the same commands on the same seed give the same log")
	check_eq(again.tick, first.tick, "in the same number of ticks")
	var other: Array[int] = [Battle.Command.DEFEND, Battle.Command.ATTACK]
	check(_log_hash(_scripted(other, 11)) != _log_hash(first), "other commands give another battle")
	check(_log_hash(_scripted(script, 12)) != _log_hash(first), "and so does another seed")


func test_the_turn_order_is_the_order_units_really_act_in() -> void:
	var battle := _battle(3, 2, 0)
	var fills: Array[int] = [500, 350, 200, 450, 300]
	for i: int in battle.combatants.size():
		battle.combatants[i].atb_fill = fills[i]
	var predicted := battle.turn_order(12)
	check_eq(predicted.size(), 12, "it names as many turns as asked")
	var acted := PackedInt32Array()
	var guard := 0
	while acted.size() < 12 and guard < 400:
		guard += 1
		var before := battle.events.size()
		battle.step()
		for i: int in range(before, battle.events.size()):
			var ev := battle.events[i]
			if ev[BattleEvent.KEY_KIND] == BattleEvent.READY:
				acted.append(int(ev[BattleEvent.KEY_SRC]))
			elif ev[BattleEvent.KEY_KIND] in [BattleEvent.HIT, BattleEvent.DODGE] and int(ev[BattleEvent.KEY_SRC]) >= balance.party_size:
				acted.append(int(ev[BattleEvent.KEY_SRC]))
		while battle.is_waiting():
			battle.command(battle.ready[0].id, Battle.Command.DEFEND)
	check_eq(acted.slice(0, 12), predicted, "the strip's order is the sim's order")
	battle.step()
	while not battle.is_waiting():
		battle.step()
	check_eq(battle.turn_order(3)[0], battle.ready[0].id, "a unit already waiting comes first")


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
	ActivePlay.reset()


func test_the_driver_holds_manual_to_active_play_and_never_saves_it() -> void:
	_keep()
	Game.state = make_state(first_ids(2), 30, STAGE, 4)
	Game.state.ascension.count = 2
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	Game.running = true
	check(not Game.manual, "a run starts in AUTO")
	ActivePlay.set_focused(false)
	check(not Game.set_manual(true), "manual cannot be turned on while away")
	ActivePlay.set_focused(true)
	check(Game.set_manual(true) and Game.manual, "it turns on while the player is here")
	check(Game.loop.battle.manual, "and reaches the battle under way")
	check_eq(Game.tick_multiplier(), 1, "manual plays at 1x")
	check_eq(Game.command(0, Battle.Command.ATTACK, balance.party_size), Battle.Refusal.NOT_READY, "a command before a unit is ready is refused")
	Game.set_auto_blitz(true)
	check(not Game.manual, "turning auto blitz on turns manual off")
	Game.set_auto_blitz(false)
	Game.stop_blitz()
	Game.set_manual(true)
	Game.start_blitz()
	check(not Game.manual or not Game.is_blitzing(), "a rush and manual never run together")
	Game.stop_blitz()
	Game.set_manual(true)
	if not ActivePlay.active_changed.is_connected(Game._on_active_changed):
		ActivePlay.active_changed.connect(Game._on_active_changed)
	ActivePlay.set_focused(false)
	check(not Game.manual, "losing focus drops back to AUTO")
	check(not Game.loop.battle.manual, "in the battle too")
	ActivePlay.set_focused(true)
	Game.set_manual(true)
	Game.begin_catch_up(3600.0)
	check(not Game.manual, "catching up on time away is always AUTO")
	while Game.is_catching_up():
		Game.call("_run_catch_up_chunk", balance.offline_chunk_ticks)
	Game.set_manual(true)
	var data: Dictionary = JSON.parse_string(JSON.stringify(Game.state.to_dict()))
	check(not JSON.stringify(data).contains("manual"), "the save holds no manual flag")
	var loaded := StageLoop.new(balance, catalog, GameState.from_dict(data))
	check(not loaded.manual and not loaded.battle.manual, "a save made in manual mode reloads in AUTO")
	Game.set_manual(false)
	if ActivePlay.active_changed.is_connected(Game._on_active_changed):
		ActivePlay.active_changed.disconnect(Game._on_active_changed)
	_restore()


func test_auto_never_waits_and_never_defends_or_flees() -> void:
	var state := make_state(first_ids(3), 30, STAGE, 8)
	var loop := StageLoop.new(balance, catalog, state)
	var kinds := {}
	for _n: int in 3000:
		loop.tick()
		for ev: Dictionary in loop.outbox:
			kinds[ev[BattleEvent.KEY_KIND]] = true
		loop.outbox.clear()
		check(not loop.battle.is_waiting(), "AUTO never waits") if loop.battle.is_waiting() else null
	for kind: StringName in [BattleEvent.READY, BattleEvent.DEFEND, BattleEvent.FLEE, BattleEvent.FLED]:
		check(not kinds.has(kind), "AUTO never emits %s" % kind)
