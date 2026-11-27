class_name SkillDef
extends Resource
## A unit or enemy skill. Passives shape the combatant when a battle starts. An active
## replaces the basic attack on every `every_turns`-th full ATB gauge. A reactive active
## (hp_below_pct > 0) fires once per battle, right after the user's HP first drops below
## that share. No randomness decides when any skill fires.
## The basic attack itself is a SkillDef with no effects.

@export var id: StringName = &""
@export var display_name: String = ""
@export var kind: DefEnums.SkillKind = DefEnums.SkillKind.ACTIVE
@export var channel: DefEnums.Channel = DefEnums.Channel.MELEE ## The channel this skill belongs to.
@export var every_turns: int = 0 ## Actives: fires on turns every_turns, 2 x every_turns, ...
@export var hp_below_pct: int = 0 ## Reactive actives: fires once when HP first drops below this %.
@export var effects: Array[SkillEffect] = []
@export_multiline var description: String = ""


func is_active() -> bool:
	return kind == DefEnums.SkillKind.ACTIVE and every_turns > 0 and hp_below_pct <= 0 and not effects.is_empty()


func is_reactive() -> bool:
	return kind == DefEnums.SkillKind.ACTIVE and hp_below_pct > 0 and not effects.is_empty()


## True when an effect heals (the skill waits for a hurt ally before firing).
func heals() -> bool:
	for effect: SkillEffect in effects:
		if effect.kind == SkillEffect.Kind.HEAL_LOWEST:
			return true
	return false
