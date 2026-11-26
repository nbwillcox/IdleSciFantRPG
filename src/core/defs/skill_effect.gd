class_name SkillEffect
extends Resource
## One effect of a skill. Every number lives here in data; Battle and CombatantFactory read it.
##
## Active effects (used when the skill fires):
##   DAMAGE_ALL   hit every living foe at pct % of a basic attack
##   MULTI_HIT    hit `hits` random foes (repeats allowed) at pct % each
##   HEAL_LOWEST  heal the ally with the lowest HP share by pct % of the user's raw attack
## Passive effects (applied when the combatant is built for a battle):
##   MAX_HP_PCT     + pct % max HP
##   ATB_START_PCT  start each battle with the ATB gauge pct % full
##   DAMAGE_PCT     + pct % damage

enum Kind { DAMAGE_ALL, MULTI_HIT, HEAL_LOWEST, MAX_HP_PCT, ATB_START_PCT, DAMAGE_PCT }

@export var kind: Kind = Kind.DAMAGE_ALL
@export var pct: int = 0
@export var hits: int = 1 ## MULTI_HIT only.


func is_active_effect() -> bool:
	return kind in [Kind.DAMAGE_ALL, Kind.MULTI_HIT, Kind.HEAL_LOWEST]
