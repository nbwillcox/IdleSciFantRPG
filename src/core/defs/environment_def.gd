class_name EnvironmentDef
extends Resource
## A background plate with a music family and a pick weight (ARCHITECTURE.md section 9).
## Unlocks once the best stage reaches unlock_stage; unlocks survive ascension.
## Until the art pass, views draw a placeholder from accent_token and skyline.

@export var id: StringName = &""
@export var display_name: String = ""
@export var music_family: StringName = &""
@export var weight: int = 0
@export var unlock_stage: int = 0
@export var plate: Texture2D
@export var accent_token: StringName = &"CYAN" ## Palette token for the placeholder.
@export var skyline: DefEnums.Skyline = DefEnums.Skyline.TOWERS
@export_multiline var flavor_text: String = ""
