extends "res://tests/test_case.gd"
## v0.9: lifetime records and save backup and restore.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"


func test_records_count_play() -> void:
	var state := make_state(first_ids(4), 60, 5, 21)
	var loop := StageLoop.new(balance, catalog, state)
	var kills: int = 0
	var gold: int = 0
	var victories: int = 0
	var skills: int = 0
	for _i: int in 6000:
		loop.tick()
		for ev: Dictionary in loop.outbox:
			match ev[BattleEvent.KEY_KIND]:
				BattleEvent.GOLD:
					kills += 1
					gold += int(ev[BattleEvent.KEY_VALUE])
				BattleEvent.VICTORY:
					victories += 1
				BattleEvent.SKILL:
					if int(ev[BattleEvent.KEY_SRC]) < balance.party_size:
						skills += 1
		loop.outbox.clear()
	check_eq(state.records.get(Records.TICKS, 0), 6000, "ticks")
	check_eq(state.records.get(Records.KILLS, 0), kills, "kills")
	check_eq(state.records.get(Records.GOLD, 0), gold, "gold earned")
	check_eq(state.records.get(Records.VICTORIES, 0), victories, "victories")
	check_eq(state.records.get(Records.SKILLS, 0), skills, "party skills used")
	check(victories > 0 and kills > 0, "the run played")
	var restored := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check_eq(restored.records, state.records, "records survive saves")
	state.run_start_stage = 1
	state.run_best_stage = balance.ascension_min_level
	AscensionRules.ascend(state, balance, catalog)
	check_eq(state.records.get(Records.KILLS, 0), kills, "records survive ascension")


func test_backup_round_trip_and_rejects_junk() -> void:
	Game.begin_new_run(Game.starter_choices(5)[0], 5)
	Game.state.gold = 4242
	Game.state.shards = 7
	var text := SaveService.export_text()
	check(not text.is_empty(), "a run exports")
	check(not text.contains("{"), "exported as one opaque line")
	var data := SaveService.import_text("  " + text + "\n")
	check_eq(int(data.get("gold", -1)), 4242, "gold comes back")
	check_eq(int(data.get("shards", -1)), 7, "shards come back")
	check(SaveService.import_text("").is_empty(), "empty rejected")
	check(SaveService.import_text("not a save").is_empty(), "junk rejected")
	check(SaveService.import_text(Marshalls.utf8_to_base64("{\"seed\": 1}")).is_empty(), "missing fields rejected")
	var future := data.duplicate()
	future["version"] = SaveService.SAVE_VERSION + 1
	check(SaveService.import_text(Marshalls.utf8_to_base64(JSON.stringify(future))).is_empty(), "newer saves rejected")
	check(not SaveService.write_data(data), "tests never write the save file")
	Game.leave_run()


func test_records_and_backup_panels_open() -> void:
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	Game.stop()
	(view.get_node("TopBar/MenuBar/RecordsButton") as Button).pressed.emit()
	var records: OverlayPanel = view.get_node("Overlays/Records")
	check(records.visible, "Records opens from the top bar")
	var values: Dictionary = records.get("_values")
	check_eq((values["ROSTER"] as Label).text, "%d / %d" % [Game.state.roster.size(), balance.roster_max], "shows the roster")
	records.close()
	var settings: OverlayPanel = view.get_node("Overlays/Settings")
	settings.emit_signal(&"backup_requested")
	var backup: OverlayPanel = view.get_node("Overlays/Backup")
	check(backup.visible, "Backup opens from Settings")
	check(not (backup.get("_export") as TextEdit).text.is_empty(), "shows the export line")
	backup.close()
	view.get_parent().remove_child(view)
	view.free()
