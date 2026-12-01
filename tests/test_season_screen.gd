extends "res://tests/test_case.gd"
## Weekly seasons on screen (ARCHITECTURE.md section 21, change 78): the section in MODES, the
## battle screen during a season run, the board in Records, and the badge on the title.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const TITLE_SCENE: String = "res://src/scenes/title.tscn"
const TEST_SAVE: String = "user://test_season_title.json"
const STAGE: int = 21
const PHONES: Array[Vector2] = [Vector2(360, 640), Vector2(390, 844), Vector2(844, 390)]

var _saved_state: GameState
var _saved_loop: StageLoop


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for _i: int in count:
		await _tree().process_frame


func _open() -> Control:
	_saved_state = Game.state
	_saved_loop = Game.loop
	ActivePlay.reset()
	UiNav.reset()
	Game.state = make_state(first_ids(4), 60, STAGE, 5)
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


func test_modes_shows_the_week_and_runs_the_season() -> void:
	var view := _open()
	var main := Game.state
	var panel := _modes(view)
	var stage_label: Label = view.get_node("TopBar/StageLabel")
	var alert := (view.call("guide") as GuideStrip).alert_button()
	panel.open()
	var week := main.season_week
	check_eq(week, SeasonRules.week_of(Time.get_unix_time_from_system()), "opening MODES brings the season to this week")
	var rules := SeasonRules.rules(week, catalog, balance)
	var text := panel.season_rules_text()
	check(text.contains(SeasonBoard.week_text(week)), "the section names the week (%s)" % text.get_slice("\n", 0))
	check(text.contains(catalog.find_unit(rules.starter).display_name), "its starter")
	for id: StringName in rules.banned:
		check(text.contains(catalog.find_unit(id).display_name), "and each banned unit")
	check(text.contains(rules.modifiers[0].display_name) and text.contains(rules.modifiers[0].text()), "and its modifier with what it does")
	check_eq(panel.season_status(), ModesView.S_IDLE_TEXT % [ModesView.NONE_TEXT, "3:00:00"], "no score yet, three hours left")
	var pay: String = (panel.get("_s_pay") as Label).text
	check_eq(pay.split("\n").size(), balance.season_thresholds.size(), "every threshold is listed")
	check(pay.contains(String(rules.theme)) and pay.contains("season badge"), "the last names the week's color and the badge")
	var button := panel.season_button()
	check(button.is_visible_in_tree() and button.text == ModesView.S_START_TEXT and not button.disabled, "START THE SEASON RUN is offered")
	ActivePlay.set_focused(false)
	panel.refresh_light()
	check(button.disabled and button.tooltip_text == ModesView.AWAY_TIP, "away: it is greyed with the reason")
	ActivePlay.set_focused(true)
	panel.refresh_light()
	button.pressed.emit()
	check(Game.in_season and not panel.visible, "it starts the run and closes the panel")
	check_eq(stage_label.text, "STAGE %d" % balance.start_stage, "the battle screen is at stage 1")
	check(not (view.get_node("Overlays/Intro") as Control).visible, "with no new-player welcome: this is not a new game")
	var shown := 0
	for slot: UnitSlotView in (view.call("party_slots") as Array):
		shown += int(slot.combatant_id != BattleEvent.NONE)
	check_eq(shown, 1, "with the starter alone on the field")
	check(alert.visible and alert.text.begins_with("SEASON RUN") and alert.text.contains("left"), "the guide's alert shows the time left (%s)" % alert.text)
	for _n: int in 3000:
		Game.loop.tick()
	Game.call("_flush")
	panel.open()
	check(panel.season_status().begins_with("IN THE SEASON RUN: stage %d" % Game.state.stage.stage), "MODES shows the run under way")
	check_eq(panel.season_button().text, ModesView.S_LEAVE_TEXT, "with LEAVE")
	check(not panel.gauntlet_button(&"_g_start").is_visible_in_tree(), "the Gauntlet is not offered from inside a season run")
	var reached := Game.state.best_stage
	panel.season_button().pressed.emit()
	check(not Game.in_season and Game.state == main, "LEAVE brings the main run back")
	check_eq(stage_label.text, "STAGE %d" % STAGE, "at its own stage")
	check(not alert.visible, "and the alert goes")
	check_eq(panel.season_button().text, ModesView.S_RESUME_TEXT, "the button now reads RESUME")
	check(panel.season_status().contains("stage %d" % reached), "and the section shows the week's best (%s)" % panel.season_status())
	main.season_done = true
	panel.refresh_light()
	check(panel.season_status().begins_with("This week's time is used up"), "with the time used up it says so")
	check(not panel.season_button().is_visible_in_tree(), "and offers no run")
	panel.close()
	_close(view)


func test_the_board_lists_weeks_newest_first_and_says_it_is_local() -> void:
	var view := _open()
	var records: OverlayPanel = view.get_node("Overlays/Records")
	records.open()
	await _frames()
	var button: Button = records.call("seasons_button")
	check(button != null and button.is_visible_in_tree(), "Records has a SEASONS button")
	button.pressed.emit()
	var board: SeasonBoard = records.call("season_board")
	await _frames()
	check(board.visible, "it opens the board")
	check(board.note_text().contains("no online services"), "which says scores stay on this device")
	check_eq(board.row_count(), 0, "empty before any season is played")
	board.close()
	var week := Game.state.season_week
	Game.state.season_best = {week: 44, week - 1: 71, week - 3: 12}
	Game.state.season_badges = 1
	button.pressed.emit()
	await _frames()
	check_eq(board.row_count(), 3, "one row per week with a score")
	var first := (board.get("_rows") as VBoxContainer).get_child(0)
	var labels := first.find_children("*", "Label", true, false)
	check((labels[0] as Label).text.contains("(this week)") and (labels[0] as Label).text.contains(SeasonBoard.week_text(week)), "this week first, named as such")
	check_eq((labels[1] as Label).text, SeasonBoard.SCORE_TEXT % 44, "with its score")
	check((board.get("_badges") as Label).visible and (board.get("_badges") as Label).text.ends_with("1"), "and the badges earned")
	check(SeasonBoard.week_text(SeasonRules.week_of(1_796_000_000.0)).begins_with("Week of "), "a week reads as a date")
	for css: Vector2 in PHONES:
		Layout.simulate(css, true)
		await _frames(4)
		var where := "%dx%d" % [int(css.x), int(css.y)]
		var safe := Layout.safe_rect()
		check(safe.grow(1.0).encloses(board.frame().get_global_rect()), "%s: the board is inside the safe area" % where)
		board.close()
		await _frames(2)
		var trophies: Button = records.call("trophies_button")
		for b: Button in [button, trophies, records.close_button()]:
			check(safe.grow(1.0).encloses(b.get_global_rect()), "%s: %s is on the screen" % [where, b.text if not b.text.is_empty() else "close"])
			check(b.size.y >= Layout.touch_min() - 1.0, "%s: %s is thumb-sized" % [where, b.text if not b.text.is_empty() else "close"])
		check(not button.get_global_rect().intersects(trophies.get_global_rect()) and not button.get_global_rect().intersects(records.close_button().get_global_rect()), "%s: the header's buttons do not overlap" % where)
		button.pressed.emit()
		Layout.reset()
		await _frames(2)
	board.close()
	records.close()
	_close(view)


func test_the_season_section_fits_phones() -> void:
	var view := _open()
	var panel := _modes(view)
	for css: Vector2 in PHONES:
		Layout.simulate(css, true)
		await _frames(4)
		var where := "%dx%d" % [int(css.x), int(css.y)]
		var safe := Layout.safe_rect()
		panel.open()
		await _frames(3)
		var button := panel.season_button()
		check(button.is_visible_in_tree() and button.size.y >= Layout.touch_min() - 1.0, "%s: the season button is thumb-sized" % where)
		check(button.get_global_rect().position.x >= safe.position.x - 1.0 and button.get_global_rect().end.x <= safe.end.x + 1.0, "%s: and not off the side" % where)
		check(safe.grow(1.0).encloses(panel.frame().get_global_rect()), "%s: MODES is inside the safe area" % where)
		panel.close()
		Layout.reset()
		await _frames(2)
	_close(view)


func test_the_title_shows_season_badges_beside_the_run() -> void:
	var saved_state: GameState = Game.state
	var saved_path := SaveService.save_path
	var saved_enabled := SaveService.enabled
	SaveService.save_path = TEST_SAVE
	SaveService.enabled = true
	Game.state = make_state(first_ids(2), 30, 12, 3)
	Game.state.season_badges = 2
	check(SaveService.save_now(), "a save with two badges is written")
	var title: Control = (load(TITLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(title)
	await _frames()
	var detail: Label = title.get("_continue_detail")
	check(detail.text.contains("2 season badges"), "the title's Continue line counts them (%s)" % detail.text)
	Game.state.season_badges = 0
	SaveService.save_now()
	title.call("_refresh_menu")
	check(not detail.text.contains("season badge"), "and says nothing without any")
	title.get_parent().remove_child(title)
	title.free()
	SaveService.delete_save()
	SaveService.save_path = saved_path
	SaveService.enabled = saved_enabled
	Game.state = saved_state
	UiNav.reset()
