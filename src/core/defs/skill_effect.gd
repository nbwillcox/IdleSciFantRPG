class_name SkillEffect
extends Resource
## One effect of a skill. Every number lives here in data; Battle and CombatantFactory read it.
##
## Active effects (used when the skill fires):
##   DAMAGE_ALL   hit every living foe at pct % of a basic attack
##   MULTI_HIT    hit `hits` random foes (repeats allowed) at pct % each
##   HEAL_LOWEST  heal the ally with the lowest HP share by pct % of the user's raw attack
##   SELF_DAMAGE_PCT  the user deals + pct % damage for the rest of the battle (enrage)
##   SUMMON       call `hits` copies of the enemy `summon` into free enemy slots
##   SHIELD       the user gains a shield of pct % of its max HP; hits drain it before HP
##   ATB_DRAIN    every living foe loses pct % of a full ATB gauge (never below empty)
##   SHRED        every living foe loses pct % of its damage reduction for the rest of the battle
##   HEAL_ALL     heal every living ally by pct % of the user's raw attack
##   ATB_GAIN     every living ally gains pct % of a full ATB gauge (never past full)
## Passive effects (applied when the combatant is built for a battle):
##   MAX_HP_PCT     + pct % max HP
##   ATB_START_PCT  start each battle with the ATB gauge pct % full
##   DAMAGE_PCT     + pct % damage
##   CRIT_PCT       + pct critical chance (points, capped at 100)
##   SPEED_PCT      the turn gauge fills pct % faster
##   START_SHIELD_PCT  start each battle behind a shield of pct % of max HP

enum Kind { DAMAGE_ALL, MULTI_HIT, HEAL_LOWEST, MAX_HP_PCT, ATB_START_PCT, DAMAGE_PCT, SELF_DAMAGE_PCT, SUMMON, SHIELD, ATB_DRAIN, SHRED, HEAL_ALL, ATB_GAIN, CRIT_PCT, SPEED_PCT, START_SHIELD_PCT }

@export var kind: Kind = Kind.DAMAGE_ALL
@export var pct: int = 0
@export var hits: int = 1 ## MULTI_HIT: hits. SUMMON: how many to call.
@export var summon: StringName = &"" ## SUMMON only: the EnemyDef id to call.


func is_active_effect() -> bool:
	return kind in [Kind.DAMAGE_ALL, Kind.MULTI_HIT, Kind.HEAL_LOWEST, Kind.SELF_DAMAGE_PCT, Kind.SUMMON, Kind.SHIELD, Kind.ATB_DRAIN, Kind.SHRED, Kind.HEAL_ALL, Kind.ATB_GAIN]
