class_name TranscendRules
extends RefCounted
## Transcendence (ARCHITECTURE.md section 21, change 79): the second prestige layer, open from
## transcend_min_ascensions ascensions. It pays Star Fragments (for the Constellation) and
## takes back what ascending built: the ascension count and its bonus, Rift Shards, Rift
## Perks, and the run (levels, XP, the stage, and every piece of gear but relics, which is
## sold). Everything else stays: gold, upgrades, the roster, environments, the doctrine,
## relics, achievements, records, the journal, Void Cores, cosmetics, supplies, and the
## Constellation itself.
##
## Three counts are kept apart from here on:
##   state.ascension.count          what the stat, XP and gold bonuses grow with (back to 0);
##   state.lifetime_ascensions()    what unlocks read (speeds, blitz, auto-sell, artifacts,
##                                  mythics, the doctrine, the Gauntlet), so nothing re-locks;
##   pressure_ascensions()          what Rift Pressure grows with: the count, plus
##                                  transcend_pressure_ascensions for every transcendence (the
##                                  first transcend_pressure_cap of them).


static func can_transcend(state: GameState, b: BalanceConfig) -> bool:
	return state.ascension.count >= b.transcend_min_ascensions and state.transcend_best_stage >= b.transcend_min_stage


## The ascension count Rift Pressure is worked out on (EnemyScaling.pressure_pct): each
## transcendence counts as transcend_pressure_ascensions ascensions, for good.
static func pressure_ascensions(state: GameState, b: BalanceConfig) -> int:
	return pressure_for(state.ascension.count, state.transcends, b)


## pressure_ascensions() for a count and a number of transcendences (the first
## transcend_pressure_cap of them count).
static func pressure_for(ascensions: int, transcends: int, b: BalanceConfig) -> int:
	return ascensions + mini(transcends, b.transcend_pressure_cap) * b.transcend_pressure_ascensions


## Star Fragments a transcendence right now would pay: for the ascensions spent, and for the
## deepest stage reached since the last one.
static func fragments_for(state: GameState, b: BalanceConfig) -> int:
	return state.ascension.count * b.transcend_fragments_per_ascension \
		+ maxi(0, state.transcend_best_stage) / maxi(1, b.transcend_fragments_stage_step)


## The stage the run after a transcendence begins at: no perk is left, so only the
## Constellation's head start counts (never past the best stage minus the wipe knock-back).
static func start_stage_after(state: GameState, catalog: Catalog, b: BalanceConfig) -> int:
	return RiftPerks.start_stage_with(state, b, Constellation.amount(state, catalog, StarNodeDef.Kind.START_STAGE))


## Transcends. Returns the Star Fragments paid, or -1 (and changes nothing) if not yet
## allowed. It is plan() then apply(): what a confirmation reads from the plan is what happens.
static func transcend(state: GameState, b: BalanceConfig, catalog: Catalog = null) -> int:
	var made := plan(state, b, catalog)
	if not made.allowed:
		return -1
	apply(state, made)
	return made.fragments


## What transcending now would do, in plain numbers. Changes nothing.
static func plan(state: GameState, b: BalanceConfig, catalog: Catalog = null) -> TranscendPlan:
	var out := TranscendPlan.new()
	out.allowed = can_transcend(state, b)
	out.from_count = state.transcends
	out.to_count = out.from_count + 1
	out.fragments = fragments_for(state, b)
	out.fragments_after = state.star_fragments + out.fragments
	out.best_stage = state.transcend_best_stage
	out.ascensions_spent = state.ascension.count
	out.banked_after = state.ascensions_banked + out.ascensions_spent
	out.stat_pct_from = AscensionRules.stat_pct(out.ascensions_spent, b)
	out.stat_pct_to = AscensionRules.stat_pct(0, b)
	out.xp_pct_from = AscensionRules.xp_pct(out.ascensions_spent, b)
	out.xp_pct_to = AscensionRules.xp_pct(0, b)
	out.pressure_pct_from = EnemyScaling.pressure_pct(pressure_ascensions(state, b), b)
	out.pressure_pct_to = EnemyScaling.pressure_pct(pressure_for(0, out.to_count, b), b)
	out.shards_lost = state.shards
	for id: StringName in state.perks:
		out.perk_ranks_lost += state.perks[id]
	out.start_level = b.start_level
	out.start_stage = start_stage_after(state, catalog, b) if catalog != null else b.start_stage
	out.units = state.roster.size()
	out.highest_level = state.highest_level()
	out.stage_from = state.stage.stage
	var selling: Array[GearItem] = []
	for unit: Unit in state.roster:
		out.levels_lost += maxi(0, unit.level - out.start_level)
		for worn: GearItem in unit.gear:
			if worn != null:
				_sort_piece(worn, out, selling)
	for item: GearItem in state.inventory.items:
		_sort_piece(item, out, selling)
	out.sale_gold = Selling.total_value(selling, catalog, b) if catalog != null else 0
	out.gold_after = state.gold + out.sale_gold
	for id: StringName in state.upgrades:
		out.upgrade_levels += state.upgrades[id]
	out.environments = state.unlocked_envs.size()
	out.doctrine = state.doctrine
	out.void_cores = state.void_cores
	out.nodes = state.constellation.size()
	return out


static func _sort_piece(item: GearItem, out: TranscendPlan, selling: Array[GearItem]) -> void:
	if item.relic:
		out.kept.append(item.uid)
		return
	selling.append(item)
	out.sold.append(item.uid)
	out.artifacts_sold += int(item.special)
	out.protected_sold += int(item.protected)


## Carries out `made` on the save it was planned for, exactly. Nothing here decides anything.
static func apply(state: GameState, made: TranscendPlan) -> void:
	state.gold += made.sale_gold
	state.star_fragments += made.fragments
	state.star_fragments_earned += made.fragments
	state.transcends = made.to_count
	state.ascensions_banked = made.banked_after
	state.ascension.count = 0
	state.shards = 0
	state.perks.clear()
	for unit: Unit in state.roster:
		unit.level = made.start_level
		unit.xp = 0
		for slot: int in unit.gear.size():
			var worn: GearItem = unit.gear[slot]
			if worn != null and not made.kept.has(worn.uid):
				unit.gear[slot] = null
	var kept: Array[GearItem] = []
	for item: GearItem in state.inventory.items:
		if made.kept.has(item.uid):
			kept.append(item)
	state.inventory.items = kept
	state.stage.stage = made.start_stage
	state.stage.regroup_left = 0
	state.run_start_stage = made.start_stage
	state.run_best_stage = made.start_stage
	state.transcend_best_stage = made.start_stage
	state.doctrine_respec_used = false
