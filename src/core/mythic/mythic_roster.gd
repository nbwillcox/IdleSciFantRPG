class_name MythicRoster
extends Resource
## The two mythic bosses and when they can appear (MythicRules).

@export var min_ascensions: int = 10 ## No mythic before this many ascensions.
@export var odds_per_mille: int = 1 ## Chance per ordinary battle, in thousandths (1 = 1 in 1000).
## Every relic the player owns makes both mythics this much tougher (HP) and harder-hitting
## (damage), in percent: relics crush everything else, and the mythics remember them.
@export var vengeance_hp_pct: int = 0
@export var vengeance_damage_pct: int = 0
@export var mythics: Array[MythicDef] = []
