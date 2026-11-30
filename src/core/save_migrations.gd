class_name SaveMigrations
extends RefCounted
## Save format history (ARCHITECTURE.md section 14). A save carries "version"; migrate() brings
## an older dictionary up to CURRENT one step at a time, giving every field a newer build reads
## the value an older run should have. A step only adds or adjusts fields: it never drops
## gear, levels, gold, recruits, artifacts, or environments. Pure data: SaveService writes the
## backup copy of the old file before it calls this.
##
## Version history:
## 1  The 1.0 format.
## 2  Speeds unlock by ascending (SpeedRules). Every run starts at the default speed: the stored
##    speed is set to the first option, and from here on a load holds it to what is unlocked.

const CURRENT: int = 2
## The oldest format: a save with no version field is read as this.
const OLDEST: int = 1


## The version a save dictionary was written by.
static func version_of(data: Dictionary) -> int:
	return maxi(OLDEST, int(data.get("version", OLDEST)))


static func needs_migration(data: Dictionary) -> bool:
	return version_of(data) < CURRENT


## True for a save written by a newer build than this one: it must not be loaded or overwritten.
static func is_newer(data: Dictionary) -> bool:
	return version_of(data) > CURRENT


## A copy of `data` brought up to CURRENT. A current save comes back as an equal copy.
static func migrate(data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	var version := version_of(out)
	while version < CURRENT:
		match version:
			1:
				_to_2(out)
		version += 1
		out["version"] = version
	return out


## 1 -> 2: the run starts at the default speed (the first of speed_options).
static func _to_2(data: Dictionary) -> void:
	var settings: Dictionary = data.get("settings", {}) if data.get("settings") is Dictionary else {}
	settings["speed_index"] = 0
	data["settings"] = settings
