extends "res://tests/test_case.gd"
## Speed and pacing (ARCHITECTURE.md sections 5, 6, 12, and 14): speeds unlock by ascending and
## every run starts at 1x; a locked speed stays in the bar, greyed, naming its unlock; saves
## from before the gate migrate (with a backup first) and keep everything else; the chosen
## speed changes real time only, so offline catch-up, gold per tick, and the blitz rush match
## the totals the build before this pass produced; a boss's entrance and its fanfare hold the
## fight in real time at any speed.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const FIXTURE_RICH: String = "res://tests/fixtures/save_v1_rich.json"
const FIXTURE_EARLY: String = "res://tests/fixtures/save_v1_early.json"
const TEST_SAVE: String = "user://test_speed_save.json"
const FRAME_S: float = 1.0 / 60.0
const TWO_HOURS: int = 7200
## Reward totals from the build before the improvement pass (commit a523729), recorded there
## with the same scenarios the tests below replay. The speed gate and the boss entrance must
## leave them as they were: only real time may change. The scenarios meet no boss (the two
## long ones run with boss stages out of reach, and a rush stops in front of its boss), so the
## figures do not move when the boss roster does; a deliberate change to regular fights,
## rewards, or loot would have to record them again, and say why.
## Two hours offline from a played save (seed 99: three level-20 units at stage 25, 1000 ticks in).
const REF_OFFLINE: Dictionary = {"seconds": 7200, "kills": 993, "gold": 23637, "drops": 317, "stages_cleared": 370,
	"wipes": 73, "level_ups": 72, "end_stage": 43}
const REF_OFFLINE_WALLET: int = 28009
const REF_OFFLINE_LEVEL: int = 44
## 20,000 raw ticks of the same run: gold per tick.
const REF_RAW: Dictionary = {"gold": 4379, "stage": 27, "level": 25, "kills": 241, "drops": 75}
## A blitz rush through the tick driver at 60 frames a second (seed 7: four level-60 units,
## one ascension, stage 21 to the stage 30 boss).
## Frames and ticks were 356 and 948 before Rift Pressure (the rush runs at one ascension, so
## its enemies are 4% tougher); gold, stage, kills, and wins did not move.
const REF_RUSH: Dictionary = {"frames": 378, "ticks": 1006, "gold": 758, "stage": 30, "kills": 34, "wins": 9}
## boss_every for the boss-free reference runs.
const NO_BOSS_EVERY: int = 1000000

var _saved_state: GameState
var _saved_loop: StageLoop


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _json_copy(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))


func _fixture(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _use_game(state: GameState) -> void:
	_saved_state = Game.state
	_saved_loop = Game.loop
	Game.state = state
	Game.loop = StageLoop.new(balance, catalog, state)
	Game.release_hold()
	Game.set(&"_tick_budget", 0.0) # No part of a tick left over from an earlier test.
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


## The battle scene on `state`, welcome panel closed, with the tick driver live (no real frame
## passes inside a test, so only the test's own Game._process calls tick).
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


func _key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.physical_keycode = keycode
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _played_save() -> Dictionary:
	var state := make_state(first_ids(3), 20, 25, 99)
	state.gold = 4321
	var loop := StageLoop.new(balance, catalog, state)
	for _i: int in 1000:
		loop.tick()
	return _json_copy(state.to_dict())


# --- Rules ---------------------------------------------------------------------------------

func test_speeds_unlock_by_ascension() -> void:
	check_eq(balance.speed_options, PackedInt32Array([1, 2, 4]), "the speeds on offer")
	check_eq(balance.speed_unlock_ascensions, PackedInt32Array([0, 1, 2]), "their gates are balance data")
	check(balance.validate().is_empty(), "the shipped balance is valid")
	check(SpeedRules.is_unlocked(0, 0, balance), "1x is always there")
	check(not SpeedRules.is_unlocked(0, 1, balance) and not SpeedRules.is_unlocked(0, 2, balance), "nothing faster before ascending")
	check(SpeedRules.is_unlocked(1, 1, balance) and not SpeedRules.is_unlocked(1, 2, balance), "2x at ascension 1")
	check(SpeedRules.is_unlocked(2, 2, balance), "4x at ascension 2")
	check(not SpeedRules.is_unlocked(9, 3, balance) and not SpeedRules.is_unlocked(9, -1, balance), "no speed outside the table")
	check_eq(SpeedRules.fastest(0, balance), 0, "fastest at 0 ascensions")
	check_eq(SpeedRules.fastest(1, balance), 1, "fastest at 1")
	check_eq(SpeedRules.fastest(7, balance), 2, "fastest once all are open")
	check_eq(SpeedRules.clamp_index(0, 2, balance), 0, "a stored 4x falls to 1x with no ascension")
	check_eq(SpeedRules.clamp_index(1, 2, balance), 1, "to 2x after one")
	check_eq(SpeedRules.clamp_index(2, 2, balance), 2, "and stays 4x after two")
	check_eq(SpeedRules.step(1, 0, 1, balance), 1, "a step up to the next unlocked speed")
	check_eq(SpeedRules.step(1, 1, 1, balance), 1, "no step past a locked one")
	check_eq(SpeedRules.step(1, 1, -1, balance), 0, "a step down")
	check_eq(SpeedRules.next_locked(0, balance), 1, "2x is the next unlock")
	check_eq(SpeedRules.next_locked(1, balance), 2, "then 4x")
	check_eq(SpeedRules.next_locked(2, balance), -1, "then none")


func test_the_gate_table_is_validated() -> void:
	var b := balance_copy()
	b.speed_unlock_ascensions = PackedInt32Array([0, 1])
	check(not b.validate().is_empty(), "one gate per speed")
	b.speed_unlock_ascensions = PackedInt32Array([1, 1, 2])
	check(not b.validate().is_empty(), "the first speed is always unlocked")
	b.speed_unlock_ascensions = PackedInt32Array([0, 3, 2])
	check(not b.validate().is_empty(), "gates never decrease")
	b.speed_unlock_ascensions = PackedInt32Array([0, 0, 5])
	check(b.validate().is_empty(), "other tables are fine")
	check_eq(SpeedRules.fastest(0, b), 1, "and the rules follow the data")


func test_new_runs_start_at_1x_and_locked_speeds_are_refused() -> void:
	var saved_state := Game.state
	var saved_loop := Game.loop
	Game.speed_index = 2
	Game.begin_new_run(first_ids(1)[0], 5)
	check_eq(Game.speed_multiplier(), 1, "a new game starts at 1x")
	check(not Game.set_speed(1), "2x is refused before the first ascension")
	check_eq(Game.speed_multiplier(), 1, "and nothing changes")
	check(not Game.step_speed(1), "no step up either")
	check_eq(Game.speed_lock_text(1), "2x unlocks at Ascension 1.", "the lock names its unlock")
	check_eq(Game.speed_lock_text(2), "4x unlocks at Ascension 2.", "for each speed")
	check_eq(Game.speed_lock_text(0), "", "an unlocked speed has no lock text")
	check_eq(Game.next_speed_lock_text(), "2x unlocks at Ascension 1.", "the next unlock")
	Game.state.ascension.count = 1
	check(Game.set_speed(1), "2x can be picked after one ascension")
	check(not Game.set_speed(2), "4x still cannot")
	check_eq(Game.speed_multiplier(), 2, "the refused pick left 2x on")
	check_eq(Game.next_speed_lock_text(), "4x unlocks at Ascension 2.", "4x is next")
	Game.state.ascension.count = 2
	check(Game.step_speed(1), "a step reaches 4x after two")
	check_eq(Game.speed_multiplier(), 4, "4x")
	check_eq(Game.next_speed_lock_text(), "", "nothing left to unlock")
	Game.reset_run()
	check_eq(Game.speed_multiplier(), 1, "a reset run is back at 1x")
	Game.stop()
	Game.state = saved_state
	Game.loop = saved_loop
	Game.speed_index = 0


func test_ascending_unlocks_the_next_speed() -> void:
	_use_game(make_state(first_ids(2), balance.ascension_min_level, 30, 4))
	check(not Game.speed_unlocked(1), "2x locked before")
	Game.ascend()
	check_eq(Game.state.ascension.count, 1, "ascended once")
	check(Game.speed_unlocked(1) and not Game.speed_unlocked(2), "2x unlocked by the first ascension, 4x not")
	check_eq(Game.speed_multiplier(), 1, "the speed itself stays where the player left it")
	for unit: Unit in Game.state.roster:
		unit.level = balance.ascension_min_level
	Game.ascend()
	check(Game.speed_unlocked(2), "4x unlocked by the second")
	_restore_game()


func test_reduce_motion_keeps_the_gate() -> void:
	Settings.set_value(Settings.REDUCE_MOTION, true)
	_use_game(make_state(first_ids(1), 5, 3, 2))
	check(not Game.set_speed(1) and not Game.set_speed(2), "reduce motion unlocks nothing")
	check_eq(Game.speed_multiplier(), 1, "still 1x")
	check(balance.boss_entrance_reduced_ms < balance.boss_entrance_ms, "it only shortens the boss entrance")
	_restore_game()
	Settings.set_value(Settings.REDUCE_MOTION, false)


# --- Saves -----------------------------------------------------------------------------------

func test_a_stored_speed_is_held_to_what_is_unlocked() -> void:
	_use_game(make_state(first_ids(1), 5, 3, 2))
	for row: Array in [[0, 2, 0], [1, 2, 1], [2, 2, 2], [2, 1, 1], [0, 1, 0], [5, 99, 2], [5, -3, 0]]:
		Game.state.ascension.count = int(row[0])
		Game.settings_from_dict({"speed_index": int(row[1])})
		check_eq(Game.speed_index, int(row[2]), "%d ascensions, stored index %d" % [int(row[0]), int(row[1])])
	Game.state.ascension.count = 0
	Game.settings_from_dict({})
	check_eq(Game.speed_index, 0, "a save with no stored speed starts at 1x")
	_restore_game()


## A run's dictionary without the fields versions after 1 added.
func _old_fields(run: Dictionary) -> Dictionary:
	var out := _json_copy(run)
	out.erase("hints_seen")
	out.erase("journal")
	out.erase("rebalance_pending")
	out.erase("active_seconds")
	var pieces: Array = (out["gear"] as Array).duplicate()
	for unit: Variant in out["roster"]:
		pieces.append_array((unit as Dictionary)["gear"])
	for piece: Variant in pieces:
		if piece is Dictionary:
			(piece as Dictionary).erase("effect")
			(piece as Dictionary).erase("protected")
	return out


func test_old_saves_migrate_to_1x_and_keep_everything() -> void:
	check_eq(SaveService.SAVE_VERSION, SaveMigrations.CURRENT, "the service writes the current version")
	check(SaveMigrations.CURRENT >= 2, "the speed gate is a save version")
	for path: String in [FIXTURE_RICH, FIXTURE_EARLY]:
		var old := _fixture(path)
		check_eq(SaveMigrations.version_of(old), 1, "%s is a version 1 save" % path.get_file())
		check_eq(int(old["settings"]["speed_index"]), 2, "it stored 4x")
		check(SaveMigrations.needs_migration(old), "it needs migrating")
		var text_before := JSON.stringify(old)
		var data := SaveMigrations.migrate(old)
		check_eq(JSON.stringify(old), text_before, "migrating leaves the old dictionary alone")
		check_eq(int(data["version"]), SaveMigrations.CURRENT, "migrated to the current version")
		check_eq(int(data["settings"]["speed_index"]), 0, "the run starts at 1x")
		check_eq(bool(data["settings"]["intro_seen"]), bool(old["settings"]["intro_seen"]), "other settings are kept")
		check_eq(bool(data["settings"].get("auto_blitz", false)), bool(old["settings"].get("auto_blitz", false)), "auto blitz is kept")
		var before := GameState.from_dict(old)
		var after := GameState.from_dict(data)
		# Later versions add fields (hints, the journal, an artifact's named effect); everything
		# the old save held is unchanged.
		check_eq(JSON.stringify(_old_fields(after.to_dict())), JSON.stringify(_old_fields(before.to_dict())), "the run itself is identical")
		check_eq(after.gold, int(old["gold"]), "gold")
		check_eq(after.stage.stage, int(old["stage"]), "stage")
		check_eq(after.roster.size(), (old["roster"] as Array).size(), "every recruit")
		check_eq(after.highest_level(), int(old["level"]), "levels")
		check_eq(after.inventory.items.size(), (old["gear"] as Array).size(), "the whole bag")
		check_eq(after.unlocked_envs.size(), (old["unlocked_envs"] as Array).size(), "unlocked environments")
		check_eq(Selling.artifacts(after).size(), Selling.artifacts(before).size(), "bag artifacts")
		check(not SaveMigrations.needs_migration(data), "a migrated save needs nothing more")
		check_eq(JSON.stringify(SaveMigrations.migrate(data)), JSON.stringify(data), "migrating twice changes nothing")
	var rich := GameState.from_dict(SaveMigrations.migrate(_fixture(FIXTURE_RICH)))
	check_eq(rich.ascension.count, 5, "the late save has five ascensions")
	var worn_artifacts: int = 0
	for unit: Unit in rich.roster:
		for item: GearItem in unit.gear:
			if item != null and item.is_artifact():
				worn_artifacts += 1
	check(worn_artifacts >= 2, "worn artifacts stay on (%d)" % worn_artifacts)
	check(not rich.perks.is_empty() and not rich.upgrades.is_empty() and rich.shards == 17, "perks, upgrades, and shards are kept")


func test_loading_an_old_save_clamps_and_then_remembers_the_speed() -> void:
	var saved_state := Game.state
	var saved_loop := Game.loop
	var early := SaveMigrations.migrate(_fixture(FIXTURE_EARLY))
	Game.load_run(early, float(early["last_seen_unix"]))
	check_eq(Game.speed_multiplier(), 1, "the early save (no ascension, stored 4x) plays at 1x")
	var rich := SaveMigrations.migrate(_fixture(FIXTURE_RICH))
	Game.load_run(rich, float(rich["last_seen_unix"]))
	check_eq(Game.speed_multiplier(), 1, "the late save starts at 1x once")
	check(Game.speed_unlocked(2), "with 4x unlocked by its five ascensions")
	check(Game.set_speed(2), "so the player can pick 4x again")
	var again := _json_copy(SaveService.build_save(float(rich["last_seen_unix"])))
	check_eq(int(again["version"]), SaveMigrations.CURRENT, "saved at the current version")
	Game.load_run(again, float(rich["last_seen_unix"]))
	check_eq(Game.speed_multiplier(), 4, "and the next load keeps it")
	Game.stop()
	Game.state = saved_state
	Game.loop = saved_loop
	Game.speed_index = 0


func test_a_migration_backs_the_old_save_up_first() -> void:
	var saved_path := SaveService.save_path
	SaveService.save_path = TEST_SAVE
	SaveService.enabled = true
	var backup := SaveService.backup_path(1)
	for path: String in _backups() + PackedStringArray([TEST_SAVE, SaveService.GOOD_NAME % TEST_SAVE.get_basename()]):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var old_text := FileAccess.get_file_as_string(FIXTURE_EARLY)
	var file := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	file.store_string(old_text)
	file.close()
	check(not FileAccess.file_exists(backup), "no backup before the first load")
	var data := SaveService.load_save()
	check_eq(int(data.get("version", 0)), SaveMigrations.CURRENT, "the old save loads, migrated")
	check(FileAccess.file_exists(backup), "a backup was written beside the save")
	check_eq(FileAccess.get_file_as_string(backup), old_text, "it is the old save, byte for byte")
	check_eq(FileAccess.get_file_as_string(TEST_SAVE), old_text, "loading does not rewrite the save itself")
	SaveService.load_save()
	check_eq(_backups().size(), 1, "the same save is not backed up twice")
	# A different old save keeps its own copy: the first backup is never overwritten.
	var other_text := FileAccess.get_file_as_string(FIXTURE_RICH)
	file = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	file.store_string(other_text)
	file.close()
	var extra := SaveService.backup_before_migration(other_text, 1)
	check(extra != backup and FileAccess.file_exists(extra), "a second old save gets its own backup")
	check_eq(FileAccess.get_file_as_string(backup), old_text, "the first backup is untouched")
	check_eq(FileAccess.get_file_as_string(extra), other_text, "the second holds the second save")
	# Once the run is saved again it is a current save and loads with no further backup.
	var saved_state := Game.state
	Game.state = GameState.from_dict(data)
	check(SaveService.save_now(), "the migrated run saves")
	check_eq(int(SaveService.load_save()["version"]), SaveMigrations.CURRENT, "as a current save")
	Game.state = saved_state
	check_eq(_backups().size(), 2, "two backups in all")
	for path: String in [TEST_SAVE, backup, extra, SaveService.GOOD_NAME % TEST_SAVE.get_basename()]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	SaveService.enabled = false
	SaveService.save_path = saved_path


## Every pre-migration backup of the test save.
func _backups() -> PackedStringArray:
	var out := PackedStringArray()
	for file: String in DirAccess.get_files_at("user://"):
		if file.begins_with(TEST_SAVE.get_file().get_basename() + ".v") and file.ends_with(".backup.json"):
			out.append("user://" + file)
	return out


# --- Rewards never depend on the speed ---------------------------------------------------------

## Puts boss stages out of reach (the shipped balance is one shared resource); returns the
## value to give back to _restore_bosses().
func _no_bosses() -> int:
	var every := Data.balance.boss_every
	Data.balance.boss_every = NO_BOSS_EVERY
	balance.boss_every = NO_BOSS_EVERY
	return every


func _restore_bosses(every: int) -> void:
	Data.balance.boss_every = every
	balance.boss_every = every


func test_offline_totals_match_the_build_before_the_pass() -> void:
	var saved_state := Game.state
	var saved_loop := Game.loop
	var boss_every := _no_bosses()
	var saved := _played_save()
	saved["last_seen_unix"] = 1000000.0
	Game.load_run(saved, 1000000.0 + TWO_HOURS)
	var summary := Game.finish_catch_up_now()
	for key: String in REF_OFFLINE:
		check_eq(int(summary[key]), int(REF_OFFLINE[key]), "offline %s as before" % key)
	check_eq(Game.state.gold, REF_OFFLINE_WALLET, "the wallet after two hours away")
	check_eq(Game.state.highest_level(), REF_OFFLINE_LEVEL, "the level after two hours away")
	check_eq(Game.loop.total_ticks, TWO_HOURS * balance.ticks_per_second, "catch-up runs elapsed seconds x ticks_per_second, whatever the speed")
	_restore_bosses(boss_every)
	check_eq(balance.boss_every, 10, "bosses are back on every tenth stage")
	Game.stop()
	Game.state = saved_state
	Game.loop = saved_loop


func test_raw_ticks_pay_the_same_gold_as_before() -> void:
	var boss_every := _no_bosses()
	var state := make_state(first_ids(3), 20, 25, 99)
	var loop := StageLoop.new(balance, catalog, state)
	for _i: int in 20000:
		loop.tick()
	_restore_bosses(boss_every)
	check_eq(state.gold, int(REF_RAW["gold"]), "gold after 20,000 ticks")
	check_eq(state.stage.stage, int(REF_RAW["stage"]), "stage")
	check_eq(state.highest_level(), int(REF_RAW["level"]), "level")
	check_eq(int(state.records.get(Records.KILLS, 0)), int(REF_RAW["kills"]), "kills")
	check_eq(int(state.records.get(Records.DROPS, 0)), int(REF_RAW["drops"]), "drops")


func test_offline_gains_are_the_same_at_any_stored_speed() -> void:
	var saved_state := Game.state
	var saved_loop := Game.loop
	var base := _played_save()
	base["ascensions"] = 2 # Every speed unlocked, so the stored speed is really loaded.
	base["last_seen_unix"] = 5000.0
	var results: Array[String] = []
	var summaries: Array[String] = []
	for index: int in balance.speed_options.size():
		var saved := _json_copy(base)
		saved["settings"] = {"speed_index": index, "intro_seen": true}
		Game.load_run(saved, 5000.0 + TWO_HOURS)
		check_eq(Game.speed_index, index, "speed %d loaded" % index)
		summaries.append(JSON.stringify(Game.finish_catch_up_now()))
		results.append(JSON.stringify(Game.state.to_dict()))
	for index: int in range(1, results.size()):
		check_eq(summaries[index], summaries[0], "the same offline summary at speed %d" % index)
		check_eq(results[index], results[0], "the same run afterward at speed %d" % index)
	Game.stop()
	Game.state = saved_state
	Game.loop = saved_loop
	Game.speed_index = 0


## Drives the tick driver at 60 frames a second, at speed `index`, until `ticks` have run.
## Returns [the run as JSON, frames used].
func _drive(index: int, ticks: int) -> Array:
	var state := make_state(first_ids(3), 20, 25, 99)
	state.ascension.count = 2
	_use_game(state)
	Game.running = true
	check(Game.set_speed(index), "speed %d picked" % index)
	var frames: int = 0
	while Game.loop.total_ticks < ticks and frames < 2000000:
		Game._process(FRAME_S)
		frames += 1
	# The run without its achievements (one of them, Steady Hand, is about the speed a boss
	# was watched at, so it alone may differ), then the frames, the ticks, and the achievements.
	var run := state.to_dict()
	var earned: Dictionary = run["achievements"]
	run.erase("achievements")
	var out: Array = [JSON.stringify(run), frames, Game.loop.total_ticks, earned]
	_restore_game()
	return out


func test_gold_per_tick_is_the_same_at_every_speed() -> void:
	const TICKS: int = 6000
	var slow := _drive(0, TICKS)
	check_eq(int(slow[2]), TICKS, "1x ran exactly the ticks asked for")
	for index: int in range(1, balance.speed_options.size()):
		var fast := _drive(index, TICKS)
		check_eq(int(fast[2]), TICKS, "speed %d ran the same ticks" % index)
		check_eq(str(fast[0]), str(slow[0]), "the same gold, loot, levels, and stage after the same ticks at %dx" % balance.speed_options[index])
		# Achievements too, but for the one that asks for 1x.
		var fast_earned: Dictionary = (fast[3] as Dictionary).duplicate()
		var slow_earned: Dictionary = (slow[3] as Dictionary).duplicate()
		check(slow_earned.has("steady_hand") and not fast_earned.has("steady_hand"), "a first-try boss counts as Steady Hand at 1x and not at %dx" % balance.speed_options[index])
		slow_earned.erase("steady_hand")
		check_eq(JSON.stringify(fast_earned), JSON.stringify(slow_earned), "every other achievement is earned at the same tick at %dx" % balance.speed_options[index])
		var ratio := float(slow[1]) / float(fast[1])
		check(absf(ratio - balance.speed_options[index]) < 0.02, "only real time changes: %dx takes 1/%d of the frames (%.3f)" % [balance.speed_options[index], balance.speed_options[index], ratio])


## A blitz rush through the driver with speed `index` chosen. Returns its figures.
func _rush(index: int, ascensions: int) -> Dictionary:
	var state := make_state(first_ids(4), 60, 21, 7)
	state.ascension.count = ascensions
	_use_game(state)
	Game.running = true
	Game.set_speed(index)
	var caught: Array[Dictionary] = []
	var catcher := func(ev: Dictionary) -> void:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.BLITZ_END:
			caught.append(ev)
	Events.sim_event.connect(catcher)
	var start_ticks := Game.loop.total_ticks
	var gold_before := state.gold
	check_eq(Game.start_blitz(), Blitz.Result.OK, "the rush starts")
	check_eq(Game.tick_multiplier(), balance.blitz_speed, "a rush runs at blitz_speed whatever speed is chosen")
	var frames: int = 0
	while Game.is_blitzing() and frames < 100000:
		Game._process(FRAME_S)
		frames += 1
	Events.sim_event.disconnect(catcher)
	var summary: Dictionary = caught[0].get(BattleEvent.KEY_SUMMARY, {}) if not caught.is_empty() else {}
	var out := {"frames": frames, "ticks": Game.loop.total_ticks - start_ticks, "gold": state.gold - gold_before,
		"stage": state.stage.stage, "kills": int(summary.get("kills", -1)), "wins": int(summary.get("stages_cleared", -1)),
		"state": JSON.stringify(state.to_dict())}
	_restore_game()
	return out


func test_the_blitz_rush_matches_the_build_before_the_pass() -> void:
	check_eq(balance.blitz_speed, 16, "the rush rate is unchanged")
	check_eq(balance.blitz_unlock_ascensions, 1, "blitz still unlocks at the first ascension")
	check_eq(balance.blitz_auto_ascensions, 2, "auto blitz at the second")
	var rush := _rush(0, 1)
	for key: String in REF_RUSH:
		check_eq(int(rush[key]), int(REF_RUSH[key]), "blitz rush %s as before" % key)


func test_the_blitz_rate_ignores_the_chosen_speed() -> void:
	var at_1x := _rush(0, 2)
	var at_4x := _rush(2, 2)
	check_eq(int(at_4x["frames"]), int(at_1x["frames"]), "the rush takes the same real time at 1x and 4x")
	check_eq(int(at_4x["ticks"]), int(at_1x["ticks"]), "and the same ticks")
	check_eq(str(at_4x["state"]), str(at_1x["state"]), "and leaves the same run")


# --- The speed bar -----------------------------------------------------------------------------

func test_locked_speeds_show_greyed_and_name_their_unlock() -> void:
	var view := _open(make_state(first_ids(2), 12, 7, 3))
	var bar: SpeedBar = view.get_node("TopBar/MenuBar/SpeedBar")
	var buttons := bar.buttons()
	check_eq(buttons.size(), balance.speed_options.size(), "one button per speed")
	check(buttons[0].button_pressed and not buttons[0].disabled, "1x is on and free")
	for index: int in range(1, buttons.size()):
		var button := buttons[index]
		check(button.visible, "%s is never hidden" % button.text)
		check(button.disabled, "%s is greyed while locked" % button.text)
		check(button.icon != null, "%s shows a lock" % button.text)
		check_eq(button.tooltip_text, "%dx unlocks at Ascension %d." % [balance.speed_options[index], balance.speed_unlock_ascensions[index]], "%s names its unlock" % button.text)
		check(UiNav.focusables(view.get_node("TopBar/MenuBar")).has(button), "%s can take key focus, so its tip can be read" % button.text)
	buttons[1].pressed.emit()
	check_eq(Game.speed_multiplier(), 1, "a locked speed cannot be forced through the bar")
	check(buttons[0].button_pressed and not buttons[1].button_pressed, "and the bar still shows 1x")
	_key(KEY_PAGEUP)
	check_eq(Game.speed_multiplier(), 1, "Page Up cannot pass the lock")
	var log: BattleLog = view.get_node("LogPanel/BattleLog")
	check(log.get_parsed_text().contains("2x unlocks at Ascension 1."), "and the log says when 2x unlocks")
	Game.state.ascension.count = 1
	Events.state_changed.emit()
	check(not buttons[1].disabled and buttons[1].icon == null, "2x opens at ascension 1")
	check(not buttons[1].tooltip_text.contains("unlocks"), "and its tooltip is the speed hint again")
	check(buttons[2].disabled and buttons[2].tooltip_text == "4x unlocks at Ascension 2.", "4x still names ascension 2")
	buttons[1].pressed.emit()
	check_eq(Game.speed_multiplier(), 2, "2x can be picked")
	Game.state.ascension.count = 2
	Events.state_changed.emit()
	check(not buttons[2].disabled, "4x opens at ascension 2")
	_key(KEY_PAGEUP)
	check_eq(Game.speed_multiplier(), 4, "and Page Up reaches it")
	_close(view)


func test_blitz_controls_show_locked_from_the_start() -> void:
	var view := _open(make_state(first_ids(2), 12, 7, 3))
	var blitz: Button = view.get_node("TopBar/MenuBar/BlitzButton")
	var auto: Button = view.get_node("TopBar/MenuBar/AutoBlitzButton")
	check(blitz.visible and blitz.disabled, "BLITZ is in the bar, greyed")
	check(blitz.tooltip_text.begins_with("Blitz unlocks at Ascension 1."), "it names ascension 1")
	check(auto.visible and auto.disabled, "AUTO is in the bar, greyed")
	check(auto.tooltip_text.begins_with("Auto blitz unlocks at Ascension 2."), "it names ascension 2")
	Game.state.ascension.count = 1
	Events.state_changed.emit()
	check(not blitz.disabled and auto.disabled, "the first ascension opens BLITZ only")
	Game.state.ascension.count = 2
	Events.state_changed.emit()
	check(not auto.disabled, "the second opens AUTO")
	_close(view)


# --- Pacing: the moments that must not be skipped ------------------------------------------------

func test_a_boss_entrance_holds_the_fight_at_any_speed() -> void:
	for reduced: bool in [false, true]:
		Settings.set_value(Settings.REDUCE_MOTION, reduced)
		var state := make_state(first_ids(2), 300, 9, 5)
		state.ascension.count = 2
		var view := _open(state)
		Game.running = true
		check(Game.set_speed(2), "4x, the fastest speed")
		var met := false
		for _i: int in 4000:
			Game._process(0.25) # A long frame: ten ticks' worth at 4x.
			if Game.loop.battle.is_boss:
				met = true
				break
		check(met, "the squad reaches the stage 10 boss")
		check_eq(Game.loop.battle.tick, 0, "the frame ended on the boss battle's first tick: no blow yet")
		var entrance: float = view.call(&"boss_entrance_seconds")
		check_eq(entrance, (balance.boss_entrance_reduced_ms if reduced else balance.boss_entrance_ms) / 1000.0, "the entrance wait is balance data")
		check(Game.is_holding() and absf(Game.hold_left() - entrance) < 0.001, "the fight waits for the entrance (%.2f s)" % Game.hold_left())
		var waited := 0.0
		while Game.loop.battle.tick == 0 and waited < 10.0:
			Game._process(0.05)
			waited += 0.05
		check(waited >= entrance and waited < entrance + 0.2, "the first tick comes after the entrance, in real time (%.2f s)" % waited)
		_close(view)
	Settings.set_value(Settings.REDUCE_MOTION, false)
	check(balance.boss_entrance_ms >= 1100, "the full wait covers the 1.1 s warp-in")


func test_a_speed_change_never_cuts_the_boss_fanfare() -> void:
	var ids: Array[StringName] = [&"vex_hollowpoint"]
	var state := make_state(ids, 400, 10, 77)
	state.ascension.count = 2
	var view := _open(state)
	Game.running = true
	var won := false
	for _i: int in 4000:
		Game._process(0.05)
		if Game.loop.phase == StageLoop.Phase.INTERMISSION and Game.loop.battle.is_boss:
			won = true
			break
	check(won, "the boss falls")
	for _i: int in 200: # The win is shown a beat later; the driver waits for that.
		if Game.shows_pending() == 0:
			break
		Game._process(0.01)
	var sequence := BossDefeatFx.duration() + Audio.fanfare_length()
	var wait := Game.hold_left() + Game.seconds_to_next_battle()
	check(wait >= sequence and wait < sequence + 1.0, "at 1x the next battle waits out the fall and the fanfare (%.2f of %.2f s)" % [wait, sequence])
	check(Game.set_speed(2), "the player turns the speed up while the fanfare plays")
	var wait_fast := Game.hold_left() + Game.seconds_to_next_battle()
	check(absf(wait_fast - wait) < 0.05, "the wait is the same at 4x (%.2f s)" % wait_fast)
	var elapsed := 0.0
	while Game.state.stage.stage == 11 and Game.loop.phase == StageLoop.Phase.INTERMISSION and elapsed < 60.0:
		Game._process(0.05)
		elapsed += 0.05
	check(elapsed >= sequence and elapsed < sequence + 1.0, "the next battle starts as the fanfare ends, not before (%.2f s)" % elapsed)
	check_eq(Game.loop.battle.stage, 11, "stage 11 begins")
	_close(view)
