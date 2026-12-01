class_name GearMath
extends RefCounted
## What a unit's equipped gear adds, and the item scores auto-equip compares.

const NO_CHANNEL: int = -1
const RELIC_SCORE: int = 1000000 ## A mythic relic outscores anything else for its slot.


class Totals:
	var power: int = 0
	var hp: int = 0
	var damage_pct: int = 0
	var abilities: AbilityBlock = AbilityBlock.new()
	## From artifact effects (Artifacts.add_to): percent of max HP, percent of turn speed,
	## points of dodge, a starting shield as a percent of max HP, a head start on the turn gauge.
	var hp_pct: int = 0
	var speed_pct: int = 0
	var dodge: int = 0
	var start_shield_pct: int = 0
	var start_atb_pct: int = 0
	## Build directions: points of critical chance, percent added to a critical hit, triggers.
	var crit_pct: int = 0
	var crit_damage_pct: int = 0
	var triggers: Array[TriggerDef] = []
	var bleed_pct: int = 0 ## Percent added to the Bleed this unit applies (the Constellation).


## A unit's worn gear, summed. With a catalog every artifact adds its own effect; without one
## (bare tests) each counts as the legacy + artifact_damage_pct damage.
static func totals(unit: Unit, b: BalanceConfig, catalog: Catalog = null) -> Totals:
	var out := Totals.new()
	for item: GearItem in unit.gear:
		if item == null:
			continue
		match item.main_stat:
			DefEnums.GearStat.POWER:
				out.power += item.main_value
			DefEnums.GearStat.HP:
				out.hp += item.main_value
		for ability: AbilityBlock.Ability in AbilityBlock.ALL:
			out.abilities.set_score(ability, out.abilities.get_score(ability) + item.ability_bonus(ability))
		Artifacts.add_to(out, item, catalog, b)
	return out


## Score of an item for a unit of this channel. Bonuses to the channel's score count extra.
static func item_score(item: GearItem, channel: DefEnums.Channel, b: BalanceConfig) -> int:
	return _score(item, Stats.channel_ability(channel), b)


## Score with no channel preference; used to pick what a full bag throws away.
static func generic_score(item: GearItem, b: BalanceConfig) -> int:
	return _score(item, NO_CHANNEL, b)


static func _score(item: GearItem, channel_ability: int, b: BalanceConfig) -> int:
	var score: int = 0
	match item.main_stat:
		DefEnums.GearStat.POWER:
			score += item.main_value * b.score_power_pct
		DefEnums.GearStat.HP:
			score += item.main_value * b.score_hp_pct
		DefEnums.GearStat.ABILITY:
			score += item.main_value * _ability_pct(item.main_ability, channel_ability, b)
	for i: int in item.affix_abilities.size():
		score += item.affix_values[i] * _ability_pct(item.affix_abilities[i], channel_ability, b)
	if item.special:
		score += b.score_special * IntMath.PERCENT
	if item.relic:
		score += RELIC_SCORE * IntMath.PERCENT
	return IntMath.floor_div(score, IntMath.PERCENT)


static func _ability_pct(ability: int, channel_ability: int, b: BalanceConfig) -> int:
	return b.score_channel_pct if ability == channel_ability else b.score_ability_pct
