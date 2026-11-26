class_name AffixDef
extends Resource
## A bonus stat a gear piece can roll. Extension point for M3 and later.

@export var id: StringName = &""
@export var display_name: String = ""
@export var ability: AbilityBlock.Ability = AbilityBlock.Ability.STR
@export var per_item_level_x100: int = 0
