class_name Combatant
extends RefCounted
## One fighter inside a Battle. Built from a Unit or an EnemyDef; discarded after the battle.
## id indexes the ATB snapshot: party ids are 0..party_size-1, enemy ids follow, and a fifth
## party fighter (the Fifth Seat) comes after those (CombatantFactory.party_id).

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
var crit_pct: int = 0 ## Chance (0..100) that a hit that lands is critical. 0 for everyone without an effect that gives it.
var crit_damage_pct: int = IntMath.PERCENT ## What a critical hit deals, as a percent of the hit.
var triggers: Array[TriggerDef] = [] ## What this fighter's hits set off (artifact effects).
## Bleed on this fighter (TriggerDef.Does.BLEED): stacks, damage per stack per bleed tick, ticks
## left, ticks to the next bleed tick, and who applied the newest stack (credited with a kill).
var bleed_pct: int = 0 ## Percent added to the Bleed this fighter applies.
var bleed_stacks: int = 0
var bleed_damage: int = 0
var bleed_left: int = 0
var bleed_clock: int = 0
var bleed_src: int = -1
## One hit takes at most this share of max HP (0 = no cap): bosses, super bosses, mythics.
var hit_cap_pct: int = 0
var enraged: bool = false ## A rift boss's one enrage has fired.
var crit_next: bool = false ## The next hit that lands is critical (a consumable).
var defending: bool = false ## Defend command: damage taken is cut until this fighter's next turn.
var skill_used_turn: int = 0 ## The turn the active skill last fired (its cooldown in manual command).
var relic_used_turns: PackedInt32Array = PackedInt32Array() ## The same per relic power, by skills_of index; sized when first used by hand.
var mastery_skill: SkillDef ## A party unit's second active (MasteryRules): fires on its own every_turns cadence, before the active.
var awakened: bool = false ## A party unit at the top mastery level (views draw it so).
var relic_powers: Array[SkillDef] = [] ## Mythic relic powers (party); each fires on its own every_turns cadence, before the active.


func is_alive() -> bool:
	return hp > 0
