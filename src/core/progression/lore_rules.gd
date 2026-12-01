class_name LoreRules
extends RefCounted
## The lore log (ARCHITECTURE.md section 21, change 88): forty entries (LoreDef), each unlocked
## by something the save has done. No mechanics: an entry is text. GameState.lore holds the ids
## unlocked, in the order they came; GameState.lore_unread those not yet read.
##
## sync() never runs inside catch-up: what time away earned is unlocked when the player is
## back, and the return summary says how many wait.


## Whether the save has done what `def` asks.
static func earned(state: GameState, def: LoreDef, catalog: Catalog, b: BalanceConfig) -> bool:
	match def.trigger:
		LoreDef.Trigger.STAGE:
			return state.best_stage >= def.amount
		LoreDef.Trigger.SUPER_BOSSES:
			return super_bosses(state, catalog) >= def.amount
		LoreDef.Trigger.MYTHIC:
			var mythic := MythicRules.roster_find(catalog, def.key)
			return mythic != null and MythicRules.kills(state, mythic) > 0
		LoreDef.Trigger.MYTHICS:
			return mythics_slain(state, catalog) >= def.amount
		LoreDef.Trigger.RIFT_TIER:
			return state.rift_tier >= def.amount
		LoreDef.Trigger.TRANSCENDS:
			return state.transcends >= def.amount
		LoreDef.Trigger.AWAKENED:
			return awakened(state, b) >= def.amount
	return false


## Different super bosses this save has beaten.
static func super_bosses(state: GameState, catalog: Catalog) -> int:
	var count: int = 0
	for id: StringName in state.boss_kills:
		var def := catalog.find_enemy(id)
		if def != null and def.is_super and state.boss_kills[id] > 0:
			count += 1
	return count


## Different mythics this save has slain.
static func mythics_slain(state: GameState, catalog: Catalog) -> int:
	var count: int = 0
	if catalog.mythic_roster != null:
		for mythic: MythicDef in catalog.mythic_roster.mythics:
			count += int(MythicRules.kills(state, mythic) > 0)
	return count


## Units at the top mastery level.
static func awakened(state: GameState, b: BalanceConfig) -> int:
	var count: int = 0
	for id: StringName in state.mastery:
		count += int(MasteryRules.is_awakened(MasteryRules.level(state, id, b), b))
	return count


## Unlocks every entry the save has earned and does not hold yet, marks it unread, and returns
## the new ids in catalog order.
static func sync(state: GameState, catalog: Catalog, b: BalanceConfig) -> Array[StringName]:
	var fresh: Array[StringName] = []
	for def: LoreDef in catalog.lore:
		if not state.lore.has(def.id) and earned(state, def, catalog, b):
			state.lore.append(def.id)
			state.lore_unread.append(def.id)
			fresh.append(def.id)
	return fresh


static func is_known(state: GameState, id: StringName) -> bool:
	return state.lore.has(id)


## Marks every entry read. Returns how many were unread.
static func read_all(state: GameState) -> int:
	var count := state.lore_unread.size()
	state.lore_unread.clear()
	return count


## How an entry that is still locked is earned, in a sentence.
static func hint(def: LoreDef, catalog: Catalog, b: BalanceConfig) -> String:
	match def.trigger:
		LoreDef.Trigger.STAGE:
			return "Reach stage %d." % def.amount
		LoreDef.Trigger.SUPER_BOSSES:
			return "Beat a super boss." if def.amount == 1 else "Beat %d different super bosses." % def.amount
		LoreDef.Trigger.MYTHIC:
			return "Slay a mythic you have not slain yet."
		LoreDef.Trigger.MYTHICS:
			return "Slay a mythic boss." if def.amount == 1 else "Slay %d different mythic bosses." % def.amount
		LoreDef.Trigger.RIFT_TIER:
			return "Clear a rift at tier %d." % def.amount
		LoreDef.Trigger.TRANSCENDS:
			return "Transcend." if def.amount == 1 else "Transcend %d times." % def.amount
		LoreDef.Trigger.AWAKENED:
			return "Awaken a unit (mastery %d)." % MasteryRules.max_level(b) if def.amount == 1 else "Awaken %d units." % def.amount
	return ""
