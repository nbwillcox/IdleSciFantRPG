extends "res://tests/test_case.gd"
## Isolated dev runs (ARCHITECTURE.md section 14, "Dev runs"): a launch with any dev argument
## never reads or writes the player's save or settings file; --save= gives it a save of its
## own, only under user://probe_; --save-from= starts that save from a project file; and the
## test runner runs only the files it is given.
##
## Nothing here goes near user://save.json or user://settings.cfg. The rules are pure; the
## autoload scripts are tried on instances of their own that never enter the tree, and their
## file calls are made only once the instance is seen to be off or on the test's own path;
## every file is written under user://probe_test_dev_runs and removed again.

const Runner := preload("res://tests/run_all.gd")
const FIXTURE_RICH: String = "res://tests/fixtures/save_v1_rich.json"
const FIXTURE_EARLY: String = "res://tests/fixtures/save_v1_early.json"
const NO_FIXTURE: String = "res://tests/fixtures/no_such_save.json"
const DIR: String = "user://probe_test_dev_runs"
const SAVE: String = "user://probe_test_dev_runs/save.json"
const PLAYER_SAVE: String = "user://save.json"
## The view-only dev arguments: they set up no run, and used to load and re-save the player's.
const VIEW_ARGS: Array[String] = ["--open=Gear", "--offline=600", "--nav=wake,down,accept", "--layout=mobile",
	"--title=settings", "--scheme=VIOLET", "--env=neon_city", "--weather=1", "--tod=2"]
## Arguments no code reads: a mistyped one, and one a later build might add.
const UNKNOWN_ARGS: Array[String] = ["--opne=Gear", "--rift=3", "--"]


## One argument of every kind a dev run can carry without a save of its own.
func _dev_args() -> Array[String]:
	var out: Array[String] = []
	for prefix: String in Game.DEV_ARGS:
		out.append(prefix + "2" if prefix.ends_with("=") else prefix)
	out.append_array(VIEW_ARGS)
	out.append_array(UNKNOWN_ARGS)
	return out


func _run(args: Array[String]) -> DevRun:
	return DevRun.from_args(PackedStringArray(args))


func _wipe() -> void:
	var dir := DirAccess.open(DIR)
	if dir == null:
		return
	for file_name: String in dir.get_files():
		dir.remove(file_name)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR))


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _saved_gold() -> int:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	return int(data.get("gold", -1))


# --- The rules (pure) ------------------------------------------------------------------------------

func test_a_dev_save_is_only_ever_under_the_probe_folder() -> void:
	for path: String in ["user://probe_x/save.json", "user://probe_e14/deep/run.json", "user://probe_a.json", SAVE]:
		check(DevRun.is_probe_path(path), "%s may be a dev run's save" % path)
		var run := _run(["--save=" + path])
		check(run.refusal.is_empty() and run.saves(), "--save=%s is taken" % path)
		check_eq(run.save_path, path, "and saving goes to that file")
	var refused: Dictionary[String, String] = {
		PLAYER_SAVE: "the player's save",
		"user://save.good.json": "the player's good copy",
		"": "an empty value",
		"C:/Users/someone/AppData/Roaming/Godot/app_userdata/Idle SciFi RPG/probe_x/save.json": "an absolute path",
		"/home/someone/probe_x/save.json": "an absolute path on another system",
		"res://probe_x/save.json": "a project path",
		"save.json": "a bare file name",
		"user://runs/probe_x/save.json": "a path with probe_ further in",
		"user://my_probe_x/save.json": "a name that only contains probe_",
		"USER://probe_x/save.json": "another spelling of user://",
		"user://probe_x/../save.json": "a path that climbs back out",
		"user://probe_x\\..\\save.json": "the same climb with backslashes",
		"user://probe_x/save": "a file that is not .json",
		"user://probe_x/": "a folder",
	}
	for path: String in refused:
		check(not DevRun.is_probe_path(path), "%s is not a dev run's save (\"%s\")" % [refused[path], path])
		var run := _run(["--save=" + path, "--new"])
		check(not run.refusal.is_empty(), "--save= at %s is refused" % refused[path])
		check(run.refusal.contains("--save=" + path), "and the refusal names the argument (%s)" % run.refusal)
		check(not run.saves() and not run.keeps_settings(), "a refused launch saves nothing, %s" % refused[path])
		check(run.save_path.is_empty() and run.save_from.is_empty(), "and names no file, %s" % refused[path])


func test_any_dev_argument_keeps_the_players_save_and_settings_shut() -> void:
	var plain := DevRun.from_args(PackedStringArray())
	check(not plain.dev and plain.saves() and plain.keeps_settings(), "an ordinary launch saves, and keeps its settings, as always")
	check(plain.save_path.is_empty() and plain.refusal.is_empty(), "in the player's own file")
	var named := _run(["test_save", "test_trust.gd"])
	check(not named.dev and named.saves() and named.keeps_settings(), "the test runner's file names are not dev arguments")
	check(not DevRun.is_dev(PackedStringArray(["test_dev_runs"])), "a bare word is not a dev argument")
	check(Game.DEV_ARGS.has("--new") and Game.DEV_ARGS.has("--stage="), "the run-setup arguments are still listed (%d)" % Game.DEV_ARGS.size())
	for arg: String in _dev_args():
		var run := _run([arg])
		check(run.dev and DevRun.is_dev(PackedStringArray([arg])), "%s makes a dev run" % arg)
		check(not run.saves(), "%s alone: no save is loaded or written" % arg)
		check(not run.keeps_settings(), "%s alone: the settings file is not written" % arg)
		check(run.refusal.is_empty() and run.save_path.is_empty(), "%s alone is not refused; it plays a fresh run" % arg)
	for arg: String in VIEW_ARGS:
		var among := _run(["test_save", arg])
		check(not among.saves() and not among.keeps_settings(), "%s counts wherever it stands" % arg)


func test_a_dev_run_with_a_save_of_its_own_keeps_saving_there() -> void:
	var run := _run(["--new", "--stage=3000", "--save=" + SAVE, "--open=Gear", "--offline=600"])
	check(run.dev and run.saves(), "saving stays on beside run-setup and view arguments")
	check_eq(run.save_path, SAVE, "in the file it named")
	check(not run.keeps_settings(), "the settings file is still not written")
	check(run.save_from.is_empty() and run.refusal.is_empty(), "nothing to copy, nothing refused")
	var seeded := _run(["--save-from=" + FIXTURE_RICH, "--save=" + SAVE])
	check(seeded.saves() and seeded.refusal.is_empty(), "a file to start from is taken, in either order")
	check_eq(seeded.save_from, FIXTURE_RICH, "and remembered")
	check(DevRun.is_source_path(FIXTURE_RICH) and not DevRun.is_source_path(PLAYER_SAVE), "it is a project file, never the player's save")
	var cases: Dictionary[String, Array] = {
		"--save-from= without --save=": ["--save-from=" + FIXTURE_RICH],
		"a start file outside the project": ["--save=" + SAVE, "--save-from=" + PLAYER_SAVE],
		"a start file in another probe folder": ["--save=" + SAVE, "--save-from=user://probe_other/save.json"],
		"a start file that climbs out of the project": ["--save=" + SAVE, "--save-from=res://../save.json"],
		"a start file that is not .json": ["--save=" + SAVE, "--save-from=res://project.godot"],
		"an empty --save-from=": ["--save=" + SAVE, "--save-from="],
		"--save with no value": ["--save"],
		"--save and its path as two words": ["--save", SAVE],
		"--save-from with no =": ["--save=" + SAVE, "--save-from"],
		"a mistyped --saves=": ["--saves=" + SAVE],
		"a second --save= at the player's save": ["--save=" + SAVE, "--save=" + PLAYER_SAVE],
	}
	for what: String in cases:
		var list: Array[String] = []
		list.assign(cases[what])
		var bad := _run(list)
		check(not bad.refusal.is_empty(), "%s is refused" % what)
		check(not bad.saves() and not bad.keeps_settings(), "%s: nothing is loaded or written" % what)
		check(bad.save_path.is_empty() and bad.save_from.is_empty(), "%s: no file is named" % what)


# --- The autoloads, on instances of their own --------------------------------------------------------

func test_a_dev_run_never_writes_the_settings_file() -> void:
	var script: GDScript = Settings.get_script()
	var fresh: Node = script.new()
	check(bool(fresh.get("persist")), "a Settings of its own starts out writing its file")
	fresh.call("apply_dev_args", PackedStringArray())
	check(bool(fresh.get("persist")), "and an ordinary launch leaves it so")
	fresh.call("apply_dev_args", PackedStringArray(["test_save", "test_trust"]))
	check(bool(fresh.get("persist")), "as do the test runner's file names")
	fresh.free()
	var args := _dev_args()
	args.append_array(["--save=" + SAVE, "--save=" + PLAYER_SAVE, "--save"])
	for arg: String in args:
		var settings: Node = script.new()
		settings.call("apply_dev_args", PackedStringArray([arg]))
		check(not bool(settings.get("persist")), "%s: the settings file is not written" % arg)
		settings.free()
	var preview: Node = script.new()
	preview.call("apply_dev_args", PackedStringArray(["--scheme=VIOLET"]))
	check_eq(preview.call("get_value", Settings.SCHEME), &"VIOLET", "--scheme= still previews its scheme in memory")
	preview.free()
	check(not Settings.persist, "the runner's own settings stayed off disk throughout")


func test_save_service_shuts_or_moves_the_save_for_a_dev_run() -> void:
	_wipe()
	var script: GDScript = SaveService.get_script()
	var runner_path := SaveService.save_path
	var plain: Node = script.new()
	check(bool(plain.call("apply_dev_run", DevRun.from_args(PackedStringArray()))), "an ordinary launch goes on")
	check(bool(plain.get("enabled")) and not bool(plain.get("probe")), "with saving on")
	check_eq(str(plain.get("save_path")), PLAYER_SAVE, "in the player's file, as always")
	plain.free()
	# Any dev argument without a save of its own: saving is off before a scene can load anything.
	for arg: String in _dev_args():
		var service: Node = script.new()
		check(bool(service.call("apply_dev_run", _run([arg]))), "%s: the launch goes on" % arg)
		check(not bool(service.get("enabled")) and not bool(service.get("probe")), "%s: saving is off" % arg)
		if not bool(service.get("enabled")):
			check((service.call("load_save") as Dictionary).is_empty(), "%s: the title and the battle are given no save" % arg)
			check(not bool(service.call("has_save")) and not bool(service.call("save_now")), "%s: nothing is there, nothing is written" % arg)
		service.free()
	# A --save= anywhere but the probe folder stops the launch, with saving off.
	for bad: String in [PLAYER_SAVE, "", "user://runs/probe_x/save.json"]:
		var refused: Node = script.new()
		check(not bool(refused.call("apply_dev_run", _run(["--save=" + bad, "--new"]))), "--save=%s stops the launch" % bad)
		check(not bool(refused.get("enabled")) and not bool(refused.get("probe")), "--save=%s: saving is off" % bad)
		check(str(refused.get("refusal")).contains("--save=" + bad), "--save=%s: the refusal says so" % bad)
		refused.free()
	# A probe save: the folder is made, the fixture copied, and the real load path reads it.
	var args: Array[String] = ["--save=" + SAVE, "--save-from=" + FIXTURE_EARLY, "--stage=40", "--open=Gear"]
	var probe: Node = script.new()
	check(bool(probe.call("apply_dev_run", _run(args))), "a save under user://probe_ goes on")
	check(bool(probe.get("enabled")) and bool(probe.get("probe")), "with saving on")
	check_eq(str(probe.get("save_path")), SAVE, "in the file it named")
	check(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(DIR)), "its folder was made")
	check(FileAccess.get_file_as_bytes(SAVE) == FileAccess.get_file_as_bytes(FIXTURE_EARLY), "the fixture is there, byte for byte")
	if str(probe.get("save_path")) == SAVE:
		var data: Dictionary = probe.call("load_save")
		check_eq(int(data.get("version", 0)), SaveMigrations.CURRENT, "the real load path reads it and migrates it")
		check_eq(int((probe.get("report") as Dictionary).get(SaveService.REPORT_HEALTH, -1)), SaveService.Health.OK, "as a save that loaded")
		check_eq(int(data.get("stage", 0)), 6, "the fixture's own run, whatever --stage= says")
		var backup: String = probe.call("backup_path", 1)
		check(backup.begins_with(DIR) and FileAccess.get_file_as_string(backup) == FileAccess.get_file_as_string(FIXTURE_EARLY), "backed up before migrating, in the probe folder")
		check(FileAccess.file_exists(SaveService.GOOD_NAME % SAVE.get_basename()), "the good copy is kept there too")
	probe.free()
	# A save that is already there is never copied over.
	_write(SAVE, "a later save")
	var again: Node = script.new()
	check(bool(again.call("apply_dev_run", _run(args))), "the same launch again goes on")
	check_eq(FileAccess.get_file_as_string(SAVE), "a later save", "and leaves the save that is there")
	again.free()
	# A start file that is not there stops the launch.
	_wipe()
	var missing: Node = script.new()
	check(not bool(missing.call("apply_dev_run", _run(["--save=" + SAVE, "--save-from=" + NO_FIXTURE]))), "a start file that does not exist stops the launch")
	check(not bool(missing.get("enabled")) and not bool(missing.get("probe")), "with saving off")
	check(str(missing.get("refusal")).contains(NO_FIXTURE), "and the reason given")
	check(not FileAccess.file_exists(SAVE) and not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(DIR)), "and nothing written, not even a folder")
	missing.free()
	# With nothing to copy, the folder is still made, so the first save has somewhere to go.
	var bare: Node = script.new()
	check(bool(bare.call("apply_dev_run", _run(["--save=" + SAVE, "--new"]))), "a probe save with no start file goes on")
	check(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(DIR)) and not FileAccess.file_exists(SAVE), "with its folder made and no save in it yet")
	bare.free()
	_wipe()
	check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(DIR)), "the probe folder is gone again")
	check(not SaveService.enabled and SaveService.save_path == runner_path, "the runner's own SaveService was never touched")


func test_a_start_file_is_copied_once_and_only_into_a_probe_folder() -> void:
	_wipe()
	check(SaveService.seed_save(FIXTURE_RICH, SAVE), "a project file is copied to a probe path")
	check(FileAccess.get_file_as_bytes(SAVE) == FileAccess.get_file_as_bytes(FIXTURE_RICH), "byte for byte")
	check(SaveService.seed_save(FIXTURE_EARLY, SAVE), "a save already there is the answer")
	check(FileAccess.get_file_as_bytes(SAVE) == FileAccess.get_file_as_bytes(FIXTURE_RICH), "and is left as it is")
	_wipe()
	check(not SaveService.seed_save(NO_FIXTURE, SAVE), "a start file that does not exist copies nothing")
	check(not FileAccess.file_exists(SAVE), "and leaves no file")
	# Never out of the probe folder, never from the user folder, whoever asks.
	for target: String in ["user://test_dev_runs_copy.json", "user://test_dev_runs/save.json", "user://probe_test_dev_runs/save"]:
		check(not SaveService.seed_save(FIXTURE_EARLY, target), "nothing is copied to %s" % target)
		check(not FileAccess.file_exists(target), "%s does not exist" % target)
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(target))
	var other := DIR + "/other.json"
	_write(other, FileAccess.get_file_as_string(FIXTURE_EARLY))
	check(not SaveService.seed_save(other, SAVE), "a file in the user folder is never the source")
	check(not FileAccess.file_exists(SAVE), "so nothing was copied")
	_wipe()
	check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(DIR)), "the probe folder is gone again")


# --- The driver, on the test's own probe save -------------------------------------------------------

func test_a_probe_save_loads_and_saves_through_the_game() -> void:
	var saved_state := Game.state
	var saved_loop := Game.loop
	var saved_intro := Game.intro_seen
	var saved_speed := Game.speed_index
	var saved_auto := Game.auto_blitz
	var saved_env := EnvDirector.to_dict()
	var saved_forced := MythicRules.forced
	var saved_path := SaveService.save_path
	var saved_enabled := SaveService.enabled
	var saved_probe := SaveService.probe
	_wipe()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	SaveService.save_path = SAVE
	SaveService.enabled = true
	SaveService.probe = true
	SaveService.report = {SaveService.REPORT_HEALTH: SaveService.Health.NONE}
	var launch := PackedStringArray(["--save=" + SAVE, "--stage=40"])
	# No save there yet: a new run, written at once.
	Game.stop()
	Game.state = null
	Game.loop = null
	Game.call("_open_run", launch)
	check(Game.state != null and Game.loop != null, "with no save at the probe path a new run starts")
	check(Game.intro_seen, "a dev run skips the welcome panel")
	check(FileAccess.file_exists(SAVE), "and the probe save exists from the start")
	check_eq(int((JSON.parse_string(FileAccess.get_file_as_string(SAVE)) as Dictionary).get("version", 0)), SaveMigrations.CURRENT, "as a current save")
	# A save there: it loads, and run-setup arguments shape nothing.
	Game.state.gold = 777
	check(SaveService.save_now(), "the run saves to the probe path")
	Game.state = null
	Game.loop = null
	Game.call("_open_run", launch)
	check_eq(Game.state.gold, 777, "the next launch loads the run that was saved")
	# --new starts over, and the file holds the new run at once.
	Game.state = null
	Game.loop = null
	Game.call("_open_run", PackedStringArray(["--save=" + SAVE, "--new"]))
	check_eq(Game.state.gold, 0, "--new starts a new run although a save is there")
	check_eq(_saved_gold(), 0, "and the probe save is that new run")
	# Without a save of its own a dev run has saving off: nothing loads, nothing is written.
	Game.state.gold = 555
	check(SaveService.save_now(), "a run worth 555 gold is saved")
	SaveService.enabled = false
	SaveService.probe = false
	var before := FileAccess.get_file_as_string(SAVE)
	Game.state = null
	Game.loop = null
	Game.intro_seen = false
	Game.call("_open_run", PackedStringArray(["--open=Gear"]))
	check(Game.state != null and Game.state.gold == 0, "a view-only argument alone plays a fresh run")
	check(Game.intro_seen, "without the welcome panel")
	check_eq(FileAccess.get_file_as_string(SAVE), before, "and the save that was there is not written")
	Game.state = null
	Game.loop = null
	Game.call("_open_run", PackedStringArray(["--new", "--stage=40"]))
	check_eq(FileAccess.get_file_as_string(SAVE), before, "nor by --new, which only starts over on a dev run's own save")
	# A fixture copied in goes through the real load: migrated, backed up, and caught up.
	_wipe()
	SaveService.enabled = true
	SaveService.probe = true
	check(SaveService.seed_save(FIXTURE_EARLY, SAVE), "the fixture is copied to the probe path")
	Game.state = null
	Game.loop = null
	Game.call("_open_run", PackedStringArray(["--save=" + SAVE, "--save-from=" + FIXTURE_EARLY, "--open=Gear"]))
	check_eq(Game.state.gold, 365, "the fixture's run is the one that loads")
	check_eq(Game.state.stage.stage, 6, "at its own stage")
	check_eq(FileAccess.get_file_as_string(SaveService.backup_path(1)), FileAccess.get_file_as_string(FIXTURE_EARLY), "its old text is backed up first, byte for byte")
	check(Game.is_catching_up(), "and the time since it was saved is caught up like any absence")
	Game.leave_run()
	check_eq(int((JSON.parse_string(FileAccess.get_file_as_string(SAVE)) as Dictionary).get("version", 0)), SaveMigrations.CURRENT, "leaving saves the migrated run to the probe path")
	check(not Game.is_catching_up() and Game.state == null, "and drops the run")
	Game.stop()
	Game.take_clock_note()
	Game.state = saved_state
	Game.loop = saved_loop
	Game.intro_seen = saved_intro
	Game.speed_index = saved_speed
	Game.auto_blitz = saved_auto
	EnvDirector.from_dict(saved_env)
	MythicRules.forced = saved_forced
	SaveService.report = {SaveService.REPORT_HEALTH: SaveService.Health.NONE}
	SaveService.probe = saved_probe
	SaveService.enabled = saved_enabled
	SaveService.save_path = saved_path
	_wipe()
	check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(DIR)), "the probe folder is gone again")


# --- The runner ----------------------------------------------------------------------------------------

func test_the_runner_runs_only_the_files_it_is_given() -> void:
	var files := PackedStringArray(["test_atb.gd", "test_save.gd", "test_trust.gd"])
	var all: PackedStringArray = Runner.select(files, PackedStringArray())
	check_eq(all, files, "no names: every file, as before")
	var some: PackedStringArray = Runner.select(files, PackedStringArray(["test_trust", "test_atb.gd"]))
	check_eq(some, PackedStringArray(["test_atb.gd", "test_trust.gd"]), "named files only, in the runner's order, with or without .gd")
	var known: PackedStringArray = Runner.unknown(files, PackedStringArray(["test_trust", "test_atb.gd"]))
	check(known.is_empty(), "names that match are not reported")
	var odd: PackedStringArray = Runner.unknown(files, PackedStringArray(["test_trsut", "test_save", "--open=Gear"]))
	check_eq(odd, PackedStringArray(["test_trsut", "--open=Gear"]), "a name that matches no file is reported, so it fails the run")
	var none: PackedStringArray = Runner.select(files, PackedStringArray(["test_trsut"]))
	check(none.is_empty(), "and it runs nothing")
	var no_misses: PackedStringArray = Runner.unknown(files, PackedStringArray())
	check(no_misses.is_empty(), "a full run reports nothing")
