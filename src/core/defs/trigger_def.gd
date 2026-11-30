class_name TriggerDef
extends Resource
## One combat trigger (ARCHITECTURE.md section 6, "Triggers"): when a hit by its owner lands
## (`when`), something more happens (`does`). Triggers are data: an artifact effect carries one
## (ArtifactEffectDef.trigger), and Battle runs whatever its fighters carry.
##
## A hit made by a trigger (a chain hit) is one trigger deeper than the hit that caused it, and
## Battle fires no trigger at trigger_depth_max (balance), so no set of triggers can feed
## itself without end. Bleed damage fires nothing at all.
##
##   CHAIN  the hit jumps to up to `count` other living enemies (never more than the balance's
##          chain_max_bounces), each taking `pct` % of the hit's damage. A chain hit cannot be
##          dodged and is never critical.
##   BLEED  the target gains `count` stacks of Bleed (bleed_max_stacks at most). Each stack
##          deals `pct` % of the hit's damage every bleed_interval_ticks for
##          bleed_duration_ticks; a new stack restarts the time.

enum When {
	HIT, ## Every hit that lands (not chain hits or Bleed unless the depth limit allows it).
	CRIT, ## Only critical hits.
}

enum Does { CHAIN, BLEED }

@export var when: When = When.HIT
@export var does: Does = Does.CHAIN
@export var pct: int = 0
@export var count: int = 1


func is_valid() -> bool:
	return pct > 0 and count >= 1
