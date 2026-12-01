class_name ForgeRules
extends RefCounted
## Salvage and the Forge (ARCHITECTURE.md section 21, change 86).
##
## Salvage turns a bag piece into crafting materials (Materials) of its rarity's grade, as a
## sale turns it into gold, under the same protections: never a relic, a protected piece only
## after the player has agreed to that piece, and never a protected piece in a bulk salvage.
##
## The Forge changes one piece, in the bag or worn (never a relic):
##   REROLL   every bonus stat of the piece is rolled again, except one the player locks
##            (the lock costs Void Cores). Materials of the piece's grade and gold, both rising
##            with every reroll that piece has had.
##   TIER_UP  one rarity tier higher: a larger main stat and one more bonus stat. Materials of
##            the new tier's grade and gold. Never into the artifact tier, and at most
##            forge_tier_ups times a piece.
##   EFFECT   an artifact's effect is rolled again (never the same one). Void Cores and the
##            top grade of materials, rising like a reroll.
## Every result comes from a generator seeded with the save's seed, the piece's uid and how
## often it has been forged, so preview() shows exactly what apply() will do, and neither
## touches the loot stream.

enum Action { REROLL, TIER_UP, EFFECT }
enum Result { OK, UNKNOWN, RELIC, NOTHING, BAD_LOCK, COST }
enum Salvage { DONE, NOT_IN_BAG, RELIC, PROTECTED }

const NO_LOCK: int = -1
const SEED: String = "%d:forge:%d:%d:%d"


## What a forge action costs.
class Cost:
	extends RefCounted
	var gold: int = 0
	var cores: int = 0
	var materials: PackedInt32Array = PackedInt32Array([0, 0, 0])


## The Materials grade a rarity tier belongs to: two tiers a grade.
static func grade_of(tier: int) -> int:
	return clampi((tier - 1) / 2, 0, Materials.GRADES - 1)


# --- Salvage ----------------------------------------------------------------------------------

## What salvaging `item` yields, per grade.
static func salvage_yield(item: GearItem, b: BalanceConfig) -> PackedInt32Array:
	var out := PackedInt32Array([0, 0, 0])
	var index := clampi(item.tier - 1, 0, b.salvage_amounts.size() - 1)
	if not b.salvage_amounts.is_empty():
		out[grade_of(item.tier)] = b.salvage_amounts[index]
	return out


## Whether one bag piece can be salvaged by hand, and if not, why (as Selling.check_one).
static func check_salvage(state: GameState, uid: int, confirmed: bool = false) -> Salvage:
	var item := state.inventory.find(uid)
	if item == null:
		return Salvage.NOT_IN_BAG
	if item.relic:
		return Salvage.RELIC
	if item.protected and not confirmed:
		return Salvage.PROTECTED
	return Salvage.DONE


## Salvages one bag piece. Returns what it yielded per grade; all zero when it was refused.
static func salvage_one(state: GameState, uid: int, b: BalanceConfig, confirmed: bool = false) -> PackedInt32Array:
	if check_salvage(state, uid, confirmed) != Salvage.DONE:
		return PackedInt32Array([0, 0, 0])
	var picked: Array[GearItem] = [state.inventory.find(uid)]
	return _salvage(state, picked, b)


## What a bulk salvage would yield: every junk piece (Selling.junk: never a relic, never a
## protected piece, never an artifact the run keeps).
static func junk_yield(state: GameState, catalog: Catalog, b: BalanceConfig) -> PackedInt32Array:
	var out := PackedInt32Array([0, 0, 0])
	for item: GearItem in Selling.junk(state, catalog, b):
		var gain := salvage_yield(item, b)
		for grade: int in Materials.GRADES:
			out[grade] += gain[grade]
	return out


## Salvages every junk piece. Returns [pieces, grade 0, grade 1, grade 2].
static func salvage_junk(state: GameState, catalog: Catalog, b: BalanceConfig) -> PackedInt32Array:
	var items := Selling.junk(state, catalog, b)
	var gain := _salvage(state, items, b)
	return PackedInt32Array([items.size(), gain[0], gain[1], gain[2]])


static func _salvage(state: GameState, items: Array[GearItem], b: BalanceConfig) -> PackedInt32Array:
	var out := PackedInt32Array([0, 0, 0])
	for item: GearItem in items:
		var gain := salvage_yield(item, b)
		for grade: int in Materials.GRADES:
			out[grade] += gain[grade]
			Materials.add(state, grade, gain[grade])
		state.inventory.remove(item.uid)
	return out


# --- The Forge --------------------------------------------------------------------------------

## The highest tier a tier-up can reach: the one below the artifact tier.
static func top_tier(catalog: Catalog) -> int:
	var top: int = 0
	for def: RarityDef in catalog.rarities:
		if not def.has_special_effect:
			top = maxi(top, def.tier)
	return top


## Why `action` cannot be done to `item` whatever the player holds (OK when it can).
static func fits(item: GearItem, action: Action, lock: int, catalog: Catalog, b: BalanceConfig) -> Result:
	if item == null:
		return Result.UNKNOWN
	if item.relic:
		return Result.RELIC
	match action:
		Action.REROLL:
			if item.affix_abilities.is_empty():
				return Result.NOTHING
			if lock != NO_LOCK and (lock < 0 or lock >= item.affix_abilities.size() or item.affix_abilities.size() < 2):
				return Result.BAD_LOCK
		Action.TIER_UP:
			if lock != NO_LOCK:
				return Result.BAD_LOCK
			if item.is_artifact() or item.tier >= top_tier(catalog) or item.tier_ups >= b.forge_tier_ups:
				return Result.NOTHING
		Action.EFFECT:
			if lock != NO_LOCK:
				return Result.BAD_LOCK
			if not item.is_artifact() or catalog.artifact_effects.size() < 2:
				return Result.NOTHING
	return Result.OK


## What `action` on `item` costs now (zero for an action that does not fit).
static func cost(item: GearItem, action: Action, lock: int, catalog: Catalog, b: BalanceConfig) -> Cost:
	var out := Cost.new()
	if fits(item, action, lock, catalog, b) != Result.OK:
		return out
	var times := 1 + item.rerolls
	var worth := Selling.value(item, catalog, b)
	match action:
		Action.REROLL:
			out.materials[grade_of(item.tier)] = b.forge_reroll_materials * times
			out.gold = IntMath.apply_pct(worth, b.forge_reroll_gold_pct) * times
			if lock != NO_LOCK:
				out.cores = b.forge_lock_cores
		Action.TIER_UP:
			var index := clampi(item.tier - 1, 0, b.forge_tier_materials.size() - 1)
			out.materials[grade_of(item.tier + 1)] = b.forge_tier_materials[index] if not b.forge_tier_materials.is_empty() else 0
			out.gold = IntMath.apply_pct(worth, b.forge_tier_gold_pct)
		Action.EFFECT:
			out.materials[Materials.GRADES - 1] = b.forge_effect_materials * times
			out.cores = b.forge_effect_cores * times
	return out


static func can_pay(state: GameState, price: Cost) -> bool:
	if state.gold < price.gold or state.void_cores < price.cores:
		return false
	for grade: int in Materials.GRADES:
		if Materials.count(state, grade) < price.materials[grade]:
			return false
	return true


## The piece as `action` would leave it: a copy, the original untouched. Null when the action
## does not fit. The same call with the same save gives the same piece, and apply() makes it.
static func preview(state: GameState, item: GearItem, action: Action, lock: int, catalog: Catalog, b: BalanceConfig) -> GearItem:
	if fits(item, action, lock, catalog, b) != Result.OK:
		return null
	var out := GearItem.from_dict(item.to_dict())
	var rng := RandomNumberGenerator.new()
	rng.seed = (SEED % [state.rng.base_seed, item.uid, int(action), item.rerolls + item.tier_ups]).hash()
	match action:
		Action.REROLL:
			_reroll(out, lock, rng)
			out.rerolls += 1
		Action.TIER_UP:
			var old := catalog.rarity(item.tier)
			var new := catalog.rarity(item.tier + 1)
			out.tier = new.tier
			out.main_value = item.main_value * new.main_pct / maxi(1, old.main_pct)
			var value := IntMath.linear_x100(b.affix_base, b.affix_per_ilvl_x100, item.item_level)
			for _i: int in maxi(0, new.bonus_stats - item.affix_abilities.size()):
				var free := _free_abilities(out, NO_LOCK)
				if free.is_empty():
					break
				out.affix_abilities.append(free[rng.randi_range(0, free.size() - 1)])
				out.affix_values.append(value)
			out.tier_ups += 1
		Action.EFFECT:
			var now := Artifacts.effect_id(item)
			var total: int = 0
			for def: ArtifactEffectDef in catalog.artifact_effects:
				if def.id != now:
					total += maxi(0, def.weight)
			var roll := rng.randi_range(0, maxi(1, total) - 1)
			for def: ArtifactEffectDef in catalog.artifact_effects:
				if def.id == now:
					continue
				if roll < maxi(0, def.weight):
					out.effect = def.id
					break
				roll -= maxi(0, def.weight)
			out.rerolls += 1
	return out


## Every bonus stat but the locked one becomes an ability the piece does not already carry
## (and not the one it was), where there is one to take.
static func _reroll(item: GearItem, lock: int, rng: RandomNumberGenerator) -> void:
	var before := item.affix_abilities.duplicate()
	var kept: Array[int] = []
	if lock != NO_LOCK:
		kept.append(before[lock])
	for i: int in before.size():
		if i == lock:
			continue
		var pool: Array[int] = []
		for ability: AbilityBlock.Ability in AbilityBlock.ALL:
			if int(ability) != before[i] and not kept.has(int(ability)):
				pool.append(int(ability))
		if pool.is_empty():
			kept.append(before[i])
			continue
		var pick := pool[rng.randi_range(0, pool.size() - 1)]
		item.affix_abilities[i] = pick
		kept.append(pick)


## The abilities `item` has no bonus stat for yet.
static func _free_abilities(item: GearItem, _lock: int) -> Array[int]:
	var out: Array[int] = []
	for ability: AbilityBlock.Ability in AbilityBlock.ALL:
		if not item.affix_abilities.has(int(ability)):
			out.append(int(ability))
	return out


## Why the action cannot be done now (OK when it can): the piece, the action, then the price.
static func check(state: GameState, uid: int, action: Action, lock: int, catalog: Catalog, b: BalanceConfig) -> Result:
	var item := Artifacts.find_piece(state, uid)
	var fit := fits(item, action, lock, catalog, b)
	if fit != Result.OK:
		return fit
	return Result.OK if can_pay(state, cost(item, action, lock, catalog, b)) else Result.COST


## Pays for the action and changes the piece into its preview. Anything but OK changes nothing.
static func apply(state: GameState, uid: int, action: Action, lock: int, catalog: Catalog, b: BalanceConfig) -> Result:
	var result := check(state, uid, action, lock, catalog, b)
	if result != Result.OK:
		return result
	var item := Artifacts.find_piece(state, uid)
	var price := cost(item, action, lock, catalog, b)
	var made := preview(state, item, action, lock, catalog, b)
	state.gold -= price.gold
	state.void_cores -= price.cores
	for grade: int in Materials.GRADES:
		Materials.spend(state, grade, price.materials[grade])
	item.tier = made.tier
	item.main_value = made.main_value
	item.affix_abilities = made.affix_abilities
	item.affix_values = made.affix_values
	item.effect = made.effect
	item.rerolls = made.rerolls
	item.tier_ups = made.tier_ups
	return Result.OK
