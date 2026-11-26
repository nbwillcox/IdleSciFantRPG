class_name GearDef
extends Resource
## A gear base: slot and main stat. Item level equals the drop stage, and the main stat
## grows linearly with it: base_stat + stat_per_item_level_x100 x item_level / 100.

@export var id: StringName = &""
@export var display_name: String = ""
@export var slot: DefEnums.GearSlot = DefEnums.GearSlot.WEAPON
@export var main_stat: DefEnums.GearStat = DefEnums.GearStat.POWER
@export var main_ability: AbilityBlock.Ability = AbilityBlock.Ability.STR ## Used when main_stat is ABILITY.
@export var base_stat: int = 0
@export var stat_per_item_level_x100: int = 0
