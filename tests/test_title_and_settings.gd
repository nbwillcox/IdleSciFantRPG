extends "res://tests/test_case.gd"
## Title flow (starter pick, new run, leaving to the menu), Settings, and accent schemes.

const TITLE_SCENE: String = "res://src/scenes/title.tscn"
const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"


func _add(scene_path: String) -> Control:
	var view: Control = (load(scene_path) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	return view


func _remove(view: Control) -> void:
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()


func test_starter_choices_are_distinct_valid_and_seeded() -> void:
	var a := Recruiting.starter_choices(catalog, 99, balance)
	check_eq(a.size(), balance.starter_choices, "four choices")
	var seen: Dictionary[StringName, bool] = {}
	for id: StringName in a:
		check(catalog.find_unit(id) != null, "%s is a unit" % id)
		check(not seen.has(id), "%s appears once" % id)
		seen[id] = true
	check_eq(Recruiting.starter_choices(catalog, 99, balance), a, "same seed, same choices")
	var differs: bool = false
	for seed_number: int in range(100, 110):
		differs = differs or Recruiting.starter_choices(catalog, seed_number, balance) != a
	check(differs, "other seeds offer other units")


func test_new_run_starts_with_the_pick_and_others_stay_hireable() -> void:
	var picks := Game.starter_choices(7)
	Game.begin_new_run(picks[2], 7)
	check_eq(Game.state.roster.size(), 1, "one unit")
	check_eq(Game.state.roster[0].def_id, picks[2], "the chosen unit")
	check_eq(Game.state.stage.stage, balance.start_stage, "stage 1")
	check_eq(Game.state.gold, 0, "no gold")
	check(not Game.intro_seen, "welcome panel will show")
	Game.state.gold = 1_000_000
	for other: StringName in [picks[0], picks[1], picks[3]]:
		check_eq(Recruiting.check_hire(Game.state, other, catalog, balance), Recruiting.Result.OK, "%s can be hired later" % other)
	Game.leave_run()
	check(Game.state == null and Game.loop == null and not Game.running, "leaving drops the run")


func test_title_screen_menu_and_starter_select() -> void:
	var title := _add(TITLE_SCENE)
	title.call("_refresh_menu")
	var cont: Button = title.get("_continue")
	check(not cont.visible, "no Continue without a save (saving is off in tests)")
	title.call("_on_new_game")
	var starters: StarterSelect = title.get("_starters")
	check(starters.visible, "New Game opens the starter pick")
	check_eq(starters.get("_cards").size(), balance.starter_choices, "four cards")
	var begin: Button = starters.get("_begin")
	check(begin.disabled, "Begin waits for a pick")
	starters.select(1)
	check(not begin.disabled, "a pick enables Begin")
	check_eq(starters.selected_id(), Game.starter_choices(title.get("_seed"))[1], "picked the second card")
	starters.call("_on_back")
	check((title.get("_menu") as Control).visible, "Back returns to the menu")
	_remove(title)


func test_settings_apply_and_scheme_recolors_the_theme() -> void:
	var cyan := Palette.color(Palette.CYAN)
	var button_box := Palette.THEME.get_stylebox(&"hover", &"Button") as StyleBoxFlat
	check(button_box.border_color.is_equal_approx(cyan), "default accent on buttons")
	Settings.set_value(Settings.SCHEME, &"VIOLET")
	var violet := UiTheme.scheme_color(&"VIOLET")
	check(Palette.color(Palette.CYAN).is_equal_approx(violet), "Palette accent follows the scheme")
	check(Color(button_box.border_color, 1.0).is_equal_approx(violet), "button borders follow the scheme")
	check(Color(UiTheme.glass_material.get_shader_parameter(&"accent")).is_equal_approx(violet), "glass follows the scheme")
	Settings.set_value(Settings.SCHEME, balance.default_scheme)
	check(Palette.color(Palette.CYAN).is_equal_approx(cyan), "back to the default accent")
	Settings.set_value(Settings.GLASS_PCT, 30)
	check(is_equal_approx(float(UiTheme.glass_material.get_shader_parameter(&"density")), 0.3), "glass density applied")
	Settings.set_value(Settings.GLASS_PCT, balance.default_glass_pct)
	check_eq(UiTheme.scheme_ids().size(), 8, "eight schemes, three of them earned on the rift track")


func test_settings_panel_reflects_values_and_context() -> void:
	var title := _add(TITLE_SCENE)
	var panel: OverlayPanel = title.get("_settings")
	panel.open()
	check(not (panel.get("_main_menu") as Button).visible, "no Main Menu on the title screen")
	var checks: Dictionary = panel.get("_checks")
	(checks[Settings.DAMAGE_NUMBERS] as CheckButton).toggled.emit(false)
	check(not Settings.get_bool(Settings.DAMAGE_NUMBERS), "toggle writes the setting")
	Settings.set_value(Settings.DAMAGE_NUMBERS, true)
	panel.close()
	_remove(title)
	var battle := _add(BATTLE_SCENE)
	var in_game: OverlayPanel = battle.get_node("Overlays/Settings")
	in_game.open()
	check((in_game.get("_main_menu") as Button).visible, "Main Menu inside a run")
	in_game.close()
	_remove(battle)


func test_damage_numbers_setting_hides_floating_numbers() -> void:
	var battle := _add(BATTLE_SCENE)
	Game.stop()
	var ev := BattleEvent.make(BattleEvent.SPAWN, 0, balance.party_size, 0, 80, BattleEvent.FLAG_ENEMY)
	ev[BattleEvent.KEY_DEF] = &"rift_hound"
	Events.sim_event.emit(ev)
	var numbers: DamageNumberPool = battle.get_node("DamageNumbers")
	Settings.set_value(Settings.DAMAGE_NUMBERS, false)
	Events.sim_event.emit(BattleEvent.make(BattleEvent.HIT, 0, 0, balance.party_size, 5, 0))
	check_eq(numbers.active_count(), 0, "no number while disabled")
	Settings.set_value(Settings.DAMAGE_NUMBERS, true)
	Events.sim_event.emit(BattleEvent.make(BattleEvent.HIT, 0, 0, balance.party_size, 5, 0))
	check_eq(numbers.active_count(), 1, "number shown when enabled")
	_remove(battle)


func test_credits_carry_version_and_engine_license() -> void:
	check_eq(str(ProjectSettings.get_setting("application/config/version", "")), "1.0.0", "version 1.0.0")
	var title := _add(TITLE_SCENE)
	var credits: OverlayPanel = title.get("_credits")
	credits.open()
	var text: String = (credits.get("_text") as RichTextLabel).get_parsed_text()
	check(text.contains("1.0.0"), "credits show the version")
	check(text.contains("Godot Engine"), "credits name the engine")
	check(text.contains("Permission is hereby granted"), "the engine license text ships in game")
	check(text.contains("SIL Open Font License"), "font licenses credited")
	credits.close()
	_remove(title)
