class_name Combatant
extends RefCounted
## One fighter inside a Battle. Built from a Unit or an EnemyDef; discarded after the battle.
## id indexes the ATB snapshot: party ids are 0..party_size-1, enemy ids follow.

var id: int = 0
var side: DefEnums.Side = DefEnums.Side.PARTY
var slot: int = 0 ## Position on its own side of the field.
var def_id: StringName = &""
var is_boss: bool = false
var is_super: bool = false
var is_mythic: bool = false ## A mythic boss (MythicRules); also is_boss and is_super.
var level: int = 0
var max_hp: int = 0
var hp: int = 0
var shield: int = 0 ## Absorbs damage before HP; from SHIELD skills, lasts the battle.
var power: int = 0
var channel_mod: int = 0
var gear_power: int = 0 ## Weapon power from gear.
var damage_pct: int = IntMath.PERCENT ## Artifact effects raise this.
var reduction: int = 0
var dodge_pct: int = 0
var atb_fill: int = 0
var atb: int = 0
var turns: int = 0 ## Full gauges so far this battle.
var active_skill: SkillDef ## Fires on every active_skill.every_turns-th turn; null = basic attacks only.
var reactions: Array[SkillDef] = [] ## Reactive skills not yet fired this battle.
var relic_powers: Array[SkillDef] = [] ## Mythic relic powers (party); each fires on its own every_turns cadence, before the active.


func is_alive() -> bool:
	return hp > 0
