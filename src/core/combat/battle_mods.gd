class_name BattleMods
extends RefCounted
## Rules one battle is fought under on top of the usual ones: a rift's modifiers, added up
## (RiftModifierDef), and its tier. Battle reads it where each rule bites; a battle with no
## mods (every ordinary stage) is untouched. All percents are multipliers out of 100.

var enemy_hp_pct: int = IntMath.PERCENT ## Enemy max HP, summons included.
var enemy_atk_pct: int = IntMath.PERCENT ## Enemy attack, summons included.
var reflect_pct: int = 0 ## Share of each hit an enemy takes that goes back to the attacker.
var no_healing: bool = false ## Heals do nothing (skills and Medkits; a revive still works).
var hit_bleed: TriggerDef ## Applied by every hit that lands, either side; null for none.
var time_limit_ticks: int = 0 ## The battle is lost after this many ticks (0: the usual limit).
var explode_pct: int = 0 ## A dying enemy hits every party member for this share of its attack.
var no_crits: bool = false ## No hit is critical.
var bleed_pct: int = IntMath.PERCENT ## Bleed damage.
var enrage_below_pct: int = 0 ## A boss under this share of its HP enrages, once (0: never).
var enrage_damage_pct: int = 0 ## What the enrage adds to its damage percent.
