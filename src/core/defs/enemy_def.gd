class_name EnemyDef
extends Resource
## An enemy archetype. HP, attack, and defense follow the stage curves in BalanceConfig,
## scaled by this def's percents. Ability scores set dodge, speed, and channel mod.

@export var id: StringName = &""
@export var display_name: String = ""
@export var channel: DefEnums.Channel = DefEnums.Channel.MELEE
@export var abilities: AbilityBlock
@export var hp_pct: int = 0
@export var attack_pct: int = 0
@export var defense_pct: int = 0
@export var is_boss: bool = false ## Spawns only on boss stages; boss multipliers apply.
@export var is_super: bool = false ## A super boss (also is_boss): guards only super stages; super multipliers stack on the boss ones.
@export var min_stage: int = 0 ## Regular enemies join the spawn table from this stage on.
@export var sprite: Texture2D ## Painted sprite (M9); views fall back to a placeholder shape.
@export var skills: Array[SkillDef] = [] ## Passives, at most one cadence active, and any reactive actives.
@export_multiline var flavor_text: String = ""
