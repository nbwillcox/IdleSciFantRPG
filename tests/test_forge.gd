extends "res://tests/test_case.gd"
## Salvage and the Forge in the sim (ARCHITECTURE.md section 21, change 86): salvage yields
## materials by rarity and respects protection; a reroll's price rises with every reroll of that
## piece; a locked bonus stat holds; a tier-up is capped; an artifact's effect can be rolled
## again; relics are refused everywhere; a preview is exactly what apply does.


## One unit wearing level-50 legendaries in every slot, so plain level-10 pieces are junk.
func _state(seed_number: int = 12) -> GameState:
	var state := make_state(first_ids(1), 50, 30, seed_number)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for slot: int in DefEnums.GearSlot.size():
		state.roster[0].gear[slot] = LootRoller.make_item(_base(slot), catalog.rarity(5), 50, _uid(state), rng, balance)
	return state


func _uid(state: GameState) -> int:
	state.next_item_uid += 1
	return state.next_item_uid - 1


func _base(slot: int) -> GearDef:
	for def: GearDef in catalog.gear:
		if int(def.slot) == slot:
			return def
	return null


## A bag piece of `tier` at item level `level`.
func _piece(state: GameState, tier: int, level: int = 10, slot: int = 0) -> GearItem:
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + state.next_item_uid
	var item := LootRoller.make_item(_base(slot), catalog.rarity(tier), level, _uid(state), rng, balance)
	if item.is_artifact():
		item.effect = catalog.artifact_effects[0].id
	state.inventory.items.append(item)
	return item


func _rich(state: GameState) -> void:
	state.gold = 1_000_000_000
	state.void_cores = 1000
	state.materials = PackedInt32Array([1000, 1000, 1000])


func test_salvage_yields_materials_by_rarity() -> void:
	var state := _state()
	check_eq([ForgeRules.grade_of(1), ForgeRules.grade_of(2), ForgeRules.grade_of(3), ForgeRules.grade_of(4), ForgeRules.grade_of(5), ForgeRules.grade_of(6)], [0, 0, 1, 1, 2, 2], "two rarity tiers a grade")
	for tier: int in range(1, 7):
		var item := _piece(state, tier)
		var gain := ForgeRules.salvage_yield(item, balance)
		var grade := ForgeRules.grade_of(tier)
		check_eq(gain[grade], balance.salvage_amounts[tier - 1], "tier %d yields its amount" % tier)
		check_eq(gain[0] + gain[1] + gain[2], gain[grade], "tier %d yields only its own grade" % tier)
	var common := state.inventory.items[0]
	var gold := state.gold
	check_eq(Array(ForgeRules.salvage_one(state, common.uid, balance)), [1, 0, 0], "a common piece becomes one Scrap Plating")
	check(state.inventory.find(common.uid) == null and Materials.count(state, 0) == 1, "the piece is gone and the material is held")
	check_eq(state.gold, gold, "salvage pays no gold")
	check_eq(Array(ForgeRules.salvage_one(state, common.uid, balance)), [0, 0, 0], "a piece that is gone yields nothing")
	check_eq(ForgeRules.check_salvage(state, 99999), ForgeRules.Salvage.NOT_IN_BAG, "and is not in the bag")
	check_eq(ForgeRules.check_salvage(state, state.roster[0].gear[0].uid), ForgeRules.Salvage.NOT_IN_BAG, "a worn piece cannot be salvaged")


func test_salvage_respects_protection_and_relics() -> void:
	var state := _state()
	var kept := _piece(state, 2)
	kept.protected = true
	var plain := _piece(state, 2)
	var plain_too := _piece(state, 1)
	var relic := _piece(state, 5)
	relic.relic = true
	var artifact := _piece(state, 6)
	check_eq(ForgeRules.check_salvage(state, relic.uid, true), ForgeRules.Salvage.RELIC, "a relic is never salvaged, even confirmed")
	check_eq(Array(ForgeRules.salvage_one(state, relic.uid, balance, true)), [0, 0, 0], "it yields nothing")
	check_eq(ForgeRules.check_salvage(state, kept.uid), ForgeRules.Salvage.PROTECTED, "a protected piece asks first")
	check_eq(Array(ForgeRules.salvage_one(state, kept.uid, balance)), [0, 0, 0], "and unconfirmed it stays")
	# The bulk action: junk only, never the protected piece, the relic, or the artifact.
	var junk := Selling.junk(state, catalog, balance)
	check(junk.has(plain) and junk.has(plain_too) and not junk.has(kept) and not junk.has(artifact), "junk is the two plain pieces")
	var expect := ForgeRules.junk_yield(state, catalog, balance)
	var done := ForgeRules.salvage_junk(state, catalog, balance)
	check_eq(done[0], junk.size(), "the bulk salvage takes every junk piece")
	check_eq([done[1], done[2], done[3]], Array(expect), "and yields what it said it would")
	check(state.inventory.find(kept.uid) != null, "the protected piece is still in the bag")
	check(state.inventory.find(relic.uid) != null and state.inventory.find(artifact.uid) != null, "so are the relic and the artifact")
	check(state.inventory.find(plain.uid) == null and state.inventory.find(plain_too.uid) == null, "the junk is gone")
	check_eq(ForgeRules.salvage_junk(state, catalog, balance)[0], 0, "a second bulk salvage finds nothing")
	check(state.inventory.find(kept.uid) != null, "and still leaves the protected piece")
	check_eq(Array(ForgeRules.salvage_one(state, kept.uid, balance, true)), [balance.salvage_amounts[1], 0, 0], "confirmed, the protected piece can be salvaged by hand")


func test_a_reroll_changes_every_bonus_stat_and_its_price_rises() -> void:
	var state := _state()
	var item := _piece(state, 4, 40)
	_rich(state)
	check_eq(item.affix_abilities.size(), 3, "a majestic piece has three bonus stats")
	var before := item.affix_abilities.duplicate()
	var values := item.affix_values.duplicate()
	var first := ForgeRules.cost(item, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance)
	check_eq(Array(first.materials), [0, balance.forge_reroll_materials, 0], "it costs materials of the piece's grade")
	check_eq(first.gold, IntMath.apply_pct(Selling.value(item, catalog, balance), balance.forge_reroll_gold_pct), "and gold from its sale value")
	check_eq(first.cores, 0, "no Void Cores without a lock")
	var shown := ForgeRules.preview(state, item, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance)
	check_eq(item.affix_abilities, before, "a preview leaves the piece alone")
	var again := ForgeRules.preview(state, item, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance)
	check_eq(shown.affix_abilities, again.affix_abilities, "and shows the same result every time")
	var gold := state.gold
	check_eq(ForgeRules.apply(state, item.uid, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance), ForgeRules.Result.OK, "the reroll is applied")
	check_eq(item.affix_abilities, shown.affix_abilities, "the piece is exactly its preview")
	for i: int in before.size():
		check(item.affix_abilities[i] != before[i], "bonus stat %d changed" % i)
	var distinct: Dictionary[int, bool] = {}
	for ability: int in item.affix_abilities:
		distinct[ability] = true
	check_eq(distinct.size(), item.affix_abilities.size(), "no ability twice")
	check_eq(item.affix_values, values, "the values are as they were")
	check_eq(state.gold, gold - first.gold, "the gold was paid once")
	check_eq(Materials.count(state, 1), 1000 - first.materials[1], "and the materials")
	check_eq(item.rerolls, 1, "the piece remembers")
	var second := ForgeRules.cost(item, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance)
	check(second.gold == first.gold * 2 and second.materials[1] == first.materials[1] * 2, "the second reroll of that piece costs twice as much")
	ForgeRules.apply(state, item.uid, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance)
	var third := ForgeRules.cost(item, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance)
	check(third.gold == first.gold * 3 and third.materials[1] == first.materials[1] * 3, "and the third three times")
	var other := _piece(state, 4, 40)
	check_eq(ForgeRules.cost(other, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance).gold, first.gold, "another piece starts at the first price")
	# What cannot be rerolled, and what cannot be paid.
	check_eq(ForgeRules.check(state, _piece(state, 1).uid, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance), ForgeRules.Result.NOTHING, "a piece with no bonus stat has nothing to reroll")
	check_eq(ForgeRules.check(state, 424242, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance), ForgeRules.Result.UNKNOWN, "an unknown piece is refused")
	state.gold = 0
	var rerolls := item.rerolls
	check_eq(ForgeRules.apply(state, item.uid, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance), ForgeRules.Result.COST, "without the gold nothing happens")
	check_eq(item.rerolls, rerolls, "truly nothing")
	# A worn piece can be forged where it is.
	_rich(state)
	var worn := state.roster[0].gear[0]
	var worn_before := worn.affix_abilities.duplicate()
	check_eq(ForgeRules.apply(state, worn.uid, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance), ForgeRules.Result.OK, "a worn piece is rerolled in place")
	check(worn.affix_abilities != worn_before and state.roster[0].gear[0] == worn, "and stays worn")


func test_a_locked_bonus_stat_holds() -> void:
	for seed_number: int in 30:
		var state := _state(seed_number)
		var item := _piece(state, 5, 40)
		_rich(state)
		var lock := seed_number % item.affix_abilities.size()
		var held := item.affix_abilities[lock]
		var before := item.affix_abilities.duplicate()
		var price := ForgeRules.cost(item, ForgeRules.Action.REROLL, lock, catalog, balance)
		check_eq(price.cores, balance.forge_lock_cores, "seed %d: the lock costs Void Cores" % seed_number)
		check_eq(ForgeRules.apply(state, item.uid, ForgeRules.Action.REROLL, lock, catalog, balance), ForgeRules.Result.OK, "seed %d: applied" % seed_number)
		check_eq(item.affix_abilities[lock], held, "seed %d: the locked stat held" % seed_number)
		var moved := 0
		var distinct: Dictionary[int, bool] = {}
		for i: int in before.size():
			moved += int(item.affix_abilities[i] != before[i])
			distinct[item.affix_abilities[i]] = true
		check_eq(moved, before.size() - 1, "seed %d: every other stat changed" % seed_number)
		check_eq(distinct.size(), before.size(), "seed %d: and none repeats the locked one" % seed_number)
		check_eq(state.void_cores, 1000 - balance.forge_lock_cores, "seed %d: the cores were paid" % seed_number)
	var state := _state()
	var item := _piece(state, 4, 40)
	_rich(state)
	check_eq(ForgeRules.check(state, item.uid, ForgeRules.Action.REROLL, 7, catalog, balance), ForgeRules.Result.BAD_LOCK, "a lock on a stat the piece does not have is refused")
	check_eq(ForgeRules.check(state, _piece(state, 2, 40).uid, ForgeRules.Action.REROLL, 0, catalog, balance), ForgeRules.Result.BAD_LOCK, "so is locking a piece's only stat")
	state.void_cores = 0
	check_eq(ForgeRules.check(state, item.uid, ForgeRules.Action.REROLL, 0, catalog, balance), ForgeRules.Result.COST, "and a lock without the cores")
	check_eq(ForgeRules.check(state, item.uid, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance), ForgeRules.Result.OK, "the same reroll without a lock needs none")


func test_a_tier_up_raises_the_piece_once_and_never_into_an_artifact() -> void:
	var state := _state()
	var item := _piece(state, 3, 40)
	_rich(state)
	var main := item.main_value
	var stats := item.affix_abilities.duplicate()
	var price := ForgeRules.cost(item, ForgeRules.Action.TIER_UP, ForgeRules.NO_LOCK, catalog, balance)
	check_eq(Array(price.materials), [0, balance.forge_tier_materials[2], 0], "a tier-up costs materials of the new tier's grade")
	check(price.gold > 0 and price.cores == 0, "and gold")
	var shown := ForgeRules.preview(state, item, ForgeRules.Action.TIER_UP, ForgeRules.NO_LOCK, catalog, balance)
	check_eq(ForgeRules.apply(state, item.uid, ForgeRules.Action.TIER_UP, ForgeRules.NO_LOCK, catalog, balance), ForgeRules.Result.OK, "the tier-up is applied")
	check_eq(item.tier, 4, "one tier higher")
	check_eq(item.main_value, main * catalog.rarity(4).main_pct / catalog.rarity(3).main_pct, "the main stat grows with the tier")
	check_eq(item.affix_abilities.size(), catalog.rarity(4).bonus_stats, "it gains the new tier's bonus stat")
	check_eq(Array(item.affix_abilities.slice(0, stats.size())), Array(stats), "and keeps the ones it had")
	check(not stats.has(item.affix_abilities[stats.size()]), "the new one is a new ability")
	check_eq([item.tier, item.main_value, item.affix_abilities], [shown.tier, shown.main_value, shown.affix_abilities], "exactly as previewed")
	check_eq(ForgeRules.check(state, item.uid, ForgeRules.Action.TIER_UP, ForgeRules.NO_LOCK, catalog, balance), ForgeRules.Result.NOTHING, "a piece is raised only once")
	check_eq(ForgeRules.top_tier(catalog), 5, "the top tier a forge can reach is legendary")
	check_eq(ForgeRules.check(state, _piece(state, 5, 40).uid, ForgeRules.Action.TIER_UP, ForgeRules.NO_LOCK, catalog, balance), ForgeRules.Result.NOTHING, "a legendary piece cannot become an artifact")
	check_eq(ForgeRules.check(state, _piece(state, 6, 40).uid, ForgeRules.Action.TIER_UP, ForgeRules.NO_LOCK, catalog, balance), ForgeRules.Result.NOTHING, "and an artifact has no higher tier")
	var top := _piece(state, 4, 40)
	check_eq(Array(ForgeRules.cost(top, ForgeRules.Action.TIER_UP, ForgeRules.NO_LOCK, catalog, balance).materials), [0, 0, balance.forge_tier_materials[3]], "into legendary costs the top grade")
	check_eq(ForgeRules.check(state, top.uid, ForgeRules.Action.TIER_UP, 0, catalog, balance), ForgeRules.Result.BAD_LOCK, "a tier-up takes no lock")


func test_an_artifacts_effect_is_rolled_again_and_relics_are_refused() -> void:
	var state := _state()
	var artifact := _piece(state, 6, 40)
	_rich(state)
	var effect := artifact.effect
	var price := ForgeRules.cost(artifact, ForgeRules.Action.EFFECT, ForgeRules.NO_LOCK, catalog, balance)
	check_eq([price.cores, Array(price.materials), price.gold], [balance.forge_effect_cores, [0, 0, balance.forge_effect_materials], 0], "it costs Void Cores and the top grade")
	var shown := ForgeRules.preview(state, artifact, ForgeRules.Action.EFFECT, ForgeRules.NO_LOCK, catalog, balance)
	check_eq(ForgeRules.apply(state, artifact.uid, ForgeRules.Action.EFFECT, ForgeRules.NO_LOCK, catalog, balance), ForgeRules.Result.OK, "the effect is rolled again")
	check(artifact.effect != effect and catalog.find_artifact_effect(artifact.effect) != null, "to a different, real effect (%s)" % artifact.effect)
	check_eq(artifact.effect, shown.effect, "the one the preview showed")
	check_eq(state.void_cores, 1000 - price.cores, "the cores were paid")
	check_eq(ForgeRules.cost(artifact, ForgeRules.Action.EFFECT, ForgeRules.NO_LOCK, catalog, balance).cores, price.cores * 2, "and the next one costs more")
	for _n: int in 12:
		var was := artifact.effect
		ForgeRules.apply(state, artifact.uid, ForgeRules.Action.EFFECT, ForgeRules.NO_LOCK, catalog, balance)
		check(artifact.effect != was, "it never lands on the effect it had")
	check_eq(ForgeRules.check(state, _piece(state, 5, 40).uid, ForgeRules.Action.EFFECT, ForgeRules.NO_LOCK, catalog, balance), ForgeRules.Result.NOTHING, "a piece that is no artifact has no effect to roll")
	# Relics: every action is refused, whatever is held.
	var relic := _piece(state, 6, 40)
	relic.relic = true
	var copy := relic.to_dict()
	for action: ForgeRules.Action in [ForgeRules.Action.REROLL, ForgeRules.Action.TIER_UP, ForgeRules.Action.EFFECT]:
		check_eq(ForgeRules.check(state, relic.uid, action, ForgeRules.NO_LOCK, catalog, balance), ForgeRules.Result.RELIC, "action %d refuses a relic" % action)
		check_eq(ForgeRules.apply(state, relic.uid, action, ForgeRules.NO_LOCK, catalog, balance), ForgeRules.Result.RELIC, "and applying it changes nothing")
		check(ForgeRules.preview(state, relic, action, ForgeRules.NO_LOCK, catalog, balance) == null, "there is no preview either")
	check_eq(relic.to_dict(), copy, "the relic is untouched")


func test_the_forge_has_its_own_rolls_and_forged_pieces_are_saved() -> void:
	var state := _state(40)
	var twin := _state(40)
	var item := _piece(state, 5, 40)
	var same := _piece(twin, 5, 40)
	_rich(state)
	_rich(twin)
	var loot_before := state.rng.get_states()
	ForgeRules.apply(state, item.uid, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance)
	ForgeRules.apply(twin, same.uid, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance)
	check_eq(item.affix_abilities, same.affix_abilities, "the same save forges the same result")
	check_eq(state.rng.get_states(), loot_before, "and no other stream moved")
	ForgeRules.apply(state, item.uid, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance)
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	var loaded := GameState.from_dict(data)
	var back := loaded.inventory.find(item.uid)
	check_eq([back.rerolls, back.tier_ups, back.affix_abilities], [2, 0, item.affix_abilities], "a forged piece round-trips through a save")
	check_eq(ForgeRules.cost(back, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance).gold, ForgeRules.cost(item, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance).gold, "and its next price is the same")
	check(not _piece(state, 3).to_dict().has("rerolls"), "an unforged piece is saved as it always was")
	check(SaveMigrations.CURRENT >= 17, "the Forge arrived with save version 17")
	var old: Dictionary = data.duplicate(true)
	old["version"] = 16
	check_eq(int(SaveMigrations.migrate(old)["version"]), SaveMigrations.CURRENT, "a version 16 save is brought up to date")
	check(catalog.validate().is_empty() and balance.validate().is_empty(), "the data is sound: %s %s" % [", ".join(catalog.validate()), ", ".join(balance.validate())])
