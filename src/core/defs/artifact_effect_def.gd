class_name ArtifactEffectDef
extends Resource
## One artifact effect (data/artifact_effects, listed in the catalog). An artifact rolls one
## when it drops and keeps it for good. Every kind hooks a stat or a battle rule the game
## already has; the number lives here. The same sentence (Artifacts.effect_text) describes an
## effect wherever it is shown.
##
## What each kind does, with `amount`:
##   DAMAGE_PCT        the wearer deals + amount % damage
##   MAX_HP_PCT        + amount % max HP
##   SPEED_PCT         the turn gauge fills + amount % faster
##   DODGE             + amount points of dodge chance
##   START_SHIELD_PCT  starts each battle behind a shield worth amount % of max HP
##   START_ATB_PCT     starts each battle with the turn gauge amount % fuller
##   GOLD_PCT          + amount % gold per kill while the wearer is in the active squad
##   XP_PCT            + amount % victory XP while the wearer is in the active squad
##   CRIT_CHANCE       + amount points of critical chance (a critical hit deals crit_damage_pct)
##   CRIT_DAMAGE       critical hits deal + amount % more
##   TRIGGER           `trigger` fires on the wearer's hits (TriggerDef); amount repeats its pct
##
## Build directions (section 6): CRIT_CHANCE, CRIT_DAMAGE, and a chain trigger make the
## critical build; Bleed triggers make the damage-over-time build. `crit_pct` lets an effect
## that needs critical hits bring some critical chance of its own, so no artifact is dead
## weight when worn alone.

enum Kind { DAMAGE_PCT, MAX_HP_PCT, SPEED_PCT, DODGE, START_SHIELD_PCT, START_ATB_PCT, GOLD_PCT, XP_PCT, CRIT_CHANCE, CRIT_DAMAGE, TRIGGER }

@export var id: StringName = &""
@export var display_name: String = ""
@export var kind: Kind = Kind.DAMAGE_PCT
@export var amount: int = 0
@export var weight: int = 1 ## How often it is rolled, against the other effects' weights (0 = never rolled).
@export var crit_pct: int = 0 ## Critical chance this effect adds on top of what its kind does.
@export var trigger: TriggerDef ## What a TRIGGER effect does (null for every other kind).
