class_name Catalog
extends Resource
## Index of every definition, so loading never depends on directory listing in exports.

@export var units: Array[UnitDef] = []
@export var enemies: Array[EnemyDef] = []
@export var basic_attack: SkillDef
@export var gear: Array[GearDef] = []
@export var rarities: Array[RarityDef] = [] ## Ordered by tier, common first.
@export var environments: Array[EnvironmentDef] = []
@export var ascension_lore: PackedStringArray = PackedStringArray() ## Line n-1 shows before ascension n; the last repeats.


func rarity(tier: int) -> RarityDef:
	for def: RarityDef in rarities:
		if def.tier == tier:
			return def
	return rarities[0]


func common_tier() -> int:
	return rarities[0].tier


func find_gear(id: StringName) -> GearDef:
	for def: GearDef in gear:
		if def.id == id:
			return def
	return null


func find_unit(id: StringName) -> UnitDef:
	for def: UnitDef in units:
		if def.id == id:
			return def
	return null


func find_enemy(id: StringName) -> EnemyDef:
	for def: EnemyDef in enemies:
		if def.id == id:
			return def
	return null


func regular_enemies() -> Array[EnemyDef]:
	return _enemies_where_boss(false)


func boss_enemies() -> Array[EnemyDef]:
	return _enemies_where_boss(true)


func _enemies_where_boss(boss: bool) -> Array[EnemyDef]:
	var out: Array[EnemyDef] = []
	for def: EnemyDef in enemies:
		if def.is_boss == boss:
			out.append(def)
	return out


## Returns a list of problems; empty means the catalog is usable.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if units.is_empty():
		problems.append("no units")
	if regular_enemies().is_empty():
		problems.append("no regular enemies")
	if boss_enemies().is_empty():
		problems.append("no boss enemies")
	if gear.is_empty():
		problems.append("no gear")
	if rarities.is_empty():
		problems.append("no rarities")
	for i: int in range(1, rarities.size()):
		if rarities[i].tier <= rarities[i - 1].tier:
			problems.append("rarities must be ordered by tier")
	for def: UnitDef in units:
		if def.abilities == null:
			problems.append("unit %s has no abilities" % def.id)
	for def: EnemyDef in enemies:
		if def.abilities == null:
			problems.append("enemy %s has no abilities" % def.id)
	return problems
