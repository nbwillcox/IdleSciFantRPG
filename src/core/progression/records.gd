class_name Records
extends RefCounted
## Lifetime record keys (GameState.records), counted by StageLoop and shown on the Records
## screen. Records survive ascension; only a new game clears them.

const KILLS: StringName = &"kills"
const BOSSES: StringName = &"bosses"
const VICTORIES: StringName = &"victories"
const WIPES: StringName = &"wipes"
const GOLD: StringName = &"gold_earned"
const DROPS: StringName = &"drops"
const ARTIFACTS: StringName = &"artifacts"
const SKILLS: StringName = &"skills_used"
const TICKS: StringName = &"ticks"
const FIRST_TRY_BOSSES: StringName = &"first_try_bosses" ## Bosses beaten with no wipe on that boss stage first.

const MANUAL_BOSSES: StringName = &"manual_bosses" ## Bosses beaten in manual command (super bosses included).
const MANUAL_SUPERS: StringName = &"manual_supers" ## Super bosses beaten in manual command.
const KEYS: Array[StringName] = [KILLS, BOSSES, VICTORIES, WIPES, GOLD, DROPS, ARTIFACTS, SKILLS, TICKS, FIRST_TRY_BOSSES]
