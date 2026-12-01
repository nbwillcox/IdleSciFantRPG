extends "res://tests/test_case.gd"
## Readable hits (ARCHITECTURE.md sections 11 and 12): BeatQueue gives a cast, the blows of one
## skill, a shield's soak, and a battle's result their beat without reordering, dropping, or
## slowing anything in the sim; beats shrink with the speed and under reduce motion and vanish
## in a rush; the attacker steps toward its target; a sound that matters is never cut off by
## one that matters less; and the settings screen carries the volume and motion controls.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const FRAME_S: float = 1.0 / 60.0
const EPS: float = 0.0005

var _saved_state: GameState
var _saved_loop: StageLoop
var _shown: Array[Dictionary] = []
var _raw: Array[Dictionary] = []


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _queue() -> BeatQueue:
	var queue := BeatQueue.new()
	queue.configure(balance)
	return queue


func _ev(kind: StringName, src: int, dst: int, tick: int, flags: int = 0) -> Dictionary:
	return BattleEvent.make(kind, tick, src, dst, 1, flags)


## Pushes `events` at time zero and returns when each one shows (seconds), in order shown.
func _schedule(queue: BeatQueue, events: Array[Dictionary], scale: float = 1.0) -> Array:
	var out: Array = []
	for ev: Dictionary in events:
		if queue.push(ev, scale):
			out.append([ev, 0.0])
	var t := 0.0
	var guard := 0
	while not queue.is_empty() and guard < 100000:
		t += 0.001
		for ev: Dictionary in queue.advance(0.001):
			out.append([ev, t])
		guard += 1
	return out


func _times(shown: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for entry: Array in shown:
		out.append(float(entry[1]))
	return out


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.002


func _use_game(state: GameState) -> void:
	_saved_state = Game.state
	_saved_loop = Game.loop
	Game.state = state
	Game.loop = StageLoop.new(balance, catalog, state)
	Game.release_hold()
	Game.set(&"_tick_budget", 0.0)
	Game.speed_index = 0
	Game.auto_blitz = false


func _restore_game() -> void:
	Game.stop_blitz()
	Game.stop()
	Game.auto_blitz = false
	Game.state = _saved_state
	Game.loop = _saved_loop
	Game.speed_index = 0
	Game.fit_speed()


func _open(state: GameState) -> Control:
	_use_game(state)
	Game.intro_seen = true
	UiNav.reset()
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_root().add_child(view)
	return view


func _close(view: Control) -> void:
	_restore_game()
	view.get_parent().remove_child(view)
	view.free()
	UiNav.reset()


func _on_shown(ev: Dictionary) -> void:
	_shown.append(ev)


func _on_raw(ev: Dictionary) -> void:
	_raw.append(ev)


func _listen() -> void:
	_shown.clear()
	_raw.clear()
	Events.show_event.connect(_on_shown)
	Events.sim_event.connect(_on_raw)


func _unlisten() -> void:
	Events.show_event.disconnect(_on_shown)
	Events.sim_event.disconnect(_on_raw)


# --- The queue ---------------------------------------------------------------------------------

func test_a_quiet_blow_shows_at_once() -> void:
	var queue := _queue()
	check(queue.push(_ev(BattleEvent.HIT, 0, 4, 10), 1.0), "a lone basic attack is not delayed")
	check(queue.push(_ev(BattleEvent.KO, 0, 4, 10), 1.0), "nor its fall")
	check(queue.push(_ev(BattleEvent.GOLD, 0, 4, 10), 1.0), "nor the gold")
	check(queue.is_empty(), "nothing waits")
	check_eq(queue.lag(), 0.0, "no lag")


func test_a_cast_reads_before_its_blows() -> void:
	var queue := _queue()
	var shown := _schedule(queue, [
		_ev(BattleEvent.SKILL, 0, BattleEvent.NONE, 20),
		_ev(BattleEvent.HIT, 0, 4, 20), _ev(BattleEvent.KO, 0, 4, 20), _ev(BattleEvent.GOLD, 0, 4, 20),
		_ev(BattleEvent.HIT, 0, 5, 20),
		_ev(BattleEvent.DODGE, 0, 6, 20),
	])
	var t := _times(shown)
	check_eq(shown.size(), 6, "every event shows")
	check_eq(t[0], 0.0, "the cast is called out at once")
	check(_near(t[1], queue.cast_s), "its first blow waits the cast beat (%.3f s)" % t[1])
	check(_near(t[2], t[1]) and _near(t[3], t[1]), "the fall and the gold come with their blow")
	check(_near(t[4], t[1] + queue.strike_s), "the next blow waits the strike beat (%.3f s)" % t[4])
	check(_near(t[5], t[4] + queue.strike_s), "and the next, a dodge, again")
	for i: int in shown.size():
		check_eq(shown[i][0][BattleEvent.KEY_KIND], [BattleEvent.SKILL, BattleEvent.HIT, BattleEvent.KO, BattleEvent.GOLD, BattleEvent.HIT, BattleEvent.DODGE][i], "order kept at %d" % i)


func test_a_soak_reads_before_the_damage_that_got_through() -> void:
	var queue := _queue()
	var shown := _schedule(queue, [_ev(BattleEvent.ABSORB, 4, 0, 30), _ev(BattleEvent.HIT, 4, 0, 30), _ev(BattleEvent.HIT, 5, 0, 30)])
	var t := _times(shown)
	check_eq(t[0], 0.0, "the shield's soak shows at once")
	check(_near(t[1], queue.absorb_s), "the damage that got through waits the absorb beat (%.3f s)" % t[1])
	check(_near(t[2], t[1] + queue.turn_s), "another unit's blow in the same instant waits its turn (%.3f s)" % t[2])


func test_shields_results_and_crits_get_their_beat() -> void:
	var queue := _queue()
	var shown := _schedule(queue, [
		_ev(BattleEvent.SKILL, 4, BattleEvent.NONE, 40), _ev(BattleEvent.SHIELD, 4, 4, 40),
		_ev(BattleEvent.HIT, 0, 4, 40, BattleEvent.FLAG_CRIT), _ev(BattleEvent.KO, 0, 4, 40),
		_ev(BattleEvent.VICTORY, BattleEvent.NONE, BattleEvent.NONE, 40), _ev(BattleEvent.XP, 0, 0, 40),
	])
	var t := _times(shown)
	check(_near(t[1], queue.cast_s), "the shield goes up after the cast beat")
	check(_near(t[2], t[1] + queue.shield_s), "the next blow waits for the shield to form (%.3f s)" % (t[2] - t[1]))
	check(_near(t[3], t[2]), "a critical hit's fall comes with it")
	check(_near(t[4], t[2] + maxf(queue.crit_s, queue.result_s)), "the victory waits out the critical hit and the result beat (%.3f s)" % (t[4] - t[2]))
	check(_near(t[5], t[4]), "the rewards come with the victory")
	# The blow after a critical hit waits for it; the blow after an ordinary one only its turn.
	var crit := _schedule(_queue(), [_ev(BattleEvent.HIT, 0, 4, 41, BattleEvent.FLAG_CRIT), _ev(BattleEvent.HIT, 1, 5, 41)])
	check(_near(float(crit[1][1]), maxf(queue.crit_s, queue.turn_s)), "the next blow waits the crit beat (%.3f s)" % float(crit[1][1]))
	var plain := _schedule(_queue(), [_ev(BattleEvent.HIT, 0, 4, 41), _ev(BattleEvent.HIT, 1, 5, 41)])
	check(_near(float(plain[1][1]), queue.turn_s), "an ordinary one only the turn beat (%.3f s)" % float(plain[1][1]))
	check(queue.crit_s > queue.turn_s, "so a critical hit is given more room")


func test_beats_shrink_with_the_scale_and_never_reorder() -> void:
	var events: Array[Dictionary] = []
	for unit: int in 4:
		events.append(_ev(BattleEvent.SKILL, unit, BattleEvent.NONE, 50))
		for foe: int in 3:
			events.append(_ev(BattleEvent.HIT, unit, 4 + foe, 50))
	var full := _schedule(_queue(), events, 1.0)
	var half := _schedule(_queue(), events, 0.5)
	check_eq(full.size(), events.size(), "nothing dropped")
	for i: int in events.size():
		check(full[i][0] == events[i] and half[i][0] == events[i], "event %d keeps its place" % i)
	var queue := _queue()
	var first_cast: float = full[1][1]
	check(_near(first_cast, queue.cast_s), "full beats at scale 1")
	check(_near(float(half[1][1]), queue.cast_s * 0.5), "half beats at scale 0.5 (2x, or reduce motion)")
	var previous := 0.0
	for entry: Array in full:
		check(float(entry[1]) >= previous - EPS, "show times never go back")
		previous = float(entry[1])


func test_no_event_waits_longer_than_the_cap() -> void:
	var queue := _queue()
	var events: Array[Dictionary] = []
	for unit: int in 40: # Far more casts in one instant than a fight can hold.
		events.append(_ev(BattleEvent.SKILL, unit, BattleEvent.NONE, 60))
		events.append(_ev(BattleEvent.HIT, unit, 50, 60))
	var shown := _schedule(queue, events, 1.0)
	check_eq(shown.size(), events.size(), "a pile-up loses nothing")
	check(float(shown[shown.size() - 1][1]) <= queue.max_lag_s + 0.002, "the last one shows within the cap (%.3f s)" % float(shown[shown.size() - 1][1]))
	var half := _schedule(_queue(), events, 0.5)
	check(float(half[half.size() - 1][1]) <= queue.max_lag_s * 0.5 + 0.002, "the cap shrinks with the scale too")


func test_flush_shows_everything_in_order_and_owes_nothing() -> void:
	var queue := _queue()
	check(queue.push(_ev(BattleEvent.SKILL, 0, BattleEvent.NONE, 70), 1.0), "the cast shows")
	check(not queue.push(_ev(BattleEvent.HIT, 0, 4, 70), 1.0), "its blow waits")
	check(not queue.push(_ev(BattleEvent.KO, 0, 4, 70), 1.0), "and the fall behind it")
	check_eq(queue.pending(), 2, "two wait")
	check(queue.lag() > 0.0, "there is lag")
	var out := queue.flush()
	check_eq(out.size(), 2, "flush hands both over")
	check(out[0][BattleEvent.KEY_KIND] == BattleEvent.HIT and out[1][BattleEvent.KEY_KIND] == BattleEvent.KO, "in order")
	check(queue.push(_ev(BattleEvent.HIT, 1, 4, 71), 1.0), "and the next event owes no beat")


func test_beat_lengths_are_balance_data() -> void:
	var queue := _queue()
	check_eq(queue.cast_s, balance.beat_cast_ms / 1000.0, "cast beat")
	check_eq(queue.max_lag_s, balance.beat_max_lag_ms / 1000.0, "cap")
	check(balance.beat_cast_ms > balance.beat_strike_ms and balance.beat_cast_ms <= 300, "a cast's beat is the longest, and short")
	check(balance.validate().is_empty(), "the shipped balance is valid")
	var b := balance_copy()
	b.beat_cast_ms = b.beat_max_lag_ms + 1
	check(not b.validate().is_empty(), "a beat longer than the cap is refused")
	b = balance_copy()
	b.beat_reduced_pct = 150
	check(not b.validate().is_empty(), "reduce motion may only shorten beats")


# --- The driver --------------------------------------------------------------------------------

func test_events_show_at_once_when_nothing_is_running() -> void:
	Game.stop()
	_listen()
	Events.sim_event.emit(_ev(BattleEvent.SKILL, 0, BattleEvent.NONE, 5))
	Events.sim_event.emit(_ev(BattleEvent.HIT, 0, 4, 5))
	check_eq(_shown.size(), 2, "a stopped driver shows events as they come")
	check_eq(Game.shows_pending(), 0, "nothing waits")
	_unlisten()


func test_the_beat_scale_follows_speed_motion_and_rushes() -> void:
	var state := make_state(first_ids(4), 60, 21, 7)
	state.ascension.count = 2
	_use_game(state)
	check_eq(Game.beat_scale(), 0.0, "no beats while the driver is stopped")
	Game.running = true
	check_eq(Game.beat_scale(), 1.0, "full beats at 1x")
	Game.set_speed(1)
	check_eq(Game.beat_scale(), 0.5, "half at 2x")
	Game.set_speed(2)
	check_eq(Game.beat_scale(), 0.25, "a quarter at 4x")
	Game.set_speed(0)
	Settings.set_value(Settings.REDUCE_MOTION, true)
	check_eq(Game.beat_scale(), balance.beat_reduced_pct / 100.0, "reduce motion shortens them")
	check(Game.beat_scale() > 0.0, "but keeps the order of things readable")
	Settings.set_value(Settings.REDUCE_MOTION, false)
	Game.start_blitz()
	check_eq(Game.beat_scale(), 0.0, "none during a blitz rush")
	Game.stop_blitz()
	Game.begin_catch_up(3600.0)
	check_eq(Game.beat_scale(), 0.0, "none while time away is caught up")
	Game.finish_catch_up_now()
	_restore_game()


func test_a_running_fight_holds_the_blow_for_the_cast() -> void:
	_use_game(make_state(first_ids(2), 10, 3, 2))
	Game.running = true
	_listen()
	Events.sim_event.emit(_ev(BattleEvent.SKILL, 0, BattleEvent.NONE, 900))
	Events.sim_event.emit(_ev(BattleEvent.HIT, 0, 4, 900))
	check_eq(_shown.size(), 1, "the cast shows; its blow waits")
	check_eq(Game.shows_pending(), 1, "one event waits")
	Game.paused = true
	Game._process(1.0)
	check_eq(_shown.size(), 1, "the pause menu holds what is shown too")
	Game.paused = false
	Game.hold(5.0)
	var waited := 0.0
	while _shown.size() < 2 and waited < 2.0:
		Game._process(0.01)
		waited += 0.01
	check(absf(waited - balance.beat_cast_ms / 1000.0) < 0.03, "the blow lands after the cast beat, in real time, even during a hold (%.2f s)" % waited)
	Game.release_hold()
	_unlisten()
	_restore_game()


func test_a_rush_shows_everything_at_once_and_in_order() -> void:
	var state := make_state(first_ids(4), 60, 21, 7)
	state.ascension.count = 1
	_use_game(state)
	Game.running = true
	_listen()
	Events.sim_event.emit(_ev(BattleEvent.SKILL, 0, BattleEvent.NONE, 900))
	Events.sim_event.emit(_ev(BattleEvent.HIT, 0, 4, 900))
	check_eq(_shown.size(), 1, "a blow waits behind its cast")
	check_eq(Game.start_blitz(), Blitz.Result.OK, "then a rush starts")
	check_eq(Game.shows_pending(), 0, "what waited is shown first")
	check(_shown.size() >= 3, "then the rush's own events")
	check_eq(_shown[1][BattleEvent.KEY_KIND], BattleEvent.HIT, "the waiting blow came before the rush's start")
	for _i: int in 120:
		Game._process(FRAME_S)
	check_eq(Game.shows_pending(), 0, "a rush never queues")
	check_eq(_shown.size(), _raw.size(), "every event of the rush is shown as it happens")
	_unlisten()
	_restore_game()


func test_every_event_is_shown_once_in_order_and_the_sim_keeps_its_pace() -> void:
	const SECONDS: int = 90
	var boss_every := balance.boss_every
	Data.balance.boss_every = 1000000 # No boss on the way: a boss's entrance and fall hold the fight.
	balance.boss_every = 1000000
	var runs: Array = []
	var ran: Array[int] = []
	for index: int in [0, 2]:
		var state := make_state(first_ids(4), 14, 12, 21)
		state.ascension.count = 2
		_use_game(state)
		Game.running = true
		Game.set_speed(index)
		_listen()
		var worst := 0
		for _i: int in SECONDS * 60:
			Game._process(FRAME_S)
			worst = maxi(worst, Game.shows_pending())
		var ticks := Game.loop.total_ticks
		Game.stop() # Whatever still waited shows now.
		check_eq(_shown.size(), _raw.size(), "%dx: every sim event is shown exactly once" % balance.speed_options[index])
		var same := _shown.size() == _raw.size()
		for i: int in mini(_shown.size(), _raw.size()):
			if not is_same(_shown[i], _raw[i]):
				same = false
				break
		check(same, "%dx: in the order it happened" % balance.speed_options[index])
		var expected := SECONDS * balance.ticks_per_second * balance.speed_options[index]
		check(absi(ticks - expected) <= 1, "%dx: the sim ran its %d ticks, beats or not (%d)" % [balance.speed_options[index], expected, ticks])
		check(worst > 0, "%dx: beats were in play (%d events waiting at most)" % [balance.speed_options[index], worst])
		var paced := state.to_dict()
		paced.erase("achievements") # Given by the driver; raw ticks have no driver.
		paced.erase("rift") # So is the rift schedule: it runs on live, active frames.
		paced.erase("lore") # And the lore log: the driver unlocks it.
		runs.append(JSON.stringify(paced))
		ran.append(ticks)
		_unlisten()
		_restore_game()
	# The same fight, tick for tick, from raw ticks alone.
	var plain := make_state(first_ids(4), 14, 12, 21)
	plain.ascension.count = 2
	var loop := StageLoop.new(balance, catalog, plain)
	for _i: int in ran[0]:
		loop.tick()
	var raw := plain.to_dict()
	raw.erase("achievements")
	raw.erase("rift")
	raw.erase("lore")
	check_eq(str(runs[0]), JSON.stringify(raw), "the paced fight is the same run as raw ticks")
	Data.balance.boss_every = boss_every
	balance.boss_every = boss_every


func test_a_boss_win_waits_for_the_last_blow_to_show() -> void:
	var ids: Array[StringName] = [&"vex_hollowpoint"]
	var view := _open(make_state(ids, 400, 10, 77))
	Game.running = true
	var won := false
	for _i: int in 4000:
		Game._process(0.05)
		if Game.loop.phase == StageLoop.Phase.INTERMISSION and Game.loop.battle.is_boss:
			won = true
			break
	check(won, "the boss falls")
	var left := Game.loop.intermission_left()
	var frames := 0
	while Game.shows_pending() > 0 and frames < 200:
		Game._process(0.01)
		frames += 1
		check_eq(Game.loop.intermission_left(), left, "no tick runs while the win is still being shown")
	check_eq(Game.shows_pending(), 0, "the win is shown")
	check(Game.is_holding(), "and the view's hold for the fall and fanfare is in place before any tick")
	check_eq(Game.loop.intermission_left(), balance.intermission_ticks, "the whole intermission is still ahead")
	_close(view)


# --- The strike step ---------------------------------------------------------------------------

func _spawn_pair() -> void:
	Events.sim_event.emit(BattleEvent.make(BattleEvent.BATTLE_START, 0, BattleEvent.NONE, BattleEvent.NONE, 3, 0))
	var unit := BattleEvent.make(BattleEvent.SPAWN, 0, 0, 0, 100, 0)
	unit[BattleEvent.KEY_DEF] = &"orin_coilheart"
	Events.sim_event.emit(unit)
	var enemy := BattleEvent.make(BattleEvent.SPAWN, 0, balance.party_size, 0, 100, BattleEvent.FLAG_ENEMY)
	enemy[BattleEvent.KEY_DEF] = &"scrap_drone"
	Events.sim_event.emit(enemy)


func test_the_attacker_steps_toward_its_target() -> void:
	var view := _open(make_state(first_ids(1), 5, 3, 2))
	Game.stop()
	_spawn_pair()
	var hero: UnitSlotView = view.call("party_slots")[0]
	var foe: UnitSlotView = view.call("enemy_slots")[0]
	check(not hero.sprite.is_lunging(), "at rest before the blow")
	Events.sim_event.emit(_ev(BattleEvent.HIT, 0, balance.party_size, 5))
	check(hero.sprite.is_lunging(), "the attacker steps as it strikes")
	check(not foe.sprite.is_lunging(), "the target does not")
	hero.sprite._process(balance.lunge_ms / 1000.0 * UnitSprite.LUNGE_OUT_SHARE)
	var step := hero.sprite.lunge_offset()
	var toward := foe.spark_anchor() - hero.spark_anchor()
	check(absf(step.length() - balance.lunge_px) < 0.5, "it reaches the balance's step (%.1f px)" % step.length())
	check(step.normalized().dot(toward.normalized()) > 0.99, "toward the target")
	hero.sprite._process(balance.lunge_ms / 1000.0)
	check(not hero.sprite.is_lunging() and hero.sprite.lunge_offset() == Vector2.ZERO, "and comes back to rest")
	# The enemy answers; a dodge still shows the swing.
	Events.sim_event.emit(_ev(BattleEvent.DODGE, balance.party_size, 0, 6))
	check(foe.sprite.is_lunging(), "an enemy steps too, even into a dodge")
	foe.sprite._process(balance.lunge_ms / 1000.0 * UnitSprite.LUNGE_OUT_SHARE)
	check(foe.sprite.lunge_offset().normalized().dot(-toward.normalized()) > 0.99, "toward the party")
	# A soak and the damage behind it are one blow: one step.
	foe.sprite._process(1.0)
	Events.sim_event.emit(_ev(BattleEvent.ABSORB, balance.party_size, 0, 7))
	foe.sprite._process(0.1)
	var mid := foe.sprite.lunge_offset()
	Events.sim_event.emit(_ev(BattleEvent.HIT, balance.party_size, 0, 7))
	check_eq(foe.sprite.lunge_offset(), mid, "the damage behind a soak does not restart the step")
	_close(view)


func test_reduce_motion_keeps_everyone_still() -> void:
	Settings.set_value(Settings.REDUCE_MOTION, true)
	var view := _open(make_state(first_ids(1), 5, 3, 2))
	Game.stop()
	_spawn_pair()
	Events.sim_event.emit(_ev(BattleEvent.HIT, 0, balance.party_size, 5))
	var hero: UnitSlotView = view.call("party_slots")[0]
	check(not hero.sprite.is_lunging(), "no strike step under reduce motion")
	check_eq((view.call("enemy_slots")[0] as UnitSlotView).hp, 99, "the blow still lands")
	_close(view)
	Settings.set_value(Settings.REDUCE_MOTION, false)


func test_a_boss_steps_further_and_the_fallen_do_not() -> void:
	var view := _open(make_state(first_ids(1), 5, 3, 2))
	Game.stop()
	Events.sim_event.emit(BattleEvent.make(BattleEvent.BATTLE_START, 0, BattleEvent.NONE, BattleEvent.NONE, 10, BattleEvent.FLAG_BOSS))
	var unit := BattleEvent.make(BattleEvent.SPAWN, 0, 0, 0, 100, 0)
	unit[BattleEvent.KEY_DEF] = &"orin_coilheart"
	Events.sim_event.emit(unit)
	var boss := BattleEvent.make(BattleEvent.SPAWN, 0, balance.party_size, 0, 900, BattleEvent.FLAG_ENEMY | BattleEvent.FLAG_BOSS)
	boss[BattleEvent.KEY_DEF] = &"null_warden"
	Events.sim_event.emit(boss)
	var foe: UnitSlotView = view.call("enemy_slots")[0]
	Events.sim_event.emit(_ev(BattleEvent.HIT, balance.party_size, 0, 4))
	foe.sprite._process(balance.lunge_ms / 1000.0 * UnitSprite.LUNGE_OUT_SHARE)
	check(absf(foe.sprite.lunge_offset().length() - balance.lunge_px * UnitSprite.BOSS_LUNGE_SCALE) < 0.5, "a boss's step is larger")
	var hero: UnitSlotView = view.call("party_slots")[0]
	Events.sim_event.emit(_ev(BattleEvent.KO, balance.party_size, 0, 5))
	check(hero.sprite.knocked_out, "the hero falls")
	hero.sprite.lunge(Vector2.RIGHT, balance.lunge_px, balance.lunge_ms / 1000.0)
	check(not hero.sprite.is_lunging(), "a fallen unit does not step")
	_close(view)


# --- Sound ---------------------------------------------------------------------------------------

func _length_ms(sfx_name: StringName) -> int:
	var stream: AudioStream = Audio.catalog.sfx[sfx_name]
	if stream is AudioStreamRandomizer:
		stream = (stream as AudioStreamRandomizer).get_stream(0)
	return int(stream.get_length() * 1000.0)


func test_priorities_name_real_sounds_and_rank_cues_over_hits() -> void:
	var sounds := Audio.catalog
	for sfx_name: StringName in sounds.sfx_priority:
		check(sounds.sfx.has(sfx_name), "%s is a catalog sound" % sfx_name)
	var hits: Array[StringName] = []
	hits.append_array(sounds.party_attack_sfx)
	hits.append_array(sounds.enemy_attack_sfx)
	hits.append_array([sounds.boss_attack_sfx, sounds.fallback_attack_sfx, &"gold", &"dodge"])
	var cues: Array[StringName] = [sounds.skill_fallback_sfx]
	for cue: StringName in sounds.skill_sfx:
		if cue != &"":
			cues.append(cue)
	for cue: StringName in cues:
		for hit: StringName in hits:
			check(sounds.priority_of(cue) > sounds.priority_of(hit), "%s outranks %s" % [cue, hit])
	for boss_cue: StringName in [&"boss_crash", &"boss_rumble", &"boss_burst", &"boss_charge", &"boss_explode"]:
		for cue: StringName in cues:
			check(sounds.priority_of(boss_cue) > sounds.priority_of(cue), "%s outranks %s" % [boss_cue, cue])


func test_a_voice_that_matters_is_not_taken_by_one_that_matters_less() -> void:
	var voices: int = balance.sfx_voices
	Audio.reset_voices()
	var first := Audio.take_voice(0, 400, 1000)
	check(first >= 0, "a free voice is used")
	check(Audio.take_voice(0, 400, 1000) != first, "the next effect takes another free voice")
	Audio.reset_voices()
	# Every voice busy with hits of different lengths; one ends soonest.
	for index: int in voices:
		Audio.take_voice(0, 500 + index * 50, 0)
	var skill := Audio.take_voice(2, 900, 10)
	check_eq(skill, 0, "with every voice busy, a skill cue takes the hit nearest its end")
	for _i: int in voices * 3:
		check(Audio.take_voice(0, 300, 20) != skill, "the hits that follow never take the cue's voice")
	var later: Array[int] = []
	for _i: int in voices:
		later.append(Audio.take_voice(0, 5000, 911))
	check(later.has(skill), "once the cue has rung out its voice is free again")
	# Every voice holds a cue: a hit is skipped, a cue shares, a boss cue takes over.
	Audio.reset_voices()
	for index: int in voices:
		Audio.take_voice(2, 1000 + index * 10, 0)
	check_eq(Audio.take_voice(0, 300, 5), -1, "a hit is skipped rather than cut a cue off")
	check_eq(Audio.take_voice(1, 300, 5), -1, "so is a fall")
	check_eq(Audio.take_voice(2, 800, 5), 0, "another cue takes the cue nearest its end")
	var blast := Audio.take_voice(3, 2500, 6)
	check(blast >= 0, "a boss's blast always finds a voice")
	for _i: int in voices * 3:
		check(Audio.take_voice(2, 300, 7) != blast, "and no cue takes it back")
	Audio.reset_voices()


## Replays a busy fight's sounds on a clock, at 1x and at 4x pace, and counts cues cut off by
## lesser effects under this build's voice rule and under the old one (the next voice in turn,
## whatever it played).
func test_skill_cues_ring_out_in_a_busy_fight() -> void:
	var old_cuts: int = 0
	for speed: int in [1, 4]:
		var result := _replay_fight_sounds(speed)
		check(int(result["cues"]) > 100, "%dx: the fight calls plenty of cues (%d)" % [speed, int(result["cues"])])
		check_eq(int(result["cuts"]), 0, "%dx: no cue is cut off by a lesser effect (the old rule cut %d)" % [speed, int(result["cuts_old"])])
		check(int(result["skipped"]) * 5 <= int(result["played"]), "%dx: few effects are skipped to protect them (%d of %d)" % [speed, int(result["skipped"]), int(result["played"])])
		old_cuts += int(result["cuts_old"])
	check(old_cuts > 0, "the old rule did cut cues off (%d), so the new one earns its keep" % old_cuts)


func _replay_fight_sounds(speed: int) -> Dictionary:
	var state := make_state(first_ids(4), 30, 26, 5)
	var loop := StageLoop.new(balance, catalog, state)
	var router := SfxRouter.new(Audio.catalog, catalog, balance.rare_drop_tier)
	var voices: int = balance.sfx_voices
	var tick_ms := 1000 / (balance.ticks_per_second * speed)
	Audio.reset_voices()
	var last_played: Dictionary[StringName, int] = {}
	var held: Array = [] # [voice, until, priority] under the new rule.
	var old_until := PackedInt64Array()
	var old_priority := PackedInt32Array()
	old_until.resize(voices)
	old_priority.resize(voices)
	var old_next := 0
	var cuts_new := 0
	var cuts_old := 0
	var cues := 0
	var skipped := 0
	var played := 0
	for _i: int in 6000:
		loop.tick()
		var now := loop.total_ticks * tick_ms
		for ev: Dictionary in loop.outbox:
			var names: Array[StringName] = [router.route(ev)]
			if ev[BattleEvent.KEY_KIND] == BattleEvent.DODGE:
				names.append(router.attack_sfx(int(ev[BattleEvent.KEY_SRC])))
			for sfx_name: StringName in names:
				if sfx_name == &"" or not Audio.catalog.sfx.has(sfx_name):
					continue
				if now - int(last_played.get(sfx_name, -1000)) < balance.sfx_min_gap_ms:
					continue
				var priority := Audio.catalog.priority_of(sfx_name)
				var length := _length_ms(sfx_name)
				# The old rule: the next voice in turn.
				if old_until[old_next] > now and old_priority[old_next] >= 2 and priority < old_priority[old_next]:
					cuts_old += 1
				old_until[old_next] = now + length
				old_priority[old_next] = priority
				old_next = (old_next + 1) % voices
				# This build's rule.
				var voice := Audio.take_voice(priority, length, now)
				if voice < 0:
					skipped += 1
					continue
				last_played[sfx_name] = now
				played += 1
				for entry: Array in held:
					if int(entry[0]) == voice and int(entry[1]) > now and int(entry[2]) >= 2 and priority < int(entry[2]):
						cuts_new += 1
				held = held.filter(func(entry: Array) -> bool: return int(entry[0]) != voice and int(entry[1]) > now)
				held.append([voice, now + length, priority])
				if priority >= 2:
					cues += 1
		loop.outbox.clear()
	Audio.reset_voices()
	return {"cues": cues, "cuts": cuts_new, "cuts_old": cuts_old, "skipped": skipped, "played": played}


func test_the_fanfare_has_its_own_player() -> void:
	check(Audio.fanfare_length() > 3.0, "the fanfare is a real tune")
	var fanfare: AudioStreamPlayer = Audio.get(&"_fanfare")
	check(fanfare != null and not (Audio.get(&"_voices") as Array).has(fanfare), "it never competes with effects for a voice")
	check_eq(fanfare.bus, &"Music", "and plays on the Music bus")


# --- Settings ------------------------------------------------------------------------------------

func test_settings_carry_volume_and_motion_controls() -> void:
	var view := _open(make_state(first_ids(1), 5, 3, 2))
	Game.stop()
	var panel: OverlayPanel = view.get_node("Overlays/Settings")
	panel.open()
	var sliders: Dictionary = panel.get(&"_sliders")
	var checks: Dictionary = panel.get(&"_checks")
	for key: StringName in [Settings.MUSIC_PCT, Settings.SFX_PCT]:
		check(sliders.has(key) and (sliders[key] as HSlider).is_visible_in_tree(), "%s has a volume slider" % key)
	check(checks.has(Settings.REDUCE_MOTION) and (checks[Settings.REDUCE_MOTION] as CheckButton).is_visible_in_tree(), "reduce motion has a switch")
	check(checks.has(Settings.DAMAGE_NUMBERS) and checks.has(Settings.SCREEN_SHAKE), "and the feedback switches are there")
	(sliders[Settings.SFX_PCT] as HSlider).value = 35.0
	check_eq(Settings.get_int(Settings.SFX_PCT), 35, "the effects slider changes the setting")
	check_eq(Audio.sfx_volume_pct, 35, "and Audio follows")
	(checks[Settings.REDUCE_MOTION] as CheckButton).button_pressed = true
	check(Settings.get_bool(Settings.REDUCE_MOTION), "the reduce motion switch changes the setting")
	Game.running = true
	check_eq(Game.beat_scale(), balance.beat_reduced_pct / 100.0, "and beats shorten at once")
	(checks[Settings.REDUCE_MOTION] as CheckButton).button_pressed = false
	Settings.set_value(Settings.SFX_PCT, balance.sfx_volume_pct)
	panel.close()
	_close(view)
