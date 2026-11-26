class_name EnvRules
extends RefCounted
## Environment unlocks and rotation (ARCHITECTURE.md section 9). The next environment is
## picked by weight from the unlocked set, skipping the most recent env_skip_recent.
## Time of day and weather are rolled per visit and are cosmetic.


## Unlocks every environment whose unlock_stage the best stage has reached.
## Returns the newly unlocked defs.
static func unlock_new(state: GameState, catalog: Catalog) -> Array[EnvironmentDef]:
	var added: Array[EnvironmentDef] = []
	for def: EnvironmentDef in catalog.environments:
		if def.unlock_stage <= state.best_stage and not state.unlocked_envs.has(def.id):
			state.unlocked_envs.append(def.id)
			added.append(def)
	return added


## Weighted pick among unlocked environments not in `recent` (newest last).
## Falls back to anything but the current one, then to the current one.
static func pick_next(catalog: Catalog, unlocked: Array[StringName], recent: Array[StringName], rng: RandomNumberGenerator, b: BalanceConfig) -> StringName:
	var skip: Array[StringName] = recent.slice(maxi(0, recent.size() - b.env_skip_recent))
	var current: StringName = recent.back() if not recent.is_empty() else &""
	var pool := _candidates(catalog, unlocked, skip)
	if pool.is_empty():
		pool = _candidates(catalog, unlocked, [current] as Array[StringName])
	if pool.is_empty():
		return current
	var total: int = 0
	for def: EnvironmentDef in pool:
		total += def.weight
	var roll: int = rng.randi_range(0, total - 1)
	for def: EnvironmentDef in pool:
		if roll < def.weight:
			return def.id
		roll -= def.weight
	return pool.back().id


static func roll_time_of_day(rng: RandomNumberGenerator, b: BalanceConfig) -> DefEnums.TimeOfDay:
	return _weighted_index(b.time_of_day_weights, rng) as DefEnums.TimeOfDay


static func roll_weather(rng: RandomNumberGenerator, b: BalanceConfig) -> DefEnums.Weather:
	return _weighted_index(b.weather_weights, rng) as DefEnums.Weather


static func roll_hold_seconds(rng: RandomNumberGenerator, b: BalanceConfig) -> int:
	return rng.randi_range(b.env_hold_min_s, b.env_hold_max_s)


static func _candidates(catalog: Catalog, unlocked: Array[StringName], skip: Array[StringName]) -> Array[EnvironmentDef]:
	var out: Array[EnvironmentDef] = []
	for def: EnvironmentDef in catalog.environments:
		if unlocked.has(def.id) and not skip.has(def.id) and def.weight > 0:
			out.append(def)
	return out


static func _weighted_index(weights: PackedInt32Array, rng: RandomNumberGenerator) -> int:
	var total: int = 0
	for w: int in weights:
		total += w
	var roll: int = rng.randi_range(0, total - 1)
	for i: int in weights.size():
		if roll < weights[i]:
			return i
		roll -= weights[i]
	return 0
