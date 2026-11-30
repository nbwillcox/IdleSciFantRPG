class_name RelicDef
extends GearDef
## A mythic relic: one of the three pieces a mythic boss drops. It is a gear base like any
## other (slot, main stat), never in the random drop table, and it never leaves the player:
## ascending keeps it, selling and the full-bag discard skip it, and it re-levels to the
## deepest stage ever reached. The wearer gains these percent bonuses on top of its stats
## and wields the mythic's power (one per mythic, however many of its pieces they wear).

@export var mythic_id: StringName = &"" ## The MythicDef that drops it.
@export var main_bonus_pct: int = 300 ## Main stat x this %, over a glowing piece of its level.
@export var affix_bonus_pct: int = 250 ## Every bonus stat x this %.
@export var hp_pct: int = 0 ## + max HP %.
@export var damage_pct: int = 0 ## + damage %.
@export var speed_pct: int = 0 ## + ATB fill %.
@export var dodge_pct: int = 0 ## + dodge chance (points).
@export var power: SkillDef ## The mythic's power, wielded in battle on its own cadence.
@export_multiline var flavor_text: String = ""
