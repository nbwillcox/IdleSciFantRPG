class_name Opening
extends RefCounted
## The opening (ARCHITECTURE.md section 4). The first stages and the first purchases are tuned
## apart from the long game, through data, so a new run earns a real upgrade inside its first
## minute and meets a first choice inside its first few. Nothing here reaches past the opening:
## from stage opening_stages + 1, from the level after an upgrade's intro prices, and from the
## hire after the intro hires, every formula is the one it always was.


## Enemy max HP in the opening, as a percent of the stage formula: opening_enemy_hp_pct at the
## first stage, rising in equal steps to 100 at stage opening_stages + 1.
static func enemy_hp_pct(stage: int, b: BalanceConfig) -> int:
	if b.opening_stages <= 0 or stage > b.opening_stages:
		return IntMath.PERCENT
	var steps := clampi(stage - b.stage_floor, 0, b.opening_stages)
	return b.opening_enemy_hp_pct + (IntMath.PERCENT - b.opening_enemy_hp_pct) * steps / b.opening_stages


## The chance a regular battle drops a piece: at least opening_drop_pct through the opening.
static func drop_pct(stage: int, base_pct: int, b: BalanceConfig) -> int:
	if b.opening_stages <= 0 or stage > b.opening_stages:
		return base_pct
	return maxi(base_pct, b.opening_drop_pct)


## True in the opening while a run has no weapon at all (nobody wears one, none in the bag):
## its next drop is a weapon (first_drop_slot), the piece that changes a fight most. Once any
## exists, or past the opening, drops are drawn from every base as before. Off when
## first_drop_slot is negative.
static func wants_first_slot(state: GameState, stage: int, b: BalanceConfig) -> bool:
	if b.first_drop_slot < 0 or b.first_drop_slot >= DefEnums.GearSlot.size():
		return false
	if b.opening_stages <= 0 or stage > b.opening_stages:
		return false
	for unit: Unit in state.roster:
		if unit.gear[b.first_drop_slot] != null:
			return false
	for item: GearItem in state.inventory.items:
		if item.slot == b.first_drop_slot:
			return false
	return true


## The gear bases a drop is drawn from: only first_drop_slot's while wants_first_slot() holds
## (and the catalog has such bases), every base otherwise.
static func drop_bases(state: GameState, stage: int, catalog: Catalog, b: BalanceConfig) -> Array[GearDef]:
	if not wants_first_slot(state, stage, b):
		return catalog.gear
	var out: Array[GearDef] = []
	for def: GearDef in catalog.gear:
		if def.slot == b.first_drop_slot:
			out.append(def)
	return out if not out.is_empty() else catalog.gear


## The price of hire number `hire_number` (1-based) when it is one of the intro hires, else 0
## (the doubling formula applies).
static func recruit_intro_cost(hire_number: int, b: BalanceConfig) -> int:
	if hire_number < 1 or hire_number > b.recruit_intro_costs.size():
		return 0
	return b.recruit_intro_costs[hire_number - 1]
