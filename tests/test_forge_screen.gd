extends "res://tests/test_case.gd"
## The Forge on screen (ARCHITECTURE.md section 21, change 87): opened from the Gear screen or
## by its key; a piece opens in place with what each action would make of it and its price; one
## press applies it; a lock holds a stat; salvage asks twice for a protected piece and for the
## bulk action; relics are not listed.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const PHONES: Array[Vector2] = [Vector2(360, 640), Vector2(390, 844), Vector2(844, 390)]

var _saved_state: GameState
var _saved_loop: StageLoop
var _saved_intro: bool = true


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for _i: int in count:
		await _tree().process_frame


func _base(slot: int) -> GearDef:
	for def: GearDef in catalog.gear:
		if int(def.slot) == slot:
			return def
	return null


func _make(state: GameState, tier: int, level: int, slot: int = 0) -> GearItem:
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + state.next_item_uid
	var item := LootRoller.make_item(_base(slot), catalog.rarity(tier), level, state.next_item_uid, rng, balance)
	state.next_item_uid += 1
	if item.is_artifact():
		item.effect = catalog.artifact_effects[0].id
	return item


## One unit in level-50 legendaries; in the bag a majestic piece, an artifact, a relic, a
## protected good piece and two plain junk pieces. Rich in everything.
func _state() -> GameState:
	var state := make_state(first_ids(1), 50, 30, 12)
	for slot: int in DefEnums.GearSlot.size():
		state.roster[0].gear[slot] = _make(state, 5, 50, slot)
	for spec: Array in [[4, 40], [6, 40], [5, 40], [2, 10], [1, 10], [2, 10]]:
		state.inventory.items.append(_make(state, spec[0], spec[1]))
	state.inventory.items[2].relic = true
	state.inventory.items[3].protected = true
	state.gold = 1_000_000_000
	state.void_cores = 500
	state.materials = PackedInt32Array([500, 500, 500])
	return state


func _open(state: GameState) -> Control:
	_saved_state = Game.state
	_saved_loop = Game.loop
	_saved_intro = Game.intro_seen
	Game.intro_seen = true
	ActivePlay.reset()
	UiNav.reset()
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	Game.stop()
	Game.state = state
	Game.loop = StageLoop.new(balance, catalog, state)
	Game.call("_flush")
	var intro := view.get_node("Overlays/Intro") as OverlayPanel
	if intro.visible:
		intro.close()
	return view


func _close(view: Control) -> void:
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	Game.state = _saved_state
	Game.loop = _saved_loop
	Game.intro_seen = _saved_intro
	UiNav.reset()
	ActivePlay.reset()
	Layout.reset()


func _forge(view: Control) -> ForgeView:
	var gear: OverlayPanel = view.get_node("Overlays/Gear")
	gear.open()
	await _frames()
	(gear.call("forge_button") as Button).pressed.emit()
	await _frames()
	return gear.call("forge_panel")


func _press(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func test_the_gear_screen_and_a_key_open_it() -> void:
	check(Bindings.BATTLE.has(Bindings.FORGE) and Bindings.DEFAULT_KEYS[Bindings.FORGE] == KEY_F, "the Forge is a rebindable action, on F")
	var state := _state()
	var view := _open(state)
	await _frames()
	var gear: OverlayPanel = view.get_node("Overlays/Gear")
	var panel: ForgeView = gear.call("forge_panel")
	_press(KEY_F)
	await _frames()
	check(panel.visible, "F opens it from the battle screen")
	_press(KEY_F)
	await _frames()
	check(not panel.visible, "and closes it")
	panel = await _forge(view)
	check(panel.visible and panel.title() == "FORGE", "the Gear screen's FORGE button opens it")
	check_eq(panel.rule_label().text, ForgeView.RULE_TEXT, "it says a change is shown before it is paid for")
	check(panel.purse_label().text.begins_with("Gold ") and panel.purse_label().text.contains("Void Cores 500") and panel.purse_label().text.contains("Aether Coil 500"), "the purse shows gold, cores and materials (%s)" % panel.purse_label().text)
	check_eq(panel.piece_count(), DefEnums.GearSlot.size() + 5, "every worn and bag piece is listed, but not the relic")
	check(panel.piece_button(state.inventory.items[2].uid) == null, "the relic has no row")
	check(panel.piece_button(state.roster[0].gear[0].uid).text.contains("worn by"), "a worn piece says who wears it")
	check(panel.piece_button(state.inventory.items[0].uid).text.contains("in the bag"), "a bag piece says so")
	check(panel.action_button(ForgeRules.Action.REROLL) == null, "nothing is open until a piece is pressed")
	_close(view)


func test_a_reroll_shows_its_result_and_one_press_applies_it() -> void:
	var state := _state()
	var view := _open(state)
	var panel: ForgeView = await _forge(view)
	var item := state.inventory.items[0]
	panel.piece_button(item.uid).pressed.emit()
	await _frames()
	check_eq(panel.selected(), item.uid, "pressing a piece opens it")
	var made := ForgeRules.preview(state, item, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance)
	var price := ForgeRules.cost(item, ForgeRules.Action.REROLL, ForgeRules.NO_LOCK, catalog, balance)
	check_eq(panel.preview_label(ForgeRules.Action.REROLL).text, "Becomes: %s" % "; ".join(GearCompare.lines(made, item, catalog, balance)), "the reroll's result is shown through GearCompare")
	check_eq(panel.cost_label(ForgeRules.Action.REROLL).text, "Costs %s." % ForgeView.cost_text(price), "with its price")
	check_eq(panel.lock_buttons().size(), 3, "each bonus stat can be locked")
	# A lock changes the preview and the price before anything is paid.
	panel.lock_buttons()[1].pressed.emit()
	await _frames()
	var held := item.affix_abilities[1]
	check(panel.lock_buttons()[1].text.begins_with("LOCKED: "), "the locked stat says so")
	check(panel.cost_label(ForgeRules.Action.REROLL).text.contains("%d Void Cores" % balance.forge_lock_cores), "the lock's cores join the price")
	var locked := ForgeRules.preview(state, item, ForgeRules.Action.REROLL, 1, catalog, balance)
	check_eq(panel.preview_label(ForgeRules.Action.REROLL).text, "Becomes: %s" % "; ".join(GearCompare.lines(locked, item, catalog, balance)), "and the preview holds that stat")
	var gold := state.gold
	panel.action_button(ForgeRules.Action.REROLL).pressed.emit()
	await _frames()
	check_eq(item.affix_abilities, locked.affix_abilities, "one press makes the piece what was shown")
	check_eq(item.affix_abilities[1], held, "the locked stat held")
	check(state.gold < gold and state.void_cores == 500 - balance.forge_lock_cores, "and the price was paid once")
	check(not panel.lock_buttons()[1].text.begins_with("LOCKED"), "the lock is chosen again for the next reroll")
	check(panel.cost_label(ForgeRules.Action.REROLL).text.contains(UiFormat.short_text(price.gold * 2) + " gold"), "which costs twice as much (%s)" % panel.cost_label(ForgeRules.Action.REROLL).text)
	# Too poor: the button is off and the row says what is missing.
	state.gold = 0
	Events.state_changed.emit()
	await _frames()
	check(panel.action_button(ForgeRules.Action.REROLL).disabled, "without the gold the button is off")
	check(panel.cost_label(ForgeRules.Action.REROLL).text.contains("You need ") and panel.cost_label(ForgeRules.Action.REROLL).text.ends_with("gold more."), "and the row says what is missing (%s)" % panel.cost_label(ForgeRules.Action.REROLL).text)
	_close(view)


func test_tier_and_effect_are_offered_where_they_fit() -> void:
	var state := _state()
	var view := _open(state)
	var panel: ForgeView = await _forge(view)
	var item := state.inventory.items[0]
	panel.piece_button(item.uid).pressed.emit()
	await _frames()
	check(panel.action_button(ForgeRules.Action.EFFECT) == null, "a plain piece has no effect to reroll")
	check(panel.preview_label(ForgeRules.Action.TIER_UP).text.begins_with("Becomes: Majestic to Legendary; "), "a tier-up names both tiers (%s)" % panel.preview_label(ForgeRules.Action.TIER_UP).text)
	panel.action_button(ForgeRules.Action.TIER_UP).pressed.emit()
	await _frames()
	check_eq(item.tier, 5, "one press raises the tier")
	check(panel.action_button(ForgeRules.Action.TIER_UP) == null and panel.reason_label(ForgeRules.Action.TIER_UP).text == ForgeView.TIER_TOP_TEXT, "and then says the piece is at the top")
	var artifact := state.inventory.items[1]
	panel.piece_button(artifact.uid).pressed.emit()
	await _frames()
	check_eq(panel.reason_label(ForgeRules.Action.TIER_UP).text, ForgeView.TIER_ARTIFACT_TEXT, "an artifact has no higher tier")
	var effect := artifact.effect
	var made := ForgeRules.preview(state, artifact, ForgeRules.Action.EFFECT, ForgeRules.NO_LOCK, catalog, balance)
	check(panel.preview_label(ForgeRules.Action.EFFECT).text.length() > "Becomes: ".length(), "its effect reroll is previewed")
	panel.action_button(ForgeRules.Action.EFFECT).pressed.emit()
	await _frames()
	check(artifact.effect != effect and artifact.effect == made.effect, "and one press gives the effect that was shown")
	# A worn piece: no salvage row.
	panel.piece_button(state.roster[0].gear[0].uid).pressed.emit()
	await _frames()
	check(panel.salvage_button() == null and panel.action_button(ForgeRules.Action.REROLL) != null, "a worn piece can be forged but not salvaged")
	_close(view)


func test_salvage_asks_twice_where_it_should() -> void:
	var state := _state()
	var view := _open(state)
	var panel: ForgeView = await _forge(view)
	var kept := state.inventory.items[3]
	var plain := state.inventory.items[4]
	# The bulk action: two presses, junk only.
	var junk := Selling.junk(state, catalog, balance).size()
	check(junk >= 2, "the bag holds junk")
	check_eq(panel.junk_button().text, "SALVAGE ALL JUNK  ·  %d" % junk, "the bulk button counts the junk")
	panel.junk_button().pressed.emit()
	await _frames()
	check_eq(state.inventory.items.size(), 6, "one press salvages nothing")
	check_eq(panel.junk_button().text, "SURE? SALVAGE %d" % junk, "it asks first")
	panel.junk_button().pressed.emit()
	await _frames()
	check(state.inventory.find(plain.uid) == null and state.inventory.find(kept.uid) != null, "the second press takes the junk and leaves the protected piece")
	check(Materials.count(state, 0) > 500, "the materials arrive")
	check(panel.junk_button().disabled and panel.junk_button().text == ForgeView.NO_JUNK_TEXT, "then there is no junk left")
	check(panel.purse_label().text.contains("Scrap Plating %s" % UiFormat.short_text(Materials.count(state, 0))), "the purse shows the new count")
	# One piece by hand: a protected one asks twice.
	panel.piece_button(kept.uid).pressed.emit()
	await _frames()
	check((panel.find_child("SalvageLine", true, false) as Label).text.contains("protected"), "a protected piece is marked")
	panel.salvage_button().pressed.emit()
	await _frames()
	check(state.inventory.find(kept.uid) != null and panel.salvage_button().text == "SURE? SALVAGE", "one press only asks")
	panel.salvage_button().pressed.emit()
	await _frames()
	check(state.inventory.find(kept.uid) == null, "the second salvages it")
	check_eq(panel.selected(), -1, "and nothing is open")
	var majestic := state.inventory.items[0]
	panel.piece_button(majestic.uid).pressed.emit()
	await _frames()
	panel.salvage_button().pressed.emit()
	await _frames()
	check(state.inventory.find(majestic.uid) == null, "an unprotected piece is salvaged at once")
	_close(view)


func test_words_for_prices() -> void:
	var price := ForgeRules.Cost.new()
	check_eq(ForgeView.cost_text(price), "nothing", "no price")
	price.materials = PackedInt32Array([0, 4, 1])
	price.gold = 1200
	price.cores = 1
	check_eq(ForgeView.cost_text(price), "4 Aether Coil, 1 Riftglass Shard, %s gold, 1 Void Core" % UiFormat.short_text(1200), "a full price")
	check_eq(ForgeView.materials_text(PackedInt32Array([2, 0, 3])), "2 Scrap Plating, 3 Riftglass Shard", "a yield")
	var state := make_state(first_ids(1), 5, 1, 1)
	state.gold = 200
	check_eq(ForgeView.short_text(state, price), "4 Aether Coil, 1 Riftglass Shard, %s gold, 1 Void Core more" % UiFormat.short_text(1000), "what is missing")


func test_it_fits_phones() -> void:
	for css: Vector2 in PHONES:
		var state := _state()
		var view := _open(state)
		Layout.simulate(css, true)
		await _frames(4)
		var panel: ForgeView = await _forge(view)
		panel.piece_button(state.inventory.items[1].uid).pressed.emit()
		await _frames(4)
		var where := "%d x %d" % [int(css.x), int(css.y)]
		var screen := Rect2(Vector2.ZERO, panel.get_viewport_rect().size).grow(1.0)
		var controls: Array[Control] = [panel.junk_button(), panel.piece_button(state.inventory.items[1].uid), panel.action_button(ForgeRules.Action.REROLL),
			panel.action_button(ForgeRules.Action.EFFECT), panel.salvage_button(), panel.purse_label(), panel.rule_label(), panel.preview_label(ForgeRules.Action.REROLL)]
		controls.append_array(panel.lock_buttons())
		for control: Control in controls:
			var rect := control.get_global_rect()
			check(rect.position.x >= screen.position.x and rect.end.x <= screen.end.x, "%s: %s stays on the screen" % [where, control.name])
			if control is BaseButton:
				check(rect.size.y >= Layout.touch_min() - 0.5, "%s: %s is thumb sized" % [where, control.name])
		check(panel.scrolls_as_page(), "%s: the page scrolls" % where)
		var gear: OverlayPanel = view.get_node("Overlays/Gear")
		var forge_button: Button = gear.call("forge_button")
		check(forge_button.get_global_rect().end.x <= screen.end.x and forge_button.get_global_rect().position.x >= 0.0, "%s: the Gear screen's FORGE button is on the screen" % where)
		_close(view)
