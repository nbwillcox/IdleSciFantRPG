class_name AchievementDef
extends Resource
## One local achievement (ARCHITECTURE.md section 14, "Achievements"). Earned once per save and
## kept in it. Most are met by the run's own state (Achievements.is_met); FIRST_TRY_BOSS_1X is
## awarded by the driver, which is the only part that knows the speed a battle was played at.

enum Kind {
	BOSSES, ## Lifetime bosses defeated >= amount.
	ASCENSIONS, ## Ascension count >= amount.
	ARTIFACTS, ## Lifetime artifacts found >= amount.
	BEST_STAGE, ## Deepest stage ever reached >= amount.
	ROSTER, ## Recruited units >= amount.
	BLITZ, ## Blitz is unlocked.
	DOCTRINE, ## A doctrine is chosen.
	EFFECTS, ## Distinct artifact effects in the journal >= amount.
	FIRST_TRY_BOSS_1X, ## A boss beaten on the first attempt, live, at 1x speed.
	MANUAL_BOSSES, ## Bosses beaten in manual command >= amount.
	MANUAL_SUPERS, ## Super bosses beaten in manual command >= amount.
}

@export var id: StringName = &""
@export var title: String = ""
@export var description: String = ""
@export var kind: Kind = Kind.BOSSES
@export var amount: int = 1
