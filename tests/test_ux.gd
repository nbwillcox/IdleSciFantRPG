extends "res://tests/test_case.gd"
## Tooltips, the guarded reset-save button, and the first-run explainer.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"


func _open() -> Control:
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	return view


func _close(view: Control) -> void:
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()


func test_gear_tooltip_lists_every_stat() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var item := LootRoller.make_item(catalog.find_gear(&"arc_blade"), catalog.rarity(6), 40, 77, rng, balance)
	var text := GearText.tooltip(item, catalog, balance)
	check(text.begins_with(GearText.item_name(item, catalog)), "starts with the name")
	check(text.contains("item level 40"), "item level")
	check(text.contains("Weapon power +%d" % item.main_value), "main stat")
	for i: int in item.affix_abilities.size():
		check(text.contains("%s +%d (bonus)" % [UiFormat.ability_name(item.affix_abilities[i]), item.affix_values[i]]), "affix %d" % i)
	check_eq(item.special, true, "tier 6 is an artifact")
	check(text.contains("Artifact") and text.contains(Artifacts.line_for(item, catalog, balance))
		and text.contains("+%d%% damage" % balance.artifact_damage_pct), "artifact line")


func test_unit_tooltip_shows_scores_and_skills() -> void:
	var def := catalog.find_unit(&"orin_coilheart")
	var text := UnitText.unit_tooltip(def, 12, balance)
	check(text.contains("Orin Coilheart") and text.contains("Lv 12"), "name and level")
	var scores := Progression.abilities_at_level(def.abilities, 12, balance)
	check(text.contains("STR %d" % scores.strength), "level-12 strength")
	for skill: SkillDef in def.skills:
		check(text.contains(skill.display_name + ": " + skill.description), "skill %s" % skill.id)
	var boss := catalog.boss_enemies()[0]
	check(UnitText.enemy_tooltip(boss, 30, true).contains("BOSS"), "boss tag on enemies")


func test_battle_slots_get_tooltips() -> void:
	var view := _open()
	Game.stop()
	var ev := BattleEvent.make(BattleEvent.SPAWN, 0, 0, 0, 80, 0)
	ev[BattleEvent.KEY_DEF] = Game.state.roster[Game.state.party[0]].def_id
	Events.sim_event.emit(ev)
	var slot: UnitSlotView = view.call("party_slots")[0]
	check(slot.tooltip_text.contains(catalog.find_unit(ev[BattleEvent.KEY_DEF]).display_name), "party slot tooltip")
	check_eq(slot.mouse_filter, Control.MOUSE_FILTER_PASS, "slot receives hover")
	_close(view)


func test_reset_needs_two_presses_and_starts_fresh() -> void:
	var view := _open()
	Game.stop()
	Game.state.gold = 99999
	Game.state.stage.stage = 77
	Game.state.upgrades[&"bounty_contracts"] = 3
	Game.intro_seen = true
	var panel: OverlayPanel = view.get_node("Overlays/Settings")
	panel.open()
	var reset: Button = panel.call("reset_button")
	reset.pressed.emit()
	check(panel.call("is_armed"), "first press only arms")
	check_eq(Game.state.gold, 99999, "nothing erased yet")
	panel.close()
	check(not panel.call("is_armed"), "closing disarms")
	panel.open()
	reset.pressed.emit()
	reset.pressed.emit()
	check_eq(Game.state.gold, 0, "gold reset")
	check_eq(Game.state.stage.stage, balance.start_stage, "back to stage 1")
	check_eq(Game.state.roster.size(), 1, "only the starting unit")
	check(Game.state.upgrades.is_empty(), "upgrades erased")
	check(not Game.intro_seen, "explainer shows again")
	check((view.get_node("Overlays/Intro") as Control).visible, "explainer opened")
	_close(view)


func test_delete_save_respects_disabled_saving() -> void:
	var path := "user://test_reset_guard.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	var old_path := SaveService.save_path
	SaveService.save_path = path
	SaveService.delete_save()
	check(FileAccess.file_exists(path), "tests and dev runs never erase a save")
	SaveService.save_path = old_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_intro_flag_round_trips_and_defaults_to_seen() -> void:
	Game.settings_from_dict({})
	check(Game.intro_seen, "older saves skip the explainer")
	Game.intro_seen = false
	Game.settings_from_dict(Game.settings_to_dict())
	check(not Game.intro_seen, "flag saved with settings")
	var view := _open()
	Game.stop()
	var intro: OverlayPanel = view.get_node("Overlays/Intro")
	intro.open()
	check(intro.body.get_child_count() >= 5, "explainer has its lines and button")
	var text := ""
	for child: Node in intro.body.get_children():
		if child is Label:
			text += (child as Label).text
	check(text.contains("back %d stages" % balance.wipe_knockback), "numbers come from balance")
	intro.close()
	check(Game.intro_seen, "closing marks it seen")
	_close(view)


func test_panels_keep_rows_while_only_gold_ticks() -> void:
	var view := _open()
	Game.stop()
	Game.state.gold = 10
	var panel: OverlayPanel = view.get_node("Overlays/Recruit")
	panel.open()
	var first_row: Node = panel.call("recruit_rows")[0]
	var card: UpgradeCard = panel.call("card", catalog.upgrades[0].id)
	Game.state.gold = 20
	Events.state_changed.emit()
	check(is_instance_valid(first_row) and first_row.get_parent() != null, "rows survive a gold tick")
	check(str(panel.call(&"summary_text")).contains("20 GOLD"), "gold text still updates")
	check(card.buy_button().disabled, "nothing affordable yet")
	Game.state.gold = 1_000_000
	Events.state_changed.emit()
	check(not first_row.is_queued_for_deletion(), "the rows stay; affordability updates in place")
	check(not card.buy_button().disabled and card.status_text() == UpgradeCard.AVAILABLE_TEXT, "the card says it is affordable")
	panel.close()
	_close(view)
