class_name OfflineSummary
extends RefCounted
## Tallies sim events during offline catch-up or a blitz rush: kills, gold, drops by tier,
## stages cleared (battles won), wipes, and level-ups. Counts only; the sim already applied
## every effect.

var start_stage: int = 0
var end_stage: int = 0
var kills: int = 0
var gold: int = 0
var drops: int = 0
var drops_by_tier: Dictionary[int, int] = {}
var stages_cleared: int = 0
var wipes: int = 0
var level_ups: int = 0
var unlocks: int = 0


func add(ev: Dictionary) -> void:
	match ev[BattleEvent.KEY_KIND]:
		BattleEvent.KO:
			if BattleEvent.has_flag(ev, BattleEvent.FLAG_ENEMY):
				kills += 1
		BattleEvent.GOLD, BattleEvent.SELL:
			gold += int(ev[BattleEvent.KEY_VALUE])
		BattleEvent.DROP:
			drops += 1
			var tier: int = ev[BattleEvent.KEY_VALUE]
			drops_by_tier[tier] = drops_by_tier.get(tier, 0) + 1
		BattleEvent.VICTORY:
			stages_cleared += 1
		BattleEvent.WIPE:
			wipes += 1
		BattleEvent.LEVEL_UP:
			level_ups += 1
		BattleEvent.UNLOCK:
			unlocks += 1
		BattleEvent.STAGE:
			end_stage = ev[BattleEvent.KEY_VALUE]


func to_dict() -> Dictionary:
	var tiers := {}
	for tier: int in drops_by_tier:
		tiers[tier] = drops_by_tier[tier]
	return {
		"start_stage": start_stage, "end_stage": end_stage, "kills": kills, "gold": gold,
		"drops": drops, "drops_by_tier": tiers, "stages_cleared": stages_cleared,
		"wipes": wipes, "level_ups": level_ups, "unlocks": unlocks,
	}
