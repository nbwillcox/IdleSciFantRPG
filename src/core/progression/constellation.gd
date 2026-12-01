class_name Constellation
extends RefCounted
## The Constellation (ARCHITECTURE.md section 21, change 79): stars bought with Star
## Fragments, kept for good through every ascension and transcendence. A star may be bought
## once the star it hangs from is owned. Most raise a number for the whole squad; the
## keystones change how a run is played. Everything here reads state.constellation and the
## catalog's ConstellationDef; nothing is random.

enum Result { OK, UNKNOWN, OWNED, LOCKED, NOT_ENOUGH }

const REALM_NAMES: PackedStringArray = ["Vanguard", "Tempest", "Fracture", "Hemorrhage", "Oracle"]
const REALM_LINES: PackedStringArray = [
	"The squad's size and how much it can take.",
	"Turn speed and the turn gauge.",
	"Critical hits and chains.",
	"Bleed, and the damage that feeds it.",
	"Loot, Void Cores, and time away.",
]


static func realm_name(realm: int) -> String:
	return REALM_NAMES[clampi(realm, 0, REALM_NAMES.size() - 1)]


static func owns(state: GameState, id: StringName) -> bool:
	return state.constellation.has(id)


static func _defs(catalog: Catalog) -> ConstellationDef:
	return catalog.constellation if catalog != null else null


static func check_buy(state: GameState, id: StringName, catalog: Catalog) -> Result:
	var all := _defs(catalog)
	var def := all.find(id) if all != null else null
	if def == null:
		return Result.UNKNOWN
	if owns(state, id):
		return Result.OWNED
	if def.requires != &"" and not owns(state, def.requires):
		return Result.LOCKED
	if state.star_fragments < def.cost:
		return Result.NOT_ENOUGH
	return Result.OK


## Buys a star: the price is checked again here and spent once.
static func buy(state: GameState, id: StringName, catalog: Catalog) -> Result:
	var result := check_buy(state, id, catalog)
	if result != Result.OK:
		return result
	state.star_fragments -= catalog.constellation.find(id).cost
	state.constellation.append(id)
	return Result.OK


## The stars this save owns, as defs (ids the data no longer has are skipped).
static func owned(state: GameState, catalog: Catalog) -> Array[StarNodeDef]:
	var out: Array[StarNodeDef] = []
	var all := _defs(catalog)
	if all == null:
		return out
	for id: StringName in state.constellation:
		var def := all.find(id)
		if def != null:
			out.append(def)
	return out


## The sum of the owned stars' amounts for one kind (0: none owned).
static func amount(state: GameState, catalog: Catalog, kind: StarNodeDef.Kind) -> int:
	var total := 0
	for def: StarNodeDef in owned(state, catalog):
		if def.kind == kind:
			total += def.amount
	return total


static func has(state: GameState, catalog: Catalog, kind: StarNodeDef.Kind) -> bool:
	return amount(state, catalog, kind) > 0


## Star Fragments spent so far.
static func spent(state: GameState, catalog: Catalog) -> int:
	var total := 0
	for def: StarNodeDef in owned(state, catalog):
		total += def.cost
	return total


## How many units fight at once: party_size, and one more with the Fifth Seat.
static func party_cap(state: GameState, catalog: Catalog, b: BalanceConfig) -> int:
	return b.party_size + mini(1, amount(state, catalog, StarNodeDef.Kind.FIFTH_SLOT))


## Adds the owned stars' combat numbers to one unit's totals, as gear and the doctrine do.
static func add_to(totals: GearMath.Totals, stars: Array[StarNodeDef]) -> void:
	for def: StarNodeDef in stars:
		match def.kind:
			StarNodeDef.Kind.DAMAGE_PCT:
				totals.damage_pct += def.amount
			StarNodeDef.Kind.MAX_HP_PCT:
				totals.hp_pct += def.amount
			StarNodeDef.Kind.SPEED_PCT:
				totals.speed_pct += def.amount
			StarNodeDef.Kind.DODGE:
				totals.dodge += def.amount
			StarNodeDef.Kind.START_SHIELD_PCT:
				totals.start_shield_pct += def.amount
			StarNodeDef.Kind.START_ATB_PCT:
				totals.start_atb_pct += def.amount
			StarNodeDef.Kind.CRIT_CHANCE:
				totals.crit_pct += def.amount
			StarNodeDef.Kind.CRIT_DAMAGE:
				totals.crit_damage_pct += def.amount
			StarNodeDef.Kind.BLEED_PCT:
				totals.bleed_pct += def.amount
			StarNodeDef.Kind.CRIT_CHAIN:
				totals.triggers.append(_trigger(TriggerDef.When.CRIT, TriggerDef.Does.CHAIN, def.amount))
			StarNodeDef.Kind.HIT_BLEED:
				totals.triggers.append(_trigger(TriggerDef.When.HIT, TriggerDef.Does.BLEED, def.amount))


static func _trigger(when: TriggerDef.When, does: TriggerDef.Does, pct: int) -> TriggerDef:
	var out := TriggerDef.new()
	out.when = when
	out.does = does
	out.pct = pct
	out.count = 1
	return out


## What a star does, as one sentence.
static func effect_text(def: StarNodeDef, b: BalanceConfig) -> String:
	match def.kind:
		StarNodeDef.Kind.DAMAGE_PCT:
			return "Every unit deals %d%% more damage." % def.amount
		StarNodeDef.Kind.MAX_HP_PCT:
			return "Every unit has %d%% more max HP." % def.amount
		StarNodeDef.Kind.SPEED_PCT:
			return "Every unit's turns come %d%% faster." % def.amount
		StarNodeDef.Kind.DODGE:
			return "Every unit dodges %d%% more often." % def.amount
		StarNodeDef.Kind.START_SHIELD_PCT:
			return "Every unit starts each battle with a shield worth %d%% of its max HP." % def.amount
		StarNodeDef.Kind.START_ATB_PCT:
			return "Every unit starts each battle with %d%% more of its turn gauge filled." % def.amount
		StarNodeDef.Kind.CRIT_CHANCE:
			return "Every unit has %d%% more critical chance." % def.amount
		StarNodeDef.Kind.CRIT_DAMAGE:
			return "Critical hits deal %d%% more." % def.amount
		StarNodeDef.Kind.BLEED_PCT:
			return "Bleed the squad applies deals %d%% more damage." % def.amount
		StarNodeDef.Kind.GOLD_PCT:
			return "Kills pay %d%% more gold." % def.amount
		StarNodeDef.Kind.XP_PCT:
			return "Victories pay %d%% more XP." % def.amount
		StarNodeDef.Kind.RARITY_PCT:
			return "Rarer gear drops %d%% more often." % def.amount
		StarNodeDef.Kind.VOID_CORE_PCT:
			return "Everything that pays Void Cores pays %d%% more." % def.amount
		StarNodeDef.Kind.OFFLINE_HOURS:
			return "The squad fights on for %d more hour%s while you are away." % [def.amount, "" if def.amount == 1 else "s"]
		StarNodeDef.Kind.FIFTH_SLOT:
			return "A fifth unit fights in the squad."
		StarNodeDef.Kind.START_STAGE:
			return "Every run starts at stage %d (never past your best stage less %d)." % [b.start_stage + def.amount, b.wipe_knockback]
		StarNodeDef.Kind.DOCTRINE_RESPEC:
			return "The doctrine may be chosen again, once per transcendence."
		StarNodeDef.Kind.FREE_COMMAND:
			return "In manual command, the first command of each battle costs no turn."
		StarNodeDef.Kind.RIFT_CHOICE:
			return "Every rift offers two sets of modifiers: choose the one to fight under."
		StarNodeDef.Kind.CRIT_CHAIN:
			return "Critical hits jump to one more enemy for %d%% of the hit." % def.amount
		StarNodeDef.Kind.HIT_BLEED:
			return "Every hit applies Bleed for %d%% of the hit." % def.amount
		StarNodeDef.Kind.EXPEDITION_SLOT:
			return "%d more expedition%s may be out at once." % [def.amount, "" if def.amount == 1 else "s"]
	return ""
