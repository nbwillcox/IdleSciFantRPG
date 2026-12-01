class_name Blitz
extends RefCounted
## Blitz (ARCHITECTURE.md section 5). Once the run has ascended blitz_unlock_ascensions times,
## the player can send the squad rushing through every stage up to the next boss. The tick
## driver runs the rush at blitz_speed; the fights are the same battles, with the same rewards
## and RNG, as at any other speed, so only real time changes. The rush ends when the next
## stage is the boss (fought at the player's own speed), on a wipe (the usual knock-back
## follows), or when the player stops it. A rush is never saved.
##
## Auto blitz (from blitz_auto_ascensions ascensions, a saved run setting): the tick driver
## starts a rush by itself at the start of every battle where one can start, so the squad
## races from boss to boss.
##
## StageLoop owns the running Blitz and feeds every event of the rush to its tally.

enum Result {
	OK,
	LOCKED, ## Not enough ascensions yet.
	RUNNING, ## A rush is already on.
	BOSS_NEXT, ## The current or next battle is a boss: fight it first.
	WAIT, ## Never returned by the sim: the tick driver's boss fall, fanfare, or catch-up is on.
}
## Why a rush ended: the blitz_end event's src.
enum End { BOSS, WIPE, STOPPED }

var start_stage: int = 0
## The boss stage the rush stops in front of.
var target: int = 0
## Every event of the rush, counted (stages cleared, kills, gold, drops, level-ups).
var tally: OfflineSummary = OfflineSummary.new()


func _init(from_stage: int, boss_stage: int) -> void:
	start_stage = from_stage
	target = boss_stage
	tally.start_stage = from_stage
	tally.end_stage = from_stage


static func is_unlocked(state: GameState, b: BalanceConfig) -> bool:
	return state.lifetime_ascensions() >= b.blitz_unlock_ascensions


static func is_auto_unlocked(state: GameState, b: BalanceConfig) -> bool:
	return state.lifetime_ascensions() >= b.blitz_auto_ascensions


## The first boss stage at or after `stage`.
static func boss_ahead(stage: int, b: BalanceConfig) -> int:
	return (stage + b.boss_every - 1) / b.boss_every * b.boss_every


## Whether a rush can start now. `running` is the rush already on, if any.
static func check(state: GameState, b: BalanceConfig, running: Blitz) -> Result:
	if not is_unlocked(state, b):
		return Result.LOCKED
	if running != null:
		return Result.RUNNING
	if StageState.is_boss_stage(state.stage.stage, b):
		return Result.BOSS_NEXT
	return Result.OK


## Stages left before the boss, counting the one being fought.
func stages_left(stage: int) -> int:
	return maxi(0, target - stage)
