extends Control
## Boot scene: hands off to the battle scene once autoloads are ready.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"


func _ready() -> void:
	if ResourceLoader.exists(BATTLE_SCENE):
		get_tree().change_scene_to_file.call_deferred(BATTLE_SCENE)
