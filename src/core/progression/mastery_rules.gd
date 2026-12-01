class_name MasteryRules
extends RefCounted
## Unit mastery (ARCHITECTURE.md section 21, change 83). Every unit has a mastery level, 0 to
## the length of BalanceConfig.mastery_xp, earned in seconds of active play spent in the active
## squad (GameState.mastery, by unit id). It belongs to the unit, not to the run: hiring the
## unit again after an ascension or a transcendence finds it where it was.
##
## Each level adds mastery_hp_pct % max HP and mastery_damage_pct % damage. At
## mastery_skill_level the unit fights with a second active skill (UnitDef.mastery_skill) on
## its own cadence, and at the top level it awakens: UnitDef.awakened_passive, and
## Combatant.awakened for the views.
##
## The away rule: grant() is called only for whole seconds the ActiveClock handed out, so
## time away, catch-up, and a game left open and untouched earn nothing.


static func max_level(b: BalanceConfig) -> int:
	return b.mastery_xp.size()


## The mastery level `xp` seconds have reached.
static func level_for(xp: int, b: BalanceConfig) -> int:
	var level: int = 0
	for need: int in b.mastery_xp:
		if xp < need:
			break
		level += 1
	return level


static func xp(state: GameState, def_id: StringName) -> int:
	return int(state.mastery.get(def_id, 0))


static func level(state: GameState, def_id: StringName, b: BalanceConfig) -> int:
	return level_for(xp(state, def_id), b)


static func has_skill(mastery: int, b: BalanceConfig) -> bool:
	return mastery >= b.mastery_skill_level


static func is_awakened(mastery: int, b: BalanceConfig) -> bool:
	return mastery >= max_level(b) and max_level(b) > 0


## Seconds into the current level and seconds the level takes, as [have, need]; [1, 1] at the
## top level (a full bar).
static func progress(state: GameState, def_id: StringName, b: BalanceConfig) -> PackedInt32Array:
	var have := xp(state, def_id)
	var mastery := level_for(have, b)
	if mastery >= max_level(b):
		return PackedInt32Array([1, 1])
	var floor_xp: int = b.mastery_xp[mastery - 1] if mastery > 0 else 0
	return PackedInt32Array([have - floor_xp, b.mastery_xp[mastery] - floor_xp])


## The units fighting now: the active squad's ids, in slot order.
static func fielded(state: GameState) -> Array[StringName]:
	var out: Array[StringName] = []
	for index: int in state.party:
		if index >= 0 and index < state.roster.size():
			out.append(state.roster[index].def_id)
	return out


## Adds `seconds` of active play to every unit in `def_ids` (never past the top level's mark).
## Returns the ids that reached a new level.
static func grant(state: GameState, def_ids: Array[StringName], seconds: int, b: BalanceConfig) -> Array[StringName]:
	var rose: Array[StringName] = []
	var top := max_level(b)
	if seconds <= 0 or top <= 0:
		return rose
	var cap: int = b.mastery_xp[top - 1]
	for id: StringName in def_ids:
		var before := xp(state, id)
		if before >= cap:
			continue
		var after := mini(cap, before + seconds)
		state.mastery[id] = after
		if level_for(after, b) > level_for(before, b):
			rose.append(id)
	return rose


## Puts `mastery` levels on a fighter that CombatantFactory.from_unit built for `def`.
static func apply(c: Combatant, def: UnitDef, mastery: int, b: BalanceConfig) -> void:
	mastery = clampi(mastery, 0, max_level(b))
	if mastery <= 0:
		return
	c.max_hp = IntMath.apply_pct(c.max_hp, IntMath.PERCENT + b.mastery_hp_pct * mastery)
	c.hp = c.max_hp
	c.damage_pct += b.mastery_damage_pct * mastery
	if has_skill(mastery, b) and def.mastery_skill != null:
		c.mastery_skill = def.mastery_skill
	if is_awakened(mastery, b):
		c.awakened = true
		CombatantFactory.add_passive(c, def.awakened_passive, b)


## The XP that puts a unit exactly at `mastery` (dev args and tools).
static func xp_for(mastery: int, b: BalanceConfig) -> int:
	mastery = clampi(mastery, 0, max_level(b))
	return b.mastery_xp[mastery - 1] if mastery > 0 else 0
