class_name SkillDef
extends Resource
## A battle action. v0.1 has the basic attack only, so effects stays empty.
## Extension point: later skills add effect resources here and Battle reads them.

@export var id: StringName = &""
@export var display_name: String = ""
@export var effects: Array[Resource] = []
