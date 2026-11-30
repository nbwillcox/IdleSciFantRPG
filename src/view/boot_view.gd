extends Control
## Boot scene: hands off to the title screen once autoloads are ready. Dev run arguments
## (--party, --stage, ...) skip straight to a battle for visual checks. A launch SaveService
## refused (a --save= outside user://probe_) is quitting: it opens nothing.

const TITLE_SCENE: String = "res://src/scenes/title.tscn"
const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"


func _ready() -> void:
	if not SaveService.refusal.is_empty():
		return
	var target := BATTLE_SCENE if Game.has_dev_run_args() or not Game.dev_arg("--open=").is_empty() else TITLE_SCENE
	get_tree().change_scene_to_file.call_deferred(target)
