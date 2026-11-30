class_name AscensionPlan
extends RefCounted
## What one ascension does to a run, in plain numbers (ARCHITECTURE.md section 8).
## AscensionRules.plan() works it out without changing anything; AscensionRules.apply() then
## carries out exactly this plan and nothing else. The confirmation shows these same figures,
## so what the player reads is what happens.

var allowed: bool = false ## Whether the run may ascend now (a unit at ascension_min_level).
var from_count: int = 0
var to_count: int = 0

# Gained.
var shards: int = 0 ## Rift Shards paid.
var shards_after: int = 0
var stat_pct_from: int = 0
var stat_pct_to: int = 0
var xp_pct_from: int = 0
var xp_pct_to: int = 0
var pressure_pct_from: int = 0 ## Rift Pressure: what enemy HP and attack are multiplied by, before and after.
var pressure_pct_to: int = 0
var sale_gold: int = 0 ## Gold from the bag pieces sold first (0 before artifact keeping).
var gold_after: int = 0

# Lost.
var units: int = 0
var highest_level: int = 0
var levels_lost: int = 0 ## Every unit's levels above the new start level, summed.
var start_level: int = 0
var stage_from: int = 0
var start_stage: int = 0
var worn_lost: PackedInt32Array = PackedInt32Array() ## Uids of worn pieces that are removed.
var bag_lost: PackedInt32Array = PackedInt32Array() ## Uids of bag pieces removed for nothing.
var bag_sold: PackedInt32Array = PackedInt32Array() ## Uids of bag pieces sold first.
var artifacts_lost: int = 0 ## Artifacts among the worn and bag pieces lost for nothing.
var artifacts_sold: int = 0
var protected_lost: int = 0 ## Protected pieces among those lost for nothing.
var protected_sold: int = 0

# Kept.
var keeps_artifacts: bool = false ## Whether worn artifacts stay on (from keep_artifacts_ascensions).
var worn_kept: PackedInt32Array = PackedInt32Array() ## Uids of worn pieces that stay: artifacts (when kept) and relics.
var bag_kept: PackedInt32Array = PackedInt32Array() ## Uids of bag pieces that stay: relics.
var gold_kept: int = 0
var upgrade_levels: int = 0
var perk_ranks: int = 0
var environments: int = 0
var doctrine: StringName = &""


func pieces_lost() -> int:
	return worn_lost.size() + bag_lost.size()


func stages_lost() -> int:
	return maxi(0, stage_from - start_stage)


## Everything the ascension does, as one string: two plans with the same signature do the same
## thing. A confirmation keeps the signature it showed and refuses to act on a different one.
## Gold on hand is left out (it rises with every kill and the ascension does not touch it);
## the gold the sale adds is in.
func signature() -> String:
	return "%d>%d|%d|%d|%d>%d|%d>%d|%d|L%d:%d|S%d:%d|w%s|b%s|s%s|k%s|K%s" % [from_count, to_count, int(allowed), shards,
		stat_pct_from, stat_pct_to, xp_pct_from, xp_pct_to, sale_gold, levels_lost, start_level, stage_from, start_stage,
		str(worn_lost), str(bag_lost), str(bag_sold), str(worn_kept), str(bag_kept)]
