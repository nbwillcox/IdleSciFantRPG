class_name Selling
extends RefCounted
## Selling from the bag (ARCHITECTURE.md section 3). A bag piece is junk when it would not
## improve any roster unit, by the same score auto-equip uses. Artifacts are never junk; they
## sell on their own button (mythic relics never sell), and their rarity's sell_pct makes them worth about 10x anything else.
## Price: (sell_base + sell_per_item_level x item level) x the rarity's sell_pct.
## From auto_sell_ascensions the player can have junk and bag artifacts sell as they drop
## (StageLoop, after auto-equip has taken any upgrade). From keep_artifacts_ascensions,
## ascending sells the bag's artifacts and junk and keeps worn artifacts (AscensionRules).
##
## Protection (GearItem.protected, set by the player on one piece): a protected piece is never
## junk and never in the artifact sale, so no bulk sale and no auto-sell takes it. Selling it by
## hand (sell_one) is refused until the player confirms that very sale. An ascension still
## resets the bag as it always has: what it sells there includes protected pieces, which would
## otherwise simply be lost.

## sell_one() answers.
enum One { SOLD, NOT_IN_BAG, RELIC, PROTECTED }


static func value(item: GearItem, catalog: Catalog, b: BalanceConfig) -> int:
	var gold: int = IntMath.linear_x100(b.sell_base, b.sell_per_item_level_x100, item.item_level)
	return IntMath.apply_pct(gold, catalog.rarity(item.tier).sell_pct)


static func is_junk(state: GameState, item: GearItem, catalog: Catalog, b: BalanceConfig, heed_protection: bool = true) -> bool:
	if item.special or (heed_protection and item.protected):
		return false
	for unit: Unit in state.roster:
		var worn: GearItem = unit.gear[item.slot]
		if worn == null:
			return false
		var channel := catalog.find_unit(unit.def_id).channel
		if GearMath.item_score(item, channel, b) > GearMath.item_score(worn, channel, b):
			return false
	return true


static func junk(state: GameState, catalog: Catalog, b: BalanceConfig) -> Array[GearItem]:
	var out: Array[GearItem] = []
	for item: GearItem in state.inventory.items:
		if is_junk(state, item, catalog, b):
			out.append(item)
	return out


static func junk_value(state: GameState, catalog: Catalog, b: BalanceConfig) -> int:
	return total_value(junk(state, catalog, b), catalog, b)


## Every artifact in the bag the artifact sale takes: not relics, not protected pieces. Worn
## artifacts are not in the bag, so they are never sold.
static func artifacts(state: GameState, heed_protection: bool = true) -> Array[GearItem]:
	var out: Array[GearItem] = []
	for item: GearItem in state.inventory.items:
		if item.special and not item.relic and not (heed_protection and item.protected):
			out.append(item)
	return out


## The protected pieces in the bag (what the bulk sales leave alone).
static func protected_pieces(state: GameState) -> Array[GearItem]:
	var out: Array[GearItem] = []
	for item: GearItem in state.inventory.items:
		if item.protected:
			out.append(item)
	return out


## True once the player can turn auto-sell on.
static func auto_sell_unlocked(state: GameState, b: BalanceConfig) -> bool:
	return state.lifetime_ascensions() >= b.auto_sell_ascensions


## True once ascending keeps worn artifacts and sells the bag's artifacts and junk.
static func keeps_artifacts(state: GameState, b: BalanceConfig) -> bool:
	return state.lifetime_ascensions() >= b.keep_artifacts_ascensions


## What ascending now would sell: every bag artifact and every junk piece (nothing before
## keep_artifacts_ascensions). Ordinary pieces some unit could use are reset as before.
static func ascension_sale(state: GameState, catalog: Catalog, b: BalanceConfig) -> Array[GearItem]:
	var out: Array[GearItem] = []
	if not keeps_artifacts(state, b):
		return out
	for item: GearItem in state.inventory.items:
		if item.relic:
			continue
		if item.special or is_junk(state, item, catalog, b, false):
			out.append(item)
	return out


static func total_value(items: Array[GearItem], catalog: Catalog, b: BalanceConfig) -> int:
	var total: int = 0
	for item: GearItem in items:
		total += value(item, catalog, b)
	return total


## Sells every junk piece for gold. Returns [pieces sold, gold earned].
static func sell_junk(state: GameState, catalog: Catalog, b: BalanceConfig) -> PackedInt32Array:
	return _sell(state, junk(state, catalog, b), catalog, b)


## Sells every artifact in the bag for gold. Returns [pieces sold, gold earned].
static func sell_artifacts(state: GameState, catalog: Catalog, b: BalanceConfig) -> PackedInt32Array:
	return _sell(state, artifacts(state), catalog, b)


## Sells what ascending sells (ascension_sale). Returns [pieces sold, gold earned].
static func sell_for_ascension(state: GameState, catalog: Catalog, b: BalanceConfig) -> PackedInt32Array:
	return _sell(state, ascension_sale(state, catalog, b), catalog, b)


## The bag pieces a manual bulk sale of this kind covers now: junk, or (with `artifacts`) every
## bag artifact. Worn pieces are never in the bag, so never covered.
static func eligible(state: GameState, artifacts_only: bool, catalog: Catalog, b: BalanceConfig) -> Array[GearItem]:
	return artifacts(state) if artifacts_only else junk(state, catalog, b)


## Sells exactly the pieces with these uids, if every one is still in the bag and still eligible
## for this kind of sale; otherwise sells nothing (the player confirmed a different set). Pieces
## that became eligible after the confirmation are not sold. Returns [pieces sold, gold earned],
## or [-1, 0] when the set changed.
static func sell_confirmed(state: GameState, uids: PackedInt32Array, artifacts_only: bool, catalog: Catalog,
		b: BalanceConfig) -> PackedInt32Array:
	var now: Dictionary[int, GearItem] = {}
	for item: GearItem in eligible(state, artifacts_only, catalog, b):
		now[item.uid] = item
	var picked: Array[GearItem] = []
	for uid: int in uids:
		if not now.has(uid):
			return PackedInt32Array([-1, 0])
		if not picked.has(now[uid]): # A repeated uid counts once.
			picked.append(now[uid])
	return _sell(state, picked, catalog, b)


## Whether one bag piece can be sold by hand, and if not, why. A protected piece answers
## PROTECTED until `confirmed` says the player has agreed to sell that piece.
static func check_one(state: GameState, uid: int, confirmed: bool = false) -> One:
	var item := state.inventory.find(uid)
	if item == null:
		return One.NOT_IN_BAG
	if item.relic:
		return One.RELIC
	if item.protected and not confirmed:
		return One.PROTECTED
	return One.SOLD


## Sells one bag piece by hand, whatever it is worth to the squad (never a relic). Returns
## [answer, gold earned]; anything but SOLD changes nothing.
static func sell_one(state: GameState, uid: int, catalog: Catalog, b: BalanceConfig, confirmed: bool = false) -> PackedInt32Array:
	var answer := check_one(state, uid, confirmed)
	if answer != One.SOLD:
		return PackedInt32Array([answer, 0])
	var picked: Array[GearItem] = [state.inventory.find(uid)]
	return PackedInt32Array([One.SOLD, _sell(state, picked, catalog, b)[1]])


static func _sell(state: GameState, items: Array[GearItem], catalog: Catalog, b: BalanceConfig) -> PackedInt32Array:
	var gold := total_value(items, catalog, b)
	for item: GearItem in items:
		state.inventory.remove(item.uid)
	state.gold += gold
	return PackedInt32Array([items.size(), gold])
