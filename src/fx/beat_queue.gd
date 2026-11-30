class_name BeatQueue
extends RefCounted
## Paces how sim events are shown (ARCHITECTURE.md section 12). The sim resolves a whole turn
## in one tick: a cast, every blow it deals, the falls, the gold, even the victory arrive in
## the same instant, and shown that way the cast is lost under its own hits. This queue hands
## events on in the order they came, each no sooner than the beats before it allow:
##
##   cast     after a skill is called out, before anything it does shows
##   strike   between the blows of one skill (an area sweep, a multi-hit)
##   turn     between two units' turns that fall on top of each other
##   absorb   after a shield soaks a blow, before the damage that got through
##   shield   after a shield goes up, before the next blow or cast
##   crit     after a critical hit, before the next blow or cast
##   result   before a battle's victory or wipe, so the last blow reads first
##
## Blows, casts, and results are "actions" and wait for those beats. Everything else (a fall,
## the gold, XP, a drop) follows the action it belongs to and shows with it. An event with
## nothing ahead of it and no beat owed shows at once, so a quiet fight is not delayed at all.
## Beats shrink with the chosen speed and under reduce motion (the caller's `scale`), and no
## event ever waits longer than max_lag: past that the beats give way.
## Presentation only: nothing is reordered or dropped, and the sim never reads this.

const STRIKES: Array[StringName] = [BattleEvent.HIT, BattleEvent.DODGE, BattleEvent.ABSORB]
const LONG_AGO: float = -1.0e9

var cast_s: float = 0.0
var strike_s: float = 0.0
var turn_s: float = 0.0
var absorb_s: float = 0.0
var shield_s: float = 0.0
var crit_s: float = 0.0
var result_s: float = 0.0
var max_lag_s: float = 0.0

var _now: float = 0.0
var _events: Array[Dictionary] = []
var _due: PackedFloat64Array = PackedFloat64Array()
## Nothing shows before this (a cast's beat).
var _free_at: float = 0.0
## No action shows before this (a shield's or a critical hit's beat).
var _action_at: float = 0.0
## When the last event shows (or showed): later events never show before it.
var _last_at: float = 0.0
## When the last action shows (or showed): turn, strike, absorb, and result beats count from it.
var _last_action_at: float = LONG_AGO
## The cast under way: its user and tick, and how many of its blows have been scheduled.
var _cast_src: int = BattleEvent.NONE
var _cast_tick: int = -1
var _cast_strikes: int = 0
## The last blow scheduled: who struck whom, with what, on which tick.
var _strike_kind: StringName = &""
var _strike_src: int = BattleEvent.NONE
var _strike_dst: int = BattleEvent.NONE
var _strike_tick: int = -1


## Reads the beat lengths from the balance (milliseconds there, seconds here).
func configure(b: BalanceConfig) -> void:
	cast_s = b.beat_cast_ms / 1000.0
	strike_s = b.beat_strike_ms / 1000.0
	turn_s = b.beat_turn_ms / 1000.0
	absorb_s = b.beat_absorb_ms / 1000.0
	shield_s = b.beat_shield_ms / 1000.0
	crit_s = b.beat_crit_ms / 1000.0
	result_s = b.beat_result_ms / 1000.0
	max_lag_s = b.beat_max_lag_ms / 1000.0


func is_empty() -> bool:
	return _events.is_empty()


func pending() -> int:
	return _events.size()


## Seconds until the last waiting event shows (0 when nothing waits).
func lag() -> float:
	return maxf(0.0, _due[_due.size() - 1] - _now) if not _due.is_empty() else 0.0


## Takes an event. Returns true when it shows now (the caller shows it); false when it waits
## its turn and will come out of advance(). `scale` stretches every beat (1 at 1x, 0.5 at 2x
## or under reduce motion...).
func push(ev: Dictionary, scale: float) -> bool:
	var kind: StringName = ev[BattleEvent.KEY_KIND]
	var action := is_action(kind)
	var at := maxf(_now, _free_at)
	if action:
		at = maxf(at, maxf(_action_at, _last_action_at + _lead(ev) * scale))
	at = maxf(_last_at, minf(at, _now + max_lag_s * scale))
	if kind == BattleEvent.SKILL:
		_free_at = at + cast_s * scale
	elif kind == BattleEvent.SHIELD:
		_action_at = at + shield_s * scale
	elif kind == BattleEvent.HIT and BattleEvent.has_flag(ev, BattleEvent.FLAG_CRIT):
		_action_at = at + crit_s * scale
	_last_at = at
	if action:
		_last_action_at = at
	_note(ev)
	if _events.is_empty() and at <= _now:
		return true
	_events.append(ev)
	_due.append(at)
	return false


## Moves time on by `delta` seconds and returns the events now due, in order.
func advance(delta: float) -> Array[Dictionary]:
	_now += delta
	var out: Array[Dictionary] = []
	var count: int = 0
	while count < _events.size() and _due[count] <= _now:
		out.append(_events[count])
		count += 1
	if count > 0:
		_events = _events.slice(count)
		_due = _due.slice(count)
	return out


## Everything still waiting, in order, with no beat owed afterward (the fight is being rushed,
## caught up, or left).
func flush() -> Array[Dictionary]:
	var out := _events
	_events = []
	_due = PackedFloat64Array()
	_free_at = _now
	_action_at = _now
	_last_at = _now
	_last_action_at = LONG_AGO
	return out


## Forgets everything waiting and every beat owed.
func clear() -> void:
	flush()
	_cast_src = BattleEvent.NONE
	_cast_tick = -1
	_strike_kind = &""


## Blows, casts, and results wait for beats; every other event follows the one before it.
static func is_action(kind: StringName) -> bool:
	return STRIKES.has(kind) or kind == BattleEvent.SKILL or kind == BattleEvent.VICTORY or kind == BattleEvent.WIPE


## The wait an action asks for after the action before it.
func _lead(ev: Dictionary) -> float:
	var kind: StringName = ev[BattleEvent.KEY_KIND]
	if kind == BattleEvent.VICTORY or kind == BattleEvent.WIPE:
		return result_s
	if kind == BattleEvent.SKILL:
		return turn_s
	if _continues_strike(ev):
		return absorb_s
	if int(ev[BattleEvent.KEY_SRC]) == _cast_src and int(ev[BattleEvent.KEY_TICK]) == _cast_tick:
		return strike_s if _cast_strikes > 0 else 0.0
	return turn_s


## True for the hit that follows a shield's soak of the same blow.
func _continues_strike(ev: Dictionary) -> bool:
	return ev[BattleEvent.KEY_KIND] == BattleEvent.HIT and _strike_kind == BattleEvent.ABSORB \
		and int(ev[BattleEvent.KEY_SRC]) == _strike_src and int(ev[BattleEvent.KEY_DST]) == _strike_dst \
		and int(ev[BattleEvent.KEY_TICK]) == _strike_tick


func _note(ev: Dictionary) -> void:
	var kind: StringName = ev[BattleEvent.KEY_KIND]
	if kind == BattleEvent.SKILL:
		_cast_src = int(ev[BattleEvent.KEY_SRC])
		_cast_tick = int(ev[BattleEvent.KEY_TICK])
		_cast_strikes = 0
		_strike_kind = &""
	elif STRIKES.has(kind):
		if not _continues_strike(ev) and int(ev[BattleEvent.KEY_SRC]) == _cast_src and int(ev[BattleEvent.KEY_TICK]) == _cast_tick:
			_cast_strikes += 1
		_strike_kind = kind
		_strike_src = int(ev[BattleEvent.KEY_SRC])
		_strike_dst = int(ev[BattleEvent.KEY_DST])
		_strike_tick = int(ev[BattleEvent.KEY_TICK])
	elif kind == BattleEvent.BATTLE_START:
		_cast_src = BattleEvent.NONE
		_cast_tick = -1
		_strike_kind = &""
