extends Node
## Versioned saves (ARCHITECTURE.md section 14): user://save.json, written to a temp file and
## then renamed. Autosaves every autosave_s and when the window loses focus or closes.
## Tests and dev runs set `enabled = false` so they never touch the player's save.

const SAVE_VERSION: int = 1
const TEMP_SUFFIX: String = ".tmp"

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
	if int(data.get("version", 0)) > SAVE_VERSION:
		push_warning("SaveService: save is from a newer version; starting fresh.")
		return {}
	return data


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
