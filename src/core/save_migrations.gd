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
## 3  One-time hints (Guide): "hints_seen" lists the hints a run has been shown. An older run
##    is taken to have seen every hint whose moment is already behind it (it has gear,
##    upgrades, hires, wipes, a boss, an ascension), so it is not taught what it knows. The
##    speed hint stays unseen: it tells such a run, once, that speeds now unlock by ascending.

const CURRENT: int = 3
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
			2:
				_to_3(out)
		version += 1
		out["version"] = version
	return out


## 1 -> 2: the run starts at the default speed (the first of speed_options).
static func _to_2(data: Dictionary) -> void:
	var settings: Dictionary = data.get("settings", {}) if data.get("settings") is Dictionary else {}
	settings["speed_index"] = 0
	data["settings"] = settings


## 2 -> 3: the hints an older run no longer needs are marked as seen.
static func _to_3(data: Dictionary) -> void:
	if data.has("hints_seen"):
		return
	var records: Dictionary = data.get("records", {}) if data.get("records") is Dictionary else {}
	var roster: Array = data.get("roster", []) if data.get("roster") is Array else []
	var seen: Array = []
	var geared: bool = not (data.get("gear", []) as Array).is_empty() or int(records.get("drops", 0)) > 0
	for unit: Variant in roster:
		if unit is Dictionary:
			for piece: Variant in (unit as Dictionary).get("gear", []):
				geared = geared or piece is Dictionary
	if geared:
		seen.append(String(Guide.HINT_GEAR))
	var upgrades: Dictionary = data.get("upgrades", {}) if data.get("upgrades") is Dictionary else {}
	for id: Variant in upgrades:
		if int(upgrades[id]) > 0 and not seen.has(String(Guide.HINT_UPGRADE)):
			seen.append(String(Guide.HINT_UPGRADE))
	if roster.size() > 1 or int(data.get("hires", 0)) > 0:
		seen.append(String(Guide.HINT_RECRUIT))
	var ascended: bool = int(data.get("ascensions", 0)) > 0
	var best_stage: int = maxi(int(data.get("best_stage", 0)), int(data.get("stage", 0)))
	if ascended or int(records.get("wipes", 0)) > 0:
		seen.append(String(Guide.HINT_WIPE))
	if ascended or int(records.get("bosses", 0)) > 0 or best_stage >= 10:
		seen.append(String(Guide.HINT_BOSS))
	if ascended:
		seen.append(String(Guide.HINT_ASCEND))
		var perks: Dictionary = data.get("perks", {}) if data.get("perks") is Dictionary else {}
		for id: Variant in perks:
			if int(perks[id]) > 0 and not seen.has(String(Guide.HINT_SHARDS)):
				seen.append(String(Guide.HINT_SHARDS))
	seen.sort()
	data["hints_seen"] = seen
