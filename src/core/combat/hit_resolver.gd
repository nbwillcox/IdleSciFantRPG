class_name HitResolver
extends RefCounted
## Basic-attack hit resolution (ARCHITECTURE.md section 6):
## roll 0..sides-1, under the target's dodge % is a dodge; otherwise
## raw = (power + channel_mod + gear) x damage_pct, scaled by a 90-110% roll, minus reduction, at least 1.

const DODGED: int = -1


## Returns damage dealt, or DODGED.
static func resolve(attacker: Combatant, target: Combatant, rng: RandomNumberGenerator, b: BalanceConfig) -> int:
	var roll: int = rng.randi_range(0, b.dodge_roll_sides - 1)
	if roll < target.dodge_pct:
		return DODGED
	var raw: int = IntMath.apply_pct(attacker.power + attacker.channel_mod + attacker.gear_power, attacker.damage_pct)
	var variance: int = rng.randi_range(b.variance_min_pct, b.variance_max_pct)
	return maxi(b.min_damage, IntMath.apply_pct(raw, variance) - target.reduction)
