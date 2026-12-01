class_name Achievements
extends RefCounted
## Local achievements (ARCHITECTURE.md section 14): which are earned, kept in the save
## (GameState.achievements: id -> ticks played when it was earned), never taken back. Pure
## rules; Game awards them, tells the screen, and passes them to a platform adapter when one
## exists (PlatformServices).


static func is_earned(state: GameState, id: StringName) -> bool:
	return state.achievements.has(id)


static func earned_count(state: GameState, catalog: Catalog) -> int:
	var total: int = 0
	for def: AchievementDef in catalog.achievements:
		total += int(is_earned(state, def.id))
	return total


## How far the run is toward `def`, in the unit its amount is in (0 or 1 for yes-or-no ones).
static func progress(state: GameState, def: AchievementDef, b: BalanceConfig) -> int:
	match def.kind:
		AchievementDef.Kind.BOSSES:
			return int(state.records.get(Records.BOSSES, 0))
		AchievementDef.Kind.ASCENSIONS:
			return state.lifetime_ascensions()
		AchievementDef.Kind.ARTIFACTS:
			return int(state.records.get(Records.ARTIFACTS, 0))
		AchievementDef.Kind.BEST_STAGE:
			return state.best_stage
		AchievementDef.Kind.ROSTER:
			return state.roster.size()
		AchievementDef.Kind.BLITZ:
			return int(Blitz.is_unlocked(state, b))
		AchievementDef.Kind.DOCTRINE:
			return int(state.doctrine != &"")
		AchievementDef.Kind.EFFECTS:
			return state.journal_effects.size()
		AchievementDef.Kind.FIRST_TRY_BOSS_1X:
			return int(is_earned(state, def.id))
		AchievementDef.Kind.MANUAL_BOSSES:
			return int(state.records.get(Records.MANUAL_BOSSES, 0))
		AchievementDef.Kind.MANUAL_SUPERS:
			return int(state.records.get(Records.MANUAL_SUPERS, 0))
	return 0


## Whether the run's state meets `def`. Never true for the kinds only the driver can judge.
static func is_met(state: GameState, def: AchievementDef, b: BalanceConfig) -> bool:
	if def.kind == AchievementDef.Kind.FIRST_TRY_BOSS_1X:
		return false
	return progress(state, def, b) >= maxi(1, def.amount)


## The achievements the run's state has met and not been given yet.
static func newly_met(state: GameState, catalog: Catalog, b: BalanceConfig) -> Array[AchievementDef]:
	var out: Array[AchievementDef] = []
	for def: AchievementDef in catalog.achievements:
		if not is_earned(state, def.id) and is_met(state, def, b):
			out.append(def)
	return out


## Records `id` as earned, stamped with the ticks played. Returns false when it already was.
static func award(state: GameState, id: StringName) -> bool:
	if is_earned(state, id):
		return false
	state.achievements[id] = int(state.records.get(Records.TICKS, 0))
	return true


## "3 / 10" for a counted achievement not earned yet; "" for a yes-or-no one.
static func progress_text(state: GameState, def: AchievementDef, b: BalanceConfig) -> String:
	if def.amount <= 1 or def.kind == AchievementDef.Kind.FIRST_TRY_BOSS_1X:
		return ""
	return "%s / %s" % [mini(progress(state, def, b), def.amount), def.amount]
