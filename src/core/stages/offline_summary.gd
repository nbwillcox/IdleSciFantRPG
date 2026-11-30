class_name OfflineSummary
extends RefCounted
## Tallies sim events during offline catch-up or a blitz rush: kills, gold, drops by tier,
## stages cleared (battles won), wipes, and level-ups, and the events worth telling the player
## about on return: bosses beaten (and at which stages), artifacts found (and which), mythic
## kills, pieces auto-equip put on, pieces sold, and pieces a full bag threw away. Counts only;
## the sim already applied every effect.

## How many boss stages and artifact finds are kept by name; the counts are always whole.
## A boss stage is listed once however often its boss fell there (a squad knocked back past a
## boss beats it again on the way up).
const LISTED_MAX: int = 6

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
var boss_wins: int = 0 ## Boss battles won (super and mythic ones included).
var super_wins: int = 0
var mythic_wins: int = 0
var boss_stages: PackedInt32Array = PackedInt32Array() ## The first LISTED_MAX different stages a boss fell at.
var boss_stage_count: int = 0 ## How many different stages a boss fell at.
var artifacts: int = 0
## The first LISTED_MAX artifacts found: {"def": gear base id, "tier": tier, "effect": effect id}.
var artifact_finds: Array[Dictionary] = []
var equips: int = 0 ## Pieces auto-equip put on.
var sold: int = 0 ## Pieces sold (auto-sell).
var sold_gold: int = 0
var discarded: int = 0 ## Pieces a full bag threw away.

var _boss_stage_seen: Dictionary[int, bool] = {}


func add(ev: Dictionary) -> void:
	match ev[BattleEvent.KEY_KIND]:
		BattleEvent.KO:
			if BattleEvent.has_flag(ev, BattleEvent.FLAG_ENEMY):
				kills += 1
		BattleEvent.GOLD:
			gold += int(ev[BattleEvent.KEY_VALUE])
		BattleEvent.SELL:
			gold += int(ev[BattleEvent.KEY_VALUE])
			sold += int(ev[BattleEvent.KEY_SRC])
			sold_gold += int(ev[BattleEvent.KEY_VALUE])
		BattleEvent.DROP:
			drops += 1
			var tier: int = ev[BattleEvent.KEY_VALUE]
			drops_by_tier[tier] = drops_by_tier.get(tier, 0) + 1
			if BattleEvent.has_flag(ev, BattleEvent.FLAG_ARTIFACT):
				artifacts += 1
				if artifact_finds.size() < LISTED_MAX:
					var piece: Variant = ev.get(BattleEvent.KEY_ITEM)
					artifact_finds.append({"def": String(ev.get(BattleEvent.KEY_DEF, &"")), "tier": tier,
						"effect": str((piece as Dictionary).get("effect", "")) if piece is Dictionary else ""})
		BattleEvent.DISCARD:
			discarded += 1
		BattleEvent.EQUIP:
			equips += 1
		BattleEvent.VICTORY:
			stages_cleared += 1
			if BattleEvent.has_flag(ev, BattleEvent.FLAG_BOSS):
				boss_wins += 1
				super_wins += int(BattleEvent.has_flag(ev, BattleEvent.FLAG_SUPER))
				mythic_wins += int(BattleEvent.has_flag(ev, BattleEvent.FLAG_MYTHIC))
				var boss_stage := int(ev[BattleEvent.KEY_VALUE])
				if not _boss_stage_seen.has(boss_stage):
					_boss_stage_seen[boss_stage] = true
					boss_stage_count += 1
					if boss_stages.size() < LISTED_MAX:
						boss_stages.append(boss_stage)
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
		"boss_wins": boss_wins, "super_wins": super_wins, "mythic_wins": mythic_wins, "boss_stages": Array(boss_stages), "boss_stage_count": boss_stage_count,
		"artifacts": artifacts, "artifact_finds": artifact_finds.duplicate(true),
		"equips": equips, "sold": sold, "sold_gold": sold_gold, "discarded": discarded,
	}
