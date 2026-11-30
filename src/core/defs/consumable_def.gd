class_name ConsumableDef
extends Resource
## One kind of supply (data/consumables): an item a unit spends its turn to use in manual
## command. AUTO and time away never use one. Held in GameState.supplies, up to stack_max.

enum Kind {
	HEAL_PCT, ## Restores pct % of an ally's max HP.
	REVIVE_PCT, ## Brings a fallen ally back at pct % of max HP.
	ATB_FILL_PCT, ## Fills an ally's turn gauge to pct %.
	SHIELD_PCT, ## Shields an ally for pct % of max HP.
	CLEANSE, ## Ends an ally's Bleed.
	DAMAGE_ALL_PCT, ## Hits every enemy for pct % of the user's attack; cannot be dodged.
	CRIT_NEXT, ## An ally's next hit that lands is critical.
}
## What using one needs chosen.
enum Aim { NONE, ALLY, FALLEN_ALLY }

@export var id: StringName = &""
@export var display_name: String = ""
@export var kind: Kind = Kind.HEAL_PCT
@export var pct: int = 0
@export var stack_max: int = 1 ## The most a save can hold.
@export var price_base: int = 0 ## Gold price = price_base + price_per_stage x best stage.
@export var price_per_stage: int = 0
@export var drop_weight: int = 1 ## How often a boss's supply drop is this one.


func aim() -> Aim:
	match kind:
		Kind.REVIVE_PCT:
			return Aim.FALLEN_ALLY
		Kind.DAMAGE_ALL_PCT:
			return Aim.NONE
	return Aim.ALLY


## What it does, in one sentence, from its own numbers.
func text() -> String:
	match kind:
		Kind.HEAL_PCT:
			return "Restores %d%% of an ally's max HP." % pct
		Kind.REVIVE_PCT:
			return "Brings a fallen ally back at %d%% of max HP." % pct
		Kind.ATB_FILL_PCT:
			return "Fills an ally's turn gauge to %d%%." % pct
		Kind.SHIELD_PCT:
			return "Shields an ally for %d%% of max HP." % pct
		Kind.CLEANSE:
			return "Ends an ally's Bleed."
		Kind.DAMAGE_ALL_PCT:
			return "Hits every enemy for %d%% of the user's attack. Cannot be dodged." % pct
		Kind.CRIT_NEXT:
			return "An ally's next hit that lands is critical."
	return ""


func is_valid() -> bool:
	var needs_pct := kind != Kind.CLEANSE and kind != Kind.CRIT_NEXT
	return id != &"" and not display_name.is_empty() and stack_max >= 1 and price_base >= 0 and price_per_stage >= 0 \
		and drop_weight >= 0 and (pct > 0 or not needs_pct)
