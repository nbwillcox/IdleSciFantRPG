class_name RiftPerks
extends RefCounted
## Rift Shards and Rift Perks (ARCHITECTURE.md section 8). Ascending pays shards for the
## stages this run pushed past where it began: (run_best_stage - run_start_stage) / divisor.
## Perks spend shards on permanent bonuses that shape every later run.

enum Result { OK, UNKNOWN, MAXED, NOT_ENOUGH_SHARDS }


static func level(state: GameState, id: StringName) -> int:
	return state.perks.get(id, 0)


static func cost_at(def: RiftPerkDef, owned: int) -> int:
	var cost: int = def.cost_base
	for _i: int in owned:
		cost = maxi(cost + 1, IntMath.apply_pct(cost, IntMath.PERCENT + def.cost_growth_pct))
	return cost


static func next_cost(state: GameState, def: RiftPerkDef) -> int:
	return cost_at(def, level(state, def.id))


static func check_buy(state: GameState, id: StringName, catalog: Catalog) -> Result:
	var def := catalog.find_perk(id)
	if def == null:
		return Result.UNKNOWN
	if def.max_level > 0 and level(state, id) >= def.max_level:
		return Result.MAXED
	if state.shards < next_cost(state, def):
		return Result.NOT_ENOUGH_SHARDS
	return Result.OK


static func buy(state: GameState, id: StringName, catalog: Catalog) -> Result:
	var result := check_buy(state, id, catalog)
	if result != Result.OK:
		return result
	state.shards -= next_cost(state, catalog.find_perk(id))
	state.perks[id] = level(state, id) + 1
	return Result.OK


## Total bonus from every perk with this effect.
static func bonus(state: GameState, catalog: Catalog, effect: DefEnums.PerkEffect) -> int:
	var total: int = 0
	for def: RiftPerkDef in catalog.perks:
		if def.effect == effect:
			total += def.per_level * level(state, def.id)
	return total


## Shards an ascension right now would pay.
static func shards_for_ascending(state: GameState, b: BalanceConfig) -> int:
	return maxi(0, state.run_best_stage - state.run_start_stage) / maxi(1, b.shard_stage_divisor)


## The stage a new run begins at: start_stage plus the START_STAGE perk and the Head Start star, but never past
## the best stage ever reached minus the wipe knock-back (so a skip never lands on a wall).
static func run_start_stage(state: GameState, catalog: Catalog, b: BalanceConfig) -> int:
	return start_stage_with(state, b, bonus(state, catalog, DefEnums.PerkEffect.START_STAGE) + Constellation.amount(state, catalog, StarNodeDef.Kind.START_STAGE))


## run_start_stage() for a START_STAGE bonus of `stages` (the Ascension screen asks what the
## next Rift Momentum level would give).
static func start_stage_with(state: GameState, b: BalanceConfig, stages: int) -> int:
	return clampi(b.start_stage + stages, b.start_stage, start_stage_cap(state, b))


## The deepest stage a new run may begin at: the best stage ever reached minus the wipe
## knock-back.
static func start_stage_cap(state: GameState, b: BalanceConfig) -> int:
	return maxi(b.start_stage, state.best_stage - b.wipe_knockback)


## The level units start a new run at: start_level plus the START_LEVEL perk, kept below the
## ascension requirement so every run still has to earn its next ascension.
static func run_start_level(state: GameState, catalog: Catalog, b: BalanceConfig) -> int:
	return start_level_with(b, bonus(state, catalog, DefEnums.PerkEffect.START_LEVEL))


## run_start_level() for a START_LEVEL bonus of `levels`.
static func start_level_with(b: BalanceConfig, levels: int) -> int:
	return clampi(b.start_level + levels, b.start_level, start_level_cap(b))


## The highest level units may begin a run at: one below the ascension requirement.
static func start_level_cap(b: BalanceConfig) -> int:
	return maxi(b.start_level, b.ascension_min_level - 1)
