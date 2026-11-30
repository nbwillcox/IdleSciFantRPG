extends Node
## Versioned saves (ARCHITECTURE.md section 14): user://save.json, written to a temp file and
## then renamed. Autosaves every autosave_s and when the window loses focus or closes.
## Tests and dev runs set `enabled = false` so they never touch the player's save.
##
## A save from an older version is migrated in memory when it loads (SaveMigrations). Before
## that, the old file's exact text is copied beside it (save.v1.backup.json), so the run as the
## older build left it can always be had back; the migrated run replaces save.json only at the
## next ordinary save.

const SAVE_VERSION: int = SaveMigrations.CURRENT
const TEMP_SUFFIX: String = ".tmp"
## A pre-migration backup: <save name>.v<old version>.backup.json beside the save.
const BACKUP_NAME: String = "%s.v%d.backup.json"
## A second, different save of the same old version keeps its own copy, stamped with the time.
const BACKUP_NAME_STAMPED: String = "%s.v%d.%d.backup.json"

var save_path: String = "user://save.json"
var enabled: bool = true

var _since_save: float = 0.0


func has_save() -> bool:
	return enabled and FileAccess.file_exists(save_path)


## Writes the current run. Returns true on success.
func save_now() -> bool:
	if not enabled or Game.state == null:
		return false
	var data := build_save(Time.get_unix_time_from_system())
	var temp_path := save_path + TEMP_SUFFIX
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_warning("SaveService: cannot write %s (%s)" % [temp_path, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	var dir := DirAccess.open(save_path.get_base_dir())
	if dir == null:
		return false
	var target := save_path.get_file()
	if dir.file_exists(target):
		dir.remove(target)
	var ok := dir.rename(temp_path.get_file(), target) == OK
	_since_save = 0.0
	return ok


## The save dictionary for the current run, stamped with `now_unix`.
func build_save(now_unix: float) -> Dictionary:
	var data := Game.state.to_dict()
	data["version"] = SAVE_VERSION
	data["last_seen_unix"] = now_unix
	data["ascension_bonus"] = AscensionRules.stat_pct(Game.state.ascension.count, Data.balance) - IntMath.PERCENT
	data["env"] = EnvDirector.to_dict()
	data["settings"] = Game.settings_to_dict()
	return data


## Reads and parses the save. Returns {} if there is none or it cannot be used.
func load_save() -> Dictionary:
	if not has_save():
		return {}
	var text := FileAccess.get_file_as_string(save_path)
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_warning("SaveService: save is unreadable; starting fresh.")
		return {}
	var data: Dictionary = parsed
	if SaveMigrations.is_newer(data):
		push_warning("SaveService: save is from a newer version; starting fresh.")
		return {}
	if SaveMigrations.needs_migration(data):
		var from := SaveMigrations.version_of(data)
		if backup_before_migration(text, from).is_empty():
			push_warning("SaveService: could not back up the version %d save before migrating it." % from)
		data = SaveMigrations.migrate(data)
	return data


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
	for key: String in ["seed", "stage", "gold", "roster", "party"]:
		if not data.has(key):
			return {}
	if SaveMigrations.is_newer(data) or (data["roster"] as Array).is_empty():
		return {}
	return data


static func _is_base64(text: String) -> bool:
	var regex := RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$")
	return regex.search(text) != null


## Writes `data` as the save (restoring a backup). The time away starts now, so a restored
## backup does not catch up the days since it was made.
func write_data(data: Dictionary) -> bool:
	if not enabled:
		return false
	var copy := data.duplicate(true)
	copy["last_seen_unix"] = Time.get_unix_time_from_system()
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(copy))
	file.close()
	return true


## Erases the save file. Does nothing while saving is off (tests and dev runs).
func delete_save() -> void:
	if enabled and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))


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
