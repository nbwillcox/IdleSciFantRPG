class_name StageState
extends RefCounted
## The stage counter. A victory adds one; a wipe knocks back, never below stage_floor.
## After a wipe the party regroups: the next regroup_victories wins repeat the knocked-back
## stage instead of pushing straight back into the wall. A beaten boss is never repeated:
## if the knock-back lands on a boss stage, the win advances and the regroup carries on at
## the next stage.

var stage: int = 0
var regroup_left: int = 0


func _init(start_stage: int) -> void:
	stage = start_stage


static func is_boss_stage(stage_number: int, b: BalanceConfig) -> bool:
	return stage_number % b.boss_every == 0


func on_victory(b: BalanceConfig) -> int:
	if regroup_left > 0 and not is_boss_stage(stage, b):
		regroup_left -= 1
	else:
		stage += 1
	return stage


func on_wipe(b: BalanceConfig) -> int:
	stage = maxi(b.stage_floor, stage - b.wipe_knockback)
	regroup_left = b.regroup_victories
	return stage


func is_regrouping() -> bool:
	return regroup_left > 0
