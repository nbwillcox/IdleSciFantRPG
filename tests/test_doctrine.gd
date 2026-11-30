extends "res://tests/test_case.gd"
## Ascension in plain numbers, once, and the permanent choice (ARCHITECTURE.md section 8): the
## plan a confirmation shows is the plan that is applied, figure for figure; one confirmation
## ascends at most once, and not at all when the run changed since it was drawn; a save may
## choose one doctrine, once, for good, and it reaches every active unit in battle.
##
## Tests that wait for a frame are coroutines (the runner awaits them).

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const FIXTURE_RICH: String = "res://tests/fixtures/save_v1_rich.json"
const ARTIFACT_TIER: int = 6
const PHONES: Array[Vector2] = [Vector2(360, 640), Vector2(390, 844), Vector2(844, 390)]
const SLACK: float = 1.0
const WEAPON: int = DefEnums.GearSlot.WEAPON
const ARMOR: int = DefEnums.GearSlot.ARMOR
const ACCESSORY: int = DefEnums.GearSlot.ACCESSORY

var _saved_state: GameState
var _saved_loop: StageLoop
var _saved_intro: bool = true


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for _i: int in count:
		await _tree().process_frame


func _item(gear_id: StringName, tier: int, item_level: int, uid: int) -> GearItem:
	var rng := RandomNumberGenerator.new()
	rng.seed = uid
	return LootRoller.make_item(catalog.find_gear(gear_id), catalog.rarity(tier), item_level, uid, rng, balance)


## A run ready to ascend at `ascensions`: every unit at the ascension level with ordinary worn
## gear; unit 0 wears an artifact and a protected coat; the bag holds an artifact, a protected
## artifact, a junk piece, a protected junk piece, a useful piece, and a mythic relic.
func _ready_state(ascensions: int) -> GameState:
	var state := make_state(first_ids(balance.party_size + 1), balance.ascension_min_level, 60, 909)
	state.ascension.count = ascensions
	state.best_stage = 80
	state.run_start_stage = 1
	state.run_best_stage = 80
	state.gold = 5000
	state.shards = 4
	state.roster[1].level = balance.ascension_min_level + 3
	state.upgrades[catalog.upgrades[0].id] = 7
	state.perks[catalog.perks[0].id] = 2
	var uid := 100
	for unit: Unit in state.roster:
		unit.gear[WEAPON] = _item(&"arc_blade", 4, 300, uid)
		unit.gear[ARMOR] = _item(&"plated_coat", 4, 300, uid + 1)
		unit.gear[ACCESSORY] = _item(&"ember_sigil", 4, 300, uid + 2)
		uid += 3
	state.roster[0].gear[WEAPON] = _item(&"rivet_maul", ARTIFACT_TIER, 300, 200)
	state.roster[0].gear[ARMOR].protected = true
	state.inventory.items.append(_item(&"arc_blade", ARTIFACT_TIER, 5, 201))
	var guarded := _item(&"ember_sigil", ARTIFACT_TIER, 5, 202)
	guarded.protected = true
	state.inventory.items.append(guarded)
	state.inventory.items.append(_item(&"arc_blade", 1, 5, 203))
	var kept_junk := _item(&"plated_coat", 1, 5, 204)
	kept_junk.protected = true
	state.inventory.items.append(kept_junk)
	state.inventory.items.append(_item(&"arc_blade", 5, 900, 205))
	state.inventory.items.append(MythicRules.make_relic(catalog.mythic_roster.mythics[0].relics[0], 50, 206, catalog, balance))
	return state


func _json(state: GameState) -> String:
	return JSON.stringify(state.to_dict())


func _worn_uids(state: GameState) -> Array[int]:
	var out: Array[int] = []
	for unit: Unit in state.roster:
		for item: GearItem in unit.gear:
			if item != null:
				out.append(item.uid)
	out.sort()
	return out


func _bag_uids(state: GameState) -> Array[int]:
	var out: Array[int] = []
	for item: GearItem in state.inventory.items:
		out.append(item.uid)
	out.sort()
	return out


func _sorted(values: PackedInt32Array) -> Array[int]:
	var out: Array[int] = []
	out.assign(values)
	out.sort()
	return out


func _open(state: GameState) -> Control:
	_saved_intro = Game.intro_seen
	Game.intro_seen = true
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	var intro := view.get_node("Overlays/Intro") as OverlayPanel
	if intro.visible:
		intro.close()
	Game.stop()
	_saved_state = Game.state
	_saved_loop = Game.loop
	Game.state = state
	Game.loop = StageLoop.new(balance, catalog, state)
	Events.state_changed.emit()
	return view


func _close(view: Control) -> void:
	Game.stop()
	Game.paused = false
	Game.state = _saved_state
	Game.loop = _saved_loop
	Game.intro_seen = _saved_intro
	view.get_parent().remove_child(view)
	view.free()
	UiNav.reset()
	Layout.reset()


# --- The plan is what happens ------------------------------------------------------------------------

func test_the_plan_states_the_reset_and_apply_does_exactly_that() -> void:
	for ascensions: int in [balance.keep_artifacts_ascensions - 2, balance.keep_artifacts_ascensions, balance.keep_artifacts_ascensions + 3]:
		var state := _ready_state(ascensions)
		var where := "at %d ascensions" % ascensions
		var before := _json(state)
		var plan := AscensionRules.plan(state, balance, catalog)
		check_eq(_json(state), before, "%s: planning changes nothing" % where)
		check(plan.allowed, "%s: the run may ascend" % where)
		# Counted here by hand, from the state, for the plan to be held to.
		var keeping := ascensions >= balance.keep_artifacts_ascensions
		var levels := 0
		for unit: Unit in state.roster:
			levels += unit.level - plan.start_level
		var worn_total := _worn_uids(state).size()
		check_eq(plan.from_count, ascensions, "%s: from" % where)
		check_eq(plan.to_count, ascensions + 1, "%s: to" % where)
		check_eq(plan.shards, RiftPerks.shards_for_ascending(state, balance), "%s: the shards are the rule's" % where)
		check_eq(plan.shards_after, state.shards + plan.shards, "%s: shards on hand afterwards" % where)
		check_eq(plan.units, state.roster.size(), "%s: every unit is counted" % where)
		check_eq(plan.levels_lost, levels, "%s: levels lost in all" % where)
		check_eq(plan.highest_level, balance.ascension_min_level + 3, "%s: the highest level" % where)
		check_eq(plan.stage_from, 60, "%s: the stage now" % where)
		check_eq(plan.keeps_artifacts, keeping, "%s: the artifact rule" % where)
		check_eq(plan.worn_kept.size(), 1 if keeping else 0, "%s: worn pieces that stay" % where)
		check_eq(plan.worn_lost.size(), worn_total - plan.worn_kept.size(), "%s: worn pieces lost" % where)
		check_eq(_sorted(plan.bag_kept), [206] as Array[int], "%s: the relic stays in the bag" % where)
		if keeping:
			check_eq(_sorted(plan.bag_sold), [201, 202, 203, 204] as Array[int], "%s: the bag's artifacts and junk are sold, protected or not" % where)
			check_eq(_sorted(plan.bag_lost), [205] as Array[int], "%s: the useful piece is reset" % where)
			check_eq(plan.artifacts_lost, 0, "%s: no artifact is lost for nothing" % where)
			check_eq(plan.artifacts_sold, 2, "%s: two artifacts are sold" % where)
			check_eq(plan.protected_sold, 2, "%s: two protected pieces are sold" % where)
			check_eq(plan.protected_lost, 1, "%s: the protected worn coat is lost" % where)
			check(plan.sale_gold > 0, "%s: the sale pays" % where)
		else:
			check(plan.bag_sold.is_empty() and plan.sale_gold == 0, "%s: nothing is sold before artifact keeping" % where)
			check_eq(_sorted(plan.bag_lost), [201, 202, 203, 204, 205] as Array[int], "%s: the whole bag is reset" % where)
			check_eq(plan.artifacts_lost, 3, "%s: three artifacts are lost (one worn, two in the bag)" % where)
			check_eq(plan.protected_lost, 3, "%s: three protected pieces are lost" % where)
		check_eq(plan.gold_kept, 5000, "%s: gold kept" % where)
		check_eq(plan.gold_after, 5000 + plan.sale_gold, "%s: gold afterwards" % where)
		check_eq(plan.upgrade_levels, 7, "%s: upgrade levels kept" % where)
		check_eq(plan.perk_ranks, 2, "%s: perk ranks kept" % where)
		# Now it happens, through the same plan, and the run is exactly what the plan said.
		var roster_before := state.roster.size()
		var envs_before := state.unlocked_envs.size()
		check_eq(AscensionRules.ascend(state, balance, catalog), plan.shards, "%s: ascending pays the planned shards" % where)
		check_eq(state.ascension.count, plan.to_count, "%s: the count" % where)
		check_eq(state.shards, plan.shards_after, "%s: the shards" % where)
		check_eq(state.gold, plan.gold_after, "%s: the gold" % where)
		check_eq(state.stage.stage, plan.start_stage, "%s: the stage" % where)
		for unit: Unit in state.roster:
			check(unit.level == plan.start_level and unit.xp == 0, "%s: every unit restarts at level %d" % [where, plan.start_level])
		check_eq(_worn_uids(state), _sorted(plan.worn_kept), "%s: exactly the planned worn pieces stay" % where)
		check_eq(_bag_uids(state), _sorted(plan.bag_kept), "%s: exactly the planned bag pieces stay" % where)
		check(state.roster.size() == roster_before and state.unlocked_envs.size() == envs_before, "%s: the roster and environments stay" % where)
		check(state.upgrades[catalog.upgrades[0].id] == 7 and state.perks[catalog.perks[0].id] == 2, "%s: upgrades and perks stay" % where)
	# A run that may not ascend: the plan says so and nothing happens.
	var early := _ready_state(2)
	for unit: Unit in early.roster:
		unit.level = balance.ascension_min_level - 1
	var text := _json(early)
	check(not AscensionRules.plan(early, balance, catalog).allowed, "below the level, the plan is not allowed")
	check_eq(AscensionRules.ascend(early, balance, catalog), -1, "and ascending is refused")
	check_eq(_json(early), text, "changing nothing")


func test_a_signature_tells_whether_the_run_changed() -> void:
	var state := _ready_state(balance.keep_artifacts_ascensions)
	var first := AscensionRules.plan(state, balance, catalog).signature()
	check_eq(AscensionRules.plan(state, balance, catalog).signature(), first, "the same run gives the same signature")
	state.gold += 123456
	check_eq(AscensionRules.plan(state, balance, catalog).signature(), first, "gold from kills does not change what the ascension does")
	state.inventory.items.append(_item(&"arc_blade", 1, 5, 300))
	var with_piece := AscensionRules.plan(state, balance, catalog).signature()
	check(with_piece != first, "a new bag piece does")
	state.stage.stage += 1
	check(AscensionRules.plan(state, balance, catalog).signature() != with_piece, "so does a stage won")
	var other := _ready_state(balance.keep_artifacts_ascensions)
	other.roster[0].level += 1
	check(AscensionRules.plan(other, balance, catalog).signature() != first, "and a level gained")


func test_one_confirmation_ascends_at_most_once() -> void:
	var state := _ready_state(3)
	var keep_state := Game.state
	var keep_loop := Game.loop
	Game.stop()
	Game.state = state
	Game.loop = StageLoop.new(balance, catalog, state)
	var events: Array[int] = [0]
	var listen := func(ev: Dictionary) -> void:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.ASCEND:
			events[0] += 1
	Events.sim_event.connect(listen)
	var plan := Game.ascension_plan()
	var signature := plan.signature()
	check(Game.ascend(signature), "the confirmed plan ascends")
	check_eq(state.ascension.count, 4, "once")
	var after := _json(state)
	check(not Game.ascend(signature), "the same confirmation again does nothing")
	check_eq(_json(state), after, "and changes nothing")
	# Even when the run is ready again, the old confirmation is spent: it described another run.
	for unit: Unit in state.roster:
		unit.level = balance.ascension_min_level
	var ready_again := _json(state)
	check(AscensionRules.can_ascend(state, balance), "the run is ready to ascend again")
	check(not Game.ascend(signature), "the spent confirmation still does nothing")
	check_eq(_json(state), ready_again, "and the run is untouched")
	check_eq(events[0], 1, "one ascension was reported")
	check_eq(state.shards, plan.shards_after, "the shards were paid once")
	# A confirmation for a run that changed is refused; a fresh one works.
	var stale := Game.ascension_plan().signature()
	state.inventory.items.append(_item(&"arc_blade", 1, 5, 400))
	check(not Game.ascend(stale), "a plan drawn before loot landed is refused")
	check_eq(state.ascension.count, 4, "nothing happened")
	check(Game.ascend(Game.ascension_plan().signature()), "the new figures, confirmed, ascend")
	check_eq(state.ascension.count, 5, "exactly once more")
	check_eq(events[0], 2, "two ascensions in all")
	# With nothing to compare (dev tools), the current plan is applied; never below the level.
	check(not Game.ascend(), "a run below the level never ascends")
	Events.sim_event.disconnect(listen)
	Game.state = keep_state
	Game.loop = keep_loop


func test_the_confirmation_shows_the_plan_in_numbers_and_checks_it_again() -> void:
	var state := _ready_state(balance.keep_artifacts_ascensions)
	var view := _open(state)
	var panel := view.get_node("Overlays/Ascension") as OverlayPanel
	panel.open()
	await _frames()
	(panel.call(&"ascend_button") as Button).pressed.emit()
	var confirm := panel.call(&"confirm_panel") as AscendConfirm
	await _frames()
	check(confirm.visible, "Ascend opens the confirmation")
	var plan := Game.ascension_plan()
	check_eq(confirm.shown_signature(), plan.signature(), "it is drawn from the run's plan")
	var gains := "\n".join(AscendConfirm.gain_lines(plan))
	var losses := "\n".join(AscendConfirm.loss_lines(plan))
	var keeps := AscendConfirm.keep_line(plan)
	check(gains.contains("+%s Rift Shards" % UiFormat.short_text(plan.shards)), "the shards (%s)" % gains.replace("\n", " | "))
	check(gains.contains("%s  to  %s" % [UiFormat.short_text(state.shards), UiFormat.short_text(plan.shards_after)]), "shards on hand, before and after")
	check(gains.contains("selling %d bag pieces first" % plan.bag_sold.size()) and gains.contains(UiFormat.short_text(plan.sale_gold)), "the sale and its gold")
	check(losses.contains("%d units restart at level %d" % [plan.units, plan.start_level]), "units and the level they restart at (%s)" % losses.replace("\n", " | "))
	check(losses.contains("%s levels lost in all" % UiFormat.int_text(plan.levels_lost)), "levels lost, as a number")
	check(losses.contains("%d worn pieces and %d bag piece" % [plan.worn_lost.size(), plan.bag_lost.size()]), "pieces lost, as numbers")
	check(losses.contains("from stage 60 back to stage %d" % plan.start_stage), "the stage, from and to")
	check(losses.contains("Protection does not survive an ascension: 1 protected piece is lost too."), "a protected piece that is lost is called out")
	check(losses.contains("2 protected bag pieces are sold with the rest."), "and the protected pieces that are sold")
	check(keeps.contains("Roster: %d units" % plan.units) and keeps.contains("Gold: %s" % UiFormat.short_text(plan.gold_kept))
		and keeps.contains("Upgrade levels: 7") and keeps.contains("Rift Perk ranks: 2"), "what stays, with its figures (%s)" % keeps)
	check(keeps.contains("Worn pieces that stay: 1") and keeps.contains("Bag relics: 1"), "the worn artifact and the relic stay")
	var shown := PackedStringArray()
	for box_name: StringName in [&"_gains", &"_resets"]:
		for child: Node in (confirm.get(box_name) as VBoxContainer).get_children():
			if (child as Label).visible:
				shown.append((child as Label).text)
	shown.append((confirm.get(&"_keeps") as Label).text)
	for line: String in AscendConfirm.gain_lines(plan) + AscendConfirm.loss_lines(plan) + ([keeps] as Array[String]):
		check(shown.has(line), "the dialog shows: %s" % line)
	# The run changes behind the dialog (no refresh reaches it): Confirm does nothing and says so.
	var listening := Events.state_changed.is_connected(confirm._on_state_changed)
	if listening:
		Events.state_changed.disconnect(confirm._on_state_changed)
	state.inventory.items.append(_item(&"arc_blade", 1, 5, 500))
	confirm.confirm_button().pressed.emit()
	check_eq(state.ascension.count, balance.keep_artifacts_ascensions, "a run that changed is not ascended on the old figures")
	check(confirm.visible and (confirm.get(&"_changed") as Control).visible, "the dialog stays and says the run changed")
	check_eq(confirm.shown_signature(), Game.ascension_plan().signature(), "with the new figures on screen")
	check(not confirm.confirm_button().disabled, "ready to be confirmed again")
	if listening:
		Events.state_changed.connect(confirm._on_state_changed)
	# Confirming the new figures ascends, once, however often it is pressed.
	var expected := Game.ascension_plan()
	confirm.confirm_button().pressed.emit()
	confirm.confirm_button().pressed.emit()
	confirm.call("_on_confirm")
	check_eq(state.ascension.count, balance.keep_artifacts_ascensions + 1, "exactly one ascension")
	check_eq(state.shards, expected.shards_after, "paid once")
	check_eq(state.gold, expected.gold_after, "the sale credited once")
	check(not confirm.visible, "and the dialog closes")
	_close(view)


# --- Doctrines -----------------------------------------------------------------------------------------

func test_doctrines_are_data_and_one_is_chosen_once_for_good() -> void:
	check_eq(catalog.doctrines.size(), 3, "three doctrines")
	check_eq(balance.doctrine_unlock_ascensions, 1, "open from the first ascension")
	check(catalog.validate().is_empty(), "the catalog is valid (%s)" % ", ".join(catalog.validate()))
	var ids: Dictionary[StringName, bool] = {}
	for def: DoctrineDef in catalog.doctrines:
		check(not ids.has(def.id) and not def.display_name.is_empty() and not def.motto.is_empty(), "%s has an id, a name, and a motto" % def.id)
		ids[def.id] = true
		check(not Doctrines.effect_lines(def).is_empty() and not Doctrines.notes(def, balance).is_empty(), "%s says what it does and how" % def.id)
		check(FileAccess.file_exists("res://data/doctrines/%s.tres" % def.id), "%s is a data file" % def.id)
		for effect: ArtifactEffectDef in def.effects:
			check(catalog.find_artifact_effect(effect.id) == null, "%s: its effects are its own, never rolled on gear" % def.id)
	# A doctrine may not carry a reward effect (those count artifacts worn by the squad).
	var broken := catalog.duplicate() as Catalog
	var copies: Array[DoctrineDef] = []
	for def: DoctrineDef in catalog.doctrines:
		copies.append(def.duplicate(true) as DoctrineDef)
	broken.doctrines = copies
	var reward := ArtifactEffectDef.new()
	reward.id = &"greed"
	reward.display_name = "Greed"
	reward.kind = ArtifactEffectDef.Kind.GOLD_PCT
	reward.amount = 10
	copies[0].effects = [reward] as Array[ArtifactEffectDef]
	check(not broken.validate().is_empty(), "a doctrine with a gold effect is refused")
	# Locked before its ascension; then one choice, once.
	var state := make_state(first_ids(2), 10, 1, 31)
	check(not Doctrines.is_unlocked(state, balance), "locked before the first ascension")
	check(not Doctrines.can_choose(state, &"precision", catalog, balance) and not Doctrines.choose(state, &"precision", catalog, balance), "nothing can be chosen yet")
	check_eq(state.doctrine, &"", "nothing was")
	state.ascension.count = balance.doctrine_unlock_ascensions
	check(not Doctrines.choose(state, &"no_such_doctrine", catalog, balance), "an unknown doctrine is refused")
	check(Doctrines.choose(state, &"attrition", catalog, balance), "at the unlock a doctrine can be chosen")
	check_eq(Doctrines.chosen(state, catalog), catalog.find_doctrine(&"attrition"), "and it is the save's doctrine")
	check(not Doctrines.choose(state, &"precision", catalog, balance) and not Doctrines.choose(state, &"attrition", catalog, balance), "never a second time")
	check_eq(state.doctrine, &"attrition", "the first choice stands")
	# Permanent: through ascensions and saves.
	for unit: Unit in state.roster:
		unit.level = balance.ascension_min_level
	check(AscensionRules.ascend(state, balance, catalog) >= 0, "the run ascends")
	check_eq(state.doctrine, &"attrition", "the doctrine survives an ascension")
	var parsed: Variant = JSON.parse_string(JSON.stringify(state.to_dict()))
	check_eq(GameState.from_dict(parsed).doctrine, &"attrition", "and a save")
	# Through Game: saved at once, refused when not allowed.
	var keep_state := Game.state
	var fresh := make_state(first_ids(2), 10, 1, 32)
	Game.state = fresh
	check(not Game.choose_doctrine(&"bastion"), "Game refuses before the unlock")
	fresh.ascension.count = 1
	check(Game.choose_doctrine(&"bastion") and fresh.doctrine == &"bastion", "and chooses at it")
	check(not Game.choose_doctrine(&"precision") and fresh.doctrine == &"bastion", "once")
	Game.state = keep_state


func test_a_doctrine_reaches_every_active_unit_in_battle() -> void:
	var precision := catalog.find_doctrine(&"precision")
	var bastion := catalog.find_doctrine(&"bastion")
	var attrition := catalog.find_doctrine(&"attrition")
	var plain := make_state(first_ids(balance.party_size + 1), 20, 3, 41)
	var loop := StageLoop.new(balance, catalog, plain)
	for c: Combatant in loop.battle.combatants:
		if c.side == DefEnums.Side.PARTY:
			check(c.crit_pct == 0 and c.triggers.is_empty(), "no doctrine: unit %d has no critical chance and no trigger" % c.id)
	for def: DoctrineDef in [precision, bastion, attrition]:
		var state := make_state(first_ids(balance.party_size + 1), 20, 3, 41)
		state.ascension.count = 1
		state.doctrine = def.id
		var with := StageLoop.new(balance, catalog, state)
		var base_state := make_state(first_ids(balance.party_size + 1), 20, 3, 41)
		base_state.ascension.count = 1
		var base := StageLoop.new(balance, catalog, base_state)
		var fighters := 0
		for index: int in with.battle.combatants.size():
			var c := with.battle.combatants[index]
			var plain_c := base.battle.combatants[index]
			if c.side != DefEnums.Side.PARTY:
				continue
			fighters += 1
			match def.id:
				&"precision":
					check_eq(c.crit_pct, def.effects[0].amount, "Precision: unit %d has its critical chance" % c.id)
					check(c.triggers.size() == 1 and c.triggers[0].does == TriggerDef.Does.CHAIN, "Precision: and its chain")
				&"bastion":
					check(c.shield > 0 and c.shield == IntMath.apply_pct(c.max_hp, def.effects[0].amount), "Bastion: unit %d starts behind its shield" % c.id)
					check(c.max_hp > plain_c.max_hp, "Bastion: with more max HP (%d over %d)" % [c.max_hp, plain_c.max_hp])
				&"attrition":
					check(c.triggers.size() == 1 and c.triggers[0].does == TriggerDef.Does.BLEED and c.triggers[0].when == TriggerDef.When.HIT, "Attrition: unit %d's hits apply Bleed" % c.id)
			check_eq(c.power, plain_c.power, "%s leaves unit %d's power alone" % [def.id, c.id])
		check_eq(fighters, balance.party_size, "%s reaches the whole active squad" % def.id)
	# It stacks with artifacts: a Keen Edge wearer under Precision has both chances.
	var state := make_state(first_ids(1), 20, 3, 42)
	state.ascension.count = 1
	state.doctrine = &"precision"
	var keen := _item(&"arc_blade", ARTIFACT_TIER, 20, 600)
	keen.effect = &"keen_edge"
	state.roster[0].gear[WEAPON] = keen
	var both := StageLoop.new(balance, catalog, state)
	check_eq(both.battle.combatants[0].crit_pct, precision.effects[0].amount + catalog.find_artifact_effect(&"keen_edge").amount, "doctrine and artifact critical chance add up")
	# In play: Attrition makes real fights bleed; no doctrine never does.
	var bleeds := 0
	var run_state := make_state(first_ids(balance.party_size), 30, 10, 43)
	run_state.ascension.count = 1
	run_state.doctrine = &"attrition"
	var run := StageLoop.new(balance, catalog, run_state)
	for _n: int in 3000:
		run.tick()
		for ev: Dictionary in run.outbox:
			bleeds += int(ev[BattleEvent.KEY_KIND] == BattleEvent.BLEED)
		run.outbox.clear()
	check(bleeds > 0, "an Attrition squad's hits make enemies bleed (%d)" % bleeds)


func test_older_saves_have_no_doctrine_and_may_choose() -> void:
	check(SaveMigrations.CURRENT >= 5, "the doctrine is a save version")
	var state := _ready_state(3)
	var old: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	old["version"] = 4
	old.erase("doctrine")
	var text := JSON.stringify(old)
	var data := SaveMigrations.migrate(old)
	check_eq(JSON.stringify(old), text, "migrating leaves the old dictionary alone")
	check_eq(int(data["version"]), SaveMigrations.CURRENT, "migrated to the current version")
	check_eq(str(data["doctrine"]), "", "an older run has chosen nothing")
	var loaded := GameState.from_dict(data)
	check_eq(loaded.doctrine, &"", "and loads with none")
	check(Doctrines.can_choose(loaded, &"precision", catalog, balance), "a run that has ascended may choose now")
	check_eq(loaded.gold, state.gold, "nothing else moved")
	check_eq(JSON.stringify(SaveMigrations.migrate(data)), JSON.stringify(data), "migrating twice changes nothing")
	var rich: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE_RICH))
	var rich_state := GameState.from_dict(SaveMigrations.migrate(rich))
	check(rich_state.doctrine == &"" and Doctrines.is_unlocked(rich_state, balance), "the version 1 save comes up with the choice open")


# --- The screens ---------------------------------------------------------------------------------------

func test_the_chamber_opens_the_doctrine_choice() -> void:
	var state := make_state(first_ids(balance.party_size), 20, 12, 51)
	var view := _open(state)
	var panel := view.get_node("Overlays/Ascension") as OverlayPanel
	panel.open()
	await _frames()
	var button := panel.call(&"doctrine_button") as Button
	check(button.visible and button.text == "DOCTRINE: ASCENSION 1", "before the first ascension the button names its unlock (%s)" % button.text)
	button.pressed.emit()
	var dialog := panel.call(&"doctrine_panel") as DoctrinePanel
	await _frames()
	check(dialog.visible, "it still opens, to be read")
	check(dialog.notice_text().contains("Doctrines open at Ascension 1"), "and says when it opens")
	check(dialog.pick_button(&"precision").disabled and not dialog.confirm_button().visible, "nothing can be picked")
	for def: DoctrineDef in catalog.doctrines:
		var words := dialog.card_text(def.id)
		for line: String in Doctrines.effect_lines(def):
			check(words.contains(line), "%s's card says: %s" % [def.id, line])
		for note: String in Doctrines.notes(def, balance):
			check(words.contains(note), "%s's card explains: %s" % [def.id, note])
	dialog.close()
	# Unlocked: select, then choose for good.
	state.ascension.count = 1
	Events.state_changed.emit()
	await _frames()
	check_eq(button.text, "DOCTRINE: CHOOSE ONE", "at the unlock the button offers the choice")
	button.pressed.emit()
	await _frames()
	check(dialog.notice_text().contains("can never be changed"), "the dialog says it is permanent")
	check_eq(UiNav.default_focus(dialog), dialog.cancel_button(), "keys start on Cancel")
	check(dialog.confirm_button().visible and dialog.confirm_button().disabled, "nothing to confirm until one is selected")
	dialog.pick_button(&"precision").pressed.emit()
	check_eq(dialog.selected(), &"precision", "a card is selected")
	check_eq(dialog.confirm_button().text, "CHOOSE PRECISION FOR GOOD", "and the button names it")
	dialog.pick_button(&"bastion").pressed.emit()
	check_eq(dialog.confirm_button().text, "CHOOSE BASTION FOR GOOD", "another can be selected instead")
	check_eq(state.doctrine, &"", "selecting chooses nothing")
	dialog.cancel_button().pressed.emit()
	check(not dialog.visible and state.doctrine == &"", "Cancel changes nothing")
	button.pressed.emit()
	await _frames()
	check_eq(dialog.selected(), &"", "reopened, nothing is selected")
	dialog.pick_button(&"precision").pressed.emit()
	dialog.confirm_button().pressed.emit()
	dialog.confirm_button().pressed.emit()
	dialog.call("_on_confirm")
	check_eq(state.doctrine, &"precision", "the choice is made")
	check(not dialog.visible and panel.visible, "and the dialog closes back to the chamber")
	await _frames()
	check_eq(button.text, "DOCTRINE: PRECISION", "the chamber names the doctrine")
	# Chosen: it can be read, never changed.
	button.pressed.emit()
	await _frames()
	check(dialog.pick_button(&"precision").text == "YOUR DOCTRINE" and dialog.pick_button(&"bastion").text == "NOT CHOSEN", "the cards say which is yours")
	check(dialog.pick_button(&"bastion").disabled and not dialog.confirm_button().visible, "and nothing can be chosen any more")
	check(dialog.notice_text().contains("Precision") and dialog.notice_text().contains("cannot be changed"), "the notice says so")
	dialog.pick_button(&"bastion").pressed.emit()
	dialog.call("_on_confirm")
	check_eq(state.doctrine, &"precision", "pressing anyway changes nothing")
	dialog.close()
	# The confirmation of an ascension lists the doctrine among what stays.
	for unit: Unit in state.roster:
		unit.level = balance.ascension_min_level
	check(AscendConfirm.keep_line(Game.ascension_plan()).contains("Doctrine: Precision"), "an ascension keeps the doctrine, and says so")
	panel.close()
	_close(view)


func test_the_doctrine_screens_fit_phones() -> void:
	for css: Vector2 in PHONES:
		Layout.simulate(css, true)
		var state := _ready_state(balance.keep_artifacts_ascensions)
		var view := _open(state)
		var where := "%dx%d" % [int(css.x), int(css.y)]
		var panel := view.get_node("Overlays/Ascension") as OverlayPanel
		panel.open()
		await _frames()
		var safe := Layout.safe_rect().grow(SLACK)
		var side := Layout.touch_min()
		var button := panel.call(&"doctrine_button") as Button
		var rect := button.get_global_rect()
		check(rect.position.x >= safe.position.x and rect.end.x <= safe.end.x, "%s: the Doctrine button is inside the screen sideways (%s in %s)" % [where, rect, safe])
		check(rect.size.y >= side - SLACK, "%s: and thumb-sized (%d, needs %d)" % [where, rect.size.y, side])
		button.pressed.emit()
		var dialog := panel.call(&"doctrine_panel") as DoctrinePanel
		await _frames()
		check(dialog.visible and safe.encloses(dialog.frame().get_global_rect()), "%s: the doctrine dialog fits the screen" % where)
		for control: Button in [dialog.cancel_button(), dialog.confirm_button()]:
			check(safe.encloses(control.get_global_rect()), "%s: %s is on screen (%s in %s)" % [where, control.name, control.get_global_rect(), safe])
			check(control.get_global_rect().size.y >= side - SLACK, "%s: %s is thumb-sized" % [where, control.name])
		for def: DoctrineDef in catalog.doctrines:
			var card_rect := dialog.card(def.id).get_global_rect()
			check(card_rect.position.x >= safe.position.x and card_rect.end.x <= safe.end.x, "%s: %s's card is inside the screen sideways" % [where, def.id])
			check(dialog.pick_button(def.id).get_global_rect().size.y >= side - SLACK, "%s: its SELECT is thumb-sized" % where)
		dialog.close()
		# The ascension confirmation, with its longer lines, still fits.
		(panel.call(&"ascend_button") as Button).pressed.emit()
		var confirm := panel.call(&"confirm_panel") as AscendConfirm
		await _frames()
		check(confirm.visible and safe.encloses(confirm.frame().get_global_rect()), "%s: the ascension confirmation fits the screen" % where)
		for line: Node in (confirm.get(&"_resets") as VBoxContainer).get_children():
			var line_rect := (line as Control).get_global_rect()
			if (line as Control).visible:
				check(line_rect.position.x >= safe.position.x and line_rect.end.x <= safe.end.x, "%s: a reset line stays inside the screen sideways" % where)
		confirm.close()
		panel.close()
		_close(view)
