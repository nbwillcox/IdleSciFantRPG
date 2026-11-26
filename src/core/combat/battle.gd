class_name Battle
extends RefCounted
## One stage battle in FF-style active time. Advance with step(); read `events`.
## Each tick, every living combatant (in id order) gains its ATB fill. A full gauge
## fires a basic attack and resets to 0. Same seed and inputs give the same event log.

enum Outcome { RUNNING, VICTORY, WIPE }

var stage: int = 0
var is_boss: bool = false
var tick: int = 0
var outcome: Outcome = Outcome.RUNNING
var combatants: Array[Combatant] = []
var events: Array[Dictionary] = []
## ATB gauges indexed by combatant id. Reused every tick; 0 for empty or fallen slots.
var atb_snapshot: PackedInt32Array = PackedInt32Array()

var _b: BalanceConfig
var _target_rng: RandomNumberGenerator
var _hit_rng: RandomNumberGenerator
var _alive: PackedInt32Array = PackedInt32Array()
var _targets: Array[Combatant] = []


func _init(stage_number: int, party: Array[Combatant], enemies: Array[Combatant], rng: RngStreams, b: BalanceConfig) -> void:
	stage = stage_number
	is_boss = StageState.is_boss_stage(stage, b)
	_b = b
	_target_rng = rng.stream(RngStreams.TARGET)
	_hit_rng = rng.stream(RngStreams.HIT)
	_alive.resize(DefEnums.Side.size())
	_alive.fill(0)
	atb_snapshot.resize(b.party_size + b.enemy_count_max)
	atb_snapshot.fill(0)
	combatants.append_array(party)
	combatants.append_array(enemies)
	_emit(BattleEvent.BATTLE_START, BattleEvent.NONE, BattleEvent.NONE, stage, _boss_flag())
	for c: Combatant in combatants:
		_alive[c.side] += 1
		var ev := _emit(BattleEvent.SPAWN, c.id, c.slot, c.max_hp, BattleEvent.combatant_flags(c))
		ev[BattleEvent.KEY_DEF] = c.def_id
	_check_end()


func is_over() -> bool:
	return outcome != Outcome.RUNNING


func step() -> void:
	if is_over():
		return
	tick += 1
	for c: Combatant in combatants:
		if is_over():
			break
		if not c.is_alive():
			continue
		c.atb = mini(_b.atb_max, c.atb + c.atb_fill)
		if c.atb >= _b.atb_max:
			c.atb = 0
			_basic_attack(c)
	if not is_over() and tick >= _b.battle_max_ticks:
		_emit(BattleEvent.TIMEOUT, BattleEvent.NONE, BattleEvent.NONE, tick, 0)
		_finish(Outcome.WIPE)
	_refresh_snapshot()


## Steps until the battle ends or max_ticks pass. Returns the outcome.
func run(max_ticks: int) -> Outcome:
	while not is_over() and tick < max_ticks:
		step()
	return outcome


func _basic_attack(attacker: Combatant) -> void:
	var target := _pick_target(attacker)
	if target == null:
		return
	var damage := HitResolver.resolve(attacker, target, _hit_rng, _b)
	if damage == HitResolver.DODGED:
		_emit(BattleEvent.DODGE, attacker.id, target.id, 0, 0)
		return
	target.hp = maxi(0, target.hp - damage)
	_emit(BattleEvent.HIT, attacker.id, target.id, damage, 0)
	if target.is_alive():
		return
	_alive[target.side] -= 1
	_emit(BattleEvent.KO, attacker.id, target.id, 0, BattleEvent.combatant_flags(target))
	_check_end()


func _pick_target(attacker: Combatant) -> Combatant:
	var want := DefEnums.Side.ENEMY if attacker.side == DefEnums.Side.PARTY else DefEnums.Side.PARTY
	_targets.clear()
	for c: Combatant in combatants:
		if c.side == want and c.is_alive():
			_targets.append(c)
	if _targets.is_empty():
		return null
	return _targets[_target_rng.randi_range(0, _targets.size() - 1)]


func _check_end() -> void:
	if is_over():
		return
	if _alive[DefEnums.Side.PARTY] == 0:
		_finish(Outcome.WIPE)
	elif _alive[DefEnums.Side.ENEMY] == 0:
		_finish(Outcome.VICTORY)


func _finish(result: Outcome) -> void:
	outcome = result
	var kind := BattleEvent.VICTORY if result == Outcome.VICTORY else BattleEvent.WIPE
	_emit(kind, BattleEvent.NONE, BattleEvent.NONE, stage, _boss_flag())
	_refresh_snapshot()


func _refresh_snapshot() -> void:
	for c: Combatant in combatants:
		atb_snapshot[c.id] = c.atb if c.is_alive() else 0


func _boss_flag() -> int:
	return BattleEvent.FLAG_BOSS if is_boss else 0


func _emit(kind: StringName, src: int, dst: int, value: int, flags: int) -> Dictionary:
	var ev := BattleEvent.make(kind, tick, src, dst, value, flags)
	events.append(ev)
	return ev
