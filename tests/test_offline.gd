extends "res://tests/test_case.gd"
## Background play (ARCHITECTURE.md section 14, "Offline"): time away is what the clock says
## passed, held to the cap; a clock that went backward earns nothing and the save is stamped
## again; a long absence is cut to the cap and the summary says so; the summary lists the gains
## and what mattered (bosses, artifacts, sales, discards, ascension opening).
##
## Tests that wait for a frame are coroutines (the runner awaits them).

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const OFFLINE_VIEW: GDScript = preload("res://src/view/offline_view.gd")
const OFFLINE_SCENE: String = "res://src/scenes/offline.tscn"
const TEST_SAVE: String = "user://test_offline_save.json"
const HOUR: int = 3600
const DAY: int = 86400
const NOW: float = 1800000000.0
const ARTIFACT_TIER: int = 6
const PHONES: Array[Vector2] = [Vector2(360, 640), Vector2(390, 844), Vector2(844, 390)]
const SLACK: float = 1.0

var _saved_state: GameState
var _saved_loop: StageLoop
var _saved_intro: bool = true


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for _i: int in count:
		await _tree().process_frame


## A played run as a save dictionary stamped `stamp`.
func _save(stamp: Variant, level: int = 20, stage: int = 25, seed_number: int = 99) -> Dictionary:
	var state := make_state(first_ids(3), level, stage, seed_number)
	state.gold = 4321
	var loop := StageLoop.new(balance, catalog, state)
	for _n: int in 500:
		loop.tick()
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	data["version"] = SaveMigrations.CURRENT
	data["last_seen_unix"] = stamp
	return data


func _keep() -> void:
	_saved_state = Game.state
	_saved_loop = Game.loop
	_saved_intro = Game.intro_seen


func _restore() -> void:
	Game.stop()
	Game.state = _saved_state
	Game.loop = _saved_loop
	Game.intro_seen = _saved_intro
	Game.take_clock_note()


# --- The clock -----------------------------------------------------------------------------------

func test_time_away_is_measured_capped_and_never_negative() -> void:
	var cap := balance.offline_cap_s
	var two_hours := OfflineRules.away(NOW, NOW - 2 * HOUR, cap)
	check(two_hours.away == 2 * HOUR and two_hours.played == 2 * HOUR and not two_hours.capped, "two hours away is two hours played")
	check(not two_hours.backward and not two_hours.invalid and not two_hours.needs_restamp(), "an ordinary absence needs nothing else")
	var at_cap := OfflineRules.away(NOW, NOW - cap, cap)
	check(at_cap.played == cap and not at_cap.capped, "exactly the cap is played whole and is not called capped")
	var long := OfflineRules.away(NOW, NOW - 3 * DAY, cap)
	check(long.away == 3 * DAY and long.played == cap and long.capped, "three days away plays the cap and says it was capped")
	var longer_cap := OfflineRules.away(NOW, NOW - 3 * DAY, cap + 4 * HOUR)
	check_eq(longer_cap.played, cap + 4 * HOUR, "a longer cap (Long Watch) plays more")
	var absurd := OfflineRules.away(NOW, 1.0, cap)
	check(absurd.played == cap and absurd.capped and absurd.away > 50 * 365 * DAY, "half a century away is still only the cap")
	var beyond := OfflineRules.away(1.0e18, 5.0, cap)
	check(beyond.played == cap and beyond.away == OfflineRules.MAX_AWAY_S, "an impossible span is held to a century and the cap")
	# The clock went backward: nothing is played, whatever the distance.
	for back: int in [1, 500, 10 * DAY]:
		var earlier := OfflineRules.away(NOW, NOW + back, cap)
		check(earlier.backward and earlier.backward_by == back and earlier.played == 0 and earlier.away == 0, "a clock %d s behind the save earns nothing" % back)
		check(earlier.needs_restamp(), "and the save must be stamped again")
	# A stamp that is not a time.
	for bad: Variant in [null, "yesterday", NAN, INF, -INF, -5.0, {}, []]:
		var none := OfflineRules.away(NOW, bad, cap)
		check(none.invalid and none.played == 0 and none.needs_restamp(), "a stamp of %s is not a time: nothing is played" % str(bad))
	check(OfflineRules.away(NAN, NOW, cap).invalid, "nor is a clock that reads nothing")
	# A stretch of live time (a tab that slept) follows the same cap and never runs backward.
	check_eq(OfflineRules.stretch(90.0, cap).played, 90, "ninety seconds asleep is ninety played")
	var slept := OfflineRules.stretch(5.0 * DAY, cap)
	check(slept.played == cap and slept.capped and slept.away == 5 * DAY, "five days asleep is the cap, and capped")
	for odd: float in [0.0, -30.0, NAN, INF]:
		check_eq(OfflineRules.stretch(odd, cap).played, 0, "a stretch of %s earns nothing" % str(odd))


func test_a_backward_clock_earns_nothing_and_the_save_is_stamped_again() -> void:
	_keep()
	var saved_path := SaveService.save_path
	var saved_enabled := SaveService.enabled
	SaveService.save_path = TEST_SAVE
	SaveService.enabled = true
	var data := _save(NOW + HOUR)
	Game.load_run(data, NOW)
	check(not Game.is_catching_up(), "a clock an hour behind the save queues no catch-up")
	check_eq(Game.state.gold, int(data["gold"]), "the gold is what was saved")
	check_eq(Game.state.stage.stage, int(data["stage"]), "and the stage")
	var note := Game.take_clock_note()
	check(note.contains("clock is earlier than your last save") and note.contains("no time away was counted"), "the player is told once (%s)" % note)
	check_eq(Game.take_clock_note(), "", "once")
	# The save was written again at once, with a new stamp, so the old future stamp is gone.
	var written: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	var restamped := float(written["last_seen_unix"])
	check(absf(restamped - Time.get_unix_time_from_system()) < 30.0, "the save carries the current time as its new reference")
	check_eq(int(written["gold"]), int(data["gold"]), "and the same run")
	# Measured from the new reference, time away counts again.
	Game.load_run(written, restamped + 1800.0)
	check(Game.is_catching_up(), "half an hour after the new stamp, half an hour is caught up")
	check_eq(int(Game.finish_catch_up_now()["seconds"]), 1800, "exactly that")
	# A few seconds of drift earn nothing either, quietly.
	Game.load_run(_save(NOW + 10.0), NOW)
	check(not Game.is_catching_up() and Game.take_clock_note().is_empty(), "ten seconds of drift: no gains and no notice")
	# A stamp that is not a time: no gains, a notice, a new stamp.
	Game.load_run(_save("soon"), NOW)
	check(not Game.is_catching_up(), "an unreadable stamp queues nothing")
	check(Game.take_clock_note().contains("could not be read"), "and says so")
	var again: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	check(again["last_seen_unix"] is float and float(again["last_seen_unix"]) > 0.0, "the save has a real stamp again")
	SaveService.delete_save() # The save and its last good copy.
	SaveService.save_path = saved_path
	SaveService.enabled = saved_enabled
	_restore()


func test_a_long_absence_is_cut_to_the_cap_and_the_summary_says_so() -> void:
	_keep()
	var cap := balance.offline_cap_s
	Game.load_run(_save(NOW - 3 * DAY), NOW)
	check_eq(Game.offline_cap_seconds(), cap, "no Long Watch: the cap is the balance's")
	var long := Game.finish_catch_up_now().duplicate(true)
	var long_gold := Game.state.gold
	var long_stage := Game.state.stage.stage
	check_eq(int(long["seconds"]), cap, "three days away plays eight hours")
	check_eq(int(long["away_seconds"]), 3 * DAY, "the summary knows how long it really was")
	check(bool(long["capped"]) and int(long["cap_seconds"]) == cap, "and that the cap cut it short")
	check_eq(OFFLINE_VIEW.status_line(long), "Away for 3d 0h. Offline progress is capped at 8h 00m, so 8h 00m of fighting was counted.", "the screen says so in words")
	# The gains are those of exactly the cap: time past it earns nothing.
	Game.load_run(_save(NOW - cap), NOW)
	var exact := Game.finish_catch_up_now().duplicate(true)
	check(not bool(exact["capped"]), "exactly eight hours is not capped")
	check_eq(Game.state.gold, long_gold, "three days earn what eight hours earn: the same gold")
	check_eq(Game.state.stage.stage, long_stage, "the same stage")
	for key: String in ["kills", "gold", "drops", "stages_cleared", "wipes", "level_ups", "boss_wins", "end_stage"]:
		check_eq(int(long[key]), int(exact[key]), "the same %s" % key)
	check_eq(OFFLINE_VIEW.status_line(exact), "Away for 8h 00m. Your party kept fighting.", "an absence within the cap reads plainly")
	# Long Watch raises the cap, and the summary names the new one.
	var watched := _save(NOW - 3 * DAY)
	watched["perks"] = {"long_watch": 2}
	Game.load_run(watched, NOW)
	var longer := Game.finish_catch_up_now()
	check_eq(int(longer["seconds"]), cap + 2 * HOUR, "two ranks of Long Watch play ten hours")
	check(OFFLINE_VIEW.status_line(longer).contains("capped at 10h 00m"), "and the screen names the ten-hour cap")
	# Two hours away is two hours, in full.
	Game.load_run(_save(NOW - 2 * HOUR), NOW)
	var short := Game.finish_catch_up_now()
	check(int(short["seconds"]) == 2 * HOUR and int(short["away_seconds"]) == 2 * HOUR and not bool(short["capped"]), "two hours away is two hours played")
	_restore()


# --- The summary ---------------------------------------------------------------------------------

func _victory(stage: int, flags: int) -> Dictionary:
	return BattleEvent.make(BattleEvent.VICTORY, 0, BattleEvent.NONE, BattleEvent.NONE, stage, flags)


func test_the_summary_counts_what_mattered() -> void:
	var summary := OfflineSummary.new()
	summary.add(_victory(9, 0))
	summary.add(_victory(10, BattleEvent.FLAG_BOSS))
	summary.add(_victory(20, BattleEvent.FLAG_BOSS))
	summary.add(_victory(100, BattleEvent.FLAG_BOSS | BattleEvent.FLAG_SUPER))
	var rng := RandomNumberGenerator.new()
	var piece := LootRoller.make_item(catalog.find_gear(&"arc_blade"), catalog.rarity(ARTIFACT_TIER), 30, 1, rng, balance)
	piece.effect = &"aegis"
	var drop := BattleEvent.make(BattleEvent.DROP, 0, piece.uid, BattleEvent.NONE, piece.tier, BattleEvent.FLAG_ARTIFACT)
	drop[BattleEvent.KEY_DEF] = piece.def_id
	drop[BattleEvent.KEY_ITEM] = piece.to_dict()
	summary.add(drop)
	var plain := BattleEvent.make(BattleEvent.DROP, 0, 2, BattleEvent.NONE, 2, 0)
	plain[BattleEvent.KEY_DEF] = &"arc_blade"
	summary.add(plain)
	summary.add(BattleEvent.make(BattleEvent.DISCARD, 0, 3, BattleEvent.NONE, 1, 0))
	summary.add(BattleEvent.make(BattleEvent.EQUIP, 0, 0, 0, 1, 0))
	summary.add(BattleEvent.make(BattleEvent.EQUIP, 0, 1, 0, 2, 0))
	summary.add(BattleEvent.make(BattleEvent.SELL, 0, 3, BattleEvent.NONE, 90, BattleEvent.FLAG_AUTO))
	summary.add(BattleEvent.make(BattleEvent.GOLD, 0, 0, 5, 40, 0))
	var out := summary.to_dict()
	check_eq(int(out["stages_cleared"]), 4, "four battles won")
	check_eq(int(out["boss_wins"]), 3, "three of them bosses")
	check_eq(int(out["super_wins"]), 1, "one a super boss")
	check_eq(out["boss_stages"], [10, 20, 100], "and at which stages")
	check_eq(int(out["boss_stage_count"]), 3, "three different stages")
	check_eq(int(out["drops"]), 2, "two pieces found")
	check_eq(int(out["artifacts"]), 1, "one an artifact")
	check_eq(out["artifact_finds"], [{"def": "arc_blade", "tier": ARTIFACT_TIER, "effect": "aegis"}], "kept by base and effect")
	check_eq(int(out["discarded"]), 1, "one piece thrown away")
	check_eq(int(out["equips"]), 2, "two put on")
	check(int(out["sold"]) == 3 and int(out["sold_gold"]) == 90, "three sold for 90")
	check_eq(int(out["gold"]), 130, "gold counts kills and sales together, as before")
	# Lists stop at LISTED_MAX; counts never do.
	for n: int in 20:
		summary.add(_victory(200 + n, BattleEvent.FLAG_BOSS))
		summary.add(drop)
	check_eq(summary.boss_wins, 23, "every boss win is counted")
	check_eq(summary.boss_stages.size(), OfflineSummary.LISTED_MAX, "but only the first few are listed")
	check(summary.artifacts == 21 and summary.artifact_finds.size() == OfflineSummary.LISTED_MAX, "the same for artifacts")
	# In words.
	var lines := PackedStringArray()
	for entry: Array in OFFLINE_VIEW.notable_lines(out):
		lines.append(str(entry[0]))
	check(lines.has("Bosses defeated: 3  (stages 10, 20, 100)"), "bosses, with their stages (%s)" % " | ".join(lines))
	check(lines.has("Super bosses among them: 1"), "the super boss")
	check(lines.has("Artifacts found: 1: Arc Blade (Aegis)"), "the artifact, by base and effect")
	check(lines.has("Upgrades put on by auto-equip: 2"), "auto-equip")
	check(lines.has("Auto-sold: 3 pieces for 90 gold"), "the sale")
	check(lines.has("Thrown away by a full bag: 1 piece. Sell junk or protect what matters."), "the discard, with what to do about it")
	var many := PackedStringArray()
	for entry: Array in OFFLINE_VIEW.notable_lines(summary.to_dict()):
		many.append(str(entry[0]))
	check(many[0].begins_with("Bosses defeated: 23  (stages 10, 20, 100, 200, 201, 202 and 17 more)"), "a long list says how many more (%s)" % many[0])
	# A squad knocked back past a boss beats it again on the way up: every win counts, and the
	# stage is named once.
	var again := OfflineSummary.new()
	for stage: int in [10, 20, 20, 20, 30, 20, 30]:
		again.add(_victory(stage, BattleEvent.FLAG_BOSS))
	check(again.boss_wins == 7 and again.boss_stage_count == 3, "seven wins at three stages (%d, %d)" % [again.boss_wins, again.boss_stage_count])
	check_eq(Array(again.boss_stages), [10, 20, 30], "each stage listed once")
	var again_lines: Array = OFFLINE_VIEW.notable_lines(again.to_dict())
	check_eq(str(again_lines[0][0]), "Bosses defeated: 7  (stages 10, 20, 30)", "and read that way")
	var once := OfflineSummary.new()
	once.add(_victory(10, BattleEvent.FLAG_BOSS))
	once.add(_victory(10, BattleEvent.FLAG_BOSS))
	check_eq(str(OFFLINE_VIEW.notable_lines(once.to_dict())[0][0]), "Bosses defeated: 2  (stage 10)", "one stage is one stage, however many wins")
	var ready := out.duplicate(true)
	ready["ascension_ready"] = true
	var ready_lines := PackedStringArray()
	for entry: Array in OFFLINE_VIEW.notable_lines(ready):
		ready_lines.append(str(entry[0]))
	check(ready_lines.has("Ascension is ready: a unit reached level %d." % balance.ascension_min_level), "ascension opening is called out")
	check(OFFLINE_VIEW.notable_lines(OfflineSummary.new().to_dict()).is_empty(), "a quiet absence lists nothing")
	# An older summary (a blitz tally, a hand-made one) without the new keys still reads.
	check(OFFLINE_VIEW.notable_lines({"seconds": 600, "kills": 3}).is_empty(), "missing keys read as nothing")
	check_eq(OFFLINE_VIEW.status_line({"seconds": 600}), "Away for 10m. Your party kept fighting.", "and the status still reads")


func test_a_real_absence_reports_its_bosses_and_ascension_opening() -> void:
	_keep()
	# A strong squad just before a boss: two hours away must beat it and say so.
	var strong := make_state(first_ids(balance.party_size), 40, 8, 7)
	var data: Dictionary = JSON.parse_string(JSON.stringify(strong.to_dict()))
	data["version"] = SaveMigrations.CURRENT
	data["last_seen_unix"] = NOW - 2 * HOUR
	Game.load_run(data, NOW)
	var summary := Game.finish_catch_up_now()
	check(int(summary["boss_wins"]) >= 1, "a strong squad beats bosses while away (%d)" % int(summary["boss_wins"]))
	check_eq(int((summary["boss_stages"] as Array)[0]), balance.boss_every, "the first at the first boss stage")
	check_eq(int(summary["boss_wins"]), int(Game.state.records.get(Records.BOSSES, 0)), "as many as the run's records say")
	check(int(summary["equips"]) > 0, "auto-equip put pieces on, and the summary counts them")
	check(bool(summary["ascension_ready"]), "ascension opened while away (a unit passed level %d)" % balance.ascension_min_level)
	check_eq(int(summary["highest_level"]), Game.state.highest_level(), "with the level reached")
	var words := PackedStringArray()
	for entry: Array in OFFLINE_VIEW.notable_lines(summary):
		words.append(str(entry[0]))
	check(words[0].begins_with("Bosses defeated: %s  (stage" % UiFormat.short_text(int(summary["boss_wins"]))), "the summary leads with the bosses (%s)" % words[0])
	check(words.has("Ascension is ready: a unit reached level %d." % balance.ascension_min_level), "and says ascension is ready")
	# A run that could already ascend is not told again.
	var veteran := make_state(first_ids(balance.party_size), balance.ascension_min_level + 5, 8, 7)
	var old: Dictionary = JSON.parse_string(JSON.stringify(veteran.to_dict()))
	old["version"] = SaveMigrations.CURRENT
	old["last_seen_unix"] = NOW - HOUR
	Game.load_run(old, NOW)
	check(not bool(Game.finish_catch_up_now()["ascension_ready"]), "a run that could already ascend is not told it just opened")
	_restore()


## Runs the queued catch-up the way the frame loop does: a chunk of ticks at a time.
func _catch_up_in_chunks() -> int:
	var chunks: int = 0
	while Game.is_catching_up():
		Game.call("_run_catch_up_chunk", balance.offline_chunk_ticks)
		chunks += 1
	return chunks


func test_an_absence_too_short_to_report_opens_no_screen() -> void:
	_keep()
	var offline: OverlayPanel = (load(OFFLINE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(offline)
	var seen: Array[int] = []
	var listen := func(done: int, _total: int) -> void: seen.append(done)
	Events.offline_progress.connect(listen)
	# Just under the least absence worth a report, and more ticks than one chunk runs: the case
	# that used to open the screen on its progress and leave it empty at 100%.
	var short := balance.offline_min_s - 5
	check(short * balance.ticks_per_second > balance.offline_chunk_ticks, "the short absence takes more than one chunk (%d s)" % short)
	var before := _save(NOW - short)
	Game.load_run(before, NOW)
	check(Game.is_catching_up(), "a short absence is still caught up")
	check(_catch_up_in_chunks() > 1, "over more than one chunk")
	await _frames()
	check(seen.is_empty(), "with no progress sent to the screen (%d)" % seen.size())
	check(not offline.visible, "so the return screen stays closed")
	check(int(Game.state.records.get(Records.TICKS, 0)) > int((before["records"] as Dictionary).get(Records.TICKS, 0)), "and the fighting it covered is kept")
	# An absence worth a report shows its progress and then its summary.
	Game.load_run(_save(NOW - 10 * balance.offline_min_s), NOW)
	_catch_up_in_chunks()
	await _frames()
	check(seen.size() > 1, "a reported absence sends its progress (%d)" % seen.size())
	check(offline.visible, "and the return screen opens")
	check(str(offline.call("status_text")).begins_with("Away for 10m"), "with its summary (%s)" % offline.call("status_text"))
	check(not (offline.call("line_texts") as PackedStringArray).is_empty(), "and its lines")
	Events.offline_progress.disconnect(listen)
	offline.close()
	offline.get_parent().remove_child(offline)
	offline.free()
	UiNav.reset()
	Layout.reset()
	_restore()


# --- The screen ------------------------------------------------------------------------------------

func _full_summary() -> Dictionary:
	return {"seconds": balance.offline_cap_s, "away_seconds": 3 * DAY, "capped": true, "cap_seconds": balance.offline_cap_s,
		"start_stage": 12, "end_stage": 47, "kills": 1840, "gold": 2345678, "drops": 412, "drops_by_tier": {1: 300, 2: 80, 6: 2},
		"stages_cleared": 96, "wipes": 21, "level_ups": 37, "unlocks": 1, "boss_wins": 9, "super_wins": 1, "mythic_wins": 0,
		"boss_stages": [20, 30, 40, 50, 60, 70], "boss_stage_count": 9, "artifacts": 2,
		"artifact_finds": [{"def": "arc_blade", "tier": 6, "effect": "aegis"}, {"def": "ember_sigil", "tier": 6, "effect": "keen_edge"}],
		"equips": 44, "sold": 120, "sold_gold": 9100, "discarded": 6, "ascension_ready": true, "highest_level": 51}


func test_the_return_screen_lists_gains_and_what_happened() -> void:
	_keep()
	Game.intro_seen = true
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	Game.stop()
	var offline: OverlayPanel = view.get_node("Overlays/Offline")
	var summary := _full_summary()
	Events.offline_finished.emit(summary)
	await _frames()
	check(offline.visible, "the summary shows on return")
	check_eq(str(offline.call("status_text")), "Away for 3d 0h. Offline progress is capped at 8h 00m, so 8h 00m of fighting was counted.", "it says the absence was capped")
	var lines: PackedStringArray = offline.call("line_texts")
	var text := "\n".join(lines)
	for want: String in ["Stages cleared: 96  (from stage 12, now stage 47)", "Enemies defeated: 1,840", "Gold earned: 2.3M", "Level-ups: 37", "Wipes: 21",
			"WHAT HAPPENED", "Bosses defeated: 9  (stages 20, 30, 40, 50, 60, 70 and 3 more)", "Super bosses among them: 1",
			"Artifacts found: 2: Arc Blade (Aegis), Ember Sigil (Keen Edge)", "Upgrades put on by auto-equip: 44",
			"Auto-sold: 120 pieces for 9,100 gold", "Thrown away by a full bag: 6 pieces. Sell junk or protect what matters.",
			"Ascension is ready: a unit reached level %d." % balance.ascension_min_level]:
		check(lines.has(want), "the summary says: %s (%s)" % [want, text.replace("\n", " | ")])
	check(text.contains("Gear found: 412"), "and the gear, by rarity")
	var frame := offline.frame().get_global_rect().grow(SLACK)
	check(frame.encloses(offline.close_button().get_global_rect()), "Close is inside the frame")
	offline.close()
	# A quiet half hour.
	Events.offline_finished.emit({"seconds": 1800, "stages_cleared": 3, "start_stage": 1, "end_stage": 4, "kills": 9, "gold": 120,
		"drops": 2, "drops_by_tier": {1: 2}, "level_ups": 1, "wipes": 0, "unlocks": 0})
	await _frames()
	var quiet: PackedStringArray = offline.call("line_texts")
	check_eq(str(offline.call("status_text")), "Away for 30m. Your party kept fighting.", "a short absence reads plainly")
	check(quiet.has("Nothing out of the ordinary."), "and says nothing unusual happened")
	offline.close()
	view.get_parent().remove_child(view)
	view.free()
	UiNav.reset()
	Layout.reset()
	_restore()


func test_the_return_screen_fits_phones() -> void:
	_keep()
	Game.intro_seen = true
	for css: Vector2 in PHONES:
		Layout.simulate(css, true)
		var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
		_tree().root.add_child(view)
		Game.stop()
		var offline: OverlayPanel = view.get_node("Overlays/Offline")
		Events.offline_finished.emit(_full_summary())
		await _frames()
		var where := "%dx%d" % [int(css.x), int(css.y)]
		var safe := Layout.safe_rect().grow(SLACK)
		check(offline.visible and safe.encloses(offline.frame().get_global_rect()), "%s: the summary fits the screen" % where)
		check(safe.encloses(offline.close_button().get_global_rect()), "%s: Close is on screen" % where)
		for child: Node in (offline.get("_lines") as VBoxContainer).get_children():
			var rect := (child as Control).get_global_rect()
			check(rect.position.x >= safe.position.x and rect.end.x <= safe.end.x, "%s: a line stays inside the screen sideways (%s)" % [where, (child as Label).text.left(30)])
		offline.close()
		view.get_parent().remove_child(view)
		view.free()
		UiNav.reset()
		Layout.reset()
	_restore()
