class_name MythicRoster
extends Resource
## The mythic bosses, when they can appear, and what awakening their relics costs (MythicRules).

@export var min_ascensions: int = 10 ## No mythic before this many ascensions.
@export var odds_per_mille: int = 1 ## Chance per ordinary battle, in thousandths (1 = 1 in 1000).
## Every relic the player owns makes every mythic this much tougher (HP) and harder-hitting
## (damage), in percent: relics crush everything else, and the mythics remember them.
@export var vengeance_hp_pct: int = 0
@export var vengeance_damage_pct: int = 0
@export var vengeance_relics_max: int = 0 ## Relics past this many anger them no further.
## Every awakening tier among the relics owned (all of them) adds this much more: they remember
## what was woken.
@export var vengeance_tier_hp_pct: int = 0
@export var vengeance_tier_damage_pct: int = 0
## A mythic is sized from what the squad's attacks deal, and a second skill (MasteryRules) is
## worth more than its damage: per squad member who fights with one, this much more HP.
@export var mastery_skill_hp_pct: int = 0
## Awakening (MythicRules.awaken): what each tier costs, index 0 = tier 1.
@export var awaken_cores: PackedInt32Array = PackedInt32Array() ## Void Cores.
@export var awaken_echoes: PackedInt32Array = PackedInt32Array() ## Mythic Echoes.
@export var awaken_stat_pct: int = 0 ## Each tier adds this % of the relic's own HP, damage, and speed bonuses.
@export var echoes_per_kill: int = 0 ## Echoes for a repeat kill of a mythic, in active play.
@export var echoes_full_set: int = 0 ## The same, once every relic of that mythic is owned.
@export var mythics: Array[MythicDef] = []


func max_tier() -> int:
	return mini(awaken_cores.size(), awaken_echoes.size())
