class_name Guide
extends RefCounted
## Guidance for the opening and beyond (ARCHITECTURE.md section 12): the one objective to work
## on now, the next thing to buy, the next thing an ascension unlocks, and one-time hints.
## All of it is read from the run as it stands, so an old save lands on the right objective at
## once; only which hints have been shown is saved (GameState.hints_seen). Every name here is
## a feature that exists, and every number comes from the balance or the catalog.

## Objectives, in the order a run meets them. The first one not yet done is the objective.
const FIRST_WIN: StringName = &"first_win"
const FIRST_WEAPON: StringName = &"first_weapon"
const FIRST_UPGRADE: StringName = &"first_upgrade"
const SECOND_UNIT: StringName = &"second_unit"
const FIRST_BOSS: StringName = &"first_boss"
const FULL_PARTY: StringName = &"full_party"
const ASCEND_LEVEL: StringName = &"ascend_level"
const FIRST_ASCENSION: StringName = &"first_ascension"
const FIRST_PERK: StringName = &"first_perk"
const NEXT_ASCENSION: StringName = &"next_ascension"
const FIRST_ARTIFACT: StringName = &"first_artifact"
const NEXT_BOSS: StringName = &"next_boss"
const OBJECTIVES: Array[StringName] = [FIRST_WIN, FIRST_WEAPON, FIRST_UPGRADE, SECOND_UNIT, FIRST_BOSS, FULL_PARTY,
	ASCEND_LEVEL, FIRST_ASCENSION, FIRST_PERK, FIRST_ARTIFACT, NEXT_ASCENSION, NEXT_BOSS]

## Hints, most pressing first. Each shows once per run and is then kept in the save.
const HINT_SPEED: StringName = &"speed"
const HINT_GEAR: StringName = &"gear"
const HINT_UPGRADE: StringName = &"upgrade"
const HINT_RECRUIT: StringName = &"recruit"
const HINT_WIPE: StringName = &"wipe"
const HINT_BOSS: StringName = &"boss"
const HINT_ASCEND: StringName = &"ascend"
const HINT_SHARDS: StringName = &"shards"
const HINT_ACTIVE: StringName = &"active"
const HINTS: Array[StringName] = [HINT_ASCEND, HINT_SHARDS, HINT_RECRUIT, HINT_UPGRADE, HINT_WIPE, HINT_BOSS, HINT_GEAR, HINT_SPEED, HINT_ACTIVE]

const KEY_ID: String = "id"
const KEY_TEXT: String = "text"
const KEY_HAVE: String = "have"
const KEY_NEED: String = "need"
const KEY_KIND: String = "kind"
const KEY_NAME: String = "name"
const KEY_COST: String = "cost"
const KEY_ASCENSION: String = "ascension"
const KEY_NAMES: String = "names"
const BUY_HIRE: StringName = &"hire"
const BUY_UPGRADE: StringName = &"upgrade"


# --- The objective -----------------------------------------------------------------------------

## The objective to show: {id, text, have, need}. `need` is 0 when it has no count to show.
static func objective(state: GameState, catalog: Catalog, b: BalanceConfig) -> Dictionary:
	for id: StringName in OBJECTIVES:
		if not is_done(id, state, catalog, b):
			return _describe(id, state, catalog, b)
	return _describe(NEXT_BOSS, state, catalog, b)


## Whether an objective is behind the run (or does not apply to it).
static func is_done(id: StringName, state: GameState, catalog: Catalog, b: BalanceConfig) -> bool:
	var ascended := state.lifetime_ascensions() > 0
	match id:
		FIRST_WIN:
			return ascended or state.best_stage > b.start_stage or int(state.records.get(Records.VICTORIES, 0)) > 0
		FIRST_WEAPON:
			return ascended or _wears(state, DefEnums.GearSlot.WEAPON)
		FIRST_UPGRADE:
			return _has_levels(state.upgrades)
		SECOND_UNIT:
			return state.roster.size() >= 2
		FIRST_BOSS:
			return ascended or state.best_stage > b.boss_every or int(state.records.get(Records.BOSSES, 0)) > 0
		FULL_PARTY:
			return state.party.size() >= b.party_size or state.roster.size() >= b.roster_max
		ASCEND_LEVEL:
			return ascended or AscensionRules.can_ascend(state, b)
		FIRST_ASCENSION:
			return ascended
		FIRST_PERK:
			# Skipped while the shards on hand buy nothing.
			return _has_levels(state.perks) or state.shards < cheapest_perk_cost(state, catalog)
		NEXT_ASCENSION:
			return next_unlock(state, catalog, b).is_empty()
		FIRST_ARTIFACT:
			return state.artifacts_seen or not _artifacts_can_drop(state, catalog)
	return false


static func _describe(id: StringName, state: GameState, catalog: Catalog, b: BalanceConfig) -> Dictionary:
	var text := ""
	var have: int = 0
	var need: int = 0
	match id:
		FIRST_WIN:
			text = "Win your first battle"
		FIRST_WEAPON:
			text = "Equip your first weapon"
			if _bag_has(state, DefEnums.GearSlot.WEAPON):
				text = "Equip a weapon from the bag (GEAR)"
		FIRST_UPGRADE:
			text = "Buy your first upgrade (UPGRADES)"
			have = state.gold
			need = cheapest_upgrade_cost(state, catalog)
		SECOND_UNIT:
			text = "Recruit a second unit (UPGRADES)"
			have = state.gold
			need = Recruiting.next_cost(state, b)
		FIRST_BOSS:
			text = "Beat the stage %d boss" % b.boss_every
			have = state.stage.stage
			need = b.boss_every
		FULL_PARTY:
			text = "Fill the squad: %d units fight at once" % b.party_size
			have = state.party.size()
			need = b.party_size
		ASCEND_LEVEL:
			text = "Reach level %d with any unit" % b.ascension_min_level
			have = state.highest_level()
			need = b.ascension_min_level
		FIRST_ASCENSION:
			text = "Ascend%s" % _unlock_tail(1, catalog, b)
		FIRST_PERK:
			text = "Spend Rift Shards on a Rift Perk (ASCEND)"
		NEXT_ASCENSION:
			var unlock := next_unlock(state, catalog, b)
			var target := int(unlock.get(KEY_ASCENSION, state.lifetime_ascensions() + 1))
			text = "Reach Ascension %d%s" % [target, _unlock_tail(target, catalog, b)]
			have = state.lifetime_ascensions()
			need = target
		FIRST_ARTIFACT:
			text = "Find your first artifact"
		_:
			var boss := next_boss_stage(state, b)
			text = "Beat the stage %d boss" % boss
			have = state.stage.stage
			need = boss
	return {KEY_ID: id, KEY_TEXT: text, KEY_HAVE: have, KEY_NEED: need}


## ": 2x speed, Blitz" for what ascension `n` unlocks ("" for nothing).
static func _unlock_tail(n: int, catalog: Catalog, b: BalanceConfig) -> String:
	var names := unlocks_at(n, catalog, b)
	return "" if names.is_empty() else ": " + ", ".join(names)


## The boss stage ahead of the deepest stage this save has reached.
static func next_boss_stage(state: GameState, b: BalanceConfig) -> int:
	return Blitz.boss_ahead(maxi(state.best_stage, state.stage.stage), b)


# --- The next buy and the next unlock ------------------------------------------------------------

## The cheapest thing gold buys next: a hire while the roster has room, or an upgrade level.
## {kind, name, cost}; empty when there is nothing to buy.
static func next_buy(state: GameState, catalog: Catalog, b: BalanceConfig) -> Dictionary:
	var out: Dictionary = {}
	if state.roster.size() < b.roster_max and state.roster.size() < catalog.units.size():
		out = {KEY_KIND: BUY_HIRE, KEY_NAME: "Recruit a unit", KEY_COST: Recruiting.next_cost(state, b)}
	for def: UpgradeDef in catalog.upgrades:
		if def.max_level > 0 and Upgrades.level(state, def.id) >= def.max_level:
			continue
		var cost := Upgrades.next_cost(state, def)
		if out.is_empty() or cost < int(out[KEY_COST]):
			out = {KEY_KIND: BUY_UPGRADE, KEY_NAME: "%s Lv %d" % [def.display_name, Upgrades.level(state, def.id) + 1],
				KEY_COST: cost, KEY_ID: def.id}
	return out


## The price of the cheapest upgrade level on offer (0 when every track is maxed).
static func cheapest_upgrade_cost(state: GameState, catalog: Catalog) -> int:
	var best: int = 0
	for def: UpgradeDef in catalog.upgrades:
		if def.max_level > 0 and Upgrades.level(state, def.id) >= def.max_level:
			continue
		var cost := Upgrades.next_cost(state, def)
		if best == 0 or cost < best:
			best = cost
	return best


## The price of the cheapest Rift Perk rank on offer (a huge figure when all are maxed).
static func cheapest_perk_cost(state: GameState, catalog: Catalog) -> int:
	var best: int = 1 << 60
	for def: RiftPerkDef in catalog.perks:
		if def.max_level > 0 and RiftPerks.level(state, def.id) >= def.max_level:
			continue
		best = mini(best, RiftPerks.next_cost(state, def))
	return best


## The next ascension that unlocks something: {ascension, names}; empty once nothing is left.
static func next_unlock(state: GameState, catalog: Catalog, b: BalanceConfig) -> Dictionary:
	var last := last_unlock_ascension(catalog, b)
	for n: int in range(state.lifetime_ascensions() + 1, last + 1):
		var names := unlocks_at(n, catalog, b)
		if not names.is_empty():
			return {KEY_ASCENSION: n, KEY_NAMES: names}
	return {}


## What reaching ascension `n` unlocks, by the names the game uses for them.
static func unlocks_at(n: int, catalog: Catalog, b: BalanceConfig) -> PackedStringArray:
	var out := PackedStringArray()
	if n <= 0:
		return out
	for index: int in range(1, b.speed_options.size()):
		if SpeedRules.unlock_at(index, b) == n:
			out.append("%dx speed" % b.speed_options[index])
	if b.blitz_unlock_ascensions == n:
		out.append("Blitz")
	if b.doctrine_unlock_ascensions == n:
		out.append("a Doctrine")
	if b.blitz_auto_ascensions == n:
		out.append("Auto blitz")
	if b.auto_sell_ascensions == n:
		out.append("Auto-sell")
	for rarity: RarityDef in catalog.rarities:
		if rarity.has_special_effect and rarity.weight > 0 and rarity.min_ascensions == n:
			out.append("Artifacts")
			break
	if b.keep_artifacts_ascensions == n:
		out.append("Artifact keeping")
	return out


## The last ascension that unlocks anything.
static func last_unlock_ascension(catalog: Catalog, b: BalanceConfig) -> int:
	var last: int = maxi(maxi(b.blitz_unlock_ascensions, b.blitz_auto_ascensions), maxi(b.auto_sell_ascensions, b.keep_artifacts_ascensions))
	last = maxi(last, b.doctrine_unlock_ascensions)
	for index: int in b.speed_options.size():
		last = maxi(last, SpeedRules.unlock_at(index, b))
	for rarity: RarityDef in catalog.rarities:
		if rarity.has_special_effect and rarity.weight > 0:
			last = maxi(last, rarity.min_ascensions)
	return last


# --- Hints ---------------------------------------------------------------------------------------

## The hints whose moment has come and that this run has not been shown, most pressing first.
static func due_hints(state: GameState, catalog: Catalog, b: BalanceConfig) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in HINTS:
		if not state.hints_seen.has(id) and hint_applies(id, state, catalog, b):
			out.append(id)
	return out


## Whether a hint's moment has come.
static func hint_applies(id: StringName, state: GameState, catalog: Catalog, b: BalanceConfig) -> bool:
	match id:
		HINT_SPEED:
			return true
		HINT_GEAR:
			return int(state.records.get(Records.DROPS, 0)) > 0
		HINT_UPGRADE:
			var cost := cheapest_upgrade_cost(state, catalog)
			return not _has_levels(state.upgrades) and cost > 0 and state.gold >= cost
		HINT_RECRUIT:
			return state.roster.size() == 1 and state.gold >= Recruiting.next_cost(state, b)
		HINT_WIPE:
			return int(state.records.get(Records.WIPES, 0)) > 0
		HINT_BOSS:
			return StageState.is_boss_stage(state.stage.stage, b)
		HINT_ASCEND:
			return state.lifetime_ascensions() == 0 and AscensionRules.can_ascend(state, b)
		HINT_ACTIVE:
			return b.active_hint_after_s > 0 and state.active_seconds >= b.active_hint_after_s
		HINT_SHARDS:
			return state.lifetime_ascensions() > 0 and not _has_levels(state.perks) and state.shards >= cheapest_perk_cost(state, catalog)
	return false


## A hint's one or two sentences.
static func hint_text(id: StringName, state: GameState, catalog: Catalog, b: BalanceConfig) -> String:
	match id:
		HINT_SPEED:
			var fastest := SpeedRules.fastest(state.lifetime_ascensions(), b)
			if fastest > 0:
				return "Battles now start at 1x, the pace they are meant to be watched at. You have unlocked up to %dx: pick it on the speed bar." % b.speed_options[fastest]
			var gates := PackedStringArray()
			for index: int in range(1, b.speed_options.size()):
				gates.append("%dx at Ascension %d" % [b.speed_options[index], SpeedRules.unlock_at(index, b)])
			return "Battles run at 1x so you can follow the fight. Faster speeds unlock by ascending: %s." % ", ".join(gates)
		HINT_GEAR:
			return "Gear equips itself when it is better. Open GEAR to compare pieces and swap them by hand."
		HINT_UPGRADE:
			return "You can afford an upgrade. Open UPGRADES and pick a track: every level is permanent."
		HINT_RECRUIT:
			return "You can hire a second unit. Open UPGRADES and choose who joins: up to %d fight at once." % b.party_size
		HINT_WIPE:
			return "A wipe sends the squad back %d stages to regroup. Hires, upgrades, and better gear break the wall." % b.wipe_knockback
		HINT_BOSS:
			return "A boss guards every %dth stage. Beat it to push on; losing only costs a few stages." % b.boss_every
		HINT_ASCEND:
			return "A unit reached level %d: you can ASCEND. Back to stage %d with a permanent bonus%s." % [
				b.ascension_min_level, b.start_stage, _unlock_tail(1, catalog, b).replace(": ", ", plus ")]
		HINT_ACTIVE:
			return "The dot by the stage shows you are here. Rifts and events only move while you play; your squad fights on either way."
		HINT_SHARDS:
			return "Ascending paid Rift Shards. Spend them on Rift Perks in ASCEND: they shape every run from here."
	return ""


# --- Helpers ---------------------------------------------------------------------------------------

static func _wears(state: GameState, slot: int) -> bool:
	for unit: Unit in state.roster:
		if unit.gear[slot] != null:
			return true
	return false


static func _bag_has(state: GameState, slot: int) -> bool:
	for item: GearItem in state.inventory.items:
		if item.slot == slot:
			return true
	return false


static func _has_levels(levels: Dictionary) -> bool:
	for id: Variant in levels:
		if int(levels[id]) > 0:
			return true
	return false


static func _artifacts_can_drop(state: GameState, catalog: Catalog) -> bool:
	for rarity: RarityDef in catalog.rarities:
		if rarity.has_special_effect and rarity.weight > 0 and rarity.min_ascensions <= state.lifetime_ascensions():
			return true
	return false
