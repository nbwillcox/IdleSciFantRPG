class_name RarityDef
extends Resource
## A rarity tier, common (1) to glowing artifact (6).
## color_token names a color in the "Rarity" type of src/ui/theme.tres.

@export var tier: int = 0
@export var id: StringName = &""
@export var display_name: String = ""
@export var color_token: StringName = &""
@export var bonus_stats: int = 0 ## Bonus stats (affixes) a piece of this tier rolls.
@export var main_pct: int = 0 ## Multiplier on the main stat, in percent.
@export var weight: int = 0 ## Pick weight once a drop rolls above common. 0 = never picked that way.
@export var min_ascensions: int = 0 ## Tier cannot drop before this many ascensions.
@export var has_special_effect: bool = false
@export var sell_pct: int = 0 ## Junk sell price multiplier, in percent.
