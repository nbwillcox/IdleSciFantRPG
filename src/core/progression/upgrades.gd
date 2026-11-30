class_name Upgrades
extends RefCounted
## Permanent upgrades (the gold sink in the Upgrades menu). Levels live in GameState.upgrades,
## keyed by UpgradeDef id, and are kept through ascension.

enum Result { OK, UNKNOWN, MAXED, NOT_ENOUGH_GOLD }


static func level(state: GameState, id: StringName) -> int:
	return state.upgrades.get(id, 0)


## Gold price of the next level.
static func next_cost(state: GameState, def: UpgradeDef) -> int:
	return cost_at(def, level(state, def.id))


## Price of level n + 1 (n levels owned): one of the def's intro prices for the first levels,
## then cost_base grown by cost_growth_pct n times, exactly as before the intro prices existed.
static func cost_at(def: UpgradeDef, owned: int) -> int:
	if owned >= 0 and owned < def.intro_costs.size():
		return def.intro_costs[owned]
	var cost: int = def.cost_base
	for _i: int in owned:
		cost = maxi(cost + 1, IntMath.apply_pct(cost, IntMath.PERCENT + def.cost_growth_pct))
	return cost


static func check_buy(state: GameState, id: StringName, catalog: Catalog) -> Result:
	var def := catalog.find_upgrade(id)
	if def == null:
		return Result.UNKNOWN
	if def.max_level > 0 and level(state, id) >= def.max_level:
		return Result.MAXED
	if state.gold < next_cost(state, def):
		return Result.NOT_ENOUGH_GOLD
	return Result.OK


## Pays for one level. Changes nothing unless the result is OK.
static func buy(state: GameState, id: StringName, catalog: Catalog) -> Result:
	var result := check_buy(state, id, catalog)
	if result != Result.OK:
		return result
	state.gold -= next_cost(state, catalog.find_upgrade(id))
	state.upgrades[id] = level(state, id) + 1
	return Result.OK


## Total bonus percent from every track with this effect.
static func bonus_pct(state: GameState, catalog: Catalog, effect: DefEnums.UpgradeEffect) -> int:
	var total: int = 0
	for def: UpgradeDef in catalog.upgrades:
		if def.effect == effect:
			total += def.pct_per_level * level(state, def.id)
	return total


## Gold already spent on a track (the sum of every level's price).
static func spent(state: GameState, def: UpgradeDef) -> int:
	var total: int = 0
	for n: int in level(state, def.id):
		total += cost_at(def, n)
	return total
