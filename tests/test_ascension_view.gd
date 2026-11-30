extends "res://tests/test_case.gd"
## The Ascension chamber (ARCHITECTURE.md sections 8 and 12): the concept's reference state shown
## from real calculations, purchases through Game.buy_perk (affordability checked again, spent
## once, one rank per press, saved), the projection never spendable, maximum ranks, the level
## requirement on both sides, the confirmation (Cancel and Esc change nothing, Confirm ascends
## exactly once), the artifact milestone on both sides, the layouts, keys and names.
##
## Each test runs on its own state and loop and puts the shared ones back. Tests that wait for a
## frame are coroutines (the runner awaits them).

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const SAVE_PATH: String = "user://test_ascension_view_save.json"
const ARTIFACT_TIER: int = 6
## The concept's reference state: perk levels and the next costs shown.
const FIXTURE_LEVELS: Dictionary[StringName, int] = {
	&"rift_insight": 9, &"rift_momentum": 5, &"veteran_drills": 1, &"rift_tithe": 1, &"long_watch": 2, &"treasure_sense": 7}
const FIXTURE_COSTS: Dictionary[StringName, String] = {
	&"rift_insight": "60", &"rift_momentum": "13", &"veteran_drills": "4", &"rift_tithe": "3", &"long_watch": "16", &"treasure_sense": "56"}
const FIXTURE_RANKS: Dictionary[StringName, String] = {
	&"rift_insight": "LV 9", &"rift_momentum": "LV 5 / 20", &"veteran_drills": "LV 1 / 15", &"rift_tithe": "LV 1",
	&"long_watch": "LV 2 / 4", &"treasure_sense": "LV 7 / 10"}
## What each card says now and after the next rank in the reference state.
const FIXTURE_TOTALS: Dictionary[StringName, Array] = {
	&"rift_insight": ["+90% XP", "+100% XP"], &"rift_momentum": ["Stage 26", "Stage 31"],
	&"veteran_drills": ["Level 4", "Level 7"], &"rift_tithe": ["+5% gold", "+10% gold"],
	&"long_watch": ["10 hours offline", "11 hours offline"], &"treasure_sense": ["+21% chance", "+24% chance"]}
## CSS sizes of desktop windows (the concept's own 1672x941 first) and of phones and tablets.
const DESKTOPS: Array[Vector2] = [Vector2(1672, 941), Vector2(1920, 1080), Vector2(1366, 768), Vector2(1280, 1024), Vector2(2560, 1080)]
const PHONE: Vector2 = Vector2(390, 844)
const PHONE_SIDEWAYS: Vector2 = Vector2(844, 390)
const TABLET: Vector2 = Vector2(768, 1024)
const SLACK: float = 1.0

var _saved_state: GameState
var _saved_loop: StageLoop
var _saved_intro: bool = true


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for _i: int in count:
		await _tree().process_frame


## The concept's reference state: ascension III, no shards, a run from stage 1 to 40 (+3 shards on
## ascending), highest level 17.
func _fixture() -> GameState:
	var state := make_state(first_ids(balance.party_size), 17, 40, 4242)
	state.ascension.count = 3
	state.shards = 0
	state.best_stage = 40
	state.run_start_stage = balance.start_stage
	state.run_best_stage = 40
	for id: StringName in FIXTURE_LEVELS:
		state.perks[id] = FIXTURE_LEVELS[id]
	return state


## Opens the battle scene on `state` (its own loop) and returns the Ascension panel's view.
func _open(state: GameState) -> Control:
	# A fresh run opens the welcome panel over everything; these tests are past it.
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


func _panel(view: Control) -> OverlayPanel:
	return view.get_node("Overlays/Ascension") as OverlayPanel


func _card(panel: OverlayPanel, id: StringName) -> PerkCard:
	return panel.call(&"card", id) as PerkCard


func _label(panel: Node, field: StringName) -> Label:
	return panel.get(field) as Label


## A real left click at the middle of `control` (headless: viewport coordinates).
func _click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		_tree().root.push_input(ev, true)
		UiNav.flush_focus_drop()


func test_reference_state_matches_the_concept_from_real_rules() -> void:
	var view := _open(_fixture())
	Layout.simulate(DESKTOPS[0], false)
	var panel := _panel(view)
	panel.open()
	await _frames()
	for id: StringName in FIXTURE_LEVELS:
		var perk := _card(panel, id)
		var def := catalog.find_perk(id)
		var buy := perk.buy_button()
		check_eq(buy.price_text(), FIXTURE_COSTS[id], "%s costs as in the concept" % id)
		check_eq(buy.price_text(), str(RiftPerks.next_cost(Game.state, def)), "%s cost is the rule's" % id)
		check_eq(_label(perk, &"_rank").text, FIXTURE_RANKS[id], "%s rank" % id)
		var pips := perk.get(&"_pips") as RiftMeter
		check_eq(pips.visible, def.max_level > 0, "%s shows pips only with a cap" % id)
		if def.max_level > 0:
			check_eq(pips.segments, def.max_level, "%s: one pip per rank" % id)
			check(is_equal_approx(pips.fraction(), float(FIXTURE_LEVELS[id]) / float(def.max_level)), "%s pips fill the rank fraction" % id)
		check_eq(_label(perk, &"_now").text, FIXTURE_TOTALS[id][0], "%s now" % id)
		check_eq(_label(perk, &"_next").text, FIXTURE_TOTALS[id][1], "%s next" % id)
		check(buy.disabled, "%s: no shards, no purchase" % id)
		check_eq(buy.caption_text(), "UPGRADE", "%s keeps its caption" % id)
		check_eq(_label(perk, &"_status").text, PerkCard.SHORT_TEXT, "%s says Insufficient shards" % id)
		check(buy.get_theme_color(&"font_disabled_color").a >= 0.8, "%s disabled text stays readable" % id)
	check_eq(_label(_card(panel, &"rift_momentum"), &"_limit").text, "Capped at best stage minus 3.", "Momentum's limit")
	check_eq(_label(_card(panel, &"veteran_drills"), &"_limit").text, "Up to level 49.", "Drills' limit")
	check_eq(_label(_card(panel, &"long_watch"), &"_limit").text, "Up to 12 hours.", "Long Watch's limit")
	check(not _label(_card(panel, &"rift_insight"), &"_limit").visible, "an unlimited perk has no limit line")
	check_eq(_label(panel, &"_count_label").text, "ASCENSIONS 3", "count badge")
	check_eq(_label(panel, &"_shards_label").text, "0 RIFT SHARDS", "shards on hand")
	check_eq(_label(panel, &"_from").text, "III", "from III")
	check_eq(_label(panel, &"_to").text, "IV", "to IV")
	check_eq(_label(panel, &"_reward_label").text, "+3 RIFT SHARDS", "projected reward")
	check_eq(_label(panel, &"_reward_rule").text, "1 per 10 stages pushed this run", "reward rule")
	check_eq(_label(panel, &"_stats_now").text, "+30%", "stats now")
	check_eq(_label(panel, &"_stats_after").text, "+40%", "stats after")
	check_eq(_label(panel, &"_xp_now").text, "+75%", "XP now")
	check_eq(_label(panel, &"_xp_after").text, "+100%", "XP after")
	check_eq(_label(panel, &"_level_label").text, "17 / 50", "highest level")
	check_eq(_label(panel, &"_pct").text, "34%", "progress percent")
	check(is_equal_approx((panel.get(&"_meter") as RiftMeter).fraction(), 0.34), "progress bar at 34%")
	var ascend := panel.call(&"ascend_button") as Button
	check(ascend.disabled, "Ascend stays disabled below level 50")
	check_eq(_label(panel, &"_reason").text, "Locked: a unit must reach level 50 (highest is 17).", "the blocking reason")
	check(_label(panel, &"_lore").text.begins_with("You have done this before"), "the lore line for ascension IV")
	panel.close()
	_close(view)


func test_projected_shards_never_buy_anything() -> void:
	var state := _fixture()
	var view := _open(state)
	var panel := _panel(view)
	panel.open()
	var tithe := _card(panel, &"rift_tithe")
	check_eq(RiftPerks.shards_for_ascending(state, balance), 3, "ascending would pay 3")
	check_eq(RiftPerks.next_cost(state, catalog.find_perk(&"rift_tithe")), 3, "Rift Tithe costs 3")
	check(tithe.buy_button().disabled, "the 3 projected shards do not make it affordable")
	tithe.buy_button().pressed.emit()
	check_eq(RiftPerks.level(state, &"rift_tithe"), 1, "nothing bought")
	check_eq(state.shards, 0, "nothing spent")
	panel.close()
	_close(view)


func test_exact_cost_buys_one_rank_once_and_saves() -> void:
	var state := _fixture()
	var insight := catalog.find_perk(&"rift_insight")
	var first := RiftPerks.cost_at(insight, 9)
	var second := RiftPerks.cost_at(insight, 10)
	state.shards = first + second
	var view := _open(state)
	Layout.simulate(DESKTOPS[1], false)
	var panel := _panel(view)
	panel.open()
	await _frames()
	var saved_path := SaveService.save_path
	var saved_enabled := SaveService.enabled
	SaveService.save_path = SAVE_PATH
	SaveService.enabled = true
	var perk := _card(panel, &"rift_insight")
	var buy := perk.buy_button()
	check(not buy.disabled, "affordable")
	check_eq(_label(perk, &"_status").text, PerkCard.AVAILABLE_TEXT, "says Available")
	_click(buy)
	check_eq(RiftPerks.level(state, &"rift_insight"), 10, "a real click bought one rank")
	check_eq(state.shards, second, "spent the exact cost once")
	check(perk.is_busy() and buy.disabled and buy.caption_text() == "UPGRADING", "the button shows it is working")
	_click(buy)
	buy.pressed.emit()
	check_eq(RiftPerks.level(state, &"rift_insight"), 10, "repeated presses during the lock buy nothing more")
	check_eq(state.shards, second, "and spend nothing more")
	var data := SaveService.load_save()
	check(not data.is_empty(), "the purchase was saved at once")
	var restored := GameState.from_dict(data)
	check_eq(RiftPerks.level(restored, &"rift_insight"), 10, "the saved rank survives a reload")
	check_eq(restored.shards, second, "the saved shards survive a reload")
	perk.end_busy()
	check(not buy.disabled and buy.price_text() == str(second), "after the lock: the next price, affordable")
	_click(buy)
	check_eq(RiftPerks.level(state, &"rift_insight"), 11, "the next press buys the next rank")
	check_eq(state.shards, 0, "exactly to zero")
	perk.end_busy()
	check(buy.disabled and _label(perk, &"_status").text == PerkCard.SHORT_TEXT, "then it is short again")
	check_eq(_label(perk, &"_now").text, "+110% XP", "the card's total follows")
	check_eq(_label(panel, &"_shards_label").text, "0 RIFT SHARDS", "the header follows")
	for path: String in [SAVE_PATH, SaveService.GOOD_NAME % SAVE_PATH.get_basename()]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	SaveService.save_path = saved_path
	SaveService.enabled = saved_enabled
	panel.close()
	_close(view)


func test_buying_checks_the_price_again() -> void:
	var state := _fixture()
	var tithe := catalog.find_perk(&"rift_tithe")
	state.shards = RiftPerks.next_cost(state, tithe)
	var view := _open(state)
	var panel := _panel(view)
	panel.open()
	var perk := _card(panel, &"rift_tithe")
	check(not perk.buy_button().disabled, "shown as affordable")
	state.shards = 0 # Spent elsewhere before the card refreshed.
	perk.buy_button().pressed.emit()
	check_eq(RiftPerks.level(state, &"rift_tithe"), 1, "the purchase is refused")
	check_eq(state.shards, 0, "no shards go negative")
	check(not perk.is_busy() and perk.buy_button().disabled, "the card shows the real state")
	panel.close()
	_close(view)


func test_maximum_rank_reads_max_and_cannot_buy() -> void:
	var state := _fixture()
	state.perks[&"long_watch"] = 4
	state.shards = 999
	var view := _open(state)
	var panel := _panel(view)
	panel.open()
	var perk := _card(panel, &"long_watch")
	var buy := perk.buy_button()
	check(buy.disabled, "maxed is disabled")
	check_eq(buy.caption_text(), "MAX RANK", "says MAX RANK")
	check_eq(buy.price_text(), "", "with no price")
	check_eq(_label(perk, &"_status").text, PerkCard.MAXED_TEXT, "status says so in words")
	check_eq(_label(perk, &"_rank").text, "LV 4 / 4", "rank at the cap")
	check(is_equal_approx((perk.get(&"_pips") as RiftMeter).fraction(), 1.0), "every pip lit")
	check_eq(_label(perk, &"_next").text, "Max rank", "no next rank")
	check_eq(_label(perk, &"_now").text, "12 hours offline", "the cap's total")
	buy.pressed.emit()
	check_eq(Game.buy_perk(&"long_watch"), RiftPerks.Result.MAXED, "the rules refuse it too")
	check_eq(RiftPerks.level(state, &"long_watch"), 4, "still 4")
	check_eq(state.shards, 999, "nothing spent")
	panel.close()
	_close(view)


func test_level_requirement_on_both_sides() -> void:
	var state := _fixture()
	for unit: Unit in state.roster:
		unit.level = balance.ascension_min_level - 1
	var view := _open(state)
	var panel := _panel(view)
	panel.open()
	var ascend := panel.call(&"ascend_button") as Button
	check(ascend.disabled, "49 is not enough")
	check_eq(_label(panel, &"_reason").text, "Locked: a unit must reach level 50 (highest is 49).", "49: the reason")
	check((panel.get(&"_reason_lock") as Control).visible, "a lock shows beside the reason")
	ascend.pressed.emit()
	var confirm := panel.call(&"confirm_panel") as AscendConfirm
	check(not confirm.visible, "a locked Ascend opens nothing")
	state.roster[1].level = balance.ascension_min_level
	Events.state_changed.emit()
	check(not ascend.disabled, "one unit at 50 is enough")
	check_eq(_label(panel, &"_reason").text, "Ready. You will confirm before anything resets.", "50: ready")
	check(not (panel.get(&"_reason_lock") as Control).visible, "no lock when ready")
	check_eq(_label(panel, &"_pct").text, "100%", "full bar")
	panel.close()
	_close(view)


func test_cancel_and_escape_change_nothing() -> void:
	var state := _fixture()
	for unit: Unit in state.roster:
		unit.level = balance.ascension_min_level
	var view := _open(state)
	Layout.simulate(DESKTOPS[1], false)
	var panel := _panel(view)
	panel.open()
	await _frames()
	var ascend := panel.call(&"ascend_button") as Button
	_click(ascend)
	var confirm := panel.call(&"confirm_panel") as AscendConfirm
	check(confirm.visible, "a real click on Ascend opens the confirmation")
	var gains := (confirm.get(&"_gains") as VBoxContainer)
	check_eq((gains.get_child(0) as Label).text, "+3 Rift Shards", "it shows the real reward")
	var resets := confirm.get(&"_resets") as VBoxContainer
	var start_level := RiftPerks.run_start_level(state, catalog, balance)
	var lost := state.roster.size() * (balance.ascension_min_level - start_level)
	check_eq((resets.get_child(0) as Label).text, "Levels: %d units restart at level %d. %d levels lost in all; the highest was %d." % [
		state.roster.size(), start_level, lost, balance.ascension_min_level], "levels reset to the perk's start, in numbers")
	var start_stage := RiftPerks.run_start_stage(state, catalog, balance)
	check_eq((resets.get_child(2) as Label).text, "Stage: from stage 40 back to stage %d (%d stages)." % [start_stage, 40 - start_stage], "stage resets to the perk's start, in numbers")
	check(_label(confirm, &"_keeps").text.begins_with("Roster"), "what stays")
	check(_label(confirm, &"_artifacts").text.begins_with("Artifacts reset"), "the artifact rule before ascension V")
	_click(confirm.cancel_button())
	check(not confirm.visible and panel.visible, "Cancel closes only the confirmation")
	check_eq(state.ascension.count, 3, "no ascension")
	check_eq(state.roster[0].level, balance.ascension_min_level, "levels untouched")
	confirm.open()
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	_tree().root.push_input(esc)
	check(not confirm.visible and panel.visible, "Esc closes only the confirmation")
	check_eq(state.ascension.count, 3, "still no ascension")
	panel.close()
	_close(view)


func test_confirm_ascends_exactly_once() -> void:
	var state := _fixture()
	for unit: Unit in state.roster:
		unit.level = balance.ascension_min_level
	var view := _open(state)
	Layout.simulate(DESKTOPS[1], false)
	var panel := _panel(view)
	panel.open()
	await _frames()
	var saved_path := SaveService.save_path
	var saved_enabled := SaveService.enabled
	SaveService.save_path = SAVE_PATH
	SaveService.enabled = true
	var ascends: Array[int] = [0]
	var listen := func(ev: Dictionary) -> void:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.ASCEND:
			ascends[0] += 1
	Events.sim_event.connect(listen)
	var confirm := panel.call(&"confirm_panel") as AscendConfirm
	confirm.open()
	await _frames()
	var button := confirm.confirm_button()
	check(not button.disabled, "Confirm is live at level 50")
	_click(button)
	button.pressed.emit()
	Events.sim_event.disconnect(listen)
	check_eq(ascends[0], 1, "one ascension event")
	check_eq(state.ascension.count, 4, "exactly one ascension")
	check_eq(state.shards, 3, "paid the projected 3 shards once")
	check(not confirm.visible and not panel.visible, "both panels close")
	var restored := GameState.from_dict(SaveService.load_save())
	check_eq(restored.ascension.count, 4, "the ascension was saved at once")
	for path: String in [SAVE_PATH, SaveService.GOOD_NAME % SAVE_PATH.get_basename()]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	SaveService.save_path = saved_path
	SaveService.enabled = saved_enabled
	_close(view)


## A worn artifact on unit 0, an artifact and a junk piece in the bag, every unit at 50.
func _with_artifacts(ascensions: int) -> Array:
	var state := _fixture()
	state.ascension.count = ascensions
	for unit: Unit in state.roster:
		unit.level = balance.ascension_min_level
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var worn := LootRoller.make_item(catalog.find_gear(&"arc_blade"), catalog.rarity(ARTIFACT_TIER), 50, 9700, rng, balance)
	state.roster[0].gear[DefEnums.GearSlot.WEAPON] = worn
	var bag := LootRoller.make_item(catalog.find_gear(&"ember_sigil"), catalog.rarity(ARTIFACT_TIER), 5, 9701, rng, balance)
	var junk := LootRoller.make_item(catalog.find_gear(&"plated_coat"), catalog.rarity(1), 1, 9702, rng, balance)
	state.inventory.items.append_array([bag, junk])
	return [state, worn]


func test_artifact_milestone_before_and_from_ascension_five() -> void:
	var keep := balance.keep_artifacts_ascensions
	# One short: this ascension (the fifth) still resets worn artifacts.
	var before: Array = _with_artifacts(keep - 1)
	var view := _open(before[0])
	var panel := _panel(view)
	panel.open()
	check_eq(_label(panel, &"_milestone_chip").text, "LOCKED", "%d: locked" % (keep - 1))
	check_eq(_label(panel, &"_milestone_title").text, "ASCENSION V", "the milestone names ascension V")
	check_eq(_label(panel, &"_milestone_foot").text, "Applies once you have ascended 5 times (4 so far).", "when it starts")
	check(not _label(panel, &"_keeps").text.contains("Worn artifacts"), "worn artifacts are not kept yet")
	var confirm := panel.call(&"confirm_panel") as AscendConfirm
	confirm.open()
	check(_label(confirm, &"_artifacts").text.begins_with("Artifacts reset"), "the confirmation says artifacts reset")
	confirm.confirm_button().pressed.emit()
	var state: GameState = before[0]
	check_eq(state.ascension.count, keep, "the fifth ascension")
	check(state.roster[0].gear[DefEnums.GearSlot.WEAPON] == null, "the worn artifact reset with the rest")
	_close(view)
	# From five: this ascension keeps worn artifacts and sells the bag's artifact and junk first.
	var after: Array = _with_artifacts(keep)
	state = after[0]
	var sale := Selling.ascension_sale(state, catalog, balance)
	var sale_gold := Selling.total_value(sale, catalog, balance)
	view = _open(state)
	panel = _panel(view)
	panel.open()
	check_eq(_label(panel, &"_milestone_chip").text, "ACTIVE", "%d: active" % keep)
	check(sale.size() >= 1, "the bag artifact sells")
	check_eq(_label(panel, &"_sale").text, "Sells first: %d piece%s for %s gold." % [sale.size(), "" if sale.size() == 1 else "s",
		UiFormat.short_text(sale_gold)], "what sells and for how much")
	check(_label(panel, &"_keeps").text.contains("Worn artifacts"), "worn artifacts are kept")
	check(_label(panel, &"_resets").text.contains("except worn artifacts"), "and left out of the reset")
	confirm = panel.call(&"confirm_panel") as AscendConfirm
	confirm.open()
	check(_label(confirm, &"_artifacts").text.begins_with("Worn artifacts stay"), "the confirmation says they stay")
	var gold := state.gold
	confirm.confirm_button().pressed.emit()
	check_eq(state.ascension.count, keep + 1, "the sixth ascension")
	check(state.roster[0].gear[DefEnums.GearSlot.WEAPON] == after[1], "the worn artifact stayed on")
	check_eq(state.gold, gold + sale_gold, "paid what the screen said")
	check(state.inventory.items.is_empty(), "the bag is empty")
	_close(view)


func test_desktop_layouts_fit_without_scrolling_sideways() -> void:
	var view := _open(_fixture())
	var panel := _panel(view)
	for css: Vector2 in DESKTOPS:
		Layout.simulate(css, false)
		panel.open()
		await _frames()
		var where := "%dx%d" % [int(css.x), int(css.y)]
		var viewport := Layout.viewport_size()
		var frame := panel.frame().get_global_rect()
		check(Rect2(Vector2.ZERO, viewport).grow(SLACK).encloses(frame), "%s: the frame fits the window" % where)
		check(frame.size.x <= viewport.x * 0.9 + SLACK and frame.size.x >= minf(viewport.x * 0.9, 1728.0) - SLACK, "%s: about 90%% wide" % where)
		check_eq((panel.get(&"_grid") as GridContainer).columns, 3, "%s: three columns" % where)
		var perks := (panel.get(&"_perks_col") as Control).size.x
		var summary := (panel.get(&"_summary_col") as Control).size.x
		check(perks / summary > 1.8 and perks / summary < 2.2, "%s: two thirds perks, one third summary (%d / %d)" % [where, perks, summary])
		var scroll := panel.body.get_parent() as ScrollContainer
		check(panel.body.get_combined_minimum_size().y <= scroll.size.y + SLACK, "%s: everything shows without scrolling" % where)
		var all: Array[Control] = []
		_visible(panel.body, all)
		for control: Control in all:
			var rect := control.get_global_rect()
			check(rect.position.x >= frame.position.x - SLACK and rect.end.x <= frame.end.x + SLACK, "%s: %s stays inside the frame" % [where, control.name])
		for control: Control in [panel.call(&"ascend_button") as Control, _card(panel, &"treasure_sense").buy_button()]:
			check(scroll.get_global_rect().grow(SLACK).encloses(control.get_global_rect()), "%s: %s is fully on screen" % [where, control.name])
		panel.close()
	_close(view)


func test_mobile_puts_the_summary_first_and_narrows_the_grid() -> void:
	var view := _open(_fixture())
	var panel := _panel(view)
	Layout.simulate(PHONE, true)
	panel.open()
	await _frames()
	var columns := panel.get(&"_columns") as BoxContainer
	check(columns.vertical, "phone: stacked")
	check(columns.get_child(0) == panel.get(&"_summary_col"), "phone: the summary before the cards")
	check_eq((panel.get(&"_grid") as GridContainer).columns, 1, "phone: one column")
	var details := panel.get(&"_details") as Control
	var toggle := panel.get(&"_details_toggle") as Button
	check(not details.visible and toggle.visible, "phone: what resets is folded")
	toggle.button_pressed = true
	check(details.visible, "phone: the toggle opens it")
	var ascend := panel.call(&"ascend_button") as Button
	check(ascend.get_global_rect().end.y < (panel.get(&"_grid") as Control).get_global_rect().position.y, "phone: Ascend comes before the cards")
	check((panel.get(&"_summary_col") as BoxContainer).vertical, "phone: the summary is one column")
	panel.close()
	Layout.simulate(TABLET, true)
	panel.open()
	await _frames()
	check_eq((panel.get(&"_grid") as GridContainer).columns, 2, "tablet: two columns")
	panel.close()
	Layout.simulate(PHONE_SIDEWAYS, true)
	panel.open()
	await _frames()
	check(not (panel.get(&"_summary_col") as BoxContainer).vertical, "phone sideways: the summary's two blocks side by side")
	check_eq((panel.get(&"_grid") as GridContainer).columns, 3, "phone sideways: three columns fit")
	panel.close()
	_close(view)


func test_keys_names_and_reduce_motion() -> void:
	var state := _fixture()
	state.shards = 100
	var view := _open(state)
	var panel := _panel(view)
	UiNav.use_keys()
	panel.open()
	var first := _card(panel, catalog.perks[0].id).buy_button()
	check(view.get_viewport().gui_get_focus_owner() == first, "keys start on the first perk")
	for def: RiftPerkDef in catalog.perks:
		var buy := _card(panel, def.id).buy_button()
		check(buy.focus_mode == Control.FOCUS_ALL, "%s takes focus even when disabled" % def.id)
		check(not buy.accessibility_name.is_empty(), "%s has a name" % def.id)
		check(buy.accessibility_name.contains(def.display_name), "%s's name says which perk" % def.id)
	var ascend := panel.call(&"ascend_button") as Button
	check(ascend.focus_mode == Control.FOCUS_ALL and ascend.accessibility_name == "Ascend", "Ascend is named and focusable")
	check(not ascend.accessibility_description.is_empty(), "and describes why it is locked")
	check(not panel.close_button().accessibility_name.is_empty(), "close has a name")
	var saved := Settings.get_bool(Settings.REDUCE_MOTION)
	Settings.set_value(Settings.REDUCE_MOTION, true)
	var perk := _card(panel, &"rift_tithe")
	perk.buy_button().pressed.emit()
	check(perk.is_busy(), "bought, locked")
	check_eq(float(perk.get(&"_flash")), 0.0, "reduce motion: no pulse")
	perk.end_busy()
	Settings.set_value(Settings.REDUCE_MOTION, false)
	perk = _card(panel, &"rift_insight")
	perk.buy_button().pressed.emit()
	check(float(perk.get(&"_flash")) > 0.0, "otherwise the card pulses")
	perk.end_busy()
	Settings.set_value(Settings.REDUCE_MOTION, saved)
	panel.close()
	_close(view)


func test_rift_tokens_and_roman_numerals() -> void:
	for token: StringName in Palette.RIFT_TOKENS:
		check(Palette.THEME.has_color(token, Palette.RIFT_TYPE), "theme has Rift %s" % token)
	check_eq(Palette.rift(Palette.RIFT_TEAL).to_html(false), "35e7c0", "teal")
	check_eq(Palette.rift(Palette.RIFT_VIOLET).to_html(false), "b46bff", "violet")
	check_eq(Palette.rift(Palette.RIFT_AMBER).to_html(false), "e7b65a", "amber")
	check(UiTheme.SKIP_TYPES.has(Palette.RIFT_TYPE), "the accent scheme never recolors the chamber")
	var cases: Dictionary[int, String] = {0: "0", 1: "I", 3: "III", 4: "IV", 5: "V", 9: "IX", 14: "XIV", 40: "XL", 1999: "MCMXCIX", 4000: "4000"}
	for n: int in cases:
		check_eq(RiftStyle.roman(n), cases[n], "roman %d" % n)


func test_start_helpers_match_the_run_rules() -> void:
	var state := _fixture()
	for level: int in [0, 1, 5, 7, 20]:
		state.perks[&"rift_momentum"] = level
		var bonus := RiftPerks.bonus(state, catalog, DefEnums.PerkEffect.START_STAGE)
		check_eq(RiftPerks.start_stage_with(state, balance, bonus), RiftPerks.run_start_stage(state, catalog, balance), "momentum %d" % level)
	check_eq(RiftPerks.start_stage_cap(state, balance), 37, "best 40 minus 3")
	state.perks[&"rift_momentum"] = 8
	check_eq(PerkText.total_text(catalog.find_perk(&"rift_momentum"), state, catalog, balance, 0), "Stage 37 (cap)", "a capped total says so")
	for level: int in [0, 1, 15]:
		state.perks[&"veteran_drills"] = level
		var levels := RiftPerks.bonus(state, catalog, DefEnums.PerkEffect.START_LEVEL)
		check_eq(RiftPerks.start_level_with(balance, levels), RiftPerks.run_start_level(state, catalog, balance), "drills %d" % level)
	check_eq(RiftPerks.start_level_cap(balance), 49, "one below the requirement")
	check_eq(Game.offline_cap_for(4), balance.offline_cap_s + 4 * 3600, "offline cap with 4 hours")


func _visible(root: Node, out: Array[Control]) -> void:
	for child: Node in root.get_children():
		var item := child as CanvasItem
		if item != null and not item.visible:
			continue
		var control := child as Control
		if control != null:
			out.append(control)
		_visible(child, out)
