class_name StageState
extends RefCounted
## The stage counter. A victory adds one; a wipe knocks back, never below stage_floor.

var stage: int = 0


func _init(start_stage: int) -> void:
	stage = start_stage


static func is_boss_stage(stage_number: int, b: BalanceConfig) -> bool:
	return stage_number % b.boss_every == 0


func on_victory() -> int:
	stage += 1
	return stage


func on_wipe(b: BalanceConfig) -> int:
	stage = maxi(b.stage_floor, stage - b.wipe_knockback)
	return stage
