extends "res://tests/test_case.gd"
## The Gauntlet on screen (ARCHITECTURE.md section 21, change 76): its section in MODES, the
## wave label and alert on the battle screen, carried HP on the field, and the trophy shelf.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const STAGE: int = 21
const PHONES: Array[Vector2] = [Vector2(360, 640), Vector2(390, 844), Vector2(844, 390)]

var _saved_state: GameState
var _saved_loop: StageLoop


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for _i: int in count:
		await _tree().process_frame


func _open(ascensions: int = 3, level: int = 400) -> Control:
	_saved_state = Game.state
	_saved_loop = Game.loop
	ActivePlay.reset()
	UiNav.reset()
	Game.state = make_state(first_ids(4), level, STAGE, 5)
	Game.state.ascension.count = ascensions
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	Game.stop()
	Game.call("_flush")
	return view


func _close(view: Control) -> void:
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	Game.state = _saved_state
	Game.loop = _saved_loop
	UiNav.reset()
	ActivePlay.reset()
	Layout.reset()


func _modes(view: Control) -> ModesView:
	return view.get_node("Overlays/Modes")


func _b(panel: ModesView, which: StringName) -> Button:
	return panel.gauntlet_button(which)


func _log_text(view: Control) -> String:
	return (view.get_node("LogPanel/BattleLog") as BattleLog).get_parsed_text()


## Fights the Gauntlet until `wave` is being fought, showing every event.
func _to_wave(wave: int) -> void:
	var guard := 0
	while Game.gauntlet != null and not Game.gauntlet.done and Game.gauntlet.wave < wave and guard < 200000:
		Game.loop.tick()
		guard += 1
	Game.call("_flush")


func test_the_gauntlet_is_locked_then_started_paused_resumed_and_abandoned() -> void:
	var locked := _open(0, 30)
	var gate := _modes(locked)
	gate.open()
	check(gate.gauntlet_status().begins_with("Locked: ascend %d times" % balance.gauntlet_unlock_ascensions), "a new save sees how to open it (%s)" % gate.gauntlet_status())
	check(gate.gauntlet_status().contains("(%d so far)" % GauntletRules.distinct_bosses(Game.state, catalog, balance)), "with its count so far")
	check(not _b(gate, &"_g_start").is_visible_in_tree(), "and no START")
	gate.close()
	_close(locked)
	var view := _open()
	var panel := _modes(view)
	var stage_label: Label = view.get_node("TopBar/StageLabel")
	var alert := (view.call("guide") as GuideStrip).alert_button()
	panel.open()
	check(panel.gauntlet_status().begins_with("Best wave: none"), "unlocked, it shows the best wave")
	var start := _b(panel, &"_g_start")
	check(start.is_visible_in_tree() and start.text == ModesView.G_START_TEXT and not start.disabled, "and offers START A RUN")
	check(not _b(panel, &"_g_resume").is_visible_in_tree() and not _b(panel, &"_g_pause").is_visible_in_tree() and not _b(panel, &"_g_abandon").is_visible_in_tree(), "and nothing else")
	ActivePlay.set_focused(false)
	panel.refresh_light()
	check(start.disabled and start.tooltip_text == ModesView.AWAY_TIP, "away: START is greyed with the reason")
	ActivePlay.set_focused(true)
	panel.refresh_light()
	start.pressed.emit()
	check(Game.gauntlet != null and not panel.visible, "START starts a run and closes the panel")
	check_eq(stage_label.text, "GAUNTLET 1/%d" % balance.gauntlet_waves, "the stage label counts the waves")
	check(alert.visible and alert.text.begins_with("IN THE GAUNTLET"), "the guide's alert says where the squad is")
	check(_log_text(view).contains("Gauntlet wave 1 of %d: %s." % [balance.gauntlet_waves, Game.gauntlet.boss.display_name]), "and the log names the boss")
	_to_wave(3)
	panel.open()
	check(panel.gauntlet_status().begins_with("IN THE GAUNTLET: wave 3 of %d, %s" % [balance.gauntlet_waves, Game.gauntlet.boss.display_name]), "MODES shows the wave and its boss")
	check(_b(panel, &"_g_pause").is_visible_in_tree() and _b(panel, &"_g_abandon").is_visible_in_tree() and not start.is_visible_in_tree(), "with PAUSE and ABANDON")
	check(panel.enter_button().tooltip_text == ModesView.RIFT_BUSY_TIP or not panel.enter_button().is_visible_in_tree(), "a rift waits for the Gauntlet to be paused")
	_b(panel, &"_g_pause").pressed.emit()
	check(Game.gauntlet == null, "PAUSE puts the run down")
	check_eq(stage_label.text, "STAGE %d" % STAGE, "the stage label is back")
	check(alert.visible and alert.text == (view.get(&"GAUNTLET_PAUSED_ALERT") as String) % 3, "the alert says a run waits at wave 3 (%s)" % alert.text)
	check(panel.gauntlet_status().begins_with("A run waits at wave 3 of %d" % balance.gauntlet_waves), "and so does MODES")
	var resume := _b(panel, &"_g_resume")
	check(resume.is_visible_in_tree() and resume.text == ModesView.G_RESUME_TEXT % 3, "with RESUME AT WAVE 3")
	check_eq(start.text, ModesView.G_RESTART_TEXT, "and START OVER beside it")
	resume.pressed.emit()
	check(Game.gauntlet != null and Game.gauntlet.wave == 3, "RESUME picks it up on wave 3")
	check_eq(stage_label.text, "GAUNTLET 3/%d" % balance.gauntlet_waves, "and the label counts on")
	panel.open()
	var abandon := _b(panel, &"_g_abandon")
	abandon.pressed.emit()
	check(Game.gauntlet != null and abandon.text == ModesView.G_ABANDON_CONFIRM, "ABANDON asks for a second press")
	abandon.pressed.emit()
	check(Game.gauntlet == null and not GauntletRules.has_run(Game.state), "the second press gives the run up")
	check_eq(Game.state.gauntlet_best_wave, 2, "its best wave stays on record")
	check(panel.gauntlet_status().contains("2 of %d" % balance.gauntlet_waves), "and MODES shows it")
	check(_log_text(view).contains("given up at wave 3"), "the log says how it ended")
	check(not alert.visible, "and no alert is left")
	panel.close()
	_close(view)


func test_carried_hp_shows_on_the_field() -> void:
	var view := _open()
	Game.start_gauntlet()
	Game.call("_flush")
	var fighters: Array[Combatant] = []
	for c: Combatant in Game.gauntlet.battle.combatants:
		if c.side == DefEnums.Side.PARTY:
			fighters.append(c)
	fighters[0].hp = fighters[0].max_hp / 4
	fighters[1].hp = 0
	Game.gauntlet.battle.set(&"_alive", PackedInt32Array([3, 1]))
	_to_wave(2)
	var slots: Array = view.call("party_slots")
	var hurt: UnitSlotView = slots[0]
	var down: UnitSlotView = slots[1]
	check(hurt.hp > 0 and hurt.hp < hurt.max_hp, "the hurt unit's bar starts the next wave short (%d of %d)" % [hurt.hp, hurt.max_hp])
	check_eq(down.hp, 0, "the fallen unit is shown down")
	check_eq((slots[2] as UnitSlotView).hp, (slots[2] as UnitSlotView).max_hp, "an unhurt unit is full")
	Game.abandon_gauntlet()
	_close(view)


func test_the_trophy_shelf_opens_with_the_first_milestone() -> void:
	var view := _open()
	var records: OverlayPanel = view.get_node("Overlays/Records")
	records.open()
	await _frames()
	var button: Button = records.call("trophies_button")
	check(button != null and button.is_visible_in_tree(), "Records has a TROPHIES button")
	button.pressed.emit()
	var shelf: TrophyShelf = records.call("trophy_shelf")
	await _frames()
	check(shelf.visible, "it opens the shelf")
	check(shelf.note_text().contains("wave %d of the Gauntlet" % balance.gauntlet_milestones[0]), "locked, it says how to open it")
	check_eq(shelf.shown(), 0, "and shows no boss")
	shelf.close()
	var roster := TrophyShelf.roster()
	Game.state.gauntlet_best_wave = balance.gauntlet_milestones[0]
	Game.state.boss_kills[roster[0].id] = 1
	Game.state.boss_kills[roster[5].id] = 4
	Game.state.boss_kills[roster[roster.size() - 1].id] = 2
	button.pressed.emit()
	await _frames()
	check_eq(shelf.note_text(), "", "open, the note is gone")
	check_eq(shelf.count_text(), TrophyShelf.COUNT_TEXT % [3, roster.size()], "it counts the bosses beaten (%s)" % shelf.count_text())
	check_eq(shelf.shown(), 3, "and three pedestals carry a boss")
	var first := shelf.find_child(String(roster[0].id), true, false)
	var missing := shelf.find_child(String(roster[1].id), true, false)
	check(first != null and (first as Control).tooltip_text == roster[0].display_name, "a beaten boss is named")
	check(missing != null and (missing as Control).tooltip_text == TrophyShelf.UNKNOWN_NAME, "one not beaten is not")
	check_eq(TrophyShelf.tile_text(1), TrophyShelf.KILLS_ONCE, "one kill reads once")
	check(TrophyShelf.tile_text(4).contains("4"), "more read their count")
	for css: Vector2 in PHONES:
		Layout.simulate(css, true)
		await _frames(4)
		var where := "%dx%d" % [int(css.x), int(css.y)]
		check(Layout.safe_rect().grow(1.0).encloses(shelf.frame().get_global_rect()), "%s: the shelf is inside the safe area" % where)
		Layout.reset()
		await _frames(2)
	shelf.close()
	records.close()
	_close(view)


func test_the_gauntlet_section_and_trophies_button_fit_phones() -> void:
	var view := _open()
	var panel := _modes(view)
	var records: OverlayPanel = view.get_node("Overlays/Records")
	for css: Vector2 in PHONES:
		Layout.simulate(css, true)
		await _frames(4)
		var where := "%dx%d" % [int(css.x), int(css.y)]
		var safe := Layout.safe_rect()
		panel.open()
		await _frames(3)
		var start := _b(panel, &"_g_start")
		check(start.is_visible_in_tree() and start.size.y >= Layout.touch_min() - 1.0 and start.size.x >= Layout.touch_min() - 1.0, "%s: START is thumb-sized" % where)
		check(start.get_global_rect().position.x >= safe.position.x - 1.0 and start.get_global_rect().end.x <= safe.end.x + 1.0, "%s: START is not off the side" % where)
		check(safe.grow(1.0).encloses(panel.frame().get_global_rect()), "%s: MODES is inside the safe area" % where)
		panel.close()
		records.open()
		await _frames(3)
		var trophies: Button = records.call("trophies_button")
		check(trophies.is_visible_in_tree() and trophies.size.y >= Layout.touch_min() - 1.0, "%s: TROPHIES is thumb-sized" % where)
		check(safe.grow(1.0).encloses(trophies.get_global_rect()), "%s: TROPHIES is on the screen" % where)
		check(not trophies.get_global_rect().intersects(records.close_button().get_global_rect()), "%s: and clear of the close button" % where)
		records.close()
		Layout.reset()
		await _frames(2)
	_close(view)
