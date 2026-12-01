class_name ExpeditionRules
extends RefCounted
## Expeditions (ARCHITECTURE.md section 21, change 84). A unit that is not in the active squad
## can be sent to one of the catalog's destinations (ExpeditionDef). It is gone for the
## destination's minutes of ACTIVE PLAY, then waits to be claimed: crafting materials
## (Materials), supplies, gold, and XP for the unit. Its level and mastery raise the chance of
## success and the size of the haul; both are fixed when it leaves.
##
## The away rule: advance() is called only with whole seconds the ActiveClock handed out, so an
## expedition stands still while the player is away, paused, or idle past the grace.
##
## Each expedition in GameState.expeditions is a Dictionary: "dest" (ExpeditionDef id), "unit"
## (UnitDef id), "left" and "total" (seconds of active play), "n" (its number, which seeds its
## outcome), "chance" and "reward" (percent, fixed at the start), and "stage" (the run's
## deepest stage then: what its gold and XP are worth).

enum Result { OK, UNKNOWN, LOCKED, NO_SLOT, IN_SQUAD, OUT, NOT_BACK }

const KEY_DEST: String = "dest"
const KEY_UNIT: String = "unit"
const KEY_LEFT: String = "left"
const KEY_TOTAL: String = "total"
const KEY_N: String = "n"
const KEY_CHANCE: String = "chance"
const KEY_REWARD: String = "reward"
const KEY_STAGE: String = "stage"
const SECONDS_PER_MINUTE: int = 60
const SEED: String = "expedition:%d:%d"


## What an expedition brought back (claim()).
class Outcome:
	extends RefCounted
	var dest: StringName = &""
	var unit: StringName = &""
	var success: bool = false
	var materials: PackedInt32Array = PackedInt32Array()
	var supplies: Array[StringName] = []
	var gold: int = 0
	var xp: int = 0
	var levels: int = 0 ## Levels the unit gained from the XP.


## Expeditions that may be out at once: the balance's, plus the Constellation's.
static func slots(state: GameState, catalog: Catalog, b: BalanceConfig) -> int:
	return b.expedition_slots + Constellation.amount(state, catalog, StarNodeDef.Kind.EXPEDITION_SLOT)


## Whether `def`'s environment is unlocked in this save (or its best stage has passed the mark).
static func is_open(state: GameState, def: ExpeditionDef, catalog: Catalog) -> bool:
	var env := catalog.find_environment(def.environment) if def != null else null
	return env != null and (state.unlocked_envs.has(env.id) or env.unlock_stage <= state.best_stage)


## Whether the unit is on an expedition (out, or back and not yet claimed).
static func is_out(state: GameState, unit_id: StringName) -> bool:
	return find(state, unit_id) >= 0


## The index of the unit's expedition, or -1.
static func find(state: GameState, unit_id: StringName) -> int:
	for i: int in state.expeditions.size():
		if StringName(str(state.expeditions[i].get(KEY_UNIT, ""))) == unit_id:
			return i
	return -1


static func is_back(expedition: Dictionary) -> bool:
	return int(expedition.get(KEY_LEFT, 0)) <= 0


## The chance, in percent, that `unit` succeeds at `def`: the destination's, raised by the
## unit's level and mastery.
static func success_pct(state: GameState, def: ExpeditionDef, unit: Unit, b: BalanceConfig) -> int:
	var from_level := mini(b.expedition_success_level_max, unit.level / maxi(1, b.expedition_level_step))
	return clampi(def.success_pct + from_level + b.expedition_success_mastery_pct * MasteryRules.level(state, unit.def_id, b), 0, IntMath.PERCENT)


## How large the haul is, in percent of the destination's: 100, raised by level and mastery.
static func reward_pct(state: GameState, unit: Unit, b: BalanceConfig) -> int:
	var from_level := mini(b.expedition_reward_level_max, unit.level / maxi(1, b.expedition_level_step))
	return IntMath.PERCENT + from_level + b.expedition_reward_mastery_pct * MasteryRules.level(state, unit.def_id, b)


## Why roster unit `roster_index` could not leave for `dest_id` now (OK when it could).
static func check_send(state: GameState, dest_id: StringName, roster_index: int, catalog: Catalog, b: BalanceConfig) -> Result:
	var def := catalog.find_expedition(dest_id)
	if def == null or roster_index < 0 or roster_index >= state.roster.size():
		return Result.UNKNOWN
	if not is_open(state, def, catalog):
		return Result.LOCKED
	if state.party.has(roster_index):
		return Result.IN_SQUAD
	if is_out(state, state.roster[roster_index].def_id):
		return Result.OUT
	if state.expeditions.size() >= slots(state, catalog, b):
		return Result.NO_SLOT
	return Result.OK


## Sends the unit. Changes nothing unless check_send() says OK.
static func send(state: GameState, dest_id: StringName, roster_index: int, catalog: Catalog, b: BalanceConfig) -> Result:
	var result := check_send(state, dest_id, roster_index, catalog, b)
	if result != Result.OK:
		return result
	var def := catalog.find_expedition(dest_id)
	var unit := state.roster[roster_index]
	var seconds := def.minutes * SECONDS_PER_MINUTE
	state.expeditions.append({
		KEY_DEST: String(def.id), KEY_UNIT: String(unit.def_id), KEY_LEFT: seconds, KEY_TOTAL: seconds, KEY_N: state.expedition_count,
		KEY_CHANCE: success_pct(state, def, unit, b), KEY_REWARD: reward_pct(state, unit, b), KEY_STAGE: maxi(b.start_stage, state.run_best_stage),
	})
	state.expedition_count += 1
	return Result.OK


## Moves every expedition on by `seconds` of active play. Returns the indices that came back.
static func advance(state: GameState, seconds: int) -> PackedInt32Array:
	var back := PackedInt32Array()
	if seconds <= 0:
		return back
	for i: int in state.expeditions.size():
		var left := int(state.expeditions[i].get(KEY_LEFT, 0))
		if left <= 0:
			continue
		left = maxi(0, left - seconds)
		state.expeditions[i][KEY_LEFT] = left
		if left == 0:
			back.append(i)
	return back


## Calls expedition `index` home early: the unit is free again and brings nothing.
static func recall(state: GameState, index: int) -> Result:
	if index < 0 or index >= state.expeditions.size():
		return Result.UNKNOWN
	state.expeditions.remove_at(index)
	return Result.OK


## What expedition `index` will bring, without changing anything: the same roll claim() makes.
static func outcome(state: GameState, index: int, catalog: Catalog, b: BalanceConfig) -> Outcome:
	var out := Outcome.new()
	if index < 0 or index >= state.expeditions.size():
		return out
	var expedition := state.expeditions[index]
	var def := catalog.find_expedition(StringName(str(expedition.get(KEY_DEST, ""))))
	out.dest = def.id if def != null else &""
	out.unit = StringName(str(expedition.get(KEY_UNIT, "")))
	out.materials.resize(Materials.GRADES)
	if def == null:
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = (SEED % [state.rng.base_seed, int(expedition.get(KEY_N, 0))]).hash()
	out.success = rng.randi_range(0, IntMath.PERCENT - 1) < int(expedition.get(KEY_CHANCE, 0))
	var share := int(expedition.get(KEY_REWARD, IntMath.PERCENT))
	if not out.success:
		share = IntMath.apply_pct(share, b.expedition_fail_pct)
	for grade: int in Materials.GRADES:
		var base: int = def.materials[grade] if grade < def.materials.size() else 0
		var swing := rng.randi_range(b.expedition_swing_min_pct, b.expedition_swing_max_pct)
		out.materials[grade] = IntMath.apply_pct(IntMath.apply_pct(base, share), swing)
	var stage := int(expedition.get(KEY_STAGE, b.start_stage))
	out.gold = IntMath.apply_pct(def.gold_kills * Economy.gold_per_kill(stage, state.ascension.count, false, b), share)
	out.xp = IntMath.apply_pct(def.xp_victories * Progression.victory_xp(stage, false, b), share)
	if out.success:
		var total: int = 0
		for item: ConsumableDef in catalog.consumables:
			total += item.drop_weight
		for _i: int in def.supplies if total > 0 else 0:
			var pick := rng.randi_range(0, total - 1)
			for item: ConsumableDef in catalog.consumables:
				pick -= item.drop_weight
				if pick < 0:
					out.supplies.append(item.id)
					break
	return out


## Brings expedition `index` home and pays what it earned (null, changing nothing, unless it
## is back). Supplies past the bag's room are left behind and dropped from the outcome.
static func claim(state: GameState, index: int, catalog: Catalog, b: BalanceConfig) -> Outcome:
	if index < 0 or index >= state.expeditions.size() or not is_back(state.expeditions[index]):
		return null
	var out := outcome(state, index, catalog, b)
	state.expeditions.remove_at(index)
	for grade: int in Materials.GRADES:
		Materials.add(state, grade, out.materials[grade])
	state.gold += out.gold
	var kept: Array[StringName] = []
	for id: StringName in out.supplies:
		if Supplies.add(state, catalog.find_consumable(id)) > 0:
			kept.append(id)
	out.supplies = kept
	for unit: Unit in state.roster:
		if unit.def_id == out.unit and out.xp > 0:
			out.levels = Progression.add_xp(unit, out.xp, b)
	return out
