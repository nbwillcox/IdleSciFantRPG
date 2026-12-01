class_name UnitDef
extends Resource
## One of the recruitable units. Fixed stat spread, a damage channel, and a flavor look.

@export var id: StringName = &""
@export var display_name: String = ""
@export var channel: DefEnums.Channel = DefEnums.Channel.MELEE
@export var flavor: DefEnums.Flavor = DefEnums.Flavor.GUN_MAGIC
@export var abilities: AbilityBlock ## Scores at start_level.
@export var base_power: int = 0
@export_multiline var flavor_text: String = ""
@export var skills: Array[SkillDef] = [] ## Passives and at most one active; empty means basic attacks only.
@export var mastery_skill: SkillDef ## A second active, unlocked by mastery (MasteryRules); tools/gen_mastery.py.
@export var awakened_passive: SkillDef ## The passive an awakened unit gains (the top mastery level).
@export var sprite: Texture2D ## Painted sprite (M9); views fall back to a placeholder shape.
