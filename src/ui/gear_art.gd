class_name GearArt
extends RefCounted
## Painted art for gear bases (ARCHITECTURE.md section 18, "Gear art"): one 256 px PNG per gear
## base at res://assets/gear/<def id>.png, cut from the gear sheets in art/gear_sheets by
## tools/gear_icons/extract_gear_icons.py, which takes the sheet cell from
## tools/gear_icons/mapping.json. Art follows the base id alone: rarity, artifact status, names
## and item instances never choose it, so every piece of a base looks the same and a reloaded
## save shows exactly what it showed before. A base without art shows its line icon
## (GearSort.icon_file); debug builds mark it (ItemIcon) so a missing mapping is seen.

const DIR: String = "res://assets/gear/"

## Debug builds mark gear drawn without painted art. Exported release builds never do.
static var diagnostics: bool = OS.is_debug_build()
static var _cache: Dictionary[StringName, Texture2D] = {}


## Where a base's art lives (whether or not it exists yet).
static func path(def_id: StringName) -> String:
	return DIR + String(def_id) + ".png"


## The base's painted art, or null when it has none. Loaded once, then cached.
static func texture(def_id: StringName) -> Texture2D:
	if _cache.has(def_id):
		return _cache[def_id]
	var tex: Texture2D = null
	# Ids come from saves too: only plain identifiers name a file.
	if String(def_id).is_valid_ascii_identifier() and ResourceLoader.exists(path(def_id)):
		tex = load(path(def_id)) as Texture2D
	_cache[def_id] = tex
	return tex


static func has_art(def_id: StringName) -> bool:
	return texture(def_id) != null
