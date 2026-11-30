class_name Supplies
extends RefCounted
## The save's consumables (ConsumableDef): what is held, buying with gold, and what a boss
## drops. Pure rules over GameState.supplies. Items are a manual-play reward: only a manual
## command spends one, and a boss only drops one while the player is here (Game decides when
## to call roll_drop; nothing here runs during time away).

enum Buy { OK, FULL, NO_GOLD }

const DROP_SEED: String = "%d:supply:%d"


static func count(state: GameState, id: StringName) -> int:
	return int(state.supplies.get(id, 0))


## How many more of `def` the save can hold.
static func room(state: GameState, def: ConsumableDef) -> int:
	return maxi(0, def.stack_max - count(state, def.id))


## Adds up to `amount` of `def`, never past its cap. Returns how many were added.
static func add(state: GameState, def: ConsumableDef, amount: int = 1) -> int:
	var added := mini(amount, room(state, def))
	if added > 0:
		state.supplies[def.id] = count(state, def.id) + added
	return added


## Takes one of `id`. Returns false, changing nothing, when there is none.
static func spend(state: GameState, id: StringName) -> bool:
	var held := count(state, id)
	if held <= 0:
		return false
	state.supplies[id] = held - 1
	return true


## Gold price of one `def`: it rises with the deepest stage the save has reached, as gold does.
static func price(state: GameState, def: ConsumableDef) -> int:
	return def.price_base + def.price_per_stage * state.best_stage


static func check_buy(state: GameState, def: ConsumableDef) -> Buy:
	if room(state, def) <= 0:
		return Buy.FULL
	return Buy.OK if state.gold >= price(state, def) else Buy.NO_GOLD


## Buys one `def` with gold. Changes nothing unless the result is OK.
static func buy(state: GameState, def: ConsumableDef) -> Buy:
	var result := check_buy(state, def)
	if result == Buy.OK:
		state.gold -= price(state, def)
		add(state, def)
	return result


## What a beaten boss leaves: one supply with supply_boss_drop_pct chance, supply_super_drops
## for certain from a super boss, picked by drop_weight. Rolled on a generator of its own,
## seeded by the run and how many of these rolls the save has made, so no saved stream moves.
## Counts the roll and returns the defs (the caller adds them; a full stack takes no more).
static func roll_drop(state: GameState, catalog: Catalog, b: BalanceConfig, is_super: bool) -> Array[ConsumableDef]:
	var out: Array[ConsumableDef] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = (DROP_SEED % [state.rng.base_seed, state.supply_rolls]).hash()
	state.supply_rolls += 1
	var total := 0
	for def: ConsumableDef in catalog.consumables:
		total += def.drop_weight
	if total <= 0:
		return out
	var drops := b.supply_super_drops if is_super else (1 if rng.randi_range(0, IntMath.PERCENT - 1) < b.supply_boss_drop_pct else 0)
	for _i: int in drops:
		var pick := rng.randi_range(0, total - 1)
		for def: ConsumableDef in catalog.consumables:
			pick -= def.drop_weight
			if pick < 0:
				out.append(def)
				break
	return out
