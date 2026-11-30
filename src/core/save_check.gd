class_name SaveCheck
extends RefCounted
## Whether a parsed save can be loaded (ARCHITECTURE.md section 14, "Recovery"). It checks what
## GameState.from_dict reads without a default, and the shape of everything it walks into, so a
## cut-off, hand-edited, or damaged file is turned away before it can break a load. Pure: it
## reads the dictionary and changes nothing. Version checks are SaveMigrations'.

const NUMBERS: PackedStringArray = ["seed", "stage", "gold"]
const PIECE_NUMBERS: PackedStringArray = ["uid", "slot", "main_stat", "main_ability", "tier", "ilvl", "main"]
const DICTIONARIES: PackedStringArray = ["upgrades", "perks", "records", "rng_states", "settings", "journal", "achievements", "env"]
const LISTS: PackedStringArray = ["unlocked_envs", "hints_seen"]


static func is_loadable(data: Variant) -> bool:
	return problems(data).is_empty()


## What is wrong with `data` as a save, one line each (empty when it can be loaded).
static func problems(data: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if not data is Dictionary:
		out.append("the save is not a record")
		return out
	var save: Dictionary = data
	for key: String in NUMBERS:
		if not _is_number(save.get(key)):
			out.append("%s is missing or not a number" % key)
	var roster: Variant = save.get("roster")
	if not roster is Array or (roster as Array).is_empty():
		out.append("the roster is missing or empty")
		return out
	for index: int in (roster as Array).size():
		var unit: Variant = (roster as Array)[index]
		if not unit is Dictionary or not (unit as Dictionary).get("def") is String \
				or not _is_number((unit as Dictionary).get("level")) or not _is_number((unit as Dictionary).get("xp")):
			out.append("roster unit %d is damaged" % index)
			continue
		var worn: Variant = (unit as Dictionary).get("gear", [])
		if not worn is Array:
			out.append("roster unit %d's gear is damaged" % index)
			continue
		for piece: Variant in worn:
			if piece != null and not _is_piece(piece):
				out.append("a piece worn by roster unit %d is damaged" % index)
	var party: Variant = save.get("party")
	if not party is Array:
		out.append("the party is missing")
	else:
		for slot: Variant in party:
			if not _is_number(slot) or int(slot) < 0 or int(slot) >= (roster as Array).size():
				out.append("the party names a unit the roster does not have")
				break
	var bag: Variant = save.get("gear", [])
	if not bag is Array:
		out.append("the bag is damaged")
	else:
		for piece: Variant in bag:
			if not _is_piece(piece):
				out.append("a bag piece is damaged")
				break
	for key: String in DICTIONARIES:
		if save.has(key) and not save[key] is Dictionary:
			out.append("%s is damaged" % key)
	for key: String in LISTS:
		if save.has(key) and not save[key] is Array:
			out.append("%s is damaged" % key)
	return out


static func _is_number(value: Variant) -> bool:
	return (value is int or value is float) and not (value is float and (is_nan(value) or is_inf(value)))


static func _is_piece(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var piece: Dictionary = value
	for key: String in PIECE_NUMBERS:
		if not _is_number(piece.get(key)):
			return false
	if not piece.get("def") is String or not piece.get("special") is bool:
		return false
	var abilities: Variant = piece.get("affix_abilities")
	var values: Variant = piece.get("affix_values")
	if not abilities is Array or not values is Array or (abilities as Array).size() != (values as Array).size():
		return false
	for entry: Variant in (abilities as Array) + (values as Array):
		if not _is_number(entry):
			return false
	return true
