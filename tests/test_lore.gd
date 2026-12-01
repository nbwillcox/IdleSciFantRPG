extends "res://tests/test_case.gd"
## The lore log (ARCHITECTURE.md section 21, change 88): forty entries, each unlocked by what
## the save has done; announced only while the player is here; what time away earned waits for
## the return summary; saved, and an older save starts without it.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const FRAME: float = 1.0 / 60.0
const NOW: float = 1_800_000_000.0

var _saved_state: GameState
var _saved_loop: StageLoop
var _saved_running: bool = false
var _saved_intro: bool = true


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for _i: int in count:
		await _tree().process_frame


func _keep() -> void:
	_saved_state = Game.state
	_saved_loop = Game.loop
	_saved_running = Game.running
	_saved_intro = Game.intro_seen
	ActivePlay.reset()


func _restore() -> void:
	Game.stop()
	Game.state = _saved_state
	Game.loop = _saved_loop
	Game.running = _saved_running
	Game.intro_seen = _saved_intro
	Game.take_clock_note()
	ActivePlay.reset()
	UiNav.reset()
	Layout.reset()


func _fresh() -> GameState:
	var state := make_state(first_ids(2), 5, 1, 3)
	state.best_stage = 1
	return state


func _known(state: GameState) -> Array[StringName]:
	LoreRules.sync(state, catalog, balance)
	return state.lore


func test_forty_entries_tell_it_in_order() -> void:
	check_eq(catalog.lore.size(), 40, "forty entries")
	var ids: Dictionary[StringName, bool] = {}
	var kinds: Dictionary[int, int] = {}
	for def: LoreDef in catalog.lore:
		ids[def.id] = true
		kinds[def.trigger] = kinds.get(def.trigger, 0) + 1
		var sentences := def.text.count(". ") + def.text.count("? ") + 1
		check(sentences >= 2 and sentences <= 4, "%s is two to four sentences (%d)" % [def.id, sentences])
		check(not def.title.is_empty() and not LoreRules.hint(def, catalog, balance).is_empty(), "%s has a title and says how it is earned" % def.id)
	check_eq(ids.size(), 40, "no id twice")
	check_eq(kinds.size(), LoreDef.Trigger.size(), "every kind of trigger is used")
	check(catalog.validate().is_empty(), "the catalog is sound: %s" % ", ".join(catalog.validate()))
	check(_known(_fresh()).is_empty(), "a new run knows nothing yet")


func test_each_trigger_unlocks_its_entries() -> void:
	var state := _fresh()
	state.best_stage = 10
	check_eq(LoreRules.sync(state, catalog, balance), [&"first_watch"] as Array[StringName], "stage 10 unlocks the first entry")
	check(LoreRules.sync(state, catalog, balance).is_empty(), "once")
	check_eq(state.lore_unread, [&"first_watch"] as Array[StringName], "and it is unread")
	state.best_stage = 99
	check_eq(LoreRules.sync(state, catalog, balance), [&"the_tear", &"brass_and_spell"] as Array[StringName], "passing two marks at once unlocks both, in order")
	# Super bosses: different ones, by the kills the save counts.
	var supers: Array[StringName] = []
	for def: EnemyDef in catalog.enemies:
		if def.is_super:
			supers.append(def.id)
	check(supers.size() >= 3, "the catalog has super bosses")
	state.boss_kills[supers[0]] = 4
	check_eq(LoreRules.sync(state, catalog, balance), [&"the_wardens"] as Array[StringName], "the first super boss beaten")
	state.boss_kills[supers[1]] = 1
	state.boss_kills[supers[2]] = 1
	check_eq(LoreRules.sync(state, catalog, balance), [&"locks_on_a_door", &"what_is_locked"] as Array[StringName], "three different ones")
	for def: EnemyDef in catalog.enemies:
		if def.is_boss and not def.is_super:
			state.boss_kills[def.id] = 9
			break
	check(LoreRules.sync(state, catalog, balance).is_empty(), "an ordinary boss is no warden")
	# Mythics: the first of any, then each by name.
	state.mythic_kills[&"horolyth"] = 1
	check_eq(LoreRules.sync(state, catalog, balance), [&"the_uninvited", &"horolyth"] as Array[StringName], "a mythic slain unlocks the general entry and its own")
	for mythic: MythicDef in catalog.mythic_roster.mythics:
		state.mythic_kills[mythic.id] = 1
	var fresh := LoreRules.sync(state, catalog, balance)
	check(fresh.has(&"varkhul") and fresh.has(&"syzygy") and fresh.has(&"what_the_mythics_guard") and fresh.size() == 6, "all six unlock the rest and what they guard (%s)" % str(fresh))
	state.rift_tier = 3
	check_eq(LoreRules.sync(state, catalog, balance), [&"incursion", &"void_cores"] as Array[StringName], "rift tiers")
	state.transcends = 1
	check_eq(LoreRules.sync(state, catalog, balance), [&"transcendence"] as Array[StringName], "the first transcendence")
	state.mastery[state.roster[0].def_id] = MasteryRules.xp_for(MasteryRules.max_level(balance), balance)
	state.mastery[state.roster[1].def_id] = MasteryRules.xp_for(MasteryRules.max_level(balance) - 1, balance)
	check_eq(LoreRules.sync(state, catalog, balance), [&"mastery"] as Array[StringName], "the first awakened unit, and only an awakened one")
	# Everything at once.
	var all := _fresh()
	all.best_stage = 5000
	all.rift_tier = 99
	all.transcends = 9
	for id: StringName in supers:
		all.boss_kills[id] = 1
	for mythic: MythicDef in catalog.mythic_roster.mythics:
		all.mythic_kills[mythic.id] = 1
	for def: UnitDef in catalog.units:
		all.mastery[def.id] = MasteryRules.xp_for(MasteryRules.max_level(balance), balance)
	check_eq(LoreRules.sync(all, catalog, balance).size(), 40, "a save that has done everything holds all forty")
	check_eq(LoreRules.read_all(all), 40, "reading them clears the unread mark")
	check(all.lore_unread.is_empty() and all.lore.size() == 40, "and keeps the entries")


func test_lore_is_saved_and_an_older_save_starts_without_it() -> void:
	var state := _fresh()
	state.best_stage = 60
	LoreRules.sync(state, catalog, balance)
	state.lore_unread.remove_at(0)
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	var loaded := GameState.from_dict(data)
	check_eq([loaded.lore, loaded.lore_unread], [state.lore, state.lore_unread], "the log round-trips through a save")
	check(SaveMigrations.CURRENT >= 18, "the lore log arrived with save version 18")
	var old: Dictionary = data.duplicate(true)
	old.erase("lore")
	old["version"] = 17
	var moved := SaveMigrations.migrate(old)
	check_eq(int(moved["version"]), SaveMigrations.CURRENT, "a version 17 save is brought up to date")
	check(moved.get("lore") is Dictionary, "with a lore block")
	var fresh := GameState.from_dict(moved)
	check(fresh.lore.is_empty() and fresh.lore_unread.is_empty(), "and nothing unlocked yet")
	check_eq(LoreRules.sync(fresh, catalog, balance).size(), state.lore.size(), "what it had already earned unlocks the first time it is played")
	var odd: Dictionary = data.duplicate(true)
	odd["lore"] = {"known": "x", "unread": ["never_unlocked"]}
	var read := GameState.from_dict(odd)
	check(read.lore.is_empty() and read.lore_unread.is_empty(), "a mangled block reads as none, and nothing is unread that is not known")


func test_a_new_entry_is_announced_only_while_the_player_is_here() -> void:
	_keep()
	Game.state = _fresh()
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	Game.running = true
	var told: Array[StringName] = []
	var listen := func(id: StringName) -> void: told.append(id)
	Events.lore_unlocked.connect(listen)
	Game.state.best_stage = 10
	Game.sync_lore()
	check_eq(told, [&"first_watch"] as Array[StringName], "here, a new entry is announced")
	Game.sync_lore()
	check_eq(told.size(), 1, "once")
	ActivePlay.set_focused(false)
	Game.state.best_stage = 25
	Game.sync_lore()
	check(Game.state.lore.has(&"the_tear") and Game.state.lore_unread.has(&"the_tear"), "away from the window, the entry is unlocked and waits unread")
	check_eq(told.size(), 1, "but nothing is announced")
	Events.lore_unlocked.disconnect(listen)
	_restore()


func test_time_away_unlocks_nothing_until_the_return_summary() -> void:
	_keep()
	var state := make_state(first_ids(3), 20, 9, 99)
	state.best_stage = 9
	var loop := StageLoop.new(balance, catalog, state)
	for _n: int in 200:
		loop.tick()
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	data["version"] = SaveMigrations.CURRENT
	data["last_seen_unix"] = NOW - 7200.0
	var told: Array[StringName] = []
	var listen := func(id: StringName) -> void: told.append(id)
	Events.lore_unlocked.connect(listen)
	Game.load_run(data, NOW)
	check(Game.is_catching_up(), "two hours away queues the catch-up")
	var during: int = 0
	while Game.is_catching_up():
		ActivePlay.advance(FRAME)
		Game.call("_run_catch_up_chunk", balance.offline_chunk_ticks)
		if Game.is_catching_up():
			during = maxi(during, Game.state.lore.size())
	check(Game.state.best_stage >= 10, "the squad passed stage 10 while away (%d)" % Game.state.best_stage)
	check_eq(during, 0, "nothing was unlocked inside the catch-up")
	check(Game.state.lore.has(&"first_watch"), "it is unlocked when the catch-up ends")
	check_eq(int(Game.get("_last_summary").get("lore", 0)), Game.state.lore.size(), "and the return summary counts it")
	check(told.is_empty(), "without an announcement")
	var lines: Array[Array] = (load("res://src/view/offline_view.gd") as GDScript).call("notable_lines", Game.get("_last_summary"))
	var found := false
	for entry: Array in lines:
		found = found or str(entry[0]).contains("new lore entr")
	check(found, "the return screen has a line for it")
	Events.lore_unlocked.disconnect(listen)
	_restore()


func test_records_opens_the_log() -> void:
	_keep()
	Game.intro_seen = true
	UiNav.reset()
	var state := _fresh()
	state.best_stage = 30
	LoreRules.sync(state, catalog, balance)
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	Game.stop()
	Game.state = state
	Game.loop = StageLoop.new(balance, catalog, state)
	Game.call("_flush")
	var intro := view.get_node("Overlays/Intro") as OverlayPanel
	if intro.visible:
		intro.close()
	var records: OverlayPanel = view.get_node("Overlays/Records")
	records.open()
	await _frames()
	var button: Button = records.call("lore_button")
	var unread := state.lore_unread.size()
	var found := state.lore.size()
	check(unread >= 2, "the save has unread entries")
	check_eq(button.text, "LORE  ·  %d NEW" % unread, "Records' LORE button counts the unread entries")
	button.pressed.emit()
	await _frames()
	var panel: LoreView = records.call("lore_view")
	check(panel.visible and panel.title() == "LORE", "it opens the log")
	check_eq(panel.count_label().text, "%d of 40 entries found" % found, "which counts what is found")
	check_eq(panel.title_of(&"first_watch"), "NEW  ·  The First Watch", "an unread entry is marked NEW")
	check_eq(panel.text_of(&"first_watch"), catalog.find_lore(&"first_watch").text, "and shows its text")
	check_eq(panel.title_of(&"brass_and_spell"), LoreView.LOCKED_TITLE, "an entry not found shows no title")
	check_eq(panel.text_of(&"brass_and_spell"), "Reach stage 50.", "only how it is earned")
	check_eq(panel.text_of(&"varkhul"), "Slay a mythic you have not slain yet.", "a mythic's entry does not name it")
	check(state.lore_unread.is_empty(), "opening the log marks it read")
	check_eq(button.text, "LORE", "and the button stops counting")
	panel.close()
	await _frames()
	button.pressed.emit()
	await _frames()
	check_eq(panel.title_of(&"first_watch"), "The First Watch", "opened again, nothing is NEW")
	var log: BattleLog = view.get_node("LogPanel/BattleLog")
	Events.lore_unlocked.emit(&"the_tear")
	check(log.get_parsed_text().contains("New lore: The Tear."), "a new entry is one quiet line in the battle log")
	for css: Vector2 in [Vector2(360, 640), Vector2(844, 390)]:
		Layout.simulate(css, true)
		await _frames(4)
		var screen := panel.get_viewport_rect().size.x + 1.0
		check(panel.card(&"first_watch").get_global_rect().end.x <= screen and panel.card(&"first_watch").get_global_rect().position.x >= 0.0, "%d wide: an entry fits the screen" % int(css.x))
		check(button.get_global_rect().end.x <= screen, "%d wide: Records' LORE button is on the screen" % int(css.x))
		check(panel.scrolls_as_page(), "%d wide: the log scrolls" % int(css.x))
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	_restore()
