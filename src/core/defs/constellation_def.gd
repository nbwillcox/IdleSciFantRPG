class_name ConstellationDef
extends Resource
## Every star of the Constellation, five realms of them (StarNodeDef.Realm). One file,
## data/constellation.tres, written by tools/gen_constellation.py.

@export var nodes: Array[StarNodeDef] = []


func find(id: StringName) -> StarNodeDef:
	for def: StarNodeDef in nodes:
		if def.id == id:
			return def
	return null


func of_realm(realm: StarNodeDef.Realm) -> Array[StarNodeDef]:
	var out: Array[StarNodeDef] = []
	for def: StarNodeDef in nodes:
		if def.realm == realm:
			out.append(def)
	return out


## What is wrong with the data, one line each (empty: nothing).
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	var seen := {}
	for def: StarNodeDef in nodes:
		if def.id == &"" or seen.has(def.id):
			out.append("star id missing or repeated: '%s'" % def.id)
		seen[def.id] = true
		if def.display_name.is_empty() or def.cost < 1 or def.amount < 1:
			out.append("star %s needs a name, a cost and an amount" % def.id)
		if def.at.x < 0.0 or def.at.x > 1.0 or def.at.y < 0.0 or def.at.y > 1.0:
			out.append("star %s is off its map" % def.id)
	for realm: int in StarNodeDef.Realm.size():
		var roots := 0
		for def: StarNodeDef in of_realm(realm):
			if def.requires == &"":
				roots += 1
				continue
			var parent := find(def.requires)
			if parent == null or parent.realm != def.realm or parent == def:
				out.append("star %s hangs from nothing in its own constellation" % def.id)
		if roots != 1:
			out.append("constellation %d needs exactly one first star" % realm)
	return out
