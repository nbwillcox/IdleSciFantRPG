class_name LoreDef
extends Resource
## One entry of the lore log (LoreRules). Written by tools/gen_lore.py.

enum Trigger {
	STAGE, ## The save's best stage has reached `amount`.
	SUPER_BOSSES, ## `amount` different super bosses have been beaten.
	MYTHIC, ## The mythic `key` has been slain.
	MYTHICS, ## `amount` different mythics have been slain.
	RIFT_TIER, ## Rift tier `amount` has been cleared.
	TRANSCENDS, ## The save has transcended `amount` times.
	AWAKENED, ## `amount` units are awakened (top mastery).
}

@export var id: StringName = &""
@export var title: String = ""
@export var trigger: Trigger = Trigger.STAGE
@export var amount: int = 0
@export var key: StringName = &""
@export_multiline var text: String = ""
