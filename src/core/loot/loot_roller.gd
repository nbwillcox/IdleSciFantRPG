class_name LootRoller
extends RefCounted
## Drop rolls (ARCHITECTURE.md section 3). Every battle may drop one piece; item level equals
## the stage. The chance of a tier above common is upgrade_base + 25 per 20 stages, capped at 100.
## Bosses drop more often, get a bonus to that chance, and roll their tier twice. A super boss
## drops super_drops pieces, each at least super_min_tier and the best of three upgrade rolls.

const NO_DROP: int = 0


static func upgrade_chance_pct(stage: int, is_boss: bool, b: BalanceConfig) -> int:
	var pct: int = b.upgrade_base_pct + b.upgrade_step_pct * (stage / b.upgrade_step_stages)
	if is_boss:
		pct += b.boss_upgrade_bonus_pct
	return clampi(pct, 0, b.upgrade_cap_pct)


## Returns a tier, or NO_DROP.
static func roll_tier(stage: int, is_boss: bool, ascensions: int, catalog: Catalog, rng: RandomNumberGenerator, b: BalanceConfig,
		bonus_pct: int = 0) -> int:
	var drop_pct: int = b.boss_drop_pct if is_boss else Opening.drop_pct(stage, b.drop_pct, b)
	if rng.randi_range(0, IntMath.PERCENT - 1) >= drop_pct:
		return NO_DROP
	if rng.randi_range(0, IntMath.PERCENT - 1) >= mini(b.upgrade_cap_pct, upgrade_chance_pct(stage, is_boss, b) + bonus_pct):
		return catalog.common_tier()
	var tier := _weighted_upgrade(ascensions, catalog, rng)
	if is_boss:
		tier = maxi(tier, _weighted_upgrade(ascensions, catalog, rng))
	return tier


static func make_item(def: GearDef, rarity: RarityDef, item_level: int, uid: int, rng: RandomNumberGenerator, b: BalanceConfig) -> GearItem:
	var item := GearItem.new()
	item.uid = uid
	item.def_id = def.id
	item.slot = def.slot
	item.main_stat = def.main_stat
	item.main_ability = def.main_ability
	item.tier = rarity.tier
	item.item_level = item_level
	item.special = rarity.has_special_effect
	var base: int = IntMath.linear_x100(def.base_stat, def.stat_per_item_level_x100, item_level)
	item.main_value = IntMath.apply_pct(base, rarity.main_pct)
	var pool: Array[AbilityBlock.Ability] = AbilityBlock.ALL.duplicate()
	var count: int = mini(rarity.bonus_stats, pool.size())
	var affix_value: int = IntMath.linear_x100(b.affix_base, b.affix_per_ilvl_x100, item_level)
	for i: int in count:
		var j: int = rng.randi_range(i, pool.size() - 1)
		var picked := pool[j]
		pool[j] = pool[i]
		pool[i] = picked
		item.affix_abilities.append(picked)
		item.affix_values.append(affix_value)
	return item


## A super drop's tier: the best of three upgrade rolls, never under super_min_tier.
static func roll_super_tier(ascensions: int, catalog: Catalog, rng: RandomNumberGenerator, b: BalanceConfig) -> int:
	var tier := b.super_min_tier
	for _i: int in 3:
		tier = maxi(tier, _weighted_upgrade(ascensions, catalog, rng))
	return tier


## Rolls whether this battle drops gear and builds the piece. Returns null for no drop. A super
## boss's drop (is_super) always lands; see roll_super_tier.
## `tier_bonus` (manual command's reward on boss drops) raises a drop that landed by that many
## tiers, never past the tier below the artifact tier. The lifted piece is rolled on its own
## generator, so the loot stream draws what it always did.
static func roll_drop(state: GameState, stage: int, is_boss: bool, catalog: Catalog, b: BalanceConfig, is_super: bool = false,
		tier_bonus: int = 0) -> GearItem:
	var rng := state.rng.stream(RngStreams.LOOT)
	var tier: int
	if is_super:
		tier = roll_super_tier(state.lifetime_ascensions(), catalog, rng, b)
	else:
		tier = roll_tier(stage, is_boss, state.lifetime_ascensions(), catalog, rng, b,
			RiftPerks.bonus(state, catalog, DefEnums.PerkEffect.RARITY_PCT) + Constellation.amount(state, catalog, StarNodeDef.Kind.RARITY_PCT))
	if tier == NO_DROP:
		return null
	var bases := Opening.drop_bases(state, stage, catalog, b) # Every base; in the opening, a run's first piece is a weapon.
	var def: GearDef = bases[rng.randi_range(0, bases.size() - 1)]
	var item := make_item(def, catalog.rarity(tier), stage, state.next_item_uid, rng, b)
	var below_artifact := catalog.rarities.size() - 1
	if tier_bonus > 0 and tier < below_artifact:
		# The lifted piece is made again on a generator of its own (a higher tier rolls more
		# stats), so the loot stream stands exactly where the plain drop left it.
		var bonus_rng := RandomNumberGenerator.new()
		bonus_rng.seed = ("%d:tier_bonus:%d" % [state.seed_value, state.next_item_uid]).hash()
		item = make_item(def, catalog.rarity(mini(tier + tier_bonus, below_artifact)), stage, state.next_item_uid, bonus_rng, b)
	state.next_item_uid += 1
	if item.special:
		item.effect = Artifacts.roll_effect(catalog, effect_rng(state.seed_value, item.uid))
	return item


## The generator an artifact's effect is rolled from: its own, seeded by the run and the piece.
## The loot stream is not drawn from, so every other roll of every drop is what it was before
## artifacts had effects.
static func effect_rng(seed_value: int, uid: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d:effect:%d" % [seed_value, uid]).hash()
	return rng


static func _weighted_upgrade(ascensions: int, catalog: Catalog, rng: RandomNumberGenerator) -> int:
	var total: int = 0
	for rarity: RarityDef in catalog.rarities:
		if rarity.weight > 0 and rarity.min_ascensions <= ascensions:
			total += rarity.weight
	var roll: int = rng.randi_range(0, total - 1)
	for rarity: RarityDef in catalog.rarities:
		if rarity.weight > 0 and rarity.min_ascensions <= ascensions:
			if roll < rarity.weight:
				return rarity.tier
			roll -= rarity.weight
	return catalog.common_tier()
