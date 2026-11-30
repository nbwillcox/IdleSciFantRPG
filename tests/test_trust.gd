extends "res://tests/test_case.gd"
## Trust and platform (ARCHITECTURE.md section 14): a save that cannot be read is kept and a
## good copy is loaded in its place; a save from a newer version is never loaded and never
## written over; an erased save stays erased; local achievements are earned once and kept in
## the save; and the game says plainly that Steam achievements and Cloud are not there.
##
## Tests that wait for a frame are coroutines (the runner awaits them).

const TITLE_SCENE: String = "res://src/scenes/title.tscn"
const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const FIXTURE_RICH: String = "res://tests/fixtures/save_v1_rich.json"
const FIXTURE_EARLY: String = "res://tests/fixtures/save_v1_early.json"
const DIR: String = "user://test_trust"
const SAVE: String = "user://test_trust/save.json"
const FRAME_S: float = 1.0 / 60.0
const SLACK: float = 1.0
const PHONES: Array[Vector2] = [Vector2(360, 640), Vector2(390, 844), Vector2(844, 390)]

var _saved_state: GameState
var _saved_loop: StageLoop
var _saved_path: String = ""
var _saved_enabled: bool = false
var _saved_intro: bool = true


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for _i: int in count:
		await _tree().process_frame


func _played(level: int = 20, stage: int = 25) -> GameState:
	var state := make_state(first_ids(3), level, stage, 99)
	state.gold = 4321
	var loop := StageLoop.new(balance, catalog, state)
	for _n: int in 400:
		loop.tick()
	return state


## Saving on, in a folder of its own that starts empty; Game on `state`.
func _begin(state: GameState) -> void:
	_saved_state = Game.state
	_saved_loop = Game.loop
	_saved_path = SaveService.save_path
	_saved_enabled = SaveService.enabled
	_saved_intro = Game.intro_seen
	_wipe()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	SaveService.save_path = SAVE
	SaveService.enabled = true
	SaveService.report = {SaveService.REPORT_HEALTH: SaveService.Health.NONE}
	Game.stop()
	Game.state = state
	Game.loop = StageLoop.new(balance, catalog, state) if state != null else null


func _end() -> void:
	Game.stop()
	Game.state = _saved_state
	Game.loop = _saved_loop
	Game.intro_seen = _saved_intro
	Game.take_clock_note()
	SaveService.save_path = _saved_path
	SaveService.enabled = _saved_enabled
	SaveService.report = {SaveService.REPORT_HEALTH: SaveService.Health.NONE}
	_wipe()


func _wipe() -> void:
	var dir := DirAccess.open(DIR)
	if dir == null:
		return
	for file_name: String in dir.get_files():
		dir.remove(file_name)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR))


func _files() -> PackedStringArray:
	var dir := DirAccess.open(DIR)
	var out := PackedStringArray()
	if dir != null:
		out = dir.get_files()
		out.sort()
	return out


func _named(prefix: String) -> PackedStringArray:
	var out := PackedStringArray()
	for file_name: String in _files():
		if file_name.begins_with(prefix):
			out.append(file_name)
	return out


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path)


# --- What can be loaded ----------------------------------------------------------------------------

func test_damaged_saves_are_turned_away_before_they_load() -> void:
	var good: Dictionary = JSON.parse_string(JSON.stringify(_played().to_dict()))
	check(SaveCheck.problems(good).is_empty(), "a save the game wrote is loadable (%s)" % ", ".join(SaveCheck.problems(good)))
	for path: String in [FIXTURE_RICH, FIXTURE_EARLY]:
		check(SaveCheck.is_loadable(JSON.parse_string(FileAccess.get_file_as_string(path))), "%s, from the oldest version, is loadable" % path.get_file())
	for bad: Variant in [null, 7, "save", [], {}]:
		check(not SaveCheck.is_loadable(bad), "%s is not a save" % str(bad))
	var cases: Dictionary[String, Callable] = {
		"no roster": func(d: Dictionary) -> void: d.erase("roster"),
		"an empty roster": func(d: Dictionary) -> void: d["roster"] = [],
		"gold that is text": func(d: Dictionary) -> void: d["gold"] = "plenty",
		"no stage": func(d: Dictionary) -> void: d.erase("stage"),
		"a party slot past the roster": func(d: Dictionary) -> void: d["party"] = [0, 9],
		"a unit without a level": func(d: Dictionary) -> void: (d["roster"][0] as Dictionary).erase("level"),
		"a bag that is a number": func(d: Dictionary) -> void: d["gear"] = 4,
		"a bag piece without a tier": func(d: Dictionary) -> void: d["gear"] = [{"uid": 1, "def": "arc_blade"}],
		"upgrades that are a list": func(d: Dictionary) -> void: d["upgrades"] = [],
	}
	for what: String in cases:
		var copy: Dictionary = good.duplicate(true)
		cases[what].call(copy)
		check(not SaveCheck.problems(copy).is_empty(), "a save with %s is turned away" % what)
	check(SaveCheck.is_loadable(good), "and checking changed nothing")


func test_a_save_that_cannot_be_read_is_kept_and_a_good_copy_is_loaded() -> void:
	var state := _played()
	_begin(state)
	check(SaveService.save_now(), "the run is saved")
	var good_text := _read(SAVE)
	var loaded := SaveService.load_save()
	check_eq(SaveService.health(), SaveService.Health.OK, "it loads cleanly")
	check_eq(int(loaded["gold"]), state.gold, "with its gold")
	check_eq(_read(DIR + "/save.good.json"), good_text, "and a last good copy is kept beside it")
	# The copy follows every save that is written whole.
	state.gold += 1000
	check(SaveService.save_now(), "the run is saved again")
	good_text = _read(SAVE)
	check_eq(_read(DIR + "/save.good.json"), good_text, "the last good copy is the newest whole save")
	check(not FileAccess.file_exists(SAVE + SaveService.TEMP_SUFFIX), "no temp file is left behind")
	# Garbage where the save was.
	_write(SAVE, "{{{ this is not a save")
	var recovered := SaveService.load_save()
	check_eq(SaveService.health(), SaveService.Health.RECOVERED, "a save that is not JSON is recovered from")
	check_eq(int(recovered.get("gold", -1)), state.gold, "the last good copy is loaded: the same gold")
	check_eq(int(recovered.get("stage", -1)), state.stage.stage, "the same stage")
	check_eq(str(SaveService.report[SaveService.REPORT_FROM]), "save.good.json", "the report says which copy was used")
	var kept := _named("save.corrupt.")
	check_eq(kept.size(), 1, "the unreadable file is kept under its own name (%s)" % ", ".join(_files()))
	check_eq(_read(DIR + "/" + kept[0]), "{{{ this is not a save", "exactly as it was")
	check_eq(str(SaveService.report[SaveService.REPORT_KEPT]), kept[0], "and the report names it")
	check_eq(_read(SAVE), "{{{ this is not a save", "loading changed nothing on disk")
	SaveService.load_save()
	check_eq(_named("save.corrupt.").size(), 1, "the same unreadable file is kept once, however often it is read")
	# A save cut short.
	var cut := good_text.left(good_text.length() * 6 / 10)
	_write(SAVE, cut)
	var again := SaveService.load_save()
	check_eq(SaveService.health(), SaveService.Health.RECOVERED, "a truncated save is recovered from")
	check_eq(int(again.get("gold", -1)), state.gold, "from the good copy")
	check_eq(_named("save.corrupt.").size(), 2, "and the truncated file is kept too")
	# JSON that is not a whole save.
	var hollow: Dictionary = JSON.parse_string(good_text)
	hollow.erase("roster")
	_write(SAVE, JSON.stringify(hollow))
	check(not SaveService.load_save().is_empty() and SaveService.health() == SaveService.Health.RECOVERED, "a save missing its roster is recovered from")
	check((SaveService.report[SaveService.REPORT_PROBLEMS] as PackedStringArray)[0].contains("roster"), "and the report says what was wrong")
	# The next save replaces the unreadable file with the run; the kept copies stay.
	Game.state = GameState.from_dict(again)
	check(SaveService.save_now(), "the recovered run saves")
	check(SaveCheck.is_loadable(JSON.parse_string(_read(SAVE))), "and the save reads again")
	check_eq(SaveService.load_save().size() > 0 and SaveService.health() == SaveService.Health.OK, true, "cleanly")
	check_eq(_named("save.corrupt.").size(), 3, "every unreadable file found is still there")
	_end()


func test_recovery_tries_the_temp_file_then_backups_and_says_when_nothing_is_left() -> void:
	var state := _played()
	_begin(state)
	SaveService.save_now()
	var good_text := _read(SAVE)
	# A write cut off between its two steps: no save, but the whole temp file.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	_write(SAVE + SaveService.TEMP_SUFFIX, good_text)
	var from_temp := SaveService.load_save()
	check_eq(SaveService.health(), SaveService.Health.RECOVERED, "a whole temp file with no save is loaded")
	check_eq(int(from_temp.get("gold", -1)), state.gold, "it is the run")
	check_eq(str(SaveService.report[SaveService.REPORT_FROM]), "save.json.tmp", "and the report says so")
	# An unreadable save beside a readable temp file: the temp file comes first.
	_write(SAVE, "nonsense")
	check_eq(int(SaveService.load_save().get("gold", -1)), state.gold, "the temp file is tried first")
	check_eq(str(SaveService.report[SaveService.REPORT_FROM]), "save.json.tmp", "before the good copy")
	# Nothing left that reads: the load says so, keeps the file, and a new run is not in the way.
	_wipe()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_write(SAVE, good_text.left(200))
	check(SaveService.load_save().is_empty(), "with no copy to fall back on, nothing loads")
	check_eq(SaveService.health(), SaveService.Health.CORRUPT, "and the load says the save could not be read")
	var kept := _named("save.corrupt.")
	check(kept.size() == 1 and _read(DIR + "/" + kept[0]) == good_text.left(200), "the file is kept all the same")
	check(not SaveService.is_blocked() and SaveService.save_now(), "a new run can still be saved")
	check_eq(_named("save.corrupt.").size(), 1, "and the kept file is not touched by it")
	# The last resort: a backup taken before a migration.
	_wipe()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var old_text := FileAccess.get_file_as_string(FIXTURE_RICH)
	_write(DIR + "/save.v1.backup.json", old_text)
	_write(SAVE, "[]")
	var from_backup := SaveService.load_save()
	check_eq(SaveService.health(), SaveService.Health.RECOVERED, "a pre-migration backup is the last resort")
	check_eq(int(from_backup.get("version", 0)), SaveMigrations.CURRENT, "it is migrated on the way in")
	check_eq(int(from_backup.get("ascensions", 0)), 5, "and it is that run")
	_end()


func test_a_save_from_a_newer_version_is_never_loaded_or_written_over() -> void:
	var state := _played()
	_begin(state)
	var future: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	future["version"] = SaveMigrations.CURRENT + 3
	future["something_new"] = {"tomorrow": true}
	var text := JSON.stringify(future)
	_write(SAVE, text)
	check(SaveService.load_save().is_empty(), "a newer version's save is not loaded")
	check_eq(SaveService.health(), SaveService.Health.NEWER, "the load says it is from a newer version")
	check_eq(int(SaveService.report[SaveService.REPORT_VERSION]), SaveMigrations.CURRENT + 3, "and which")
	check(SaveService.is_blocked(), "saving is refused while it is there")
	check(not SaveService.save_now(), "an autosave does not write over it")
	check(not SaveService.write_data(JSON.parse_string(JSON.stringify(state.to_dict()))), "nor does a restored backup")
	check_eq(_read(SAVE), text, "it is byte for byte what it was")
	check(_named("save.corrupt.").is_empty(), "and it is not called unreadable")
	# Starting a new run keeps it, under another name, and frees the save.
	Game.begin_new_run(catalog.units[0].id, 5)
	var kept := _named("save.newer.v%d." % (SaveMigrations.CURRENT + 3))
	check_eq(kept.size(), 1, "a new run moves it aside (%s)" % ", ".join(_files()))
	check_eq(_read(DIR + "/" + kept[0]), text, "unchanged")
	check(not SaveService.is_blocked() and SaveService.save_now(), "and the new run saves")
	check_eq(int((JSON.parse_string(_read(SAVE)) as Dictionary)["version"]), SaveMigrations.CURRENT, "at this version")
	check_eq(_read(DIR + "/" + kept[0]), text, "the newer save is still whole")
	# The title screen's words.
	var note: String = load("res://src/view/title_view.gd").save_note({SaveService.REPORT_HEALTH: SaveService.Health.NEWER,
		SaveService.REPORT_VERSION: SaveMigrations.CURRENT + 3})
	check(note.contains("newer version of the game") and note.contains("save version %d" % (SaveMigrations.CURRENT + 3))
		and note.contains("has not been changed"), "the title says what it is and that it was left alone (%s)" % note)
	_end()


func test_an_erased_save_stays_erased() -> void:
	_begin(_played())
	SaveService.save_now()
	SaveService.load_save()
	_write(SAVE + SaveService.TEMP_SUFFIX, _read(SAVE))
	_write(DIR + "/save.v1.backup.json", FileAccess.get_file_as_string(FIXTURE_EARLY))
	check(FileAccess.file_exists(DIR + "/save.good.json"), "a good copy exists")
	SaveService.delete_save()
	check(not FileAccess.file_exists(SAVE) and not FileAccess.file_exists(DIR + "/save.good.json") and not FileAccess.file_exists(SAVE + SaveService.TEMP_SUFFIX),
		"erasing removes the save and the copies recovery would load (%s)" % ", ".join(_files()))
	check(SaveService.load_save().is_empty() and SaveService.health() == SaveService.Health.NONE, "so nothing comes back")
	check(FileAccess.file_exists(DIR + "/save.v1.backup.json"), "a pre-migration backup is left where it was")
	_end()


func test_the_title_says_what_happened_to_the_save() -> void:
	var state := _played()
	_begin(state)
	SaveService.save_now()
	SaveService.load_save()
	_write(SAVE, "{ cut")
	var title: Control = (load(TITLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(title)
	await _frames()
	var note := str(title.call("save_note_text"))
	check(note.contains("could not be read") and note.contains("last good copy") and note.contains("save.corrupt."), "a recovered save is explained (%s)" % note)
	check((title.get("_continue") as Button).visible, "and can be continued")
	check_eq(str(title.call("_armed_text")), "ERASE RUN AND START OVER?", "a new game would erase the recovered run, and says so")
	var rect := (title.get("_save_note") as Control).get_global_rect()
	var menu := (title.get("_menu") as Control).get_global_rect().grow(SLACK)
	check(rect.position.x >= menu.position.x and rect.end.x <= menu.end.x, "the note stays inside the menu (%s in %s)" % [rect, menu])
	title.get_parent().remove_child(title)
	title.free()
	# Nothing to fall back on.
	_wipe()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_write(SAVE, "{ cut")
	title = (load(TITLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(title)
	await _frames()
	note = str(title.call("save_note_text"))
	check(note.contains("no good copy") and note.contains("will not delete it"), "an unreadable save with no copy is explained (%s)" % note)
	check(not (title.get("_continue") as Button).visible, "there is nothing to continue")
	check_eq(str(title.call("_armed_text")), "START A NEW RUN?", "a new game erases nothing here (the file is kept), so it does not say erase")
	title.get_parent().remove_child(title)
	title.free()
	# An ordinary save says nothing.
	_wipe()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	Game.state = state
	SaveService.report = {SaveService.REPORT_HEALTH: SaveService.Health.NONE}
	SaveService.save_now()
	title = (load(TITLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(title)
	await _frames()
	check_eq(str(title.call("save_note_text")), "", "a save that simply loads needs no note")
	title.get_parent().remove_child(title)
	title.free()
	UiNav.reset()
	Layout.reset()
	_end()


## Leaves the save folder in one of the states the title has a note for.
func _stage_note(kind: String, state: GameState) -> void:
	_wipe()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	SaveService.report = {SaveService.REPORT_HEALTH: SaveService.Health.NONE}
	Game.state = state
	match kind:
		"recovered":
			SaveService.save_now()
			SaveService.load_save()
			_write(SAVE, "{ cut")
		"corrupt":
			_write(SAVE, "{ cut")
		"newer":
			var data := SaveService.build_save(Time.get_unix_time_from_system())
			data["version"] = SaveMigrations.CURRENT + 93
			_write(SAVE, JSON.stringify(data))


func test_the_title_keeps_its_logo_and_menu_on_the_screen_with_a_save_note() -> void:
	var state := _played()
	_begin(state)
	var screen_height := float(ProjectSettings.get_setting("display/window/size/viewport_height"))
	var sizes: Array[Vector2] = [Vector2.ZERO]
	sizes.append_array(PHONES)
	for kind: String in ["recovered", "corrupt", "newer"]:
		for css: Vector2 in sizes:
			var desktop := css == Vector2.ZERO
			_stage_note(kind, state)
			if not desktop:
				Layout.simulate(css, true)
			var title: Control = (load(TITLE_SCENE) as PackedScene).instantiate()
			_tree().root.add_child(title)
			if not desktop:
				# A phone runs the web build, which has no Quit: its menu is measured without it.
				(title.get("_quit") as Button).visible = false
				title.call("_apply_layout")
			await _frames()
			var where := "%s, %s" % [kind, "desktop" if desktop else "%dx%d" % [int(css.x), int(css.y)]]
			var screen := (Rect2(Vector2.ZERO, Layout.viewport_size()) if desktop else Layout.safe_rect()).grow(SLACK)
			var stack := (title.get("_stack") as Control).get_global_rect()
			var logo := (title.get("_logo") as Control).get_global_rect()
			var menu := (title.get("_menu") as Control).get_global_rect()
			var note := (title.get("_save_note") as Control).get_global_rect()
			check(not str(title.call("save_note_text")).is_empty(), "%s: the title has a note" % where)
			check(screen.encloses(logo), "%s: the logo is on the screen (%s in %s)" % [where, logo, screen])
			check(screen.encloses(menu), "%s: the menu is on the screen (%s in %s)" % [where, menu, screen])
			check(screen.encloses(note), "%s: the note is on the screen (%s in %s)" % [where, note, screen])
			check(stack.encloses(note.grow(-SLACK)), "%s: the note is part of the block (%s in %s)" % [where, note, stack])
			if desktop:
				check(stack.size.y <= screen_height, "%s: the block fits a %d-high screen (%d)" % [where, int(screen_height), int(stack.size.y)])
			for field: String in ["_continue", "_new"]:
				var button := title.get(field) as Button
				if button.visible:
					check(screen.encloses(button.get_global_rect()), "%s: %s is on the screen" % [where, button.text])
			title.get_parent().remove_child(title)
			title.free()
			UiNav.reset()
			Layout.reset()
	# The note comes and goes with the save while the title is open, and the block is placed again.
	_stage_note("recovered", state)
	var open: Control = (load(TITLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(open)
	await _frames()
	var with_note := (open.get("_stack") as Control).get_global_rect()
	_wipe()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	open.call("_refresh_menu")
	await _frames()
	check_eq(str(open.call("save_note_text")), "", "an erased save takes its note with it")
	_stage_note("corrupt", state)
	open.call("_refresh_menu")
	await _frames()
	var again := (open.get("_stack") as Control).get_global_rect()
	var bounds := Rect2(Vector2.ZERO, Layout.viewport_size()).grow(SLACK)
	check(not str(open.call("save_note_text")).is_empty() and bounds.encloses(again) and again.size.y <= screen_height,
		"a note that appears later leaves the block on the screen (%s; first %s)" % [again, with_note])
	open.get_parent().remove_child(open)
	open.free()
	UiNav.reset()
	Layout.reset()
	_end()


# --- Achievements ----------------------------------------------------------------------------------

func test_achievements_are_data_earned_from_the_run_and_kept() -> void:
	check_eq(catalog.achievements.size(), 12, "twelve achievements")
	check(catalog.validate().is_empty(), "the catalog is valid (%s)" % ", ".join(catalog.validate()))
	for id: StringName in [&"first_ascension", &"first_artifact", &"first_boss", &"blitz_unlocked", &"steady_hand"]:
		check(catalog.find_achievement(id) != null, "%s is defined" % id)
	var state := make_state(first_ids(1), 5, 1, 61)
	check(Achievements.newly_met(state, catalog, balance).is_empty(), "a new run has earned nothing")
	var steps: Array[Array] = [
		[&"first_boss", func() -> void: state.records[Records.BOSSES] = 1],
		[&"first_artifact", func() -> void: state.records[Records.ARTIFACTS] = 1],
		[&"full_squad", func() -> void:
			for id: StringName in all_unit_ids().slice(1, balance.party_size):
				state.roster.append(Unit.new(id, 1))],
		[&"stage_50", func() -> void: state.best_stage = 50],
		[&"ten_bosses", func() -> void: state.records[Records.BOSSES] = 10],
		[&"curator", func() -> void:
			for def: ArtifactEffectDef in catalog.artifact_effects.slice(0, 5):
				state.journal_effects[def.id] = 1],
	]
	for step: Array in steps:
		var def := catalog.find_achievement(step[0])
		check(not Achievements.is_met(state, def, balance), "%s is not met yet" % def.id)
		(step[1] as Callable).call()
		check(Achievements.is_met(state, def, balance), "%s is met by the run's own state" % def.id)
	# One ascension brings two at once.
	state.ascension.count = 1
	var met: Array[StringName] = []
	for def: AchievementDef in Achievements.newly_met(state, catalog, balance):
		met.append(def.id)
	check(met.has(&"first_ascension") and met.has(&"blitz_unlocked"), "the first ascension earns Second Dawn and Fast Forward")
	state.doctrine = &"bastion"
	check(Achievements.is_met(state, catalog.find_achievement(&"sworn"), balance), "choosing a doctrine earns Sworn")
	check(not Achievements.is_met(state, catalog.find_achievement(&"steady_hand"), balance), "Steady Hand is never earned from state alone")
	# Earned once, stamped, and kept through a save and an ascension.
	state.records[Records.TICKS] = 777
	check(Achievements.award(state, &"first_boss"), "an achievement is recorded")
	check(not Achievements.award(state, &"first_boss"), "once")
	check_eq(state.achievements[&"first_boss"], 777, "with the ticks played then")
	check_eq(Achievements.earned_count(state, catalog), 1, "one earned")
	check_eq(Achievements.progress_text(state, catalog.find_achievement(&"ten_bosses"), balance), "10 / 10", "a counted one shows its count")
	check_eq(Achievements.progress_text(state, catalog.find_achievement(&"first_boss"), balance), "", "a yes-or-no one shows none")
	var copy := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check(Achievements.is_earned(copy, &"first_boss") and copy.achievements[&"first_boss"] == 777, "a save keeps it")
	for unit: Unit in state.roster:
		unit.level = balance.ascension_min_level
	AscensionRules.ascend(state, balance, catalog)
	check(Achievements.is_earned(state, &"first_boss"), "and so does an ascension")


func test_the_game_awards_achievements_once_and_quietly_on_load() -> void:
	var heard: Array[StringName] = []
	var listen := func(id: StringName) -> void: heard.append(id)
	Events.achievement_unlocked.connect(listen)
	var state := make_state(first_ids(2), 20, 5, 62)
	_begin(state)
	check_eq(Game.check_achievements(), 0, "nothing earned, nothing given")
	state.records[Records.BOSSES] = 1
	check_eq(Game.check_achievements(), 1, "a boss beaten gives Gatebreaker")
	check_eq(heard, [&"first_boss"] as Array[StringName], "announced once")
	check(Achievements.is_earned(state, &"first_boss"), "and recorded")
	check_eq(Game.check_achievements(), 0, "never twice")
	check_eq(heard.size(), 1, "and not announced again")
	check(Achievements.is_earned(GameState.from_dict(JSON.parse_string(_read(SAVE))), &"first_boss"), "it was saved at once")
	# An older run is given, on load, what it already earned, without fanfare.
	heard.clear()
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE_RICH))
	var data := SaveMigrations.migrate(old)
	check_eq((data["achievements"] as Dictionary).size(), 0, "a migrated save starts with none recorded")
	data["last_seen_unix"] = 1000.0
	Game.load_run(data, 1000.0)
	check(Achievements.is_earned(Game.state, &"first_ascension") and Achievements.is_earned(Game.state, &"blitz_unlocked"), "a five-ascension run has Second Dawn and Fast Forward")
	check(heard.is_empty(), "given quietly: nothing is announced for what happened long ago")
	check(not Achievements.is_earned(Game.state, &"steady_hand"), "and not Steady Hand, which must be watched")
	Events.achievement_unlocked.disconnect(listen)
	_end()


## Drives the live game on `state` at speed `index` until a boss falls or `frames` run out.
func _until_boss(state: GameState, index: int, frames: int = 400000) -> void:
	Game.state = state
	Game.loop = StageLoop.new(balance, catalog, state)
	Game.release_hold()
	Game.set(&"_tick_budget", 0.0)
	Game.speed_index = 0
	Game.running = true
	Game.set_speed(index)
	var done := 0
	while int(state.records.get(Records.BOSSES, 0)) < 1 and done < frames:
		Game._process(FRAME_S)
		done += 1
	for _n: int in 30:
		Game._process(FRAME_S)
	Game.stop()


func test_steady_hand_is_a_first_try_boss_watched_at_1x() -> void:
	_begin(null)
	var steady := catalog.find_achievement(&"steady_hand")
	check(steady != null and steady.kind == AchievementDef.Kind.FIRST_TRY_BOSS_1X, "Steady Hand is the first-try boss at 1x")
	# Watched at 1x, first attempt: earned.
	var watched := make_state(first_ids(balance.party_size), 60, balance.boss_every - 1, 71)
	_until_boss(watched, 0)
	check_eq(int(watched.records.get(Records.BOSSES, 0)), 1, "the boss falls at 1x")
	check_eq(int(watched.records.get(Records.FIRST_TRY_BOSSES, 0)), 1, "on the first attempt")
	check(Achievements.is_earned(watched, &"steady_hand"), "Steady Hand is earned")
	check(Achievements.is_earned(watched, &"first_boss"), "with Gatebreaker")
	# The same boss at 2x: beaten, on the first try, but not watched at 1x.
	var fast := make_state(first_ids(balance.party_size), 60, balance.boss_every - 1, 71)
	fast.ascension.count = 1
	_until_boss(fast, 1)
	check(int(fast.records.get(Records.FIRST_TRY_BOSSES, 0)) == 1 and Achievements.is_earned(fast, &"first_boss"), "at 2x the boss falls on the first try")
	check(not Achievements.is_earned(fast, &"steady_hand"), "but Steady Hand asks for 1x")
	# At 1x after a wipe on that boss: beaten, not on the first attempt.
	var bruised := make_state(first_ids(balance.party_size), 60, balance.boss_every - 1, 71)
	bruised.stage.boss_wipes = 1
	_until_boss(bruised, 0)
	check(int(bruised.records.get(Records.BOSSES, 0)) == 1 and int(bruised.records.get(Records.FIRST_TRY_BOSSES, 0)) == 0, "after a wipe the win is not a first try")
	check(not Achievements.is_earned(bruised, &"steady_hand"), "so no Steady Hand")
	check_eq(bruised.stage.boss_wipes, 0, "and the count starts over for the next boss")
	# Beaten while away: Gatebreaker, not Steady Hand, then or later.
	var away: Dictionary = JSON.parse_string(JSON.stringify(make_state(first_ids(balance.party_size), 60, balance.boss_every - 1, 71).to_dict()))
	away["version"] = SaveMigrations.CURRENT
	away["last_seen_unix"] = 5000.0
	Game.load_run(away, 5000.0 + 1800.0)
	Game.finish_catch_up_now()
	check(Achievements.is_earned(Game.state, &"first_boss"), "a boss beaten while away earns Gatebreaker")
	check(not Achievements.is_earned(Game.state, &"steady_hand"), "but nobody watched it at 1x")
	Game.running = true
	for _n: int in 600:
		Game._process(FRAME_S)
	Game.stop()
	check(not Achievements.is_earned(Game.state, &"steady_hand"), "and ordinary wins afterwards do not hand it out")
	# The wipe counter is part of the save.
	var marked := make_state(first_ids(2), 5, balance.boss_every, 72)
	var loop := StageLoop.new(balance, catalog, marked)
	var guard := 0
	while int(marked.records.get(Records.WIPES, 0)) < 1 and guard < 200000:
		loop.tick()
		loop.outbox.clear()
		guard += 1
	check_eq(marked.stage.boss_wipes, 1, "a wipe on a boss is counted")
	check_eq(GameState.from_dict(JSON.parse_string(JSON.stringify(marked.to_dict()))).stage.boss_wipes, 1, "and saved")
	_end()


# --- The platform ----------------------------------------------------------------------------------

class FakePlatform:
	extends PlatformAdapter

	var unlocked: Array[StringName] = []

	func platform_name() -> String:
		return "Testbed"

	func has_achievements() -> bool:
		return true

	func unlock(id: StringName) -> bool:
		unlocked.append(id)
		return true


func test_the_game_says_plainly_what_the_platform_does_not_offer() -> void:
	check(PlatformServices.adapter == null, "no platform adapter is built in")
	check(not PlatformServices.has_achievements() and not PlatformServices.has_cloud_saves(), "so there are no platform achievements and no cloud saves")
	var lines := PlatformServices.status_lines()
	check(lines.has("Steam achievements: not available on this platform."), "the game says so for achievements (%s)" % " | ".join(lines))
	check(lines.has("Steam Cloud saves: not available on this platform."), "and for cloud saves")
	check(lines[0].contains("kept in your save on this device"), "and says where achievements live instead")
	check(not PlatformServices.unlock(&"first_boss"), "nothing is sent anywhere")
	# A build that registers an adapter is used, and is named.
	var fake := FakePlatform.new()
	PlatformServices.adapter = fake
	var state := make_state(first_ids(1), 5, 1, 81)
	_begin(state)
	state.records[Records.BOSSES] = 1
	Game.check_achievements()
	check_eq(fake.unlocked, [&"first_boss"] as Array[StringName], "an adapter is told what was earned")
	var with := PlatformServices.status_lines()
	check(with.has("Testbed achievements: on (Testbed).") and with.has("Testbed Cloud saves: not available on this platform."), "and the lines follow what it offers (%s)" % " | ".join(with))
	PlatformServices.adapter = null
	_end()
	check(PlatformServices.status_lines().has("Steam achievements: not available on this platform."), "without it the game is back to saying it is not available")


func test_settings_records_and_the_log_show_them() -> void:
	var state := make_state(first_ids(2), 20, 5, 91)
	state.records[Records.BOSSES] = 3
	state.achievements[&"first_boss"] = 100
	_begin(state)
	SaveService.enabled = false
	Game.intro_seen = true
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	Game.stop()
	Events.state_changed.emit()
	var settings: OverlayPanel = view.get_node("Overlays/Settings")
	settings.open()
	await _frames()
	var words := str(settings.call("platform_text"))
	check(words.contains("Steam achievements: not available on this platform.") and words.contains("Steam Cloud saves: not available on this platform."), "Settings says what is not available (%s)" % words.replace("\n", " | "))
	var note := settings.get("_platform_note") as Control
	check(settings.frame().get_global_rect().grow(SLACK).encloses(note.get_global_rect()), "inside the Settings frame (%s in %s)" % [note.get_global_rect(), settings.frame().get_global_rect()])
	check(settings.frame().get_global_rect().grow(SLACK).encloses((settings.call("reset_button") as Control).get_global_rect()), "with the rest of Settings still inside it")
	settings.close()
	var records: OverlayPanel = view.get_node("Overlays/Records")
	records.open()
	await _frames()
	check_eq(str(records.call("achievements_caption")), "ACHIEVEMENTS  1 / 12", "Records counts the achievements earned")
	var earned := str(records.call("achievement_text", &"first_boss"))
	check(earned.contains("Gatebreaker") and earned.contains("Defeat a boss.") and earned.contains("EARNED"), "an earned one says EARNED (%s)" % earned.replace("\n", " | "))
	var locked := str(records.call("achievement_text", &"ten_bosses"))
	check(locked.contains("LOCKED  3 / 10"), "a counted one shows how far it is (%s)" % locked.replace("\n", " | "))
	check(str(records.call("achievement_text", &"steady_hand")).contains("LOCKED"), "a locked one says LOCKED")
	check(not records.scrolls_as_page(), "on desktop the list scrolls inside the frame, not the page")
	records.close()
	# Earned in play: the log says so, by name.
	var log: BattleLog = view.get_node("LogPanel/BattleLog")
	log.clear_lines()
	Events.achievement_unlocked.emit(&"first_boss")
	await _frames()
	check(log.get_parsed_text().contains("Achievement: Gatebreaker. Defeat a boss."), "the log announces an achievement (%s)" % log.get_parsed_text())
	view.get_parent().remove_child(view)
	view.free()
	UiNav.reset()
	Layout.reset()
	# Phones: the lines and the rows stay inside the screen.
	for css: Vector2 in PHONES:
		Layout.simulate(css, true)
		var phone: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
		_tree().root.add_child(phone)
		Game.stop()
		var where := "%dx%d" % [int(css.x), int(css.y)]
		var safe := Layout.safe_rect().grow(SLACK)
		var panel: OverlayPanel = phone.get_node("Overlays/Settings")
		panel.open()
		await _frames()
		var rect := (panel.get("_platform_note") as Control).get_global_rect()
		check(rect.position.x >= safe.position.x and rect.end.x <= safe.end.x, "%s: the platform lines stay inside the screen sideways" % where)
		panel.close()
		var book: OverlayPanel = phone.get_node("Overlays/Records")
		book.open()
		await _frames()
		check(safe.encloses(book.frame().get_global_rect()), "%s: Records fits the screen" % where)
		for id: StringName in [&"first_boss", &"steady_hand"]:
			var row_rect := (book.call("achievement_row", id) as Control).get_global_rect()
			check(row_rect.position.x >= safe.position.x and row_rect.end.x <= safe.end.x, "%s: %s's row stays inside the screen sideways" % [where, id])
		book.close()
		phone.get_parent().remove_child(phone)
		phone.free()
		UiNav.reset()
		Layout.reset()
	_end()


# --- Saves -----------------------------------------------------------------------------------------

func test_older_saves_gain_achievements_and_the_boss_counter() -> void:
	check(SaveMigrations.CURRENT >= 6, "achievements are a save version")
	var old: Dictionary = JSON.parse_string(JSON.stringify(_played().to_dict()))
	old["version"] = 5
	old.erase("achievements")
	old.erase("boss_wipes")
	var text := JSON.stringify(old)
	var data := SaveMigrations.migrate(old)
	check_eq(JSON.stringify(old), text, "migrating leaves the old dictionary alone")
	check_eq(int(data["version"]), SaveMigrations.CURRENT, "migrated to the current version")
	check(data["achievements"] is Dictionary and (data["achievements"] as Dictionary).is_empty(), "no achievement is recorded yet")
	check_eq(int(data["boss_wipes"]), 0, "and no wipe is counted against the boss")
	check_eq(GameState.from_dict(data).gold, int(old["gold"]), "nothing else moved")
	check_eq(JSON.stringify(SaveMigrations.migrate(data)), JSON.stringify(data), "migrating twice changes nothing")
	for path: String in [FIXTURE_RICH, FIXTURE_EARLY]:
		var oldest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var up := SaveMigrations.migrate(oldest)
		check(SaveCheck.is_loadable(up) and int(up["version"]) == SaveMigrations.CURRENT, "%s comes all the way up and is loadable" % path.get_file())
