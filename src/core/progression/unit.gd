class_name Unit
extends RefCounted
## A recruited unit: which def, its level, XP toward the next level, and worn gear.
## Levels and gear persist until ascension.

var def_id: StringName = &""
var level: int = 0
var xp: int = 0
var gear: Array[GearItem] = [] ## One entry per DefEnums.GearSlot; null when empty.


func _init(unit_def_id: StringName, start_level: int) -> void:
	def_id = unit_def_id
	level = start_level
	gear.resize(DefEnums.GearSlot.size())


func to_dict() -> Dictionary:
	var worn: Array = []
	for item: GearItem in gear:
		worn.append(item.to_dict() if item != null else null)
	return {"def": String(def_id), "level": level, "xp": xp, "gear": worn}


static func from_dict(d: Dictionary) -> Unit:
	var unit := Unit.new(StringName(str(d["def"])), int(d["level"]))
	unit.xp = int(d["xp"])
	var worn: Array = d.get("gear", [])
	for slot: int in mini(worn.size(), unit.gear.size()):
		if worn[slot] is Dictionary:
			unit.gear[slot] = GearItem.from_dict(worn[slot])
	return unit
