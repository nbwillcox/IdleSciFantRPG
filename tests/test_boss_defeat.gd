extends "res://tests/test_case.gd"
## Bosses (ARCHITECTURE.md section 12): they loom larger than regular enemies, and a boss's
## fall plays the defeat sequence (crashes, red burn under god rays, top-down dissolve shedding
## embers, explosions, a gathering charge, the final blast with its bending shockwave), then
## the fanfare and the victory card, while Game holds the next stage.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const STEP: float = 0.05
const LONG_DELTA: float = 1.0
const FANFARE_MIN_S: float = 3.0
const FANFARE_MAX_S: float = 6.0
const PEAK_LIMIT: float = 0.72


func _open() -> Control:
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	Game.stop()
	Game.release_hold()
	return view


func _close(view: Control) -> void:
	Game.stop()
	Game.release_hold()
	view.get_parent().remove_child(view)
	view.free()


func _emit(kind: StringName, src: int, dst: int, value: int, flags: int, def_id: StringName = &"") -> void:
	var ev := BattleEvent.make(kind, 0, src, dst, value, flags)
	if def_id != &"":
		ev[BattleEvent.KEY_DEF] = def_id
	Events.sim_event.emit(ev)


## A battle with one party unit against `enemy` (id party_size, enemy slot 0).
func _battle(stage: int, enemy: StringName, enemy_flags: int) -> void:
	_emit(BattleEvent.BATTLE_START, BattleEvent.NONE, BattleEvent.NONE, stage, enemy_flags & BattleEvent.FLAG_BOSS)
	_emit(BattleEvent.SPAWN, 0, 0, 500, 0, &"juno_starshot")
	_emit(BattleEvent.SPAWN, balance.party_size, 0, 5000, BattleEvent.FLAG_ENEMY | enemy_flags, enemy)


func _boss_falls(stage: int) -> void:
	var flags := BattleEvent.FLAG_ENEMY | BattleEvent.FLAG_BOSS
	_emit(BattleEvent.KO, 0, balance.party_size, 0, flags)
	_emit(BattleEvent.VICTORY, BattleEvent.NONE, BattleEvent.NONE, stage, BattleEvent.FLAG_BOSS)


func _run(fx: BossDefeatFx, seconds: float) -> void:
	var t := 0.0
	while t < seconds - 0.0001:
		fx._process(STEP)
		t += STEP


func test_bosses_loom_larger() -> void:
	var view := _open()
	var slot: UnitSlotView = view.call("enemy_slots")[0]
	var home := slot.position
	_battle(9, &"rift_hound", 0)
	var regular := slot.sprite.art_rect().size
	_battle(10, &"null_warden", BattleEvent.FLAG_BOSS)
	var boss := slot.sprite.art_rect().size
	check(boss.y >= regular.y * 2.2, "a boss stands over twice as tall (%.0f vs %.0f px)" % [boss.y, regular.y])
	check(slot.position != home, "the boss steps to its own place")
	var top_bar: Control = view.get_node("TopBar")
	var art_top := slot.sprite.art_top_global().y
	check(art_top > top_bar.get_global_rect().end.y, "the boss's head stays below the top bar")
	check(slot.sprite.is_processing(), "a boss keeps animating (aura and breath)")
	_battle(11, &"rift_hound", 0)
	check_eq(slot.position, home, "the next battle puts the slot back")
	slot.sprite._process(LONG_DELTA)
	check(not slot.sprite.is_processing(), "regular enemies rest once they have warped in")
	_close(view)


func test_boss_fall_plays_the_defeat_sequence() -> void:
	Settings.set_value(Settings.REDUCE_MOTION, false)
	var view := _open()
	var fx: BossDefeatFx = view.get_node("BossDefeatFx")
	check_eq(fx.mouse_filter, Control.MOUSE_FILTER_IGNORE, "the sequence never blocks clicks")
	check(fx.get_index() < view.get_node("DamageNumbers").get_index(), "numbers draw over it")
	check(fx.get_index() < view.get_node("Overlays").get_index(), "menus draw over it")
	var slot: UnitSlotView = view.call("enemy_slots")[0]
	var cues: Array[StringName] = []
	var record := func(sfx_name: StringName) -> void: cues.append(sfx_name)
	fx.cue.connect(record)
	_battle(10, &"null_warden", BattleEvent.FLAG_BOSS)
	_emit(BattleEvent.KO, 0, balance.party_size, 0, BattleEvent.FLAG_ENEMY | BattleEvent.FLAG_BOSS)
	check(view.call("is_boss_defeat_playing"), "the boss's fall starts the sequence")
	check_eq(fx.ray_level(), 0.0, "no rays before the burn")
	check(fx.active_particles() > 0, "the crash throws sparks")
	check(slot.sprite.dying, "the boss sprite is dying, not faded like a KO")
	check(fx.flash_level() > 0.0, "the first crash flashes the screen")
	_run(fx, 0.5)
	check(fx.flash_level() > 0.0, "the second crash flashes again")
	check_eq(slot.sprite.burn_amount(), 0.0, "no burn during the crashes")
	_run(fx, 0.9)
	check(slot.sprite.burn_amount() > 0.5, "then the boss burns red")
	check(fx.wash_level() > 0.0, "a red wash covers the field")
	_run(fx, 0.8)
	var dissolve := slot.sprite.dissolve_amount()
	check(dissolve > 0.0 and dissolve < 1.0, "the boss dissolves from the top down (%.2f)" % dissolve)
	check(fx.active_explosions() > 2, "explosions roll over the boss")
	check(fx.ray_level() > 0.0, "god rays wheel out as it burns")
	check(fx.active_particles() > 10, "embers lift off the cut")
	_run(fx, 1.2)
	check(fx.active_explosions() >= BossDefeatFx.FINAL_BLASTS, "a final blast")
	check(fx.is_bending(), "its shockwave bends the picture")
	check(slot.sprite.is_dissolved(), "the boss is gone")
	_run(fx, 0.5)
	check(not fx.is_playing(), "the sequence ends")
	check_eq(fx.wash_level(), 0.0, "the red wash fades out")
	check_eq(BossDefeatFx.duration(), BossDefeatFx.END_S, "duration is the timeline's end")
	check(cues.size() > 6, "the sequence sounds its beats (%d)" % cues.size())
	if cues.size() > 6:
		check_eq(cues.slice(0, 3), [&"boss_crash", &"boss_crash", &"boss_rumble"] as Array[StringName], "two crashes, then the rumble under the burn")
		check(cues.has(&"boss_burst"), "the rolling explosions sound")
		check_eq(cues.slice(cues.size() - 2), [&"boss_charge", &"boss_explode"] as Array[StringName], "the charge leads into the final blast")
	fx._process(LONG_DELTA * 2.0)
	check(not fx.is_bending(), "the shockwave has passed")
	check_eq(fx.active_particles(), 0, "the sparks and embers settle")
	check(not fx.is_processing(), "and the sequence rests")
	_close(view)


func test_boss_victory_holds_the_stage_and_plays_the_fanfare() -> void:
	var view := _open()
	var fx: BossDefeatFx = view.get_node("BossDefeatFx")
	Events.env_changed.emit(&"neon_harbor", DefEnums.TimeOfDay.DAY, DefEnums.Weather.CLEAR)
	_battle(10, &"null_warden", BattleEvent.FLAG_BOSS)
	check_eq(Audio.current_family, &"boss", "the boss theme plays")
	_boss_falls(10)
	check(Audio.is_music_held(), "the music falls quiet for the sequence")
	check(Game.is_holding(), "the next stage waits")
	var expected := fx.time_left() + Audio.fanfare_length()
	var wait := Game.hold_left() + Game.seconds_to_next_battle()
	check(wait >= expected, "the next battle waits out the sequence and the fanfare (%.1f s)" % wait)
	check(wait < expected + 1.0, "and not much more")
	check(Game.hold_left() >= fx.time_left(), "the sequence always finishes first")
	var card: BossCard = view.get_node("BossCard")
	check(not card.is_victory(), "no victory card before the boss is gone")
	_run(fx, BossDefeatFx.duration() + STEP)
	check(not fx.is_playing(), "sequence done")
	check(card.is_victory(), "the victory card shows with the fanfare")
	check_eq(card.boss_name(), BossCard.VICTORY_TEXT, "it reads VICTORY")
	check(Audio.is_music_held(), "the fanfare holds the music")
	Audio._on_fanfare_finished()
	check(not Audio.is_music_held(), "after the fanfare the music returns")
	check_eq(Audio.current_family, &"city", "the environment's music")
	_close(view)


func test_hold_pauses_the_tick_driver() -> void:
	var view := _open()
	Game.running = true
	Game.set_speed(0)
	Game.hold(0.3)
	var ticks := Game.loop.total_ticks
	Game._process(0.1)
	Game._process(0.1)
	check_eq(Game.loop.total_ticks, ticks, "no ticks while holding")
	Game._process(0.1)
	Game._process(0.1)
	check(not Game.is_holding(), "the hold runs out in real time")
	Game._process(0.1)
	check(Game.loop.total_ticks > ticks, "ticks resume")
	_close(view)


func test_a_boss_win_stops_the_frame() -> void:
	var saved_state := Game.state
	var saved_loop := Game.loop
	var ids: Array[StringName] = [&"vex_hollowpoint"]
	Game.state = make_state(ids, 400, 10, 77)
	Game.state.ascension.count = SpeedRules.unlock_at(balance.speed_options.size() - 1, balance)
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	Game.running = true
	Game.release_hold()
	check(Game.set_speed(balance.speed_options.size() - 1), "the fastest speed, unlocked")
	var stopped := false
	for _i: int in 400:
		Game._process(LONG_DELTA)
		if Game.loop.phase == StageLoop.Phase.INTERMISSION and Game.loop.battle.is_boss:
			check_eq(Game.loop.get(&"_intermission_left"), balance.intermission_ticks, "the frame ends on the winning tick")
			stopped = true
			break
	check(stopped, "a level 400 unit beats the stage 10 boss")
	Game.running = false
	Game.state = saved_state
	Game.loop = saved_loop
	Game.set_speed(0)


func test_reduce_motion_keeps_the_fall_without_flashes() -> void:
	Settings.set_value(Settings.REDUCE_MOTION, true)
	var view := _open()
	var fx: BossDefeatFx = view.get_node("BossDefeatFx")
	var slot: UnitSlotView = view.call("enemy_slots")[0]
	_battle(20, &"clockwork_colossus", BattleEvent.FLAG_BOSS)
	_emit(BattleEvent.KO, 0, balance.party_size, 0, BattleEvent.FLAG_ENEMY | BattleEvent.FLAG_BOSS)
	var flashed := fx.flash_level() > 0.0
	var bent := fx.is_bending()
	for _i: int in int(BossDefeatFx.duration() / STEP):
		fx._process(STEP)
		flashed = flashed or fx.flash_level() > 0.0
		bent = bent or fx.is_bending()
	check(not flashed, "no screen flashes under reduce motion")
	check(not bent, "no bending shockwave under reduce motion")
	check(slot.sprite.is_dissolved(), "the boss still burns away")
	Settings.set_value(Settings.REDUCE_MOTION, false)
	_close(view)


func test_a_new_battle_cancels_the_sequence() -> void:
	var view := _open()
	var fx: BossDefeatFx = view.get_node("BossDefeatFx")
	var slot: UnitSlotView = view.call("enemy_slots")[0]
	var home: Vector2 = slot.position
	_battle(10, &"null_warden", BattleEvent.FLAG_BOSS)
	_boss_falls(10)
	_run(fx, 1.0)
	_battle(1, &"rift_hound", 0)
	check(not fx.is_playing(), "a new battle (ascension, catch-up) stops the sequence")
	check(not Audio.is_music_held(), "and brings the music back")
	check_eq(slot.position, home, "the slot is home")
	check(not slot.sprite.dying, "the new enemy is whole")
	_close(view)


func test_boss_sounds_and_fanfare() -> void:
	var router := SfxRouter.new(Audio.catalog, catalog, balance.rare_drop_tier)
	var boss_ko := BattleEvent.make(BattleEvent.KO, 0, 0, 4, 0, BattleEvent.FLAG_ENEMY | BattleEvent.FLAG_BOSS)
	check_eq(router.route(boss_ko), &"", "the sequence sounds a boss's fall itself")
	var boss_win := BattleEvent.make(BattleEvent.VICTORY, 0, BattleEvent.NONE, BattleEvent.NONE, 10, BattleEvent.FLAG_BOSS)
	check_eq(router.route(boss_win), &"", "the fanfare replaces the victory jingle")
	var win := BattleEvent.make(BattleEvent.VICTORY, 0, BattleEvent.NONE, BattleEvent.NONE, 9, 0)
	check_eq(router.route(win), &"victory", "regular wins keep the jingle")
	for sfx_name: StringName in [&"boss_crash", &"boss_rumble", &"boss_burst", &"boss_charge", &"boss_explode"]:
		check(Audio.catalog.sfx.get(sfx_name) != null, "%s exists" % sfx_name)
	var charge: AudioStream = Audio.catalog.sfx.get(&"boss_charge")
	if charge != null:
		check(absf(charge.get_length() - BossDefeatFx.CHARGE_S) < 0.05, "the charge swells right up to the final blast (%.2f s)" % charge.get_length())
	var fanfare := Audio.catalog.boss_fanfare
	check(fanfare is AudioStreamWAV, "the fanfare is a WAV in the main pack")
	if fanfare == null:
		return
	var length := fanfare.get_length()
	check(length >= FANFARE_MIN_S and length <= FANFARE_MAX_S, "the fanfare is short (%.1f s)" % length)
	var wav := AudioStreamWAV.load_from_file(fanfare.resource_path)
	var peak: int = 0
	for i: int in wav.data.size() / 2:
		peak = maxi(peak, absi(wav.data.decode_s16(i * 2)))
	check(peak <= int(PEAK_LIMIT * 32767.0), "fanfare peak under the limit")
