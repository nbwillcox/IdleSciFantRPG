extends Node
## Versioned saves (ARCHITECTURE.md section 14): user://save.json, written to a temp file,
## read back, and then renamed. Autosaves every autosave_s and when the window loses focus or
## closes. Tests set `enabled = false` so they never touch the player's save.
##
## A dev run (DevRun: a launch with any `--` user argument) never touches it either. _ready()
## reads the command line before any scene exists, because the title screen loads the save
## before a run starts: without --save= saving is off for the whole launch, so nothing is
## loaded, copied to the good copy, backed up, or written; with --save=user://probe_... the
## dev run saves there instead (`probe`), from a copy of --save-from= when no save is there
## yet. A --save= anywhere else is refused, and the game quits before any save is read.
##
## A save from an older version is migrated in memory when it loads (SaveMigrations). Before
## that, the old file's exact text is copied beside it (save.v1.backup.json), so the run as the
## older build left it can always be had back; the migrated run replaces save.json only at the
## next ordinary save.
##
## Recovery (section 14, "Recovery"). No file a player made is ever silently lost:
##  - A save that reads cleanly is copied to save.good.json as it loads, and every save that
##    is written whole is copied there too: the last good copy is never more than one save old.
##  - A save that cannot be read (cut off, not JSON, damaged fields; SaveCheck) is first copied
##    to save.corrupt.<time>.json, untouched. Then the temp file a save in progress may have
##    left, the last good copy, and the newest pre-migration backup are tried in that order;
##    the first that reads is loaded. `report` says what happened, and the title screen tells
##    the player.
##  - A save from a newer version of the game is never loaded and never written over: saving
##    is refused while it is there. Starting a new run moves it to save.newer.v<N>.<time>.json.
##  - A write is read back and checked before it replaces the save, so a failed write leaves
##    the old save in place.

enum Health {
	NONE, ## No save.
	OK, ## The save loaded.
	RECOVERED, ## The save could not be read; a good copy was loaded instead.
	CORRUPT, ## The save could not be read and no copy could be either.
	NEWER, ## The save is from a newer version of the game: left alone.
}

const SAVE_VERSION: int = SaveMigrations.CURRENT
const TEMP_SUFFIX: String = ".tmp"
## A pre-migration backup: <save name>.v<old version>.backup.json beside the save.
const BACKUP_NAME: String = "%s.v%d.backup.json"
## A second, different save of the same old version keeps its own copy, stamped with the time.
const BACKUP_NAME_STAMPED: String = "%s.v%d.%d.backup.json"
## The last save that loaded cleanly.
const GOOD_NAME: String = "%s.good.json"
## An unreadable save, kept exactly as it was found.
const CORRUPT_NAME: String = "%s.corrupt.%d.json"
## A save from a newer version, moved aside when a new run starts.
const NEWER_NAME: String = "%s.newer.v%d.%d.json"
const REPORT_HEALTH: String = "health"
const REPORT_VERSION: String = "version"
const REPORT_KEPT: String = "kept" ## Where the unreadable (or newer) file was kept.
const REPORT_FROM: String = "from" ## Which copy was loaded instead.
const REPORT_PROBLEMS: String = "problems"
const REFUSED_NOTE: String = "SaveService: %s No save was read; quitting."
const SEED_FAILED: String = "--save-from=%s could not be copied to %s."

var save_path: String = "user://save.json"
var enabled: bool = true
## True when a dev run named its own save file (--save=): saving is on, in that file.
var probe: bool = false
## Why this launch was refused ("" when it was not): the game is quitting.
var refusal: String = ""
## What the last load_save() found (REPORT_* keys).
var report: Dictionary = {REPORT_HEALTH: Health.NONE}

var _since_save: float = 0.0


func _ready() -> void:
	if not apply_dev_run(DevRun.from_args(OS.get_cmdline_user_args())):
		print(REFUSED_NOTE % refusal)
		get_tree().quit(1)


## Sets saving up for this launch (DevRun). An ordinary launch changes nothing. A dev run with
## no save of its own turns saving off: nothing is read and nothing is written. One that names
## a save (--save=) saves there instead, in a folder made for it, starting from a copy of
## --save-from= when no save is there yet. Returns false, with saving off and `refusal` saying
## why, when the launch must not go on. Saving is only ever turned off here, never on.
func apply_dev_run(run: DevRun) -> bool:
	probe = false
	refusal = run.refusal
	if not run.saves():
		enabled = false
		return refusal.is_empty()
	if run.save_path.is_empty():
		return true
	save_path = run.save_path
	if not run.save_from.is_empty() and not seed_save(run.save_from, save_path):
		refusal = SEED_FAILED % [run.save_from, save_path]
		enabled = false
		return false
	probe = true
	_make_folder_for(save_path)
	return true


## Copies the project file `from` to the dev-run save `to`, byte for byte, unless a file is
## already there (--save-from=). Returns true when `to` holds a file now. Whoever calls it, it
## only reads from res:// and only writes under user://probe_ (DevRun).
func seed_save(from: String, to: String) -> bool:
	if not DevRun.is_source_path(from) or not DevRun.is_probe_path(to):
		return false
	if FileAccess.file_exists(to):
		return true
	if not FileAccess.file_exists(from):
		return false
	_make_folder_for(to)
	var file := FileAccess.open(to, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(FileAccess.get_file_as_bytes(from))
	file.close()
	return true


static func _make_folder_for(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))


func has_save() -> bool:
	return enabled and FileAccess.file_exists(save_path)


## What the last load_save() found.
func health() -> Health:
	return int(report.get(REPORT_HEALTH, Health.NONE)) as Health


## True while a save from a newer version sits at save_path: it must not be written over.
func is_blocked() -> bool:
	return health() == Health.NEWER and FileAccess.file_exists(save_path)


## Writes the current run. Returns true on success. Refused while a newer version's save is
## in the way; a write that does not read back is thrown away and the old save stays.
func save_now() -> bool:
	if not enabled or Game.state == null or is_blocked():
		return false
	var text := JSON.stringify(build_save(Time.get_unix_time_from_system()))
	var temp_path := save_path + TEMP_SUFFIX
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_warning("SaveService: cannot write %s (%s)" % [temp_path, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(text)
	file.close()
	var dir := DirAccess.open(save_path.get_base_dir())
	if dir == null:
		return false
	if FileAccess.get_file_as_string(temp_path) != text:
		push_warning("SaveService: the save did not read back as written; the earlier save is kept.")
		dir.remove(temp_path.get_file())
		return false
	var target := save_path.get_file()
	if dir.file_exists(target):
		dir.remove(target)
	var ok := dir.rename(temp_path.get_file(), target) == OK
	_since_save = 0.0
	if ok:
		# The save is whole: it is the last good copy from here on. A copy that fails to write is
		# simply not used (recovery reads it with the same care as the save).
		_copy_text(text, GOOD_NAME % save_path.get_basename())
	return ok


## The save dictionary for the current run, stamped with `now_unix`.
func build_save(now_unix: float) -> Dictionary:
	var main := Game.save_state() # The main run, even while a season's run is on screen.
	var data := main.to_dict()
	data["version"] = SAVE_VERSION
	data["last_seen_unix"] = now_unix
	data["ascension_bonus"] = AscensionRules.stat_pct(main.ascension.count, Data.balance) - IntMath.PERCENT
	data["env"] = EnvDirector.to_dict()
	data["settings"] = Game.settings_to_dict()
	return data


## Reads and parses the save, recovering from a good copy when the save itself cannot be
## read. Returns {} if there is no save or nothing could be loaded; `report` says which.
func load_save() -> Dictionary:
	report = {REPORT_HEALTH: Health.NONE}
	if not enabled:
		return {}
	if not FileAccess.file_exists(save_path):
		# No save. A write that was cut off between its two steps may have left a whole one.
		var left := _read(save_path + TEMP_SUFFIX)
		if left.is_empty():
			return {}
		report = {REPORT_HEALTH: Health.RECOVERED, REPORT_FROM: (save_path + TEMP_SUFFIX).get_file(), REPORT_KEPT: ""}
		return _migrated(left["data"], left["text"])
	var text := FileAccess.get_file_as_string(save_path)
	var parsed: Variant = _parse(text)
	if parsed is Dictionary and SaveMigrations.is_newer(parsed):
		report = {REPORT_HEALTH: Health.NEWER, REPORT_VERSION: SaveMigrations.version_of(parsed), REPORT_KEPT: save_path.get_file()}
		print("SaveService: the save is from a newer version of the game; it is left as it is.")
		return {}
	var problems := SaveCheck.problems(parsed)
	if problems.is_empty():
		report = {REPORT_HEALTH: Health.OK, REPORT_VERSION: SaveMigrations.version_of(parsed)}
		_copy_text(text, GOOD_NAME % save_path.get_basename())
		return _migrated(parsed, text)
	# Unreadable. Keep it exactly as it is under another name, then look for a copy that reads.
	var kept := _keep_corrupt(text)
	print("SaveService: the save could not be read (%s); kept as %s." % [problems[0], kept.get_file()])
	for path: String in _recovery_sources():
		var copy := _read(path)
		if copy.is_empty():
			continue
		report = {REPORT_HEALTH: Health.RECOVERED, REPORT_FROM: path.get_file(), REPORT_KEPT: kept.get_file(), REPORT_PROBLEMS: problems}
		return _migrated(copy["data"], copy["text"])
	report = {REPORT_HEALTH: Health.CORRUPT, REPORT_KEPT: kept.get_file(), REPORT_PROBLEMS: problems}
	return {}


## Moves a save this version cannot load (a newer version's) out of the way, keeping it, so a
## new run can be saved. Returns where it went ("" when there was nothing to move).
func set_aside_newer() -> String:
	if not enabled or not is_blocked():
		return ""
	var stem := save_path.get_basename()
	var stamp := int(Time.get_unix_time_from_system())
	var path := NEWER_NAME % [stem, int(report.get(REPORT_VERSION, 0)), stamp]
	while FileAccess.file_exists(path):
		stamp += 1
		path = NEWER_NAME % [stem, int(report.get(REPORT_VERSION, 0)), stamp]
	var dir := DirAccess.open(save_path.get_base_dir())
	if dir == null or dir.rename(save_path.get_file(), path.get_file()) != OK:
		return ""
	report = {REPORT_HEALTH: Health.NONE, REPORT_KEPT: path.get_file()}
	return path


## Copies an old save's exact text beside the save before it is migrated. Returns the backup's
## path ("" when it could not be written). The same text is never written twice, and a
## different save of the same old version gets its own time-stamped copy, so no earlier backup
## is ever overwritten.
func backup_before_migration(text: String, from_version: int) -> String:
	var stem := save_path.get_basename()
	var path := BACKUP_NAME % [stem, from_version]
	var stamp := int(Time.get_unix_time_from_system())
	while FileAccess.file_exists(path):
		if FileAccess.get_file_as_string(path) == text:
			return path
		path = BACKUP_NAME_STAMPED % [stem, from_version, stamp]
		stamp += 1
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(text)
	file.close()
	return path


## Where a version `from_version` save's first pre-migration backup goes.
func backup_path(from_version: int) -> String:
	return BACKUP_NAME % [save_path.get_basename(), from_version]


## The current run as one line of text (base64 JSON) for a manual backup; "" without a run.
func export_text() -> String:
	if Game.state == null:
		var data := load_save()
		return "" if data.is_empty() else Marshalls.utf8_to_base64(JSON.stringify(data))
	return Marshalls.utf8_to_base64(JSON.stringify(build_save(Time.get_unix_time_from_system())))


## Parses a backup line. Returns {} unless it is a save this version can load.
func import_text(text: String) -> Dictionary:
	var clean := text.strip_edges()
	if clean.is_empty() or clean.length() % 4 != 0 or not _is_base64(clean):
		return {}
	var json := JSON.new()
	if json.parse(Marshalls.base64_to_utf8(clean)) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	if SaveMigrations.is_newer(data) or not SaveCheck.is_loadable(data):
		return {}
	return data


static func _is_base64(text: String) -> bool:
	var regex := RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$")
	return regex.search(text) != null


## Writes `data` as the save (restoring a backup). The time away starts now, so a restored
## backup does not catch up the days since it was made.
func write_data(data: Dictionary) -> bool:
	if not enabled or is_blocked():
		return false
	var copy := data.duplicate(true)
	copy["last_seen_unix"] = Time.get_unix_time_from_system()
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(copy))
	file.close()
	return true


## Erases the save and the copies recovery would load in its place (the temp file and the last
## good copy), so an erased run stays erased. Pre-migration backups and files kept from a
## recovery are left. A newer version's save is not erased: it is moved aside and kept. Does
## nothing while saving is off (tests and dev runs).
func delete_save() -> void:
	if not enabled:
		return
	if is_blocked():
		set_aside_newer()
	for path: String in [save_path, save_path + TEMP_SUFFIX, GOOD_NAME % save_path.get_basename()]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	report = {REPORT_HEALTH: Health.NONE}


## A file as a loadable, current-or-older save: {"data", "text"}, or {} when it is missing,
## unreadable, damaged, or from a newer version.
func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = _parse(text)
	if not SaveCheck.is_loadable(parsed) or SaveMigrations.is_newer(parsed):
		return {}
	return {"data": parsed, "text": text}


## `text` as JSON, or null when it is not JSON. An unreadable save is something to recover
## from and tell the player about (report), not an engine error, so nothing is logged here.
static func _parse(text: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null


## `data` brought up to the current version, with the old text backed up first when it is older.
func _migrated(data: Dictionary, text: String) -> Dictionary:
	if not SaveMigrations.needs_migration(data):
		return data
	var from := SaveMigrations.version_of(data)
	if backup_before_migration(text, from).is_empty():
		push_warning("SaveService: could not back up the version %d save before migrating it." % from)
	return SaveMigrations.migrate(data)


## Copies an unreadable save's exact text to its own file. Returns the path ("" on failure).
## The same text is kept once.
func _keep_corrupt(text: String) -> String:
	var stem := save_path.get_basename()
	var stamp := int(Time.get_unix_time_from_system())
	var dir := DirAccess.open(save_path.get_base_dir())
	if dir != null:
		var prefix := "%s.corrupt." % stem.get_file()
		for file_name: String in dir.get_files():
			if file_name.begins_with(prefix) and FileAccess.get_file_as_string(save_path.get_base_dir().path_join(file_name)) == text:
				return save_path.get_base_dir().path_join(file_name)
	var path := CORRUPT_NAME % [stem, stamp]
	while FileAccess.file_exists(path):
		stamp += 1
		path = CORRUPT_NAME % [stem, stamp]
	return path if _copy_text(text, path) else ""


## Where a copy of the run may be, best first: the temp file of a write that was cut off, the
## last save that loaded cleanly, then the newest backup taken before a migration.
func _recovery_sources() -> PackedStringArray:
	var out := PackedStringArray([save_path + TEMP_SUFFIX, GOOD_NAME % save_path.get_basename()])
	var dir := DirAccess.open(save_path.get_base_dir())
	if dir == null:
		return out
	var stem := save_path.get_basename().get_file()
	var backups: Array[String] = []
	for file_name: String in dir.get_files():
		if file_name.begins_with(stem + ".v") and file_name.ends_with(".backup.json"):
			backups.append(file_name)
	backups.sort_custom(func(a: String, b: String) -> bool:
		return FileAccess.get_modified_time(save_path.get_base_dir().path_join(a)) > FileAccess.get_modified_time(save_path.get_base_dir().path_join(b)))
	for file_name: String in backups:
		out.append(save_path.get_base_dir().path_join(file_name))
	return out


## Writes `text` to `path` unless it already holds exactly that. Returns true when it does now.
func _copy_text(text: String, path: String) -> bool:
	if FileAccess.file_exists(path) and FileAccess.get_file_as_string(path) == text:
		return true
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	return true


func _process(delta: float) -> void:
	if not enabled or not Game.running:
		return
	_since_save += delta
	if _since_save >= Data.balance.autosave_s:
		save_now()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			if Game.running:
				save_now()
