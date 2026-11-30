class_name AscensionRules
extends RefCounted
## Ascension (ARCHITECTURE.md section 8). Optional once any unit reaches ascension_min_level.
## Pays Rift Shards for the stages this run pushed, then resets levels, XP, gear, and the
## stage counter (new runs may start deeper and stronger through Rift Perks). Keeps the
## roster, environments, gold, upgrades, perks, and the ascension count. From
## keep_artifacts_ascensions it also keeps worn artifacts, and sells the bag's artifacts and
## junk first (Selling.ascension_sale). Mythic relics are always kept, worn or in the bag. The stat bonus stacks additively: 100 + bonus_pct x
## ascensions.


static func stat_pct(ascensions: int, b: BalanceConfig) -> int:
	return IntMath.PERCENT + b.ascension_bonus_pct * ascensions


## XP percent from ascensions: 100 + ascension_xp_pct x ascensions.
static func xp_pct(ascensions: int, b: BalanceConfig) -> int:
	return IntMath.PERCENT + b.ascension_xp_pct * ascensions


static func can_ascend(state: GameState, b: BalanceConfig) -> bool:
	return state.highest_level() >= b.ascension_min_level


## Applies an ascension. Returns the Rift Shards paid, or -1 (and changes nothing) if not
## yet allowed. Without a catalog, perks are ignored (bare tests).
static func ascend(state: GameState, b: BalanceConfig, catalog: Catalog = null) -> int:
	if not can_ascend(state, b):
		return -1
	var shards := RiftPerks.shards_for_ascending(state, b)
	var keep := Selling.keeps_artifacts(state, b)
	if keep and catalog != null:
		Selling.sell_for_ascension(state, catalog, b)
	state.shards += shards
	state.ascension.count += 1
	var start_level := RiftPerks.run_start_level(state, catalog, b) if catalog != null else b.start_level
	var start_stage := RiftPerks.run_start_stage(state, catalog, b) if catalog != null else b.start_stage
	for unit: Unit in state.roster:
		unit.level = start_level
		unit.xp = 0
		for slot: int in unit.gear.size():
			var worn: GearItem = unit.gear[slot]
			if worn != null and (worn.relic or (keep and worn.special)):
				continue
			unit.gear[slot] = null
	var relics: Array[GearItem] = []
	for item: GearItem in state.inventory.items:
		if item.relic:
			relics.append(item)
	state.inventory.items = relics
	state.stage.stage = start_stage
	state.stage.regroup_left = 0
	state.run_start_stage = start_stage
	state.run_best_stage = start_stage
	return shards
