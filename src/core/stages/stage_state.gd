class_name StageState
extends RefCounted
## The stage counter. A victory adds one; a wipe knocks back, never below stage_floor.
## After a wipe the party regroups: it fights the knocked-back stage regroup_victories times
## (the top bar counts them, REGROUP 1/3), then the last of those wins pushes on. A beaten
## boss is never repeated: if the knock-back lands on a boss stage, the win advances and the
## regroup carries on at the next stage.

var stage: int = 0
## Regroup wins still owed at this stage; the battle being fought is one of them.
var regroup_left: int = 0
## Wipes on a boss battle since a boss was last beaten: 0 means the next boss win is a first try.
var boss_wipes: int = 0


func _init(start_stage: int) -> void:
	stage = start_stage


## The party fled a normal wave: one stage back, never below the floor. Not a wipe: no
## regroup is owed for it.
func on_flee(b: BalanceConfig) -> int:
	stage = maxi(b.stage_floor, stage - 1)
	return stage


static func is_boss_stage(stage_number: int, b: BalanceConfig) -> bool:
	return stage_number % b.boss_every == 0


## A super stage (every super_boss_every): a super boss guards it, when the catalog has one.
static func is_super_stage(stage_number: int, b: BalanceConfig) -> bool:
	return b.super_boss_every > 0 and stage_number % b.super_boss_every == 0


func on_victory(b: BalanceConfig) -> int:
	if regroup_left > 0 and not is_boss_stage(stage, b):
		regroup_left -= 1
		if regroup_left > 0:
			return stage
	stage += 1
	return stage


func on_wipe(b: BalanceConfig) -> int:
	stage = maxi(b.stage_floor, stage - b.wipe_knockback)
	regroup_left = b.regroup_victories
	return stage


func is_regrouping() -> bool:
	return regroup_left > 0


## Which regroup fight the current stage battle is (1 to regroup_victories), or 0 when the
## party is not regrouping.
func regroup_round(b: BalanceConfig) -> int:
	if regroup_left <= 0:
		return 0
	return b.regroup_victories - regroup_left + 1


## Saves from builds with a longer regroup may owe more wins than regroup_victories now allows.
func fit_regroup(b: BalanceConfig) -> void:
	regroup_left = clampi(regroup_left, 0, b.regroup_victories)
