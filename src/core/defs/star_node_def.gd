class_name StarNodeDef
extends Resource
## One star of the Constellation (ARCHITECTURE.md section 21, change 79): bought once with
## Star Fragments, for good. `requires` is the star it hangs from, so each constellation is a
## set of paths out from its first star. Written by tools/gen_constellation.py.

enum Realm { VANGUARD, TEMPEST, FRACTURE, HEMORRHAGE, ORACLE }

## Append only: the data file stores the number.
enum Kind {
	DAMAGE_PCT, MAX_HP_PCT, SPEED_PCT, DODGE, START_SHIELD_PCT, START_ATB_PCT, CRIT_CHANCE, CRIT_DAMAGE,
	BLEED_PCT, ## Bleed the squad applies deals `amount` % more.
	GOLD_PCT, XP_PCT, RARITY_PCT, VOID_CORE_PCT,
	OFFLINE_HOURS, ## Hours added to the offline catch-up cap.
	FIFTH_SLOT, ## Keystone: one more unit fights in the squad.
	START_STAGE, ## Keystone: every run begins `amount` stages past the first.
	DOCTRINE_RESPEC, ## Keystone: the doctrine may be chosen again, once per transcendence.
	FREE_COMMAND, ## Keystone: in manual command, `amount` commands per battle cost no turn.
	RIFT_CHOICE, ## Keystone: a rift offers `amount` more sets of modifiers to choose from.
	CRIT_CHAIN, ## Keystone: critical hits jump to one more enemy for `amount` % of the hit.
	HIT_BLEED, ## Keystone: every hit applies Bleed for `amount` % of the hit.
	EXPEDITION_SLOT, ## `amount` more expeditions may be out at once (ExpeditionRules).
}

@export var id: StringName = &""
@export var display_name: String = ""
@export var realm: Realm = Realm.VANGUARD ## Which of the five constellations it belongs to.
@export var kind: Kind = Kind.DAMAGE_PCT
@export var amount: int = 0
@export var cost: int = 1 ## Star Fragments.
@export var requires: StringName = &"" ## The star this one hangs from (empty: a constellation's first).
@export var keystone: bool = false
@export var at: Vector2 = Vector2.ZERO ## Where it sits on its constellation's map, 0..1 each way.
