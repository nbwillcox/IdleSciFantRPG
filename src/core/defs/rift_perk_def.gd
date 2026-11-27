class_name RiftPerkDef
extends Resource
## A permanent Rift Perk bought with Rift Shards (ARCHITECTURE.md section 8). Shards come
## only from ascending, so perks are the long-term layer above gold upgrades. Each level
## adds per_level to one effect; level n + 1 costs cost_base grown by cost_growth_pct n times.

@export var id: StringName = &""
@export var display_name: String = ""
@export var effect: DefEnums.PerkEffect = DefEnums.PerkEffect.START_STAGE
@export var per_level: int = 0
@export var cost_base: int = 0
@export var cost_growth_pct: int = 0
@export var max_level: int = 0 ## 0 means no cap.
@export_multiline var description: String = ""
