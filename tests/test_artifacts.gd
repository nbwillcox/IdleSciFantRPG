extends "res://tests/test_case.gd"
## Artifacts, protection, and comparisons (ARCHITECTURE.md sections 3, 12 and 14): artifact
## effects are data and each does what its sentence says; a piece is an artifact by its own
## data, never its art or colour; a protected piece survives every bulk sale, auto-sell, and a
## full bag, and selling it by hand asks on its own; comparisons list each stat that changes,
## in the bag and in loot notices; the journal counts discoveries, not pieces; old saves
## migrate. Screens are checked on the desktop layout and on phones.
##
## Tests that wait for a frame are coroutines (the runner awaits them).

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const FIXTURES: GDScript = preload("res://tests/fixtures/concept_fixtures.gd")
const FIXTURE_RICH: String = "res://tests/fixtures/save_v1_rich.json"
const ARTIFACT_TIER: int = 6
const STRONG_TIER: int = 5
const STRONG_LEVEL: int = 400
const TICK_GUARD: int = 400000
const PHONES: Array[Vector2] = [Vector2(360, 640), Vector2(390, 844), Vector2(844, 390)]
const SLACK: float = 1.0
const WEAPON: int = DefEnums.GearSlot.WEAPON
const ARMOR: int = DefEnums.GearSlot.ARMOR
const ACCESSORY: int = DefEnums.GearSlot.ACCESSORY

var _saved_state: GameState
var _saved_loop: StageLoop


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for _i: int in count:
		await _tree().process_frame


func _item(gear_id: StringName, tier: int, item_level: int, uid: int) -> GearItem:
	var rng := RandomNumberGenerator.new()
	rng.seed = uid
	return LootRoller.make_item(catalog.find_gear(gear_id), catalog.rarity(tier), item_level, uid, rng, balance)


## An artifact of this base with this effect.
func _artifact(gear_id: StringName, item_level: int, uid: int, effect: StringName) -> GearItem:
	var item := _item(gear_id, ARTIFACT_TIER, item_level, uid)
	item.effect = effect
	return item


## The same piece with no artifact flag: the same stats, no effect.
func _plain_copy(item: GearItem) -> GearItem:
	var copy := GearItem.from_dict(item.to_dict())
	copy.special = false
	copy.effect = &""
	return copy


## A strong party in strong gear at `ascensions`. The bag: two artifacts (uids 9100, 9101) and
## two junk pieces (9102, 9103).
func _state(ascensions: int) -> GameState:
	var state := make_state(first_ids(balance.party_size), 80, 1, 2024)
	state.ascension.count = ascensions
	var uid := 9000
	for unit: Unit in state.roster:
		unit.gear[WEAPON] = _item(&"arc_blade", STRONG_TIER, STRONG_LEVEL, uid)
		unit.gear[ARMOR] = _item(&"plated_coat", STRONG_TIER, STRONG_LEVEL, uid + 1)
		unit.gear[ACCESSORY] = _item(&"ember_sigil", STRONG_TIER, STRONG_LEVEL, uid + 2)
		uid += 3
	state.inventory.items.append(_artifact(&"arc_blade", 5, 9100, &"aegis"))
	state.inventory.items.append(_artifact(&"ember_sigil", 5, 9101, &"prospector"))
	state.inventory.items.append(_item(&"arc_blade", 1, 5, 9102))
	state.inventory.items.append(_item(&"plated_coat", 1, 5, 9103))
	return state


## Runs `loop` until its first drop has been handled; returns every event so far.
func _until_first_drop(loop: StageLoop) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var guard := 0
	while guard < TICK_GUARD:
		loop.tick()
		guard += 1
		var dropped := false
		for ev: Dictionary in loop.outbox:
			events.append(ev)
			dropped = dropped or ev[BattleEvent.KEY_KIND] == BattleEvent.DROP
		loop.outbox.clear()
		if dropped:
			break
	check(guard < TICK_GUARD, "a drop landed")
	return events


## The battle scene with the sim stopped and `state` loaded. Returns the view.
func _battle(state: GameState) -> Control:
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	Game.stop()
	_saved_state = Game.state
	_saved_loop = Game.loop
	Game.state = state
	Game.loop = StageLoop.new(balance, catalog, state)
	return view


func _open_gear(state: GameState) -> Array:
	var view := _battle(state)
	var gear: OverlayPanel = view.get_node("Overlays/Gear")
	gear.open()
	return [view, gear]


func _close(view: Control) -> void:
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	Game.state = _saved_state
	Game.loop = _saved_loop
	UiNav.reset()
	Layout.reset()


func _fighter(piece: GearItem, def: UnitDef) -> Combatant:
	var unit := Unit.new(def.id, 30)
	unit.gear[piece.slot] = piece
	return CombatantFactory.from_unit(0, unit, def, 0, balance, 0, 0, catalog)


## A unit with no max-HP passive, so a percent of max HP can be checked exactly.
func _plain_unit_def() -> UnitDef:
	for def: UnitDef in catalog.units:
		if CombatantFactory._passive_pct(def.skills, SkillEffect.Kind.MAX_HP_PCT) == 0:
			return def
	return catalog.units[0]


func _json_copy(data: Dictionary) -> Dictionary:
	var parsed: Variant = JSON.parse_string(JSON.stringify(data))
	return parsed if parsed is Dictionary else {}


# --- Effects are data --------------------------------------------------------------------------

func test_distinct_effects_are_defined_in_data() -> void:
	var effects := catalog.artifact_effects
	check_eq(effects.size(), 13, "thirteen artifact effects: eight for stats and rewards, five for the build directions")
	check(catalog.validate().is_empty(), "the catalog is valid (%s)" % ", ".join(catalog.validate()))
	check_eq(effects[0].id, Artifacts.LEGACY, "the legacy effect comes first")
	check_eq(effects[0].kind, ArtifactEffectDef.Kind.DAMAGE_PCT, "the legacy effect is the damage every artifact used to give")
	check_eq(effects[0].amount, balance.artifact_damage_pct, "at the same figure")
	var ids: Dictionary[StringName, bool] = {}
	var kinds: Dictionary[int, bool] = {}
	var sentences: Dictionary[String, bool] = {}
	for def: ArtifactEffectDef in effects:
		check(not ids.has(def.id), "%s is listed once" % def.id)
		ids[def.id] = true
		kinds[def.kind] = true
		var sentence := Artifacts.effect_text(def)
		check(not sentence.is_empty() and sentence.contains(str(def.amount)), "%s says its figure (%s)" % [def.id, sentence])
		check(not sentences.has(sentence), "%s has its own sentence" % def.id)
		sentences[sentence] = true
		check(def.weight > 0, "%s can be rolled" % def.id)
		check_eq(Artifacts.effect_line(def), "%s: %s" % [def.display_name, sentence], "%s line is its name and its sentence" % def.id)
		check(FileAccess.file_exists("res://data/artifact_effects/%s.tres" % def.id), "%s is a data file" % def.id)
	check_eq(kinds.size(), ArtifactEffectDef.Kind.size(), "every kind of effect is used")


func test_each_effect_changes_what_it_says_and_nothing_else() -> void:
	var def := _plain_unit_def()
	var expected: Dictionary[int, String] = {
		ArtifactEffectDef.Kind.DAMAGE_PCT: "damage", ArtifactEffectDef.Kind.MAX_HP_PCT: "hp", ArtifactEffectDef.Kind.SPEED_PCT: "speed",
		ArtifactEffectDef.Kind.DODGE: "dodge", ArtifactEffectDef.Kind.START_SHIELD_PCT: "shield", ArtifactEffectDef.Kind.START_ATB_PCT: "atb",
		ArtifactEffectDef.Kind.GOLD_PCT: "", ArtifactEffectDef.Kind.XP_PCT: "",
		ArtifactEffectDef.Kind.CRIT_CHANCE: "crit", ArtifactEffectDef.Kind.CRIT_DAMAGE: "critdmg", ArtifactEffectDef.Kind.TRIGGER: "triggers",
	}
	var order := PackedStringArray(["damage", "hp", "speed", "dodge", "shield", "atb", "crit", "critdmg", "triggers"])
	for effect: ArtifactEffectDef in catalog.artifact_effects:
		var piece := _artifact(&"arc_blade", 30, 500, effect.id)
		var with := _fighter(piece, def)
		var base := _fighter(_plain_copy(piece), def)
		var changed := PackedStringArray()
		if with.damage_pct != base.damage_pct:
			changed.append("damage")
		if with.max_hp != base.max_hp:
			changed.append("hp")
		if with.atb_fill != base.atb_fill:
			changed.append("speed")
		if with.dodge_pct != base.dodge_pct:
			changed.append("dodge")
		if with.shield != base.shield:
			changed.append("shield")
		if with.atb != base.atb:
			changed.append("atb")
		if with.crit_pct != base.crit_pct:
			changed.append("crit")
		if with.crit_damage_pct != base.crit_damage_pct:
			changed.append("critdmg")
		if with.triggers.size() != base.triggers.size():
			changed.append("triggers")
		# What its kind names, plus critical chance when the effect brings some of its own.
		var want := PackedStringArray()
		for field: String in order:
			if field == expected[effect.kind] or (field == "crit" and effect.crit_pct > 0):
				want.append(field)
		check_eq(changed, want, "%s changes only what it names" % effect.id)
		check_eq(base.crit_pct, 0, "no critical chance without an effect that gives it")
		check_eq(base.crit_damage_pct, balance.crit_damage_pct, "a critical hit's base damage is the balance's")
		check(with.power == base.power and with.gear_power == base.gear_power and with.reduction == base.reduction, "%s leaves the rest alone" % effect.id)
		match effect.kind:
			ArtifactEffectDef.Kind.DAMAGE_PCT:
				check_eq(with.damage_pct, base.damage_pct + effect.amount, "%s adds its damage" % effect.id)
			ArtifactEffectDef.Kind.MAX_HP_PCT:
				check_eq(with.max_hp, IntMath.apply_pct(base.max_hp, IntMath.PERCENT + effect.amount), "%s raises max HP" % effect.id)
				check_eq(with.hp, with.max_hp, "%s: the fight starts at full HP" % effect.id)
			ArtifactEffectDef.Kind.SPEED_PCT:
				check_eq(with.atb_fill, maxi(balance.atb_min_fill, IntMath.apply_pct(base.atb_fill, IntMath.PERCENT + effect.amount)), "%s fills the gauge faster" % effect.id)
				check(with.atb_fill > base.atb_fill, "%s is faster" % effect.id)
			ArtifactEffectDef.Kind.DODGE:
				check_eq(with.dodge_pct, base.dodge_pct + effect.amount, "%s adds dodge" % effect.id)
			ArtifactEffectDef.Kind.START_SHIELD_PCT:
				check_eq(base.shield, 0, "no shield without it")
				check_eq(with.shield, IntMath.apply_pct(with.max_hp, effect.amount), "%s starts behind a shield" % effect.id)
			ArtifactEffectDef.Kind.START_ATB_PCT:
				check_eq(with.atb, mini(balance.atb_max, base.atb + IntMath.apply_pct(balance.atb_max, effect.amount)), "%s starts with a fuller gauge" % effect.id)
			ArtifactEffectDef.Kind.CRIT_CHANCE:
				check_eq(with.crit_pct, effect.amount + effect.crit_pct, "%s adds critical chance" % effect.id)
			ArtifactEffectDef.Kind.CRIT_DAMAGE:
				check_eq(with.crit_damage_pct, balance.crit_damage_pct + effect.amount, "%s adds critical damage" % effect.id)
				check_eq(with.crit_pct, effect.crit_pct, "%s brings its own critical chance" % effect.id)
			ArtifactEffectDef.Kind.TRIGGER:
				check(with.triggers.size() == 1 and with.triggers[0] == effect.trigger, "%s gives the wearer its trigger" % effect.id)
				check_eq(with.crit_pct, effect.crit_pct, "%s brings the critical chance it says" % effect.id)
	# Two worn artifacts add up; without a catalog (bare tests) an artifact is the legacy effect.
	var unit := Unit.new(def.id, 30)
	unit.gear[WEAPON] = _artifact(&"arc_blade", 30, 510, &"overcharge")
	unit.gear[ARMOR] = _artifact(&"plated_coat", 30, 511, &"overcharge")
	unit.gear[ACCESSORY] = _artifact(&"ember_sigil", 30, 512, &"mirage")
	var totals := GearMath.totals(unit, balance, catalog)
	check_eq(totals.damage_pct, 2 * catalog.find_artifact_effect(&"overcharge").amount, "two of one effect stack")
	check_eq(totals.dodge, catalog.find_artifact_effect(&"mirage").amount, "beside a different one")
	check_eq(GearMath.totals(unit, balance).damage_pct, 3 * balance.artifact_damage_pct, "no catalog: every artifact is the legacy effect")


## The first kill's gold and unit 0's XP share from the first victory, for a lone unit wearing
## `piece`.
func _first_rewards(piece: GearItem) -> PackedInt32Array:
	var state := make_state(first_ids(1), 30, 1, 77)
	state.roster[0].gear[piece.slot] = piece
	var loop := StageLoop.new(balance, catalog, state)
	var gold := -1
	var xp := -1
	var guard := 0
	while guard < TICK_GUARD and (gold < 0 or xp < 0):
		loop.tick()
		guard += 1
		for ev: Dictionary in loop.outbox:
			var kind: StringName = ev[BattleEvent.KEY_KIND]
			if kind == BattleEvent.GOLD and gold < 0:
				gold = int(ev[BattleEvent.KEY_VALUE])
			if kind == BattleEvent.XP and xp < 0 and int(ev[BattleEvent.KEY_SRC]) == 0:
				xp = int(ev[BattleEvent.KEY_VALUE])
		loop.outbox.clear()
	check(guard < TICK_GUARD, "the first victory came")
	return PackedInt32Array([gold, xp])


func test_squad_effects_raise_gold_and_xp_for_the_active_squad() -> void:
	var prospector := catalog.find_artifact_effect(&"prospector")
	var scholar := catalog.find_artifact_effect(&"scholar")
	var piece := _artifact(&"arc_blade", 30, 600, &"prospector")
	var plain := _first_rewards(_plain_copy(piece))
	var rich := _first_rewards(piece)
	var wise := _first_rewards(_artifact(&"arc_blade", 30, 600, &"scholar"))
	check_eq(rich[0], IntMath.apply_pct(plain[0], IntMath.PERCENT + prospector.amount), "Prospector: + %d%% gold per kill" % prospector.amount)
	check_eq(rich[1], plain[1], "and the same XP")
	var xp := Progression.victory_xp(1, false, balance, false)
	var want := Progression.xp_share(IntMath.apply_pct(xp, AscensionRules.xp_pct(0, balance) + scholar.amount), false, balance)
	check_eq(wise[1], want, "Scholar: + %d%% victory XP" % scholar.amount)
	check(wise[1] > plain[1], "more than without it (%d over %d)" % [wise[1], plain[1]])
	check_eq(wise[0], plain[0], "and the same gold")
	# Only the active squad counts: a reserve's artifact adds nothing.
	var state := make_state(first_ids(balance.party_size + 1), 30, 1, 78)
	state.roster[balance.party_size].gear[WEAPON] = piece
	check(not state.party.has(balance.party_size), "the last recruit is in reserve")
	check_eq(Artifacts.party_pct(state, catalog, ArtifactEffectDef.Kind.GOLD_PCT), 0, "a reserve's Prospector pays nothing")
	state.roster[0].gear[WEAPON] = _artifact(&"arc_blade", 30, 601, &"prospector")
	state.roster[1].gear[WEAPON] = _artifact(&"arc_blade", 30, 602, &"prospector")
	check_eq(Artifacts.party_pct(state, catalog, ArtifactEffectDef.Kind.GOLD_PCT), 2 * prospector.amount, "two in the squad add up")


func test_a_starting_shield_is_announced_when_the_battle_opens() -> void:
	var def := _plain_unit_def()
	var fighter := _fighter(_artifact(&"plated_coat", 30, 700, &"aegis"), def)
	check(fighter.shield > 0, "Aegis raises a shield before the fight")
	var up := fighter.shield
	var party: Array[Combatant] = [fighter]
	var enemies: Array[Combatant] = [CombatantFactory.from_enemy(0, catalog.enemies[0], 1, balance)]
	var battle := Battle.new(1, party, enemies, RngStreams.new(1), balance, catalog)
	var told := false
	for ev: Dictionary in battle.events:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.SHIELD and int(ev[BattleEvent.KEY_SRC]) == fighter.id:
			told = int(ev[BattleEvent.KEY_VALUE]) == up
	check(told, "the battle says the shield is up, with its size")
	var plain: Array[Combatant] = [_fighter(_plain_copy(_artifact(&"plated_coat", 30, 700, &"aegis")), def)]
	var foes: Array[Combatant] = [CombatantFactory.from_enemy(0, catalog.enemies[0], 1, balance)]
	var quiet := Battle.new(1, plain, foes, RngStreams.new(1), balance, catalog)
	for ev: Dictionary in quiet.events:
		check(ev[BattleEvent.KEY_KIND] != BattleEvent.SHIELD, "no shield, no notice")


func test_effect_rolls_leave_the_loot_stream_alone() -> void:
	var bare := catalog.duplicate() as Catalog
	var none: Array[ArtifactEffectDef] = []
	bare.artifact_effects = none
	check_eq(catalog.artifact_effects.size(), 13, "the real catalog keeps its effects")
	var a := make_state(first_ids(1), 30, 50, 4242)
	var b := make_state(first_ids(1), 30, 50, 4242)
	a.ascension.count = 6
	b.ascension.count = 6
	var artifacts := 0
	for n: int in 300:
		var x := LootRoller.roll_drop(a, 50, true, catalog, balance, true)
		var y := LootRoller.roll_drop(b, 50, true, bare, balance, true)
		if x == null or y == null:
			check(x == null and y == null, "drop %d lands in both runs" % n)
			continue
		var x_dict := x.to_dict()
		var y_dict := y.to_dict()
		x_dict.erase("effect")
		y_dict.erase("effect")
		check_eq(JSON.stringify(x_dict), JSON.stringify(y_dict), "drop %d is the same piece with or without effects" % n)
		if x.special:
			artifacts += 1
			check(catalog.find_artifact_effect(x.effect) != null, "artifact %d carries a real effect (%s)" % [n, x.effect])
			check_eq(x.effect, Artifacts.roll_effect(catalog, LootRoller.effect_rng(a.seed_value, x.uid)), "the same piece always rolls the same effect")
		else:
			check_eq(x.effect, &"", "an ordinary piece has no effect")
	check(artifacts >= 5, "the super drops included artifacts (%d)" % artifacts)
	check_eq(a.rng.stream(RngStreams.LOOT).state, b.rng.stream(RngStreams.LOOT).state, "the loot stream is where it would be without effects")
	# Every effect can come up, the heavier ones more often.
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var counts: Dictionary[StringName, int] = {}
	for _n: int in 6000:
		var id := Artifacts.roll_effect(catalog, rng)
		counts[id] = counts.get(id, 0) + 1
	for def: ArtifactEffectDef in catalog.artifact_effects:
		check(counts.get(def.id, 0) > 100, "%s comes up (%d of 6000)" % [def.id, counts.get(def.id, 0)])
	check(counts.get(&"overcharge", 0) > counts.get(&"scholar", 0), "a heavier effect is rolled more often")


# --- An artifact is what its data says -----------------------------------------------------------

func test_artifact_status_comes_from_item_data_not_art_or_colour() -> void:
	# An ordinary piece of a red-painted base: its own art, no artifact anywhere.
	var ember := _item(&"ember_sigil", 3, 20, 800)
	check(not ember.special and not ember.is_artifact() and not Artifacts.is_artifact(ember, catalog), "an ordinary Ember Sigil is not an artifact")
	check_eq(Artifacts.line_for(ember, catalog, balance), "", "it has no effect line")
	check_eq(Artifacts.effect_id(ember), &"", "and no effect")
	var icon := ItemIcon.new(64.0)
	icon.show_item(ember, catalog)
	check(not icon.artifact_shown(), "its picture has no artifact layers")
	var red := _artifact(&"ember_sigil", 20, 801, &"mirage")
	var red_icon := ItemIcon.new(64.0)
	red_icon.show_item(red, catalog)
	check(red_icon.artifact_shown(), "the artifact of the same base has them")
	check(icon.art_texture() == red_icon.art_texture() and icon.art_modulate() == red_icon.art_modulate(), "over the very same art, in its own colours")
	# The glowing tier's red name without the flag is still not an artifact.
	var glowing := _plain_copy(red)
	check_eq(GearText.item_name(glowing, catalog), GearText.item_name(red, catalog), "the same red name")
	check(not glowing.is_artifact() and not Artifacts.is_artifact(glowing, catalog), "but no flag, no artifact")
	var plain_icon := ItemIcon.new(64.0)
	plain_icon.show_item(glowing, catalog)
	check(not plain_icon.artifact_shown(), "no artifact layers on it")
	check(not GearText.tooltip(glowing, catalog, balance).contains("Artifact"), "no artifact line in its tooltip")
	var unit := Unit.new(first_ids(1)[0], 30)
	unit.gear[ACCESSORY] = glowing
	check_eq(GearMath.totals(unit, balance, catalog).dodge, 0, "and no effect in battle")
	var state := make_state(first_ids(2), 30, 1, 5)
	state.inventory.items.append_array([ember, glowing, red])
	check_eq(Selling.artifacts(state).size(), 1, "the artifact sale takes only the flagged piece")
	check(Selling.artifacts(state)[0] == red, "the right one")
	# A flag on a tier that cannot be an artifact (a damaged save) is not trusted, and is cleared on load.
	var forged := _item(&"arc_blade", 3, 20, 802)
	forged.special = true
	forged.effect = &"aegis"
	check(not Artifacts.is_artifact(forged, catalog), "a flag on a Rare piece does not make an artifact")
	state.inventory.items.append(forged)
	check_eq(Artifacts.repair(state, catalog), 1, "loading clears the one bad flag")
	check(not forged.special and forged.effect == &"" and red.special and red.effect == &"mirage", "and leaves real artifacts alone")
	for made: ItemIcon in [icon, red_icon, plain_icon]:
		made.free()


func test_effect_words_are_the_same_everywhere() -> void:
	var state: GameState = FIXTURES.gear_state(catalog, balance)
	state.auto_equip = false
	var piece := _artifact(&"ward_ring", 30, 2001, &"aegis")
	state.inventory.items.append(piece)
	var def := catalog.find_artifact_effect(&"aegis")
	var line := Artifacts.line_for(piece, catalog, balance)
	check_eq(line, "%s: %s" % [def.display_name, Artifacts.effect_text(def)], "the line is the effect's name and sentence")
	check_eq(GearText.effect_line(piece, catalog, balance), line, "GearText passes it on unchanged")
	check(GearText.tooltip(piece, catalog, balance).contains(line), "the tooltip text carries it")
	check_eq(GearText.badge_text(piece, catalog), "ARTIFACT%sAEGIS" % GearText.SEPARATOR, "the badge names the effect")
	var opened := _open_gear(state)
	var gear: OverlayPanel = opened[1]
	await _frames()
	var row: GearRow = gear.call("row_for", piece.uid)
	check(row != null, "the artifact is listed")
	if row != null:
		check_eq(row.effect_text(), line, "the bag row shows the sentence")
		check(line.begins_with(def.display_name), "which starts with the effect's name")
		check_eq(row.artifact_badge_text(), GearText.badge_text(piece, catalog), "and the badge")
		check(row.tooltip_text.contains(line), "its tooltip too")
		var tip: Control = row.call("_make_custom_tooltip", row.tooltip_text)
		var words := tip.find_child("Words", true, false) as Label
		check(words != null and words.text == GearText.badge_text(piece, catalog), "the hover badge names the effect")
		tip.free()
		row.sell_button().pressed.emit()
		var confirm: SellConfirm = gear.call("confirm_panel")
		check(confirm.visible and (confirm.get("_why") as Label).text.contains(line), "the sale dialog says what would be sold")
		confirm.close()
	Game.equip(0, piece.uid)
	gear.call("rebuild")
	var card: GearSlotCard = gear.call("slot_card", ACCESSORY)
	check_eq(card.effect_text(), line, "the worn card shows the sentence")
	check_eq(card.artifact_badge_text(), GearText.badge_text(piece, catalog), "and the badge")
	# An artifact from before effects existed reads as the legacy effect, in the same words.
	var old := _item(&"arc_blade", ARTIFACT_TIER, 20, 2002)
	check_eq(old.effect, &"", "an old artifact carries no effect id")
	check_eq(Artifacts.line_for(old, catalog, balance), Artifacts.effect_line(catalog.find_artifact_effect(Artifacts.LEGACY)), "it reads as the legacy effect")
	_close(opened[0])


# --- Protection ------------------------------------------------------------------------------------

func test_protected_pieces_survive_junk_sales_and_the_artifact_sale() -> void:
	var state := _state(balance.auto_sell_ascensions)
	var kept_artifact := state.inventory.find(9100)
	var kept_junk := state.inventory.find(9102)
	check(Selling.is_junk(state, kept_junk, catalog, balance) and Selling.is_junk(state, state.inventory.find(9103), catalog, balance), "two junk pieces to start with")
	kept_artifact.protected = true
	kept_junk.protected = true
	check(not Selling.is_junk(state, kept_junk, catalog, balance), "a protected piece is never junk")
	check_eq(Selling.junk(state, catalog, balance).size(), 1, "the junk sale covers only the unprotected piece")
	check_eq(Selling.artifacts(state).size(), 1, "the artifact sale covers only the unprotected artifact")
	check_eq(Selling.protected_pieces(state).size(), 2, "two protected pieces in the bag")
	var gold := state.gold
	# A confirmed set that names a protected piece sells nothing at all.
	check_eq(Selling.sell_confirmed(state, PackedInt32Array([9102, 9103]), false, catalog, balance)[0], -1, "a junk sale naming a protected piece is refused")
	check_eq(Selling.sell_confirmed(state, PackedInt32Array([9100, 9101]), true, catalog, balance)[0], -1, "so is an artifact sale")
	check(state.gold == gold and state.inventory.items.size() == 4, "nothing sold")
	check_eq(Selling.sell_junk(state, catalog, balance)[0], 1, "Sell All Junk sells one")
	check_eq(Selling.sell_artifacts(state, catalog, balance)[0], 1, "Sell Artifacts sells one")
	check(state.inventory.find(9100) == kept_artifact and state.inventory.find(9102) == kept_junk, "both protected pieces are still in the bag")
	check_eq(state.inventory.items.size(), 2, "and only they")
	check_eq(Selling.sell_junk(state, catalog, balance)[0] + Selling.sell_artifacts(state, catalog, balance)[0], 0, "selling again sells nothing")
	# Taking the protection off makes them ordinary again.
	kept_junk.protected = false
	check_eq(Selling.sell_junk(state, catalog, balance)[0], 1, "an unprotected piece sells as junk again")


func test_auto_sell_never_takes_a_protected_piece() -> void:
	var state := _state(balance.auto_sell_ascensions)
	state.auto_sell_junk = true
	state.auto_sell_artifacts = true
	state.inventory.find(9100).protected = true
	state.inventory.find(9102).protected = true
	var events := _until_first_drop(StageLoop.new(balance, catalog, state))
	var sold := 0
	for ev: Dictionary in events:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.SELL:
			sold += int(ev[BattleEvent.KEY_SRC])
	check(sold >= 2, "auto-sell sold the unprotected artifact and junk (%d pieces)" % sold)
	check(state.inventory.find(9100) != null and state.inventory.find(9100).protected, "the protected artifact is still in the bag")
	check(state.inventory.find(9102) != null and state.inventory.find(9102).protected, "the protected junk piece is still in the bag")
	check(state.inventory.find(9101) == null and state.inventory.find(9103) == null, "the unprotected ones are gone")
	# And it keeps holding, drop after drop.
	var loop := StageLoop.new(balance, catalog, state)
	for _n: int in 20000:
		loop.tick()
		loop.outbox.clear()
	check(state.inventory.find(9100) != null and state.inventory.find(9102) != null, "still there after many more drops")


func test_a_full_bag_never_discards_a_protected_piece() -> void:
	var bag := Inventory.new()
	var capacity := 5
	for n: int in capacity:
		bag.items.append(_item(&"arc_blade", 2, 10 + n * 10, 900 + n))
	var weakest := bag.items[0]
	weakest.protected = true
	var gone := bag.add(_item(&"arc_blade", 2, 100, 950), capacity, balance)
	check(gone != null and gone != weakest and gone.uid == 901, "the lowest unprotected piece goes instead (uid %d)" % (gone.uid if gone != null else -1))
	check(bag.find(900) == weakest, "the protected piece stays")
	check_eq(bag.items.size(), capacity, "the bag is back at its size")
	# Every piece protected: the newcomer is the one that cannot stay.
	for item: GearItem in bag.items:
		item.protected = true
	var newcomer := _item(&"arc_blade", 5, 400, 951)
	check(bag.add(newcomer, capacity, balance) == newcomer, "with everything protected, the new piece is discarded")
	check_eq(bag.items.size(), capacity, "and nothing protected was lost")
	# Without protection the rule is what it always was: the first lowest-scoring piece.
	var plain := Inventory.new()
	for n: int in capacity:
		plain.items.append(_item(&"arc_blade", 2, 10 + n * 10, 960 + n))
	check_eq(plain.add(_item(&"arc_blade", 2, 100, 970), capacity, balance).uid, 960, "unprotected bags discard the lowest piece")


func test_selling_a_protected_piece_by_hand_needs_its_own_confirmation() -> void:
	var state := _state(1)
	var piece := state.inventory.find(9102)
	var price := Selling.value(piece, catalog, balance)
	var gold := state.gold
	piece.protected = true
	check_eq(Selling.check_one(state, 9102), Selling.One.PROTECTED, "a protected piece is refused")
	var refused := Selling.sell_one(state, 9102, catalog, balance)
	check(refused[0] == Selling.One.PROTECTED and refused[1] == 0, "selling it sells nothing")
	check(state.inventory.find(9102) == piece and state.gold == gold, "it is still in the bag, the gold unchanged")
	var agreed := Selling.sell_one(state, 9102, catalog, balance, true)
	check(agreed[0] == Selling.One.SOLD and agreed[1] == price, "confirmed, it sells for its price")
	check(state.inventory.find(9102) == null and state.gold == gold + price, "gone, and paid once")
	check_eq(Selling.sell_one(state, 9102, catalog, balance, true)[0], Selling.One.NOT_IN_BAG, "it cannot be sold twice")
	check_eq(state.gold, gold + price, "no second payment")
	# An unprotected piece sells by hand without that step; worn pieces and relics never do.
	var other := Selling.sell_one(state, 9103, catalog, balance)
	check(other[0] == Selling.One.SOLD and other[1] > 0, "an unprotected piece sells at once")
	var worn: GearItem = state.roster[0].gear[WEAPON]
	check_eq(Selling.sell_one(state, worn.uid, catalog, balance, true)[0], Selling.One.NOT_IN_BAG, "a worn piece is not for sale")
	var relic := MythicRules.make_relic(catalog.mythic_roster.mythics[0].relics[0], 50, 9900, catalog, balance)
	state.inventory.items.append(relic)
	check_eq(Selling.sell_one(state, relic.uid, catalog, balance, true)[0], Selling.One.RELIC, "a mythic relic never sells, confirmed or not")
	check(state.inventory.find(relic.uid) == relic, "it stays")


func test_protection_belongs_to_one_piece_and_is_saved() -> void:
	var state := make_state(first_ids(2), 30, 1, 11)
	var first := _item(&"sigil_revolver", 2, 20, 1201)
	var twin := _item(&"sigil_revolver", 2, 20, 1202)
	state.inventory.items.append_array([first, twin])
	first.protected = true
	check(first.protected and not twin.protected, "two pieces of one base: only the marked one is protected")
	check(first.to_dict().get("protected", false) == true and not twin.to_dict().has("protected"), "only a protected piece writes the field")
	var copy := GameState.from_dict(_json_copy(state.to_dict()))
	check(copy.inventory.find(1201).protected and not copy.inventory.find(1202).protected, "a save keeps it, piece by piece")
	# The mark goes with the piece: onto a unit, and back to the bag when it is swapped out.
	check(EquipRules.equip(state, 0, 1201), "the protected piece is equipped")
	check(state.roster[0].gear[WEAPON] == first and first.protected, "worn, it is still protected")
	var saved := GameState.from_dict(_json_copy(state.to_dict()))
	check(saved.roster[0].gear[WEAPON].protected, "a worn piece's protection is saved too")
	check(EquipRules.equip(state, 0, 1202), "its twin replaces it")
	check(state.inventory.find(1201) == first and first.protected, "back in the bag, still protected")
	check(not Selling.junk(state, catalog, balance).has(first), "so the junk sale leaves it")
	# Game.set_protected reaches worn and bag pieces by uid.
	var keep_state := Game.state
	Game.state = state
	check(Game.set_protected(1202, true) and twin.protected, "a worn piece can be protected")
	check(Game.set_protected(1201, false) and not first.protected, "a bag piece can be unprotected")
	check(not Game.set_protected(424242, true), "an unknown piece is reported")
	check_eq(Game.sell_item(1201), Selling.One.SOLD, "the unprotected piece sells by hand")
	check(Game.sell_item(1201) == Selling.One.NOT_IN_BAG, "once")
	Game.state = keep_state


# --- Comparisons -----------------------------------------------------------------------------------

func test_a_comparison_lists_each_stat_that_changes() -> void:
	var str_id: int = AbilityBlock.Ability.STR
	var agi_id: int = AbilityBlock.Ability.AGI
	var item: GearItem = FIXTURES.piece(1, &"arc_blade", 3, 30, 52, [[str_id, 11]], catalog)
	var worn: GearItem = FIXTURES.piece(2, &"arc_blade", 2, 20, 40, [[agi_id, 8], [str_id, 5]], catalog)
	var lines := GearCompare.lines(item, worn, catalog, balance)
	check_eq(lines[0], "POWER +12 (40 to 52)", "the main stat first, with both figures")
	check(lines.has("STR +6 (5 to 11)"), "a stat both have shows its change (%s)" % ", ".join(lines))
	check(lines.has("AGI -8 (8 to 0)"), "a stat only the worn piece has is lost")
	check_eq(lines.size(), 3, "and nothing else")
	check_eq(GearCompare.heading("Vex Hollowpoint", item.slot, worn, catalog), "Against Vex Hollowpoint's equipped %s:" % GearText.item_name(worn, catalog), "the heading names what it is measured against")
	var block := GearCompare.block(item, worn, "Vex Hollowpoint", catalog, balance)
	check(block.begins_with("Against Vex Hollowpoint's equipped") and block.contains("POWER +12 (40 to 52)"), "the block is the heading and the lines")
	# Against an empty slot every stat is a gain from nothing.
	var bare := GearCompare.lines(item, null, catalog, balance)
	check(bare.has("POWER +52 (0 to 52)") and bare.has("STR +11 (0 to 11)"), "against an empty slot (%s)" % ", ".join(bare))
	check_eq(GearCompare.heading("Vex Hollowpoint", item.slot, null, catalog), "Against Vex Hollowpoint's empty weapon slot:", "and the heading says the slot is empty")
	# Stats that do not move are left out; nothing at all says so.
	var same: GearItem = FIXTURES.piece(3, &"arc_blade", 3, 30, 52, [[str_id, 11]], catalog)
	check_eq(GearCompare.lines(item, same, catalog, balance), PackedStringArray([GearCompare.NO_CHANGE]), "identical stats say so")
	check_eq(GearCompare.headline(item, same, catalog, balance), "", "and there is no headline")
	var stronger: GearItem = FIXTURES.piece(4, &"arc_blade", 3, 30, 64, [[str_id, 11]], catalog)
	check_eq(GearCompare.lines(stronger, item, catalog, balance), PackedStringArray(["POWER +12 (52 to 64)"]), "only the stat that changes is listed")
	check_eq(GearCompare.headline(stronger, item, catalog, balance), "+12 POWER", "which is the headline too")
	# Armor and accessories compare their own main stats.
	var coat: GearItem = FIXTURES.piece(5, &"plated_coat", 3, 30, 150, [], catalog)
	var old_coat: GearItem = FIXTURES.piece(6, &"plated_coat", 2, 20, 122, [], catalog)
	check_eq(GearCompare.lines(coat, old_coat, catalog, balance), PackedStringArray(["HP +28 (122 to 150)"]), "armor compares HP")
	# The effect is gained, lost, or replaced, in the effect's own words.
	var aegis := _artifact(&"arc_blade", 30, 7, &"aegis")
	var overcharge := _artifact(&"arc_blade", 30, 7, &"overcharge")
	var plain := _plain_copy(aegis)
	var aegis_line := Artifacts.line_for(aegis, catalog, balance)
	var overcharge_line := Artifacts.line_for(overcharge, catalog, balance)
	check_eq(GearCompare.lines(aegis, plain, catalog, balance), PackedStringArray(["Gains %s" % aegis_line]), "an effect gained")
	check_eq(GearCompare.lines(plain, aegis, catalog, balance), PackedStringArray(["Loses %s" % aegis_line]), "an effect lost")
	check_eq(GearCompare.lines(aegis, overcharge, catalog, balance), PackedStringArray(["%s (replaces %s)" % [aegis_line, overcharge_line]]), "an effect replaced")
	check_eq(GearCompare.lines(aegis, GearItem.from_dict(aegis.to_dict()), catalog, balance), PackedStringArray([GearCompare.NO_CHANGE]), "the same effect is no change")
	check_eq(GearCompare.headline(aegis, plain, catalog, balance), "Gains %s" % aegis_line, "with no stat moving, the effect is the headline")


func test_drop_events_carry_the_piece_and_what_it_is_measured_against() -> void:
	var state: GameState = FIXTURES.gear_state(catalog, balance)
	state.auto_equip = true
	var loop := StageLoop.new(balance, catalog, state)
	var vex_maul: GearItem = state.roster[0].gear[WEAPON]
	var better := _artifact(&"rivet_maul", 400, 3001, &"aegis")
	var user := EquipRules.best_user(state, better, catalog, balance)
	var worn_before: GearItem = state.roster[user].gear[WEAPON]
	loop.call("_take_item", better, 0)
	var drop: Dictionary = {}
	var equipped := false
	for ev: Dictionary in loop.outbox:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.DROP:
			drop = ev
		equipped = equipped or ev[BattleEvent.KEY_KIND] == BattleEvent.EQUIP
	check(not drop.is_empty() and equipped, "the drop is reported and auto-equip put it on")
	check_eq(JSON.stringify(drop.get(BattleEvent.KEY_ITEM)), JSON.stringify(better.to_dict()), "the event carries the piece itself")
	var versus: Dictionary = drop.get(BattleEvent.KEY_VERSUS, {})
	check_eq(int(versus.get(BattleEvent.KEY_UNIT, -1)), user, "and the unit it suits best")
	check_eq(JSON.stringify(versus.get(BattleEvent.KEY_WORN)), JSON.stringify(worn_before.to_dict()), "with what that unit wore before the swap")
	check(state.roster[user].gear[WEAPON] == better, "which is now in the bag or on another unit: the event still shows the old piece")
	check(vex_maul != null, "the fixture's maul exists")
	# The journal notes the artifact as it lands.
	check_eq(Artifacts.base_count(state, &"rivet_maul"), 1, "the journal counts the base")
	check_eq(Artifacts.effect_count(state, &"aegis"), 1, "and the effect")


func test_loot_notices_compare_the_drop_with_what_is_worn() -> void:
	var state: GameState = FIXTURES.gear_state(catalog, balance)
	state.auto_equip = false
	var view := _battle(state)
	var loop := Game.loop
	var log: BattleLog = view.get_node("LogPanel/BattleLog")
	log.clear_lines()
	var better := _artifact(&"rivet_maul", 400, 3001, &"aegis")
	loop.outbox.clear()
	loop.call("_take_item", better, 0)
	var drop := _drop_in(loop)
	check(not drop.is_empty(), "the drop is reported")
	var shown := GearItem.from_dict(drop[BattleEvent.KEY_ITEM])
	var versus: Dictionary = drop[BattleEvent.KEY_VERSUS]
	var user := int(versus[BattleEvent.KEY_UNIT])
	var def := catalog.find_unit(state.roster[user].def_id)
	var worn := GearItem.from_dict(versus[BattleEvent.KEY_WORN])
	var words: String = view.call("drop_versus", drop, shown)
	var who := def.display_name.get_slice(" ", 0)
	check(words.contains("Upgrade for %s: " % who), "a better piece is called an upgrade for its unit (%s)" % words)
	check(words.contains(GearCompare.headline(shown, worn, catalog, balance)), "with the change that matters most")
	for line: String in GearCompare.lines(shown, worn, catalog, balance):
		check(words.contains(line), "the hint lists %s" % line)
	Events.show_event.emit(drop)
	await _frames()
	var text := log.get_parsed_text()
	check(text.contains("Dropped %s %s (iL 400), an artifact." % [catalog.rarity(ARTIFACT_TIER).display_name, catalog.find_gear(&"rivet_maul").display_name]), "the notice names the piece with its real item level (%s)" % text)
	check(text.contains("Upgrade for %s: " % who), "and how it compares")
	check(text.contains(Artifacts.line_for(shown, catalog, balance) + "."), "and the artifact's effect, in the same words as the Gear screen")
	check(not text.contains("[hint") and not text.contains("Against "), "the stat list stays in the hint, not in the line")
	check(log.text.contains("[hint=\"Against %s's equipped" % def.display_name), "the hint is there to hover")
	check_eq(log.mouse_filter, Control.MOUSE_FILTER_PASS, "and the log takes the hover")
	# A weaker piece says so.
	loop.outbox.clear()
	var weak := _item(&"arc_blade", 1, 1, 3002)
	loop.call("_take_item", weak, 0)
	var weak_drop := _drop_in(loop)
	var weak_words: String = view.call("drop_versus", weak_drop, GearItem.from_dict(weak_drop[BattleEvent.KEY_ITEM]))
	check(weak_words.contains("No upgrade for "), "a weaker piece is called no upgrade (%s)" % weak_words)
	# An event without the piece (an older build's) still reads, without a comparison.
	var bare := BattleEvent.make(BattleEvent.DROP, 0, 1, BattleEvent.NONE, 2, 0)
	bare[BattleEvent.KEY_DEF] = &"arc_blade"
	check_eq(view.call("drop_versus", bare, null), "", "no piece, no comparison")
	Events.show_event.emit(bare)
	await _frames()
	check(log.get_parsed_text().contains("Dropped "), "the plain notice still shows")
	_close(view)


## The first DROP event waiting in `loop`'s outbox ({} when there is none).
func _drop_in(loop: StageLoop) -> Dictionary:
	for ev: Dictionary in loop.outbox:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.DROP:
			return ev
	return {}


# --- The Gear screen -----------------------------------------------------------------------------

func test_bag_rows_protect_sell_and_compare() -> void:
	var state: GameState = FIXTURES.gear_state(catalog, balance)
	state.auto_equip = false
	var artifact := _artifact(&"ward_ring", 30, 2001, &"aegis")
	var relic := MythicRules.make_relic(catalog.mythic_roster.mythics[0].relics[0], 50, 2002, catalog, balance)
	state.inventory.items.append_array([artifact, relic])
	var opened := _open_gear(state)
	var gear: OverlayPanel = opened[1]
	await _frames()
	var row: GearRow = gear.call("row_for", 101)
	var item := state.inventory.find(101)
	var vex := state.roster[0]
	# The tooltip ends with the stat-by-stat difference against the selected unit's piece.
	var block := GearCompare.block(item, vex.gear[item.slot], "Vex Hollowpoint", catalog, balance)
	check(row.tooltip_text.contains(block), "the row tooltip lists each stat that changes")
	check(block.contains("POWER -") and block.contains(" to "), "with both figures (%s)" % block.replace("\n", " | "))
	gear.call("select_unit", 1)
	var kael := state.roster[1]
	check(row.tooltip_text.contains(GearCompare.block(item, kael.gear[item.slot], catalog.find_unit(kael.def_id).display_name, catalog, balance)),
		"and follows the selected unit")
	gear.call("select_unit", 0)
	# PROTECT marks this one piece; the bulk sale counts drop by one.
	var junk_before := Selling.junk(state, catalog, balance).size()
	check(not row.protected_badge_shown() and not row.icon().protected_shown() and not row.protect_button().button_pressed, "unprotected to start")
	row.protect_button().button_pressed = true
	check(item.protected, "the toggle protects the piece")
	check(row.protected_badge_shown() and row.icon().protected_shown() and row.protect_button().button_pressed, "the row says PROTECTED, with a lock on its picture")
	check(row.tooltip_text.contains(GearText.PROTECTED_TEXT), "and in its tooltip")
	check_eq(Selling.junk(state, catalog, balance).size(), junk_before - 1, "the junk sale no longer covers it")
	var sell_junk: RiftPriceButton = gear.call("sell_junk_button")
	check(sell_junk.caption_text().contains(" %d " % (junk_before - 1)), "Sell All Junk shows the smaller count (%s)" % sell_junk.caption_text())
	check(not (gear.call("row_for", 102) as GearRow).protected_badge_shown(), "another piece is untouched")
	# The bulk sale's dialog says protected pieces are kept, and sells around it.
	sell_junk.pressed.emit()
	var confirm: SellConfirm = gear.call("confirm_panel")
	check(not confirm.shown_uids().has(101), "the junk dialog leaves the protected piece out")
	check((confirm.get("_keep") as Label).text.contains("1 protected piece"), "and says one protected piece is kept")
	confirm.cancel_button().pressed.emit()
	# SELL on a protected piece asks on its own; nothing sells until that is confirmed.
	var gold := state.gold
	var price := Selling.value(item, catalog, balance)
	check(row.sell_asks(), "selling a protected piece asks first")
	row.sell_button().pressed.emit()
	check(confirm.visible and confirm.kind == SellConfirm.Kind.ONE, "a dialog for this one piece opens")
	check_eq(confirm.title_label().text, SellConfirm.PROTECTED_TITLE, "it says the piece is protected")
	check_eq(confirm.shown_uids(), PackedInt32Array([101]), "and names only that piece")
	check(state.inventory.find(101) == item and state.gold == gold, "nothing is sold by opening it")
	check_eq(Game.sell_item(101), Selling.One.PROTECTED, "without the confirmation the sale is refused")
	check(state.inventory.find(101) == item and state.gold == gold, "and changes nothing")
	confirm.cancel_button().pressed.emit()
	check(state.inventory.find(101) == item and state.gold == gold, "Cancel changes nothing")
	row.sell_button().pressed.emit()
	confirm.confirm_button().pressed.emit()
	check(not confirm.visible and state.inventory.find(101) == null, "confirming sells it")
	check_eq(state.gold, gold + price, "for its price, once")
	confirm.call("_on_confirm")
	check_eq(state.gold, gold + price, "a second confirm does nothing")
	# An ordinary unprotected piece sells at once.
	var plain_row: GearRow = gear.call("row_for", 102)
	var plain_price := Selling.value(state.inventory.find(102), catalog, balance)
	check(not plain_row.sell_asks(), "an ordinary piece does not ask")
	plain_row.sell_button().pressed.emit()
	check(state.inventory.find(102) == null and state.gold == gold + price + plain_price, "it is sold for its price")
	check(not confirm.visible, "with no dialog")
	# An artifact asks first even when unprotected.
	var art_row: GearRow = gear.call("row_for", artifact.uid)
	check(art_row.sell_asks(), "an artifact asks first")
	art_row.sell_button().pressed.emit()
	check(confirm.visible and confirm.kind == SellConfirm.Kind.ONE and state.inventory.find(artifact.uid) == artifact, "the dialog opens and nothing is sold")
	check_eq(confirm.title_label().text, SellConfirm.TITLES[SellConfirm.Kind.ONE], "an unprotected artifact is not called protected")
	confirm.cancel_button().pressed.emit()
	# A relic has neither action.
	var relic_row: GearRow = gear.call("row_for", relic.uid)
	check(relic_row.protect_button().disabled and relic_row.sell_button().disabled, "a relic can be neither sold nor unprotected: it is permanent")
	_close(opened[0])


func test_worn_pieces_can_be_protected_and_keep_it_when_swapped_out() -> void:
	var state: GameState = FIXTURES.gear_state(catalog, balance)
	state.auto_equip = false
	var opened := _open_gear(state)
	var gear: OverlayPanel = opened[1]
	await _frames()
	var card: GearSlotCard = gear.call("slot_card", WEAPON)
	var maul: GearItem = state.roster[0].gear[WEAPON]
	check(not card.protected_badge_shown() and card.protect_button().visible, "the worn card has the toggle")
	card.protect_button().button_pressed = true
	check(maul.protected and card.protected_badge_shown() and card.icon().protected_shown(), "the worn artifact is protected, and says so")
	# A bag weapon is equipped: the maul goes back to the bag with its protection.
	var weapon_uid := -1
	for item: GearItem in state.inventory.items:
		if item.slot == WEAPON and weapon_uid < 0:
			weapon_uid = item.uid
	(gear.call("row_for", weapon_uid) as GearRow).equip_button().pressed.emit()
	check(state.inventory.find(maul.uid) == maul and maul.protected, "swapped out, it is in the bag and still protected")
	check(not Selling.artifacts(state).has(maul), "the artifact sale leaves it")
	var sell_artifacts: RiftPriceButton = gear.call("sell_artifacts_button")
	check(sell_artifacts.disabled, "so there is nothing for Sell Artifacts to sell")
	var maul_row: GearRow = gear.call("row_for", maul.uid)
	check(maul_row != null and maul_row.protected_badge_shown(), "its bag row shows PROTECTED")
	# Empty slots have no toggle.
	state.roster[0].gear[ARMOR] = null
	gear.call("rebuild")
	check(not (gear.call("slot_card", ARMOR) as GearSlotCard).protect_button().visible, "an empty slot has nothing to protect")
	_close(opened[0])


# --- The journal -----------------------------------------------------------------------------------

func test_the_journal_counts_discoveries_not_pieces() -> void:
	var state := make_state(first_ids(2), 30, 1, 21)
	check(state.journal_bases.is_empty() and state.journal_effects.is_empty(), "a new run has found nothing")
	var blade := _artifact(&"arc_blade", 30, 1301, &"aegis")
	Artifacts.note_found(state, blade)
	Artifacts.note_found(state, _artifact(&"arc_blade", 30, 1302, &"mirage"))
	Artifacts.note_found(state, _item(&"arc_blade", 3, 30, 1303))
	check_eq(Artifacts.base_count(state, &"arc_blade"), 2, "two Arc Blade artifacts found; the ordinary one is not counted")
	check_eq(Artifacts.effect_count(state, &"aegis"), 1, "one Aegis")
	check_eq(Artifacts.effect_count(state, &"mirage"), 1, "one Mirage")
	check_eq(Artifacts.base_count(state, &"ember_sigil"), 0, "nothing of another base")
	# An old artifact with no effect id is the legacy effect; a relic is not a base's artifact.
	Artifacts.note_found(state, _item(&"ember_sigil", ARTIFACT_TIER, 30, 1304))
	check_eq(Artifacts.effect_count(state, Artifacts.LEGACY), 1, "an effect-less artifact counts as the legacy effect")
	var relic := MythicRules.make_relic(catalog.mythic_roster.mythics[0].relics[0], 50, 1305, catalog, balance)
	Artifacts.note_found(state, relic)
	check_eq(state.journal_bases.size(), 2, "a relic is left out of the base list")
	# Selling the piece changes nothing: the journal is about what was found.
	state.inventory.items.append(blade)
	check_eq(Selling.sell_one(state, blade.uid, catalog, balance)[0], Selling.One.SOLD, "the artifact is sold")
	check_eq(Artifacts.base_count(state, &"arc_blade"), 2, "the journal still counts it")
	# Saved with the run.
	var copy := GameState.from_dict(_json_copy(state.to_dict()))
	check_eq(Artifacts.base_count(copy, &"arc_blade"), 2, "a save keeps the base counts")
	check_eq(Artifacts.effect_count(copy, &"mirage"), 1, "and the effect counts")
	check_eq(JSON.stringify(copy.to_dict()["journal"]), JSON.stringify(state.to_dict()["journal"]), "exactly")


func test_the_journal_panel_lists_bases_and_effects() -> void:
	var state: GameState = FIXTURES.gear_state(catalog, balance)
	Artifacts.note_found(state, state.roster[0].gear[WEAPON])
	var opened := _open_gear(state)
	var gear: OverlayPanel = opened[1]
	await _frames()
	var button: Button = gear.call("journal_button")
	check(button.visible and button.text == "JOURNAL", "the Gear screen has a JOURNAL button")
	button.pressed.emit()
	var journal: ArtifactJournal = gear.call("journal_panel")
	await _frames()
	check(journal.visible, "it opens the journal")
	check_eq(journal.bases_caption(), "1 of %d found" % catalog.gear.size(), "one base found")
	check_eq(journal.effects_caption(), "1 of %d discovered" % catalog.artifact_effects.size(), "one effect discovered")
	for def: GearDef in catalog.gear:
		check(journal.entry("Base_%s" % def.id) != null, "%s is listed" % def.id)
	check(journal.entry_text("Base_rivet_maul").contains("Found once"), "the maul is found once (%s)" % journal.entry_text("Base_rivet_maul").replace("\n", " | "))
	check(journal.entry_text("Base_arc_blade").contains("Not found yet"), "a base not found says so")
	var legacy := catalog.find_artifact_effect(Artifacts.LEGACY)
	var known := journal.entry_text("Effect_%s" % legacy.id)
	check(known.contains(legacy.display_name.to_upper()) and known.contains("+%d%% damage" % legacy.amount), "a found effect shows its name and sentence (%s)" % known.replace("\n", " | "))
	var unknown := journal.entry_text("Effect_aegis")
	check(unknown.contains("UNDISCOVERED") and not unknown.contains("AEGIS") and not unknown.contains("shield"), "an effect not found yet keeps its secret")
	# A second find updates the open journal; a sale leaves it alone.
	var second := _artifact(&"rivet_maul", 30, 2101, &"aegis")
	Artifacts.note_found(state, second)
	state.inventory.items.append(second)
	Events.state_changed.emit()
	await _frames()
	check(journal.entry_text("Base_rivet_maul").contains("Found 2 times"), "the count rises")
	check(journal.entry_text("Effect_aegis").contains("AEGIS") and journal.entry_text("Effect_aegis").contains("shield"), "and the new effect is revealed")
	Selling.sell_one(state, second.uid, catalog, balance)
	Events.state_changed.emit()
	await _frames()
	check(journal.entry_text("Base_rivet_maul").contains("Found 2 times"), "selling the piece does not take the entry away")
	journal.close()
	check(not journal.visible and gear.visible, "closing it returns to the Gear screen")
	_close(opened[0])


# --- Saves -----------------------------------------------------------------------------------------

func test_older_saves_gain_effects_and_a_journal() -> void:
	check(SaveMigrations.CURRENT >= 4, "effects and the journal are a save version")
	var state := _state(5)
	state.roster[0].gear[WEAPON] = _item(&"rivet_maul", ARTIFACT_TIER, 40, 9200)
	var relic := MythicRules.make_relic(catalog.mythic_roster.mythics[0].relics[0], 50, 9201, catalog, balance)
	state.inventory.items.append(relic)
	# A version 3 save: no journal, no effect or protected fields on any piece.
	var old := _json_copy(state.to_dict())
	old["version"] = 3
	old.erase("journal")
	for piece: Variant in _saved_pieces(old):
		(piece as Dictionary).erase("effect")
		(piece as Dictionary).erase("protected")
	var text_before := JSON.stringify(old)
	var data := SaveMigrations.migrate(old)
	check_eq(JSON.stringify(old), text_before, "migrating leaves the old dictionary alone")
	check_eq(int(data["version"]), SaveMigrations.CURRENT, "migrated to the current version")
	var artifacts := 0
	for piece: Variant in _saved_pieces(data):
		var dict: Dictionary = piece
		if bool(dict["special"]) and not bool(dict.get("relic", false)):
			artifacts += 1
			check_eq(str(dict.get("effect", "")), String(Artifacts.LEGACY), "an old artifact is given the legacy effect by name")
		else:
			check(not dict.has("effect"), "nothing else gains an effect (uid %d)" % int(dict["uid"]))
		check(not dict.has("protected"), "nothing is protected on its own")
	check_eq(artifacts, 3, "the two bag artifacts and the worn one")
	var journal: Dictionary = data["journal"]
	check_eq(int((journal["bases"] as Dictionary).get("arc_blade", 0)), 1, "the journal starts from the artifacts owned: Arc Blade")
	check_eq(int((journal["bases"] as Dictionary).get("rivet_maul", 0)), 1, "Rivet Maul")
	check_eq(int((journal["effects"] as Dictionary).get(String(Artifacts.LEGACY), 0)), 3, "all three with the legacy effect")
	check(not (journal["bases"] as Dictionary).has(str(relic.def_id)), "the relic is not a base's artifact")
	# The run plays as it did: an old artifact still gives its + damage.
	var after := GameState.from_dict(data)
	var before := GameState.from_dict(old)
	check_eq(after.gold, before.gold, "gold")
	check_eq(after.inventory.items.size(), before.inventory.items.size(), "the whole bag")
	check_eq(GearMath.totals(after.roster[0], balance, catalog).damage_pct, balance.artifact_damage_pct, "the worn old artifact still gives + %d%% damage" % balance.artifact_damage_pct)
	check_eq(Artifacts.effect_id(after.roster[0].gear[WEAPON]), Artifacts.LEGACY, "by name now")
	check(after.inventory.find(relic.uid) != null and after.inventory.find(relic.uid).relic, "the relic is still a relic")
	check_eq(JSON.stringify(SaveMigrations.migrate(data)), JSON.stringify(data), "migrating twice changes nothing")
	# The oldest fixture comes all the way up.
	var rich: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE_RICH))
	var migrated := SaveMigrations.migrate(rich)
	var rich_artifacts := 0
	for piece: Variant in _saved_pieces(migrated):
		if bool((piece as Dictionary)["special"]):
			rich_artifacts += 1
			check_eq(str((piece as Dictionary).get("effect", "")), String(Artifacts.LEGACY), "the version 1 save's artifacts get the legacy effect")
	check(rich_artifacts > 0, "the version 1 save has artifacts (%d)" % rich_artifacts)
	var seeded := 0
	for id: Variant in (migrated["journal"]["bases"] as Dictionary):
		seeded += int(migrated["journal"]["bases"][id])
	check_eq(seeded, rich_artifacts, "and its journal counts every one of them")


## Every saved piece of a save dictionary: the bag, then what each unit wears.
func _saved_pieces(data: Dictionary) -> Array:
	var out: Array = []
	for piece: Variant in data["gear"]:
		if piece is Dictionary:
			out.append(piece)
	for unit: Variant in data["roster"]:
		for piece: Variant in (unit as Dictionary)["gear"]:
			if piece is Dictionary:
				out.append(piece)
	return out


# --- Layouts ---------------------------------------------------------------------------------------

func _row_buttons(row: GearRow) -> Array[Button]:
	return [row.equip_button(), row.protect_button(), row.sell_button()]


func test_bag_rows_fit_the_desktop_and_phones() -> void:
	# Desktop: one line per piece, every action inside the list.
	var desk_state: GameState = FIXTURES.gear_state(catalog, balance)
	desk_state.inventory.items.append(_artifact(&"ward_ring", 30, 2001, &"aegis"))
	desk_state.inventory.items[0].protected = true
	var opened := _open_gear(desk_state)
	var gear: OverlayPanel = opened[1]
	await _frames(3)
	var list := (gear.call("bag_scroll") as Control).get_global_rect().grow(SLACK)
	for row: GearRow in [gear.call("row_for", 101), gear.call("row_for", 2001)]:
		var buttons := _row_buttons(row)
		for button: Button in buttons:
			var rect := button.get_global_rect()
			check(rect.position.x >= list.position.x and rect.end.x <= list.end.x, "desktop: %s of row %d inside the list (%s in %s)" % [button.name, row.uid, rect, list])
			check(absf(rect.get_center().y - buttons[0].get_global_rect().get_center().y) <= 2.0, "desktop: %s sits on the row's one line" % button.name)
		for i: int in buttons.size():
			for j: int in range(i + 1, buttons.size()):
				check(not buttons[i].get_global_rect().grow(-SLACK).intersects(buttons[j].get_global_rect().grow(-SLACK)), "desktop: %s and %s do not overlap" % [buttons[i].name, buttons[j].name])
		check(row.get_global_rect().end.x <= list.end.x + SLACK, "desktop: row %d does not run past the list" % row.uid)
	check(not (gear.call("row_for", 2001) as GearRow).effect_text().is_empty(), "desktop: the artifact row shows its effect")
	var frame := gear.frame().get_global_rect().grow(SLACK)
	check(frame.encloses((gear.call("journal_button") as Control).get_global_rect()), "desktop: JOURNAL inside the frame")
	_close(opened[0])
	# Phones: PROTECT and SELL in words on their own line, thumb-sized, inside the screen.
	for css: Vector2 in PHONES:
		Layout.simulate(css, true)
		var state: GameState = FIXTURES.gear_state(catalog, balance)
		state.inventory.items.append(_artifact(&"ward_ring", 30, 2001, &"aegis"))
		state.inventory.items[0].protected = true
		var phone := _open_gear(state)
		var panel: OverlayPanel = phone[1]
		await _frames(3)
		var where := "%dx%d" % [int(css.x), int(css.y)]
		var safe := Layout.safe_rect().grow(SLACK)
		var side := Layout.touch_min()
		for row: GearRow in [panel.call("row_for", 101), panel.call("row_for", 2001)]:
			var buttons := _row_buttons(row)
			for button: Button in buttons:
				var rect := button.get_global_rect()
				check(rect.position.x >= safe.position.x and rect.end.x <= safe.end.x, "%s: %s of row %d inside the screen (%s in %s)" % [where, button.name, row.uid, rect, safe])
				check(rect.size.y >= side - SLACK and rect.size.x >= side - SLACK, "%s: %s is thumb-sized (%s, needs %d)" % [where, button.name, rect.size, side])
			for i: int in buttons.size():
				for j: int in range(i + 1, buttons.size()):
					check(not buttons[i].get_global_rect().grow(-SLACK).intersects(buttons[j].get_global_rect().grow(-SLACK)), "%s: %s and %s do not overlap" % [where, buttons[i].name, buttons[j].name])
			check(row.protect_button().get_global_rect().position.y >= row.equip_button().get_global_rect().end.y - SLACK, "%s: PROTECT sits under the piece, on its own line" % where)
			check(row.sell_button().text.begins_with("SELL") and row.sell_button().text.contains("+"), "%s: SELL shows the price (%s)" % [where, row.sell_button().text])
			check(row.get_global_rect().end.x <= safe.end.x and row.get_global_rect().position.x >= safe.position.x, "%s: row %d inside the screen" % [where, row.uid])
		check_eq((panel.call("row_for", 101) as GearRow).protect_button().text, GearRow.PROTECTED_TEXT, "%s: a protected piece says PROTECTED on its toggle" % where)
		check_eq((panel.call("row_for", 2001) as GearRow).protect_button().text, GearRow.PROTECT_TEXT, "%s: an unprotected one says PROTECT" % where)
		# The one-piece dialog and the journal fit the phone.
		(panel.call("row_for", 101) as GearRow).sell_button().pressed.emit()
		await _frames()
		var confirm: SellConfirm = panel.call("confirm_panel")
		check(confirm.visible, "%s: the protected sale asks" % where)
		for button: Button in [confirm.cancel_button(), confirm.confirm_button()]:
			check(safe.encloses(button.get_global_rect()), "%s: %s fits on screen (%s in %s)" % [where, button.text, button.get_global_rect(), safe])
		confirm.close()
		Artifacts.note_found(state, state.roster[0].gear[WEAPON])
		(panel.call("journal_button") as Button).pressed.emit()
		await _frames(3)
		var journal: ArtifactJournal = panel.call("journal_panel")
		check(journal.visible and safe.encloses(journal.frame().get_global_rect()), "%s: the journal fits the screen" % where)
		for node_name: String in ["Base_rivet_maul", "Effect_overcharge"]:
			var entry := journal.entry(node_name)
			check(entry != null and entry.get_global_rect().position.x >= safe.position.x and entry.get_global_rect().end.x <= safe.end.x,
				"%s: %s inside the screen sideways" % [where, node_name])
		check(safe.encloses(journal.close_button().get_global_rect()), "%s: the journal's close button is on screen" % where)
		journal.close()
		_close(phone[0])
