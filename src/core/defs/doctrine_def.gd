class_name DoctrineDef
extends Resource
## A doctrine (ARCHITECTURE.md section 8, "Doctrines"): the one permanent choice a save makes.
## Its effects apply to every unit in the active squad in every battle from then on, on top of
## everything else. They are ArtifactEffectDef resources (the same kinds an artifact can carry,
## so the same rules and the same words), kept here and never rolled on gear.

@export var id: StringName = &""
@export var display_name: String = ""
@export var motto: String = "" ## One line on what kind of squad it makes.
@export var effects: Array[ArtifactEffectDef] = []
