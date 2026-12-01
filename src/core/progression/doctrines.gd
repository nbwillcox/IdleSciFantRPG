class_name Doctrines
extends RefCounted
## Doctrines (ARCHITECTURE.md section 8): from doctrine_unlock_ascensions a save may choose one
## doctrine, once. The choice is permanent: it survives every ascension and cannot be changed,
## except by the Constellation's Second Thought star: one change per transcendence (respec).
## A doctrine changes how the whole squad fights (its effects reach every active unit), where
## the ascension bonuses, perks, and upgrades only raise numbers. Those all stay as they are.


static func is_unlocked(state: GameState, b: BalanceConfig) -> bool:
	return state.lifetime_ascensions() >= b.doctrine_unlock_ascensions


## The doctrine this save chose, or null.
static func chosen(state: GameState, catalog: Catalog) -> DoctrineDef:
	return catalog.find_doctrine(state.doctrine) if catalog != null and state.doctrine != &"" else null


## Whether this save may choose `id` now: unlocked, nothing chosen yet, and a real doctrine.
static func can_choose(state: GameState, id: StringName, catalog: Catalog, b: BalanceConfig) -> bool:
	return is_unlocked(state, b) and state.doctrine == &"" and catalog.find_doctrine(id) != null


## Chooses `id` for good. Returns false (and changes nothing) when it may not be chosen.
static func choose(state: GameState, id: StringName, catalog: Catalog, b: BalanceConfig) -> bool:
	if not can_choose(state, id, catalog, b):
		return false
	state.doctrine = id
	return true


## Whether the doctrine may be chosen again: the Second Thought star, a doctrine already
## chosen, and the one change of this transcendence not yet used.
static func can_respec(state: GameState, catalog: Catalog) -> bool:
	return state.doctrine != &"" and not state.doctrine_respec_used and Constellation.has(state, catalog, StarNodeDef.Kind.DOCTRINE_RESPEC)


## Changes the doctrine to `id` (a different, real one) and uses up this transcendence's change.
## Returns false, changing nothing, when it may not be.
static func respec(state: GameState, id: StringName, catalog: Catalog) -> bool:
	if not can_respec(state, catalog) or id == state.doctrine or catalog.find_doctrine(id) == null:
		return false
	state.doctrine = id
	state.doctrine_respec_used = true
	return true


## Adds a doctrine's effects to one unit's totals (null adds nothing).
static func add_to(totals: GearMath.Totals, def: DoctrineDef) -> void:
	if def == null:
		return
	for effect: ArtifactEffectDef in def.effects:
		Artifacts.add_effect(totals, effect)


## What a doctrine does, one sentence per effect, in the words artifacts use.
static func effect_lines(def: DoctrineDef) -> PackedStringArray:
	var out := PackedStringArray()
	for effect: ArtifactEffectDef in def.effects:
		var sentence := Artifacts.effect_text(effect)
		out.append(sentence.left(1).to_upper() + sentence.substr(1) + ".")
	return out


## How its effects work and what they combine with (Artifacts.effect_notes), without repeats.
static func notes(def: DoctrineDef, b: BalanceConfig) -> PackedStringArray:
	var out := PackedStringArray()
	for effect: ArtifactEffectDef in def.effects:
		for note: String in Artifacts.effect_notes(effect, b):
			if not out.has(note):
				out.append(note)
	return out
