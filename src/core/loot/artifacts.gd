class_name Artifacts
extends RefCounted
## Artifacts (ARCHITECTURE.md section 3). A piece is an artifact when its own data says so:
## the flag it rolled with (GearItem.special) on a rarity tier that carries a special effect.
## Never its art, its colour, or its name. Each artifact has one effect (ArtifactEffectDef),
## rolled when it drops; an artifact from before effects existed, and a mythic relic, has the
## first one (LEGACY, the +15% damage every artifact used to give).
##
## The effect's words come from here and nowhere else, so the bag, the worn cards, tooltips,
## comparisons, the battle log, sale lists, and the journal all say the same thing.

## The effect of every artifact that carries no effect id of its own.
const LEGACY: StringName = &"overcharge"
const ARTIFACT_WORD: String = "ARTIFACT"


## Whether `item` is an artifact by its data: the flag, on a tier that is an artifact tier.
static func is_artifact(item: GearItem, catalog: Catalog) -> bool:
	return item != null and item.special and catalog.rarity(item.tier).has_special_effect


## Clears an artifact flag that sits on a tier that cannot be an artifact (hand-edited or
## damaged saves), so the flag alone can be trusted afterwards. Returns how many were cleared.
static func repair(state: GameState, catalog: Catalog) -> int:
	var cleared: int = 0
	for item: GearItem in all_pieces(state):
		if item.special and not catalog.rarity(item.tier).has_special_effect:
			item.special = false
			item.effect = &""
			cleared += 1
	return cleared


## Every piece the run owns: worn, then the bag.
static func all_pieces(state: GameState) -> Array[GearItem]:
	var out: Array[GearItem] = []
	for unit: Unit in state.roster:
		for item: GearItem in unit.gear:
			if item != null:
				out.append(item)
	out.append_array(state.inventory.items)
	return out


## The piece with this uid, worn or in the bag, or null.
static func find_piece(state: GameState, uid: int) -> GearItem:
	for item: GearItem in all_pieces(state):
		if item.uid == uid:
			return item
	return null


## The id of an artifact's effect (&"" for an ordinary piece).
static func effect_id(item: GearItem) -> StringName:
	if item == null or not item.special:
		return &""
	return LEGACY if item.effect == &"" or item.relic else item.effect


## An artifact's effect definition, or null (an ordinary piece, or an id the catalog lacks).
static func effect_of(item: GearItem, catalog: Catalog) -> ArtifactEffectDef:
	var id := effect_id(item)
	return catalog.find_artifact_effect(id) if id != &"" else null


## Rolls an effect for a new artifact from the catalog's effects, by weight.
static func roll_effect(catalog: Catalog, rng: RandomNumberGenerator) -> StringName:
	var total: int = 0
	for def: ArtifactEffectDef in catalog.artifact_effects:
		total += maxi(0, def.weight)
	if total <= 0:
		return LEGACY
	var roll := rng.randi_range(0, total - 1)
	for def: ArtifactEffectDef in catalog.artifact_effects:
		if roll < maxi(0, def.weight):
			return def.id
		roll -= maxi(0, def.weight)
	return LEGACY


## Adds what a worn artifact gives its wearer to a unit's gear totals. Without a catalog
## (bare tests) every artifact counts as the legacy effect.
static func add_to(totals: GearMath.Totals, item: GearItem, catalog: Catalog, b: BalanceConfig) -> void:
	if not item.special:
		return
	var def := effect_of(item, catalog) if catalog != null else null
	if def == null:
		totals.damage_pct += b.artifact_damage_pct
		return
	add_effect(totals, def)


## Adds one effect to a unit's totals: an artifact's own, or one a doctrine gives (Doctrines).
static func add_effect(totals: GearMath.Totals, def: ArtifactEffectDef) -> void:
	totals.crit_pct += def.crit_pct
	match def.kind:
		ArtifactEffectDef.Kind.CRIT_CHANCE:
			totals.crit_pct += def.amount
		ArtifactEffectDef.Kind.CRIT_DAMAGE:
			totals.crit_damage_pct += def.amount
		ArtifactEffectDef.Kind.TRIGGER:
			if def.trigger != null:
				totals.triggers.append(def.trigger)
		ArtifactEffectDef.Kind.DAMAGE_PCT:
			totals.damage_pct += def.amount
		ArtifactEffectDef.Kind.MAX_HP_PCT:
			totals.hp_pct += def.amount
		ArtifactEffectDef.Kind.SPEED_PCT:
			totals.speed_pct += def.amount
		ArtifactEffectDef.Kind.DODGE:
			totals.dodge += def.amount
		ArtifactEffectDef.Kind.START_SHIELD_PCT:
			totals.start_shield_pct += def.amount
		ArtifactEffectDef.Kind.START_ATB_PCT:
			totals.start_atb_pct += def.amount


## The percent the active squad's worn artifacts add to a squad-wide reward (gold, XP).
static func party_pct(state: GameState, catalog: Catalog, kind: ArtifactEffectDef.Kind) -> int:
	var total: int = 0
	for roster_index: int in state.party:
		for item: GearItem in state.roster[roster_index].gear:
			var def := effect_of(item, catalog)
			if def != null and def.kind == kind:
				total += def.amount
	return total


## Notes a newly found artifact in the journal: its base type and its effect, each counted.
## The journal is about what has been discovered, not what is owned: selling the piece later
## leaves the entries. Mythic relics are not artifacts of a base type and are left out.
static func note_found(state: GameState, item: GearItem) -> void:
	if not item.special or item.relic:
		return
	state.journal_bases[item.def_id] = int(state.journal_bases.get(item.def_id, 0)) + 1
	var id := effect_id(item)
	state.journal_effects[id] = int(state.journal_effects.get(id, 0)) + 1


## How many artifacts of gear base `def_id` this save has ever found.
static func base_count(state: GameState, def_id: StringName) -> int:
	return int(state.journal_bases.get(def_id, 0))


## How many artifacts with effect `id` this save has ever found.
static func effect_count(state: GameState, id: StringName) -> int:
	return int(state.journal_effects.get(id, 0))


# --- Words -------------------------------------------------------------------------------------

## What an effect does, as one phrase: "+15% damage". An effect that brings critical chance
## of its own says so first: "+10% critical chance, critical hits deal +50% damage".
static func effect_text(def: ArtifactEffectDef) -> String:
	var main := _main_text(def)
	if def.crit_pct > 0 and def.kind != ArtifactEffectDef.Kind.CRIT_CHANCE:
		return "+%d%% critical chance, %s" % [def.crit_pct, main]
	return main


## A trigger in words: "critical hits chain to 2 more enemies for 50% damage".
static func trigger_text(trigger: TriggerDef) -> String:
	var hits := "critical hits" if trigger.when == TriggerDef.When.CRIT else "hits"
	match trigger.does:
		TriggerDef.Does.CHAIN:
			return "%s chain to %d more %s for %d%% damage" % [hits, trigger.count, "enemy" if trigger.count == 1 else "enemies", trigger.pct]
		TriggerDef.Does.BLEED:
			return "%s apply %d Bleed %s at %d%% of the hit" % [hits, trigger.count, "stack" if trigger.count == 1 else "stacks", trigger.pct]
	return ""


## How an effect works and what it does and does not combine with, one sentence per line. Shown
## under the effect's sentence in tooltips and in the journal. The figures are the balance's.
static func effect_notes(def: ArtifactEffectDef, b: BalanceConfig) -> PackedStringArray:
	var out := PackedStringArray()
	var crits := def.crit_pct > 0 or def.kind == ArtifactEffectDef.Kind.CRIT_CHANCE or def.kind == ArtifactEffectDef.Kind.CRIT_DAMAGE \
		or (def.trigger != null and def.trigger.when == TriggerDef.When.CRIT)
	match def.kind:
		ArtifactEffectDef.Kind.DAMAGE_PCT:
			out.append("Adds to damage bonuses from upgrades and skills. Critical, chain, and Bleed damage come from the hit, so they rise with it.")
		ArtifactEffectDef.Kind.MAX_HP_PCT:
			out.append("Adds to max HP bonuses from upgrades and skills. A starting shield is a share of max HP, so it grows too.")
		ArtifactEffectDef.Kind.SPEED_PCT:
			out.append("More turns: more hits, skills sooner, and more chances for critical hits and Bleed.")
		ArtifactEffectDef.Kind.DODGE:
			out.append("Adds to the dodge chance from Agility. Chain hits and Bleed cannot be dodged by anyone.")
		ArtifactEffectDef.Kind.START_SHIELD_PCT:
			out.append("The shield takes damage before HP, Bleed included, and does not refill during the battle. Shields from skills add to it.")
		ArtifactEffectDef.Kind.START_ATB_PCT:
			out.append("The first turn comes sooner; later turns are unchanged. Adds to head starts from skills, up to a full gauge.")
		ArtifactEffectDef.Kind.GOLD_PCT:
			out.append("Counts only while the wearer is in the active squad. Adds to gold bonuses from upgrades and Rift perks.")
		ArtifactEffectDef.Kind.XP_PCT:
			out.append("Counts only while the wearer is in the active squad. Adds to XP bonuses from ascensions, upgrades, and Rift perks.")
		ArtifactEffectDef.Kind.CRIT_DAMAGE:
			out.append("Added to the %d%% a critical hit deals." % b.crit_damage_pct)
		ArtifactEffectDef.Kind.TRIGGER:
			if def.trigger != null and def.trigger.does == TriggerDef.Does.CHAIN:
				out.append("Each jump hits a different living enemy, %d at most. A chain hit cannot be dodged, is never critical, and sets off nothing: it cannot chain again or apply Bleed." % mini(def.trigger.count, b.chain_max_bounces))
			elif def.trigger != null:
				out.append("Each Bleed stack deals that damage every %s for %s; a new stack restarts the time. At most %d stacks on one enemy." % [
					_seconds(b.bleed_interval_ticks, b), _seconds(b.bleed_duration_ticks, b), b.bleed_max_stacks])
				out.append("Bleed cannot be dodged, is never critical, and sets off nothing. A shield soaks it like any damage.")
	if crits:
		out.append("A critical hit deals %d%% damage. Critical chance from every worn piece adds up, to 100%% at most." % b.crit_damage_pct)
	return out


## A tick count as time in words: "1 second", "6 seconds", "0.5 seconds".
static func _seconds(ticks: int, b: BalanceConfig) -> String:
	var per := maxi(1, b.ticks_per_second)
	if ticks % per == 0:
		return "%d second%s" % [ticks / per, "" if ticks == per else "s"]
	return "%.1f seconds" % (float(ticks) / per)


static func _main_text(def: ArtifactEffectDef) -> String:
	match def.kind:
		ArtifactEffectDef.Kind.CRIT_CHANCE:
			return "+%d%% critical chance" % (def.amount + def.crit_pct)
		ArtifactEffectDef.Kind.CRIT_DAMAGE:
			return "critical hits deal +%d%% damage" % def.amount
		ArtifactEffectDef.Kind.TRIGGER:
			return trigger_text(def.trigger) if def.trigger != null else ""
		ArtifactEffectDef.Kind.DAMAGE_PCT:
			return "+%d%% damage" % def.amount
		ArtifactEffectDef.Kind.MAX_HP_PCT:
			return "+%d%% max HP" % def.amount
		ArtifactEffectDef.Kind.SPEED_PCT:
			return "+%d%% turn speed" % def.amount
		ArtifactEffectDef.Kind.DODGE:
			return "+%d%% dodge chance" % def.amount
		ArtifactEffectDef.Kind.START_SHIELD_PCT:
			return "starts each battle with a shield of %d%% max HP" % def.amount
		ArtifactEffectDef.Kind.START_ATB_PCT:
			return "starts each battle with the turn gauge %d%% fuller" % def.amount
		ArtifactEffectDef.Kind.GOLD_PCT:
			return "+%d%% gold per kill while in the squad" % def.amount
		ArtifactEffectDef.Kind.XP_PCT:
			return "+%d%% victory XP while in the squad" % def.amount
	return ""


## An effect by name and what it does: "Overcharge: +15% damage".
static func effect_line(def: ArtifactEffectDef) -> String:
	return "%s: %s" % [def.display_name, effect_text(def)]


## An artifact's effect line ("Overcharge: +15% damage"); "" for an ordinary piece. Without a
## definition (a catalog that lacks the id) it falls back to the legacy sentence.
static func line_for(item: GearItem, catalog: Catalog, b: BalanceConfig) -> String:
	if item == null or not item.special:
		return ""
	var def := effect_of(item, catalog)
	return effect_line(def) if def != null else "+%d%% damage" % b.artifact_damage_pct
