class_name ExpeditionDef
extends Resource
## One place a reserve unit can be sent (ExpeditionRules). Written by tools/gen_expeditions.py.

@export var id: StringName = &""
@export var display_name: String = ""
@export var environment: StringName = &"" ## The EnvironmentDef it is set in; open once the save has unlocked that.
@export var minutes: int = 0 ## How long it takes, in minutes of active play.
@export var success_pct: int = 0 ## The chance of success before the unit's level and mastery.
@export var materials: PackedInt32Array = PackedInt32Array() ## A full haul, per Materials grade.
@export var supplies: int = 0 ## Consumables a success brings (drawn by drop weight).
@export var gold_kills: int = 0 ## Gold: this many kills' worth at the stage the run had reached.
@export var xp_victories: int = 0 ## XP for the unit: this many victories' worth at that stage.
@export_multiline var flavor_text: String = ""


func is_valid() -> bool:
	if id == &"" or display_name.is_empty() or environment == &"" or minutes <= 0 or success_pct < 0 or success_pct > 100:
		return false
	if materials.size() != Materials.GRADES or supplies < 0 or gold_kills < 0 or xp_victories < 0:
		return false
	for amount: int in materials:
		if amount < 0:
			return false
	return true
