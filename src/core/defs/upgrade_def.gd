class_name UpgradeDef
extends Resource
## A permanent upgrade track bought with gold (the late-game gold sink).
## Each level adds pct_per_level to one effect. Each level costs cost_growth_pct more than the
## one before (like recruit prices), so the sink never runs dry and power cannot run away.
## Levels survive ascension.

@export var id: StringName = &""
@export var display_name: String = ""
@export var effect: DefEnums.UpgradeEffect = DefEnums.UpgradeEffect.HP
@export var pct_per_level: int = 0
@export var cost_base: int = 0
@export var cost_growth_pct: int = 0 ## Price of level n + 1 = cost_base x (1 + growth)^n, rounded down each step.
@export var max_level: int = 0 ## 0 means no cap.
## Prices of the first levels, in order (the opening's first purchases). The level after them
## costs what the formula above always gave it.
@export var intro_costs: PackedInt32Array = PackedInt32Array()
@export_multiline var flavor_text: String = ""
