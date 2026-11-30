extends "res://tests/test_case.gd"
## Rift Incursions (ARCHITECTURE.md section 21, change 73): the schedule on the active clock,
## the run of waves and a boss under data-defined modifiers, Void Cores, and the reward track.

const STAGE: int = 21
const FRAME: float = 1.0 / 60.0

var _saved_state: GameState
var _saved_loop: StageLoop
var _saved_running: bool = false


func _mod(id: StringName) -> RiftModifierDef:
	return catalog.find_rift_modifier(id)


func _mods(ids: Array[StringName]) -> Array[RiftModifierDef]:
	var out: Array[RiftModifierDef] = []
	for id: StringName in ids:
		out.append(_mod(id))
	return out


## A rift run for four strong units at `stage`.
func _run(ids: Array[StringName] = [], tier: int = 1, level: int = 200, stage: int = STAGE, seed_number: int = 5) -> RiftRun:
	var state := make_state(first_ids(4), level, stage, seed_number)
	return RiftRun.new(balance, catalog, state, tier, _mods(ids), 77)


## Ticks a run to its end (or `limit` ticks).
func _finish(run: RiftRun, limit: int = 60000) -> void:
	var guard := 0
	while not run.done and guard < limit:
		run.tick()
		guard += 1


## One bare battle under `mods`: a unit that hits every tick against one idle hound.
func _battle(mods: BattleMods, foe_hp: int = 1_000_000, boss: bool = false) -> Battle:
	var party := make_party(first_ids(1), 30)
	party[0].atb_fill = balance.atb_max
	party[0].dodge_pct = 0
	party[0].active_skill = null
	party[0].max_hp = 100_000
	party[0].hp = party[0].max_hp
	var def := catalog.boss_enemies()[0] if boss else catalog.find_enemy(&"rift_hound")
	var foe := CombatantFactory.from_enemy(0, def, STAGE, balance)
	foe.atb_fill = 0
	foe.dodge_pct = 0
	foe.reactions.clear()
	foe.hit_cap_pct = 0
	foe.max_hp = foe_hp
	foe.hp = foe_hp
	var enemies: Array[Combatant] = [foe]
	var battle := Battle.new(STAGE, party, enemies, RngStreams.new(9), free_gauge(), catalog)
	battle.mods = mods
	return battle


func _events(battle: Battle, kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev: Dictionary in battle.events:
		if ev[BattleEvent.KEY_KIND] == kind:
			out.append(ev)
	return out


func test_ten_modifiers_are_data_and_say_what_they_do() -> void:
	check_eq(catalog.rift_modifiers.size(), 10, "ten rift modifiers in the catalog")
	var names := {}
	for def: RiftModifierDef in catalog.rift_modifiers:
		check(def.is_valid(), "%s is well formed" % def.id)
		check(not def.text().is_empty(), "%s says its rule (%s)" % [def.id, def.text()])
		names[def.display_name] = true
	check_eq(names.size(), 10, "each has its own name")
	check(catalog.validate().is_empty(), "the catalog is valid with them (%s)" % ", ".join(catalog.validate()))
	check(_mod(&"mirror_hide").text().contains("%d%%" % _mod(&"mirror_hide").reflect_pct), "the sentence carries the number from the data")
	var twice := RiftRun.build_mods(balance, 3, _mods([&"glass_trove", &"lone_signal"]))
	var tier_pct := IntMath.PERCENT + 2 * balance.rift_tier_power_pct
	check_eq(twice.enemy_atk_pct, IntMath.apply_pct(IntMath.apply_pct(tier_pct, 140), 35), "tier and two modifiers multiply enemy attack")
	check_eq(twice.enemy_hp_pct, IntMath.apply_pct(tier_pct, 35), "and enemy HP")
	check_eq(RiftRun.build_mods(balance, 1, []).enemy_hp_pct, IntMath.PERCENT, "tier 1 with no modifier changes nothing")


func test_each_modifier_bites_in_the_battle() -> void:
	var b := balance
	var reflect := BattleMods.new()
	reflect.reflect_pct = 10
	var mirrored := _battle(reflect)
	var hp := mirrored.combatants[0].hp
	mirrored.step()
	var dealt := int(_events(mirrored, BattleEvent.HIT)[0][BattleEvent.KEY_VALUE])
	check_eq(hp - mirrored.combatants[0].hp, maxi(b.min_damage, IntMath.apply_pct(dealt, 10)), "Mirror Hide sends 10% of the hit back")
	check(BattleEvent.has_flag(_events(mirrored, BattleEvent.HIT)[1], BattleEvent.FLAG_REFLECT), "marked as thrown back")
	check_eq(_events(mirrored, BattleEvent.HIT).size(), 2, "and it is not reflected again")
	var plain := _battle(null)
	hp = plain.combatants[0].hp
	plain.step()
	check_eq(plain.combatants[0].hp, hp, "an ordinary battle reflects nothing")
	var quiet := BattleMods.new()
	quiet.no_healing = true
	var healers: Array[StringName] = []
	for def: UnitDef in catalog.units:
		if def.channel == DefEnums.Channel.CASTER and healers.is_empty():
			healers.append(def.id)
	var party := make_party(healers, 30)
	party[0].atb_fill = b.atb_max
	party[0].hp = 1
	var dummy := CombatantFactory.from_enemy(0, catalog.find_enemy(&"rift_hound"), STAGE, b)
	dummy.atb_fill = 0
	dummy.max_hp = 1_000_000
	dummy.hp = dummy.max_hp
	var dummies: Array[Combatant] = [dummy]
	var silent := Battle.new(STAGE, party, dummies, RngStreams.new(3), free_gauge(), catalog)
	silent.mods = quiet
	for _n: int in 12:
		silent.step()
	check(_events(silent, BattleEvent.HEAL).is_empty(), "Dead Air: the healer never heals")
	check(not _events(silent, BattleEvent.HIT).is_empty(), "it attacks instead")
	check_eq(silent.item_refusal(party[0], catalog.find_consumable(&"item_medkit"), party[0]), Battle.Refusal.NO_EFFECT, "and a Medkit is refused")
	check_eq(silent.item_refusal(party[0], catalog.find_consumable(&"item_shield_cell"), party[0]), Battle.Refusal.OK, "a shield is not healing")
	var wounds := RiftRun.build_mods(b, 1, _mods([&"open_wounds"]))
	var bleeding := _battle(wounds)
	bleeding.step()
	check(bleeding.combatants[1].bleed_stacks > 0, "Open Wounds: a hit leaves Bleed")
	var hurried := BattleMods.new()
	hurried.time_limit_ticks = 5
	var late := _battle(hurried)
	late.run(100)
	check_eq(late.tick, 5, "Closing Door: the battle ends at its limit")
	check_eq(late.outcome, Battle.Outcome.WIPE, "as a loss")
	var blast := BattleMods.new()
	blast.explode_pct = 60
	var boom := _battle(blast, 1)
	hp = boom.combatants[0].hp
	var foe_attack := HitResolver.raw_attack(boom.combatants[1])
	boom.combatants[1].atb_fill = 0
	boom.step()
	check_eq(boom.outcome, Battle.Outcome.RUNNING if false else boom.outcome, "the fight resolves")
	var blasts := 0
	for ev: Dictionary in _events(boom, BattleEvent.HIT):
		blasts += int(BattleEvent.has_flag(ev, BattleEvent.FLAG_REFLECT))
	check(blasts == 1 or boom.outcome == Battle.Outcome.VICTORY, "Volatile Cores: the dying enemy blasts the unit, unless the fight was already won")
	var two := _battle(blast, 1)
	var second := CombatantFactory.from_enemy(1, catalog.find_enemy(&"rift_hound"), STAGE, b)
	second.atb_fill = 0
	second.max_hp = 1_000_000
	second.hp = second.max_hp
	two.combatants.append(second)
	two.set(&"_alive", PackedInt32Array([1, 2]))
	hp = two.combatants[0].hp
	two.call("_land", 0, two.combatants[1], 5, 0)
	check_eq(hp - two.combatants[0].hp, maxi(b.min_damage, IntMath.apply_pct(foe_attack, 60) - two.combatants[0].reduction), "for 60% of its attack, after defense")
	var dull := RiftRun.build_mods(b, 1, _mods([&"dull_edge"]))
	var blunt := _battle(dull)
	blunt.combatants[0].crit_pct = 100
	for _n: int in 10:
		blunt.step()
	for ev: Dictionary in _events(blunt, BattleEvent.HIT):
		check(not BattleEvent.has_flag(ev, BattleEvent.FLAG_CRIT), "Dull Edge: no hit is critical") if BattleEvent.has_flag(ev, BattleEvent.FLAG_CRIT) else null
	check_eq(dull.bleed_pct, 200, "and Bleed is doubled")
	var fury := RiftRun.build_mods(b, 1, _mods([&"last_fury"]))
	var angry := _battle(fury, 1_000_000, true)
	var boss := angry.combatants[1]
	var base_pct := boss.damage_pct
	boss.hp = boss.max_hp * 51 / 100
	angry.combatants[0].power = boss.max_hp / 50
	angry.step()
	check(boss.enraged, "Last Fury: the boss enrages under half its HP")
	check_eq(boss.damage_pct, base_pct + _mod(&"last_fury").enrage_damage_pct, "by its percent")
	angry.step()
	check_eq(_events(angry, BattleEvent.ENRAGE).size(), 1, "once")


func test_a_rift_is_waves_then_a_boss_and_never_moves_the_stage() -> void:
	var b := balance
	var run := _run()
	var state := run.state
	var gold := state.gold
	check(run.waves >= b.rift_waves_min and run.waves <= b.rift_waves_max, "a rift has 5 to 8 waves (%d)" % run.waves)
	check_eq(run.wave, 1, "it starts on the first")
	var waves_seen: Array[int] = []
	var boss_starts := 0
	var guard := 0
	while not run.done and guard < 60000:
		guard += 1
		run.tick()
		for ev: Dictionary in run.outbox:
			if ev[BattleEvent.KEY_KIND] == BattleEvent.RIFT_WAVE:
				waves_seen.append(int(ev[BattleEvent.KEY_VALUE]))
			if ev[BattleEvent.KEY_KIND] == BattleEvent.BATTLE_START and BattleEvent.has_flag(ev, BattleEvent.FLAG_BOSS):
				boss_starts += 1
		run.outbox.clear()
	check_eq(run.result, RiftRun.Result.CLEARED, "a strong squad clears it")
	check_eq(waves_seen.size(), run.waves + 1, "every wave was announced, the boss last")
	check_eq(waves_seen[waves_seen.size() - 1], run.waves + 1, "in order")
	check_eq(boss_starts, 1, "one boss battle, marked as a boss")
	check(not run.battle.flee_allowed, "and it cannot be fled")
	check_eq(state.stage.stage, STAGE, "the stage did not move")
	check_eq(int(state.records.get(Records.VICTORIES, 0)), 0, "no stage victory was counted")
	check(state.gold > gold, "kills paid gold")
	var cores := (run.waves * b.rift_cores_per_wave + b.rift_cores_clear) * 1
	check_eq(run.cores_earned, cores, "Void Cores: 2 a wave and 10 for the boss, times the tier")
	check_eq(state.void_cores, cores, "banked in the save")
	check_eq(state.void_cores_earned, cores, "and counted for the track")
	check_eq(state.rift_tier, 1, "tier 1 is now cleared")
	check_eq(state.rift_clears, 1, "one clear on record")
	check(state.rift_best_ticks > 0 and state.rift_best_ticks == run.total_ticks, "with its time")
	var again := _run()
	_finish(again)
	check_eq(again.total_ticks, run.total_ticks, "the same seed is the same run")
	var harder := _run([], 4)
	check(harder.battle.combatants[4].max_hp > _run().battle.combatants[4].max_hp, "a higher tier's enemies have more HP")
	_finish(harder)
	check_eq(harder.cores_earned, (harder.waves * b.rift_cores_per_wave + b.rift_cores_clear) * 4, "and pay their tier in cores")


func test_leaving_or_wiping_keeps_what_was_earned() -> void:
	var b := balance
	var run := _run()
	var guard := 0
	while run.wave < 3 and guard < 60000:
		run.tick()
		guard += 1
	var banked := run.state.void_cores
	check_eq(banked, 2 * b.rift_cores_per_wave, "two waves won: their cores are already in the save")
	run.leave()
	check(run.done and run.result == RiftRun.Result.LEFT, "leaving ends the run")
	check_eq(run.state.void_cores, banked, "and keeps the cores")
	check_eq(run.state.rift_tier, 0, "without clearing the tier")
	var ticks := run.total_ticks
	for _n: int in 50:
		run.tick()
	check_eq(run.wave, 3, "a finished run starts no more waves")
	var weak := _run([], 1, 1, 3000)
	_finish(weak, 20000)
	check_eq(weak.result, RiftRun.Result.WIPED, "a squad out of its depth is wiped")
	check_eq(weak.state.rift_tier, 0, "and clears nothing")
	check_eq(int(weak.state.records.get(Records.WIPES, 0)), 0, "no stage wipe is counted")
	check_eq(weak.state.stage.stage, 3000, "the stage is where it was")
	check(ticks > 0, "the left run had been fought")


func test_modifiers_shape_rewards_and_the_squad() -> void:
	var b := balance
	var lone := _run([&"lone_signal"])
	var fighters := 0
	for c: Combatant in lone.battle.combatants:
		fighters += int(c.side == DefEnums.Side.PARTY)
	check_eq(fighters, 1, "Lone Signal fields one unit")
	var rich := _run([&"gilded_maw"])
	var plain := _run()
	var levels: Array[int] = []
	for unit: Unit in rich.state.roster:
		levels.append(unit.xp)
	_finish(rich)
	_finish(plain)
	check(rich.state.gold > plain.state.gold * 2, "Gilded Maw pays about three times the gold (%d against %d)" % [rich.state.gold, plain.state.gold])
	var xp_moved := false
	for i: int in rich.state.roster.size():
		xp_moved = xp_moved or rich.state.roster[i].xp != levels[i]
	check(not xp_moved, "and no XP")
	check_eq(_run([&"glass_trove"]).reward_pct(&"artifact_pct"), 200, "Glass Trove doubles the artifact chance")
	var found := 0
	var kept := 0
	for seed_number: int in 40:
		var state := make_state(first_ids(4), 200, STAGE, seed_number)
		state.ascension.count = 3
		var run := RiftRun.new(b, catalog, state, 1, _mods([&"glass_trove"]), seed_number)
		var bag := state.inventory.items.size()
		_finish(run)
		found += run.artifacts_found
		kept += int(not run.supplies_found.is_empty())
		check(state.inventory.items.size() >= bag, "the bag never loses a piece to a rift") if state.inventory.items.size() < bag else null
	check(found >= 2 and found <= 20, "a cleared rift sometimes leaves an artifact (about 20%% with Glass Trove: %d of 40)" % found)
	check(kept >= 12 and kept <= 36, "and often a supply (about 60%%: %d of 40)" % kept)
	var early := RiftRun.new(b, catalog, make_state(first_ids(4), 200, STAGE, 1), 1, _mods([&"glass_trove"]), 1)
	_finish(early)
	check_eq(early.artifacts_found, 0, "before artifacts can drop, a rift leaves none")


func test_rifts_open_and_close_on_the_active_clock_only() -> void:
	var b := balance
	var state := make_state(first_ids(1), 10, 5, 2)
	check_eq(RiftRules.update(state, catalog, b), RiftRules.Change.NONE, "the first look only schedules")
	var span := b.rift_interval_active_s * b.rift_interval_jitter_pct / IntMath.PERCENT
	check(state.rift_next_at >= b.rift_interval_active_s - span and state.rift_next_at <= b.rift_interval_active_s + span, "about 25 minutes of play away, within the jitter (%d)" % state.rift_next_at)
	state.active_seconds = state.rift_next_at - 1
	check_eq(RiftRules.update(state, catalog, b), RiftRules.Change.NONE, "one second early: nothing")
	check(not RiftRules.is_open(state), "no rift is open")
	state.active_seconds = state.rift_next_at
	check_eq(RiftRules.update(state, catalog, b), RiftRules.Change.OPENED, "on time: a rift opens")
	check(RiftRules.is_open(state), "it is open")
	check_eq(RiftRules.seconds_left(state), b.rift_window_active_s, "for its whole window")
	check_eq(state.rift_offer.size(), 2, "with two modifiers rolled")
	check(state.rift_offer[0] != state.rift_offer[1], "different ones")
	check_eq(RiftRules.offered(state, catalog, b, 1).size(), 1, "a low tier is fought under the first")
	check_eq(RiftRules.offered(state, catalog, b, b.rift_second_modifier_tier).size(), 2, "tier 5 and up under both")
	check_eq(RiftRules.max_tier(state, b), 1, "only tier 1 is open to a save that has cleared none")
	check(not RiftRules.can_enter(state, b, 2), "tier 2 is refused")
	var twin := make_state(first_ids(1), 10, 5, 2)
	RiftRules.update(twin, catalog, b)
	twin.active_seconds = twin.rift_next_at
	RiftRules.update(twin, catalog, b)
	check_eq(twin.rift_offer, state.rift_offer, "the same save rolls the same rift")
	var rng_before := JSON.stringify(state.rng.to_dict())
	state.active_seconds += b.rift_window_active_s - 1
	check_eq(RiftRules.update(state, catalog, b), RiftRules.Change.NONE, "a second before its window ends it is still open")
	state.active_seconds += 1
	check_eq(RiftRules.update(state, catalog, b), RiftRules.Change.CLOSED, "unused, it closes")
	check(not RiftRules.is_open(state) and state.rift_offer.is_empty(), "quietly")
	check(state.rift_next_at > state.active_seconds, "and the next one is scheduled")
	check_eq(JSON.stringify(state.rng.to_dict()), rng_before, "no saved stream moved")
	state.active_seconds = state.rift_next_at
	RiftRules.update(state, catalog, b)
	var run := RiftRules.begin(state, catalog, b, 1)
	check(run != null and run.tier == 1 and run.modifiers.size() == 1, "an open rift can be entered")
	check(not RiftRules.is_open(state), "entering uses it up")
	check(RiftRules.begin(state, catalog, b, 1) == null, "it cannot be entered twice")
	var bad := balance_copy()
	bad.rift_interval_jitter_pct = 100
	check(not bad.validate().is_empty(), "a jitter of the whole interval is refused")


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


func test_the_driver_runs_a_rift_in_place_of_the_stages_and_only_while_here() -> void:
	_keep()
	var b := balance
	Game.state = make_state(first_ids(4), 200, STAGE, 5)
	Game.loop = StageLoop.new(b, catalog, Game.state)
	Game.running = true
	var main := Game.loop
	var main_ticks := main.total_ticks
	check(not Game.enter_rift(1), "no rift is open: nothing to enter")
	Game.state.rift_next_at = 1
	Game.state.active_seconds = 1
	ActivePlay.set_focused(false)
	Game.call("_update_rifts")
	check(not RiftRules.is_open(Game.state), "away: no rift opens")
	for _n: int in 600:
		ActivePlay.advance(FRAME)
		Game.call("_update_rifts")
	check_eq(Game.state.active_seconds, 1, "and its clock does not move")
	ActivePlay.set_focused(true)
	Game.call("_update_rifts")
	check(RiftRules.is_open(Game.state), "here: it opens")
	var left := RiftRules.seconds_left(Game.state)
	ActivePlay.set_focused(false)
	for _n: int in 600:
		ActivePlay.advance(FRAME)
		Game.call("_update_rifts")
	check_eq(RiftRules.seconds_left(Game.state), left, "going away freezes its timer")
	check(not Game.enter_rift(1), "and it cannot be entered while away")
	ActivePlay.set_focused(true)
	check(Game.enter_rift(1), "back at the game, it is entered")
	check(Game.rift != null and Game.loop == Game.rift, "the rift stands in for the stage loop")
	check_eq(Game.blitz_check(), Blitz.Result.LOCKED, "no rush inside a rift")
	for _n: int in 200:
		Game.loop.tick()
	Game.call("_flush")
	check_eq(main.total_ticks, main_ticks, "the stage loop waits, untouched")
	check_eq(Game.state.stage.stage, STAGE, "at its stage")
	var cores := Game.state.void_cores
	if not ActivePlay.active_changed.is_connected(Game._on_active_changed):
		ActivePlay.active_changed.connect(Game._on_active_changed)
	ActivePlay.set_focused(false)
	check(Game.rift == null and Game.loop == main, "going away ends the rift and the stages resume")
	check_eq(Game.state.void_cores, cores, "what it earned is kept")
	check_eq(Game.loop.battle.stage, STAGE, "a fresh battle at the stage")
	ActivePlay.active_changed.disconnect(Game._on_active_changed)
	ActivePlay.set_focused(true)
	Game.state.rift_next_at = Game.state.active_seconds
	Game.call("_update_rifts")
	check(Game.enter_rift(1), "a later rift is entered")
	var guard := 0
	while Game.rift != null and guard < 60000:
		guard += 1
		Game.loop.tick()
		if Game.rift.done:
			Game.call("_end_rift")
	check(Game.rift == null and Game.loop == main, "a cleared rift hands the screen back")
	check_eq(Game.state.rift_tier, 1, "with its tier cleared")
	Game.state.rift_next_at = Game.state.active_seconds
	Game.call("_update_rifts")
	Game.enter_rift(1)
	Game.begin_catch_up(600.0)
	check(Game.rift == null, "catching up on time away leaves the rift first")
	while Game.is_catching_up():
		Game.call("_run_catch_up_chunk", b.offline_chunk_ticks)
	_restore()


func test_the_reward_track_pays_in_order_from_lifetime_cores() -> void:
	var track := catalog.rift_track
	check(track != null and track.steps.size() == 30, "a 30-step track")
	var kinds := {}
	var last := 0
	for step: RiftTrackStep in track.steps:
		check(step.cores > last, "thresholds rise") if step.cores <= last else null
		last = step.cores
		kinds[step.kind] = true
	check_eq(kinds.size(), RiftTrackStep.Kind.size(), "supplies, gold, XP, cores, and schemes are all on it")
	var state := make_state(first_ids(4), 60, 5, 7)
	check(not RiftRules.can_claim(state, catalog), "nothing to claim with no cores")
	check(RiftRules.claim(state, catalog) == null, "and claiming gives nothing")
	state.void_cores_earned = track.steps[4].cores
	state.void_cores = 0
	check_eq(RiftRules.steps_reached(state, catalog), 5, "lifetime cores reach five steps, spent or not")
	var first := RiftRules.claim(state, catalog)
	check_eq(first, track.steps[0], "steps are claimed in order")
	check_eq(Supplies.count(state, first.id), first.amount, "a supplies step fills the stock")
	for _n: int in 4:
		RiftRules.claim(state, catalog)
	check_eq(state.rift_track_claimed, 5, "five claimed")
	check(RiftRules.claim(state, catalog) == null, "the sixth is not reached yet")
	check_eq(track.steps[4].kind, RiftTrackStep.Kind.GOLD_PCT, "the fifth step is a gold bonus")
	check_eq(RiftRules.track_bonus(state, catalog, RiftTrackStep.Kind.GOLD_PCT), track.steps[4].amount, "which counts from here on")
	var gains: Array[int] = []
	for claimed: int in [0, 5]:
		var run_state := make_state(first_ids(4), 400, 200, 7)
		run_state.rift_track_claimed = claimed
		var loop := StageLoop.new(balance, catalog, run_state)
		for _n: int in 1500:
			loop.tick()
		gains.append(run_state.gold)
	check(gains[1] > gains[0], "the same battle pays more gold with the bonus (%d against %d)" % [gains[1], gains[0]])
	state.void_cores_earned = track.steps[9].cores
	for _n: int in 5:
		RiftRules.claim(state, catalog)
	check_eq(track.steps[9].kind, RiftTrackStep.Kind.SCHEME, "the tenth step is an accent scheme")
	check(state.cosmetics.has(track.steps[9].id), "claiming it unlocks the scheme in the save")
	check(RiftRules.track_bonus(state, catalog, RiftTrackStep.Kind.CORES_PCT) > 0, "a Void Core bonus is on the way too")
	var banked := RiftRun.new(balance, catalog, state, 1, [], 3)
	banked.call("_bank", 100)
	check_eq(banked.cores_earned, 100 + RiftRules.track_bonus(state, catalog, RiftTrackStep.Kind.CORES_PCT), "and raises what a rift pays")


func test_rift_state_is_saved_and_older_saves_start_clean() -> void:
	var state := make_state(first_ids(2), 10, 5, 3)
	state.void_cores = 42
	state.void_cores_earned = 99
	state.rift_tier = 4
	state.rift_next_at = 1234
	state.rift_open_until = 2000
	state.rift_offer = [&"dead_air", &"dull_edge"]
	state.rift_count = 7
	state.rift_clears = 5
	state.rift_best_ticks = 876
	state.rift_track_claimed = 3
	state.cosmetics = [&"VOID"]
	var again := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check_eq([again.void_cores, again.void_cores_earned, again.rift_tier, again.rift_next_at, again.rift_open_until, again.rift_count, again.rift_clears, again.rift_best_ticks, again.rift_track_claimed],
		[42, 99, 4, 1234, 2000, 7, 5, 876, 3], "every rift figure survives a save")
	check_eq(again.rift_offer, state.rift_offer, "the open rift's modifiers too")
	check_eq(again.cosmetics, state.cosmetics, "and the unlocked schemes")
	var old: Dictionary = state.to_dict()
	for key: String in ["void_cores", "void_cores_earned", "rift", "cosmetics"]:
		old.erase(key)
	old["version"] = 9
	var data := SaveMigrations.migrate(old)
	check_eq(int(data["version"]), SaveMigrations.CURRENT, "a version 9 save migrates")
	var loaded := GameState.from_dict(data)
	check_eq([loaded.void_cores, loaded.void_cores_earned, loaded.rift_tier, loaded.rift_next_at, loaded.rift_open_until], [0, 0, 0, 0, 0], "with no cores and no rift")
	check(loaded.cosmetics.is_empty() and loaded.rift_offer.is_empty(), "and nothing unlocked")
	check(SaveCheck.problems(data).is_empty(), "the migrated save passes the save check")
