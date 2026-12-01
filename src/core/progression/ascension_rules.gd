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
## yet allowed. Without a catalog, perks are ignored (bare tests). It is plan() then apply():
## what a confirmation reads from the plan is what happens.
static func ascend(state: GameState, b: BalanceConfig, catalog: Catalog = null) -> int:
	var made := plan(state, b, catalog)
	if not made.allowed:
		return -1
	apply(state, made)
	return made.shards


## What ascending now would do, in plain numbers. Changes nothing.
static func plan(state: GameState, b: BalanceConfig, catalog: Catalog = null) -> AscensionPlan:
	var out := AscensionPlan.new()
	out.allowed = can_ascend(state, b)
	out.from_count = state.ascension.count
	out.to_count = out.from_count + 1
	out.shards = RiftPerks.shards_for_ascending(state, b)
	out.shards_after = state.shards + out.shards
	out.stat_pct_from = stat_pct(out.from_count, b)
	out.stat_pct_to = stat_pct(out.to_count, b)
	out.xp_pct_from = xp_pct(out.from_count, b)
	out.xp_pct_to = xp_pct(out.to_count, b)
	var pressure := TranscendRules.pressure_ascensions(state, b)
	out.pressure_pct_from = EnemyScaling.pressure_pct(pressure, b)
	out.pressure_pct_to = EnemyScaling.pressure_pct(pressure + 1, b)
	out.start_level = RiftPerks.run_start_level(state, catalog, b) if catalog != null else b.start_level
	out.start_stage = RiftPerks.run_start_stage(state, catalog, b) if catalog != null else b.start_stage
	out.units = state.roster.size()
	out.highest_level = state.highest_level()
	out.stage_from = state.stage.stage
	out.keeps_artifacts = Selling.keeps_artifacts(state, b)
	for unit: Unit in state.roster:
		out.levels_lost += maxi(0, unit.level - out.start_level)
		for worn: GearItem in unit.gear:
			if worn == null:
				continue
			if worn.relic or (out.keeps_artifacts and worn.special):
				out.worn_kept.append(worn.uid)
			else:
				out.worn_lost.append(worn.uid)
				out.artifacts_lost += int(worn.special)
				out.protected_lost += int(worn.protected)
	# The bag: sold first what ascending sells (artifacts and junk, from artifact keeping on),
	# relics stay, and the rest is reset.
	var sold: Array[GearItem] = Selling.ascension_sale(state, catalog, b) if catalog != null else ([] as Array[GearItem])
	for item: GearItem in sold:
		out.bag_sold.append(item.uid)
		out.artifacts_sold += int(item.special)
		out.protected_sold += int(item.protected)
	out.sale_gold = Selling.total_value(sold, catalog, b) if catalog != null else 0
	for item: GearItem in state.inventory.items:
		if item.relic:
			out.bag_kept.append(item.uid)
		elif not sold.has(item):
			out.bag_lost.append(item.uid)
			out.artifacts_lost += int(item.special)
			out.protected_lost += int(item.protected)
	out.gold_kept = state.gold
	out.gold_after = state.gold + out.sale_gold
	for id: StringName in state.upgrades:
		out.upgrade_levels += state.upgrades[id]
	for id: StringName in state.perks:
		out.perk_ranks += state.perks[id]
	out.environments = state.unlocked_envs.size()
	out.doctrine = state.doctrine
	return out


## Carries out `made` on the run it was planned for, exactly: the shards, the sale, the count,
## the levels, the pieces it names, the stage. Nothing here decides anything again.
static func apply(state: GameState, made: AscensionPlan) -> void:
	state.gold += made.sale_gold
	state.shards += made.shards
	state.ascension.count = made.to_count
	for unit: Unit in state.roster:
		unit.level = made.start_level
		unit.xp = 0
		for slot: int in unit.gear.size():
			var worn: GearItem = unit.gear[slot]
			if worn != null and not made.worn_kept.has(worn.uid):
				unit.gear[slot] = null
	var kept: Array[GearItem] = []
	for item: GearItem in state.inventory.items:
		if made.bag_kept.has(item.uid):
			kept.append(item)
	state.inventory.items = kept
	state.stage.stage = made.start_stage
	state.stage.regroup_left = 0
	state.run_start_stage = made.start_stage
	state.run_best_stage = made.start_stage
