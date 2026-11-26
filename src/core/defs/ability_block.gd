class_name AbilityBlock
extends Resource
## Six integer ability scores: STR, INT, DEX, AGI, ZEAL, RES.

enum Ability { STR, INT, DEX, AGI, ZEAL, RES }

const ALL: Array[Ability] = [
	Ability.STR, Ability.INT, Ability.DEX, Ability.AGI, Ability.ZEAL, Ability.RES,
]

@export var strength: int = 0 ## STR: max HP and melee damage.
@export var intellect: int = 0 ## INT: Magic Capacity and caster damage.
@export var dexterity: int = 0 ## DEX: ranged damage.
@export var agility: int = 0 ## AGI: dodge.
@export var zeal: int = 0 ## ZEAL: ATB fill speed.
@export var resilience: int = 0 ## RES: flat damage reduction.


static func make(str_score: int, int_score: int, dex_score: int, agi_score: int, zeal_score: int, res_score: int) -> AbilityBlock:
	var block := AbilityBlock.new()
	block.strength = str_score
	block.intellect = int_score
	block.dexterity = dex_score
	block.agility = agi_score
	block.zeal = zeal_score
	block.resilience = res_score
	return block


func get_score(ability: Ability) -> int:
	match ability:
		Ability.STR:
			return strength
		Ability.INT:
			return intellect
		Ability.DEX:
			return dexterity
		Ability.AGI:
			return agility
		Ability.ZEAL:
			return zeal
		Ability.RES:
			return resilience
	return 0


func set_score(ability: Ability, value: int) -> void:
	match ability:
		Ability.STR:
			strength = value
		Ability.INT:
			intellect = value
		Ability.DEX:
			dexterity = value
		Ability.AGI:
			agility = value
		Ability.ZEAL:
			zeal = value
		Ability.RES:
			resilience = value
