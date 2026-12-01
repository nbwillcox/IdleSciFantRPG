class_name Materials
extends RefCounted
## Crafting materials (ARCHITECTURE.md section 21, change 84): three grades, held as counts in
## GameState.materials. Expeditions bring them home; the Forge spends them.

const GRADES: int = 3
const IDS: Array[StringName] = [&"scrap_plating", &"aether_coil", &"riftglass_shard"]
const NAMES: PackedStringArray = ["Scrap Plating", "Aether Coil", "Riftglass Shard"]


static func count(state: GameState, grade: int) -> int:
	return state.materials[grade] if grade >= 0 and grade < state.materials.size() else 0


## Adds `amount` of `grade` (nothing for a grade that does not exist or an amount below 1).
static func add(state: GameState, grade: int, amount: int) -> void:
	if grade < 0 or grade >= GRADES or amount <= 0:
		return
	if state.materials.size() < GRADES:
		state.materials.resize(GRADES)
	state.materials[grade] += amount


## Takes `amount` of `grade`. Returns false, changing nothing, when there is not enough.
static func spend(state: GameState, grade: int, amount: int) -> bool:
	if amount < 0 or count(state, grade) < amount:
		return false
	if amount > 0:
		state.materials[grade] -= amount
	return true


static func name_of(grade: int) -> String:
	return NAMES[grade] if grade >= 0 and grade < GRADES else ""
