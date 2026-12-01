class_name TranscendPlan
extends RefCounted
## What one transcendence does to a save, in plain numbers (ARCHITECTURE.md section 21, change
## 79). TranscendRules.plan() works it out without changing anything; TranscendRules.apply()
## then carries out exactly this plan and nothing else. The confirmation shows these same
## figures, so what the player reads is what happens.

var allowed: bool = false ## Whether the save may transcend now (transcend_min_ascensions).
var from_count: int = 0 ## Transcendences so far.
var to_count: int = 0

# Gained.
var fragments: int = 0 ## Star Fragments paid.
var fragments_after: int = 0
var best_stage: int = 0 ## The deepest stage since the last transcendence (part of the pay).
var sale_gold: int = 0 ## Gold for the gear that is sold.
var gold_after: int = 0

# Lost.
var ascensions_spent: int = 0 ## The ascension count, which goes back to none.
var banked_after: int = 0 ## Ascensions spent by every transcendence, this one included (unlocks read it).
var stat_pct_from: int = 0 ## The ascension bonus on every stat, before and after.
var stat_pct_to: int = 0
var xp_pct_from: int = 0
var xp_pct_to: int = 0
var shards_lost: int = 0
var perk_ranks_lost: int = 0
var units: int = 0
var highest_level: int = 0
var levels_lost: int = 0 ## Every unit's levels above the start level, summed.
var start_level: int = 0
var stage_from: int = 0
var start_stage: int = 0
var sold: PackedInt32Array = PackedInt32Array() ## Uids of every worn and bag piece sold: all but relics.
var artifacts_sold: int = 0
var protected_sold: int = 0

# Changed for good.
var pressure_pct_from: int = 0 ## Rift Pressure now, and at the start of the next run.
var pressure_pct_to: int = 0

# Kept.
var kept: PackedInt32Array = PackedInt32Array() ## Uids of the relics, worn or in the bag.
var upgrade_levels: int = 0
var environments: int = 0
var doctrine: StringName = &""
var void_cores: int = 0
var nodes: int = 0 ## Constellation nodes owned.


func stages_lost() -> int:
	return maxi(0, stage_from - start_stage)


## Everything the transcendence does, as one string: two plans with the same signature do the
## same thing. A confirmation keeps the signature it showed and refuses to act on a different
## one. Gold on hand is left out (every kill changes it); the gold the sale adds is in.
func signature() -> String:
	return "T%d>%d|%d|F%d|A%d>%d|%d>%d|%d>%d|S%d|P%d|L%d:%d|G%d:%d|%d|R%d>%d|s%s|k%s" % [from_count, to_count, int(allowed), fragments,
		ascensions_spent, banked_after, stat_pct_from, stat_pct_to, xp_pct_from, xp_pct_to, shards_lost, perk_ranks_lost,
		levels_lost, start_level, stage_from, start_stage, sale_gold, pressure_pct_from, pressure_pct_to, str(sold), str(kept)]
