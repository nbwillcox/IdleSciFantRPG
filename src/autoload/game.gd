extends Node
## Owns the run (GameState + StageLoop) and drives it from frame time: ticks_per_second x speed.
## Publishes sim events through Events and applies commands from views.
##
## Loads the save on start and catches up offline time (capped) in chunks, then shows a
## summary. A long frame gap (hidden browser tab) is caught up the same way.
##
## A boss victory stops that frame's ticks so the view can call hold(): the sim then waits
## (real time, any speed) while the boss defeat sequence and fanfare play. Purely
## presentational: the sim's ticks and results are the same with or without a hold.
##
## Speeds unlock by ascending (SpeedRules): every run starts at the first of speed_options, and a
## locked speed cannot be picked. The chosen speed only paces this driver; offline catch-up and
## blitz rushes never read it.
##
## A boss battle's first tick also ends its frame, so the view can hold() the fight while the
## boss makes its entrance. hold_through() waits like hold(), less the intermission still to
## run, measured at the current speed each frame: the next battle then starts as a boss's
## fanfare ends, whatever speed the player picks meanwhile.
##
## Every sim event is also shown: Events.show_event carries the same events in the same order,
## paced by BeatQueue so a cast reads before its hits (views and Audio listen there). Beats
## shrink with the speed and under reduce motion; a blitz rush, catch-up, and a stopped driver
## show everything at once. A boss battle's start and a boss win also wait for the queue to
## empty before the next tick, so the view's hold is asked for before the fight moves on.
##
## Blitz (unlocked by ascending): a rush to the next boss runs the ticks at blitz_speed instead
## of the chosen speed, then play returns to that speed for the boss. Only real time changes.
## Auto blitz (from the second ascension, saved with the run's settings) starts a rush by
## itself at the start of every battle where one can start.
##
## Dev-only user args (after `--` on the command line): --seed=N, --party=N, --stage=N,
## --level=N, --gold=N, --regroup=N (wins still owed after a wipe), --ascensions=N, --blitz
## (starts a rush at once), --auto-blitz, --shards=N, --perks=id:level,id:level (Rift Perk
## levels), --new. These are the run-setup ones (DEV_ARGS): they shape a new run and skip the
## title. --offline=N simulates N seconds away at start (preview of the catch-up summary).
## A launch with any dev argument, these or a view-only one (--open=, --offline=, --nav=,
## --layout=, --title=, --scheme=, --env=, ...), is a dev run (DevRun): saving is off before
## the first scene (SaveService), nothing is loaded, and the run is a fresh one. With
## --save=user://probe_... the dev run has a save of its own instead: it loads when it is
## there, and the run-setup args shape only a new run (none there yet, or --new).

const SEED_ARG: String = "--seed="
const PARTY_ARG: String = "--party="
const STAGE_ARG: String = "--stage="
const LEVEL_ARG: String = "--level="
const GOLD_ARG: String = "--gold="
const REGROUP_ARG: String = "--regroup="
const NEW_ARG: String = "--new"
const ARTIFACTS_ARG: String = "--artifacts="
const ASCENSIONS_ARG: String = "--ascensions="
const BLITZ_ARG: String = "--blitz"
const AUTO_BLITZ_ARG: String = "--auto-blitz"
const SHARDS_ARG: String = "--shards="
const PERKS_ARG: String = "--perks="
const MYTHIC_ARG: String = "--mythic=" ## The first battle meets this mythic boss (varkhul, pyrathrax).
const RIFT_ARG: String = "--rift" ## Dev: open a Rift Incursion at once.
const TRANSCENDS_ARG: String = "--transcends=" ## Dev: the run has transcended this many times.
const FRAGMENTS_ARG: String = "--fragments=" ## Dev: Star Fragments on hand.
const STARS_ARG: String = "--stars=" ## Dev: stars owned, by id with commas, or "all".
const MANUAL_SPEED: int = 1 ## Manual command plays at 1x.
const MANUAL_SPEED_TEXT: String = "Manual mode plays at 1x."
const MANUAL_AWAY_TEXT: String = "Manual command needs you here: press a key or tap first."
const REBALANCE_NOTE: String = "The rift grew stronger. Your squad regrouped at stage %d."
const CLOCK_BACKWARD_NOTE: String = "This device's clock is earlier than your last save, so no time away was counted. The save now uses the current time."
const CLOCK_INVALID_NOTE: String = "The save's time stamp could not be read, so no time away was counted. The save now uses the current time."
const RELICS_ARG: String = "--relics=" ## Unit 0 wears the first relics of the mythic roster (by roster order).
const AWAKEN_ARG: String = "--awaken=" ## Dev: every relic the run holds is at this awakening tier.
const ECHOES_ARG: String = "--echoes=" ## Dev: Mythic Echoes on hand.
const CORES_ARG: String = "--cores=" ## Dev: Void Cores on hand.
const MASTERY_ARG: String = "--mastery=" ## Dev: every unit is at this mastery level.
const MATERIALS_ARG: String = "--materials=" ## Dev: this many of every crafting material.
const EXPEDITIONS_ARG: String = "--expeditions=" ## Dev: the first N reserve units are out, to the first N destinations; "back" as the count's suffix (2back) has them returned.
const MYTHIC_KILLS_ARG: String = "--mythic-kills=" ## Dev: the first N mythics of the roster have this many kills (N:kills, e.g. 1:3).
## A hold_through() wait ends once it is within this of the intermission still to run.
const COVER_SLACK_S: float = 0.02
const USEC_PER_MS: int = 1000
const SECONDS_PER_HOUR: int = 3600
const SPEED_LOCK_TEXT: String = "%dx unlocks at Ascension %d."
const DEV_ARGS: Array[String] = [SEED_ARG, PARTY_ARG, STAGE_ARG, LEVEL_ARG, GOLD_ARG, REGROUP_ARG, NEW_ARG, ARTIFACTS_ARG, ASCENSIONS_ARG, BLITZ_ARG, AUTO_BLITZ_ARG,
	SHARDS_ARG, PERKS_ARG, MYTHIC_ARG, RELICS_ARG]

var state: GameState
var loop: StageLoop
var speed_index: int = 0
var running: bool = false
## The pause menu is open: the tick driver waits (no ticks, no hold countdown). Presentation
## only, like hold(): ticks and results are the same with or without it.
var paused: bool = false
## False until the player dismisses the first-run explainer. Saved with the settings.
var intro_seen: bool = true
## Auto blitz: rushes start by themselves (from blitz_auto_ascensions). Saved with the settings.
var auto_blitz: bool = false

var _tick_budget: float = 0.0
var _catchup_left: int = 0
var _catchup_total: int = 0
var _catchup_seconds: int = 0
var _catchup_report: bool = false
var _catchup_away: OfflineRules.Away ## What the time away measured (the cap, a backward clock).
var _catchup_ready_before: bool = false ## Whether the run could already ascend when catch-up began.
## A note for the player about the save's clock (a backward clock, a stamp that could not be
## read): the battle screen shows it once (take_clock_note).
## Manual command mode (set_manual): the player gives each unit its command. Never saved: a
## run always loads in AUTO, and time away is always fought in AUTO.
var manual: bool = false
## The Rift Incursion being fought (null outside one). While it runs it stands in for the stage
## loop (`loop` is the rift), and the stage loop waits in `_main_loop`, untouched.
var rift: RiftRun = null
## The Gauntlet run being fought (null outside one); it stands in for the stage loop as a rift does.
var gauntlet: GauntletRun = null
## A weekly season run is on screen: `state` and `loop` are the season's own, and the main
## run waits, untouched, in `_season_main` / `_season_main_loop` (save_state() is always the
## main one).
var in_season: bool = false
var _season_main: GameState = null
var _season_main_loop: StageLoop = null
var _main_loop: StageLoop = null
var _clock_note: String = ""
## Set when a run from before the enemy power curve was moved back on load (Rebalance): the
## battle screen and the return summary say so once (take_rebalance_note).
var _rebalance_note: String = ""
var _summary: OfflineSummary
var _last_summary: Dictionary = {}
var _hold_left: float = 0.0
## A wait that ends early by the intermission still to run (hold_through).
var _cover_left: float = 0.0
## Paces Events.show_event (see BeatQueue).
var _beats: BeatQueue = BeatQueue.new()
## Ticks wait until every event so far has been shown (a boss battle's start, a boss win).
var _wait_for_show: bool = false
## True while an ascension is being applied: a second call in that time does nothing.
var _ascending: bool = false
var _transcending: bool = false


func _ready() -> void:
	_beats.configure(Data.balance)
	Events.sim_event.connect(_on_sim_event)


## Hands a sim event on to be shown: now, or when the beats ahead of it have passed.
func _on_sim_event(ev: Dictionary) -> void:
	var scale := beat_scale()
	if scale <= 0.0:
		_show_all(_beats.flush())
		Events.show_event.emit(ev)
	elif _beats.push(ev, scale):
		Events.show_event.emit(ev)


## How long beats run now, against their length in the balance: 1 at 1x, less at faster speeds
## and under reduce motion, 0 (everything shows at once) while the driver is stopped, time away
## is caught up, or a blitz rush runs.
func beat_scale() -> float:
	if not running or is_catching_up() or is_blitzing():
		return 0.0
	var scale := 1.0 / speed_multiplier()
	if Settings.get_bool(Settings.REDUCE_MOTION):
		scale *= float(Data.balance.beat_reduced_pct) / IntMath.PERCENT
	return scale


## Events still waiting to be shown.
func shows_pending() -> int:
	return _beats.pending()


func _show_all(events: Array[Dictionary]) -> void:
	for ev: Dictionary in events:
		Events.show_event.emit(ev)
## The blitz state last published through Events.blitz_changed.
var _blitz_on: bool = false


## Starts the idle loop, creating a new run if there is none.
func start() -> void:
	if loop == null:
		_open_run(OS.get_cmdline_user_args())
		if OS.get_cmdline_user_args().has(RIFT_ARG) and state != null:
			state.rift_next_at = 1 # Dev: a rift opens after the first second of play.
	if not ActivePlay.active_changed.is_connected(_on_active_changed):
		ActivePlay.active_changed.connect(_on_active_changed)
	running = true
	release_hold() # A wait left by an earlier battle screen means nothing to this one.
	_beats.clear()
	_wait_for_show = false
	fit_speed()
	EnvDirector.start()
	if _arg_int("--offline=", 0) > 0 and not is_catching_up():
		begin_catch_up(_arg_int("--offline=", 0))
	Events.speed_changed.emit(speed_multiplier())
	_flush()
	Events.state_changed.emit()
	if OS.get_cmdline_user_args().has(BLITZ_ARG):
		start_blitz.call_deferred() # After the battle view is ready, so it shows the start.
	if OS.get_cmdline_user_args().has(AUTO_BLITZ_ARG):
		set_auto_blitz.call_deferred(true)


## Loads the save, or starts a new run when there is none. `args` are the launch's user
## arguments. In a dev run without a save of its own saving is already off (SaveService), so
## nothing loads and the run is new. On a dev run's own save (--save=), --new starts over even
## when a save is there, and a new run is written at once, so the file always holds the run
## that is being played.
func _open_run(args: PackedStringArray) -> void:
	var start_over := SaveService.probe and args.has(NEW_ARG)
	var data: Dictionary = {} if start_over else SaveService.load_save()
	if not data.is_empty():
		load_run(data, Time.get_unix_time_from_system())
		return
	if start_over:
		SaveService.delete_save()
	SaveService.set_aside_newer() # A newer version's save is kept, never written over.
	_new_run()
	intro_seen = DevRun.is_dev(args)
	if SaveService.probe:
		SaveService.save_now()


## Stops the driver. A hold belongs to the screen that asked for it, so it ends here too, and
## whatever was still waiting to be shown shows at once.
func stop() -> void:
	running = false
	set_manual(false)
	if in_season: # The battle screen is going: the season run is folded into the main save and the main run is back.
		save_state()
		_swap_back_from_season()
	if rift != null or gauntlet != null: # A mode does not outlive the battle screen (a Gauntlet run stays in the save).
		if rift != null:
			rift.leave()
		loop = _main_loop
		_main_loop = null
		rift = null
		gauntlet = null
	release_hold()
	_wait_for_show = false
	_show_all(_beats.flush())


## Pauses the tick driver for `seconds` of real time (the longest pending hold wins).
func hold(seconds: float) -> void:
	_hold_left = maxf(_hold_left, seconds)


## Waits like hold(), but for a sequence the next battle must not cut off (a boss's fall and
## fanfare): the driver stays put until `seconds` have shrunk to what the intermission before
## the next battle still takes at the current speed, then lets that intermission run under the
## sequence's end. A speed change meanwhile is followed frame by frame.
func hold_through(seconds: float) -> void:
	_cover_left = maxf(_cover_left, seconds)


func is_holding() -> bool:
	return hold_left() > 0.0


## Real seconds the driver still waits before its next tick.
func hold_left() -> float:
	var cover := _cover_left - seconds_to_next_battle()
	return maxf(_hold_left, cover if cover > COVER_SLACK_S else 0.0)


func release_hold() -> void:
	_hold_left = 0.0
	_cover_left = 0.0


## Real seconds from now to the next battle's first tick, were ticks to run from here at the
## current speed: the intermission left, or a whole one while a battle is on.
func seconds_to_next_battle() -> float:
	if loop == null:
		return 0.0
	var b := Data.balance
	var ticks := loop.intermission_left() if loop.phase == StageLoop.Phase.INTERMISSION else b.intermission_ticks
	return float(ticks) / float(b.ticks_per_second * tick_multiplier())


## Restores a run from a save dictionary and queues catch-up for the time since it was saved.
func load_run(data: Dictionary, now_unix: float) -> void:
	state = GameState.from_dict(data)
	Artifacts.repair(state, Data.catalog) # An artifact flag only counts on an artifact tier.
	_rebalance_note = ""
	if state.rebalance_pending:
		var stood := state.stage.stage
		var fitted := Rebalance.settle(state, Data.catalog, Data.balance)
		if fitted < stood:
			_rebalance_note = REBALANCE_NOTE % fitted
	loop = StageLoop.new(Data.balance, Data.catalog, state)
	EnvDirector.from_dict(data.get("env", {}))
	settings_from_dict(data.get("settings", {}))
	# Time away is what the clock says passed since the save's stamp, held to the cap. A clock
	# that went backward (or a stamp that is no time at all) earns nothing, and the save is
	# stamped again at once so the next load measures from now.
	var away := OfflineRules.away(now_unix, data.get("last_seen_unix", now_unix), offline_cap_seconds())
	_clock_note = ""
	# A run from before achievements is given, quietly, the ones its state already meets.
	check_achievements(false)
	if away.needs_restamp():
		if away.invalid or away.backward_by >= Data.balance.offline_min_s:
			_clock_note = CLOCK_INVALID_NOTE if away.invalid else CLOCK_BACKWARD_NOTE
		SaveService.save_now()
		return
	_begin_catch_up(away)


## Queues `seconds` of 1x sim time (capped at offline_cap_s plus Long Watch), run in chunks
## over frames. The summary says so when the cap cut the time short.
func begin_catch_up(seconds: float) -> void:
	_begin_catch_up(OfflineRules.stretch(seconds, offline_cap_seconds()))


## Gives the run every achievement its state has met and not been given. With `announce`, each
## is sent to the screen (Events.achievement_unlocked) and the save is written; without, it is
## recorded quietly (a save being loaded). A platform adapter, when there is one, is told
## either way. Returns how many were given.
func check_achievements(announce: bool = true) -> int:
	if in_season: # A season run earns none: achievements belong to the main run.
		return 0
	if state == null:
		return 0
	var given: int = 0
	for def: AchievementDef in Achievements.newly_met(state, Data.catalog, Data.balance):
		given += int(_give_achievement(def.id, announce))
	if given > 0 and announce:
		SaveService.save_now()
	return given


func _give_achievement(id: StringName, announce: bool) -> bool:
	if not Achievements.award(state, id):
		return false
	PlatformServices.unlock(id)
	if announce:
		Events.achievement_unlocked.emit(id)
	return true


## A boss fell on the first attempt (the sim's first_try event) while the battle was being
## played live at 1x: the one achievement the sim cannot judge, because only the driver knows
## the speed. Catch-up never comes here, and a blitz rush never fights a boss.
func _note_first_try_boss() -> void:
	if is_catching_up() or is_blitzing() or tick_multiplier() != Data.balance.speed_options[0]:
		return
	for def: AchievementDef in Data.catalog.achievements:
		if def.kind == AchievementDef.Kind.FIRST_TRY_BOSS_1X and _give_achievement(def.id, true):
			SaveService.save_now()


## The battle screen's one-time note about the save's clock ("" when there is none).
## The line that tells the player, once, that the run was moved back when the enemies grew
## stronger ("" when it was not). Reading it does not clear it: rebalance_note_shown() does.
func rebalance_note() -> String:
	return _rebalance_note


func rebalance_note_shown() -> void:
	_rebalance_note = ""


func take_clock_note() -> String:
	var note := _clock_note
	_clock_note = ""
	return note


func _begin_catch_up(away: OfflineRules.Away) -> void:
	var b := Data.balance
	var capped := away.played
	if capped <= 0:
		return
	set_manual(false) # Time away is always fought in AUTO.
	leave_rift() # And always on the stages.
	pause_gauntlet()
	leave_season()
	_catchup_away = away
	_catchup_ready_before = AscensionRules.can_ascend(state, b)
	_catchup_seconds = capped
	release_hold()
	_catchup_total = capped * b.ticks_per_second
	_catchup_left = _catchup_total
	_catchup_report = capped >= b.offline_min_s
	_summary = OfflineSummary.new()
	_summary.start_stage = state.stage.stage
	_summary.end_stage = state.stage.stage
	EnvDirector.pass_time(capped)


func is_catching_up() -> bool:
	return _catchup_left > 0


## Runs any queued catch-up to the end right now (tests and short gaps).
func finish_catch_up_now() -> Dictionary:
	while _catchup_left > 0:
		_run_catch_up_chunk(_catchup_left)
	return _last_summary


## Per-run settings saved with the run. Player preferences live in the Settings autoload.
func settings_to_dict() -> Dictionary:
	return {"speed_index": speed_index, "intro_seen": intro_seen, "auto_blitz": auto_blitz}


## A stored speed the run has not unlocked falls back to the fastest unlocked one at or below it.
func settings_from_dict(d: Dictionary) -> void:
	speed_index = SpeedRules.clamp_index(_ascensions(), int(d.get("speed_index", 0)), Data.balance)
	intro_seen = bool(d.get("intro_seen", true))
	auto_blitz = bool(d.get("auto_blitz", false))
	# Saves from before the settings file kept the volumes here; carry them over once.
	var audio: Dictionary = d.get("audio", {})
	if not audio.is_empty() and not Settings.had_file():
		Settings.set_value(Settings.MUSIC_PCT, int(audio.get("music_pct", Settings.get_int(Settings.MUSIC_PCT))))
		Settings.set_value(Settings.SFX_PCT, int(audio.get("sfx_pct", Settings.get_int(Settings.SFX_PCT))))


## Picks a speed. A locked speed (SpeedRules) is refused and nothing changes; returns whether
## `index` is now the speed.
func set_speed(index: int) -> bool:
	var wanted := clampi(index, 0, Data.balance.speed_options.size() - 1)
	var ok := speed_unlocked(wanted)
	if ok:
		speed_index = wanted
	Events.speed_changed.emit(speed_multiplier())
	return ok


## Steps to the next unlocked speed, faster (+1) or slower (-1). Returns false when there is
## none that way.
func step_speed(direction: int) -> bool:
	var index := SpeedRules.step(_ascensions(), speed_index, direction, Data.balance)
	if index == speed_index:
		return false
	return set_speed(index)


func speed_multiplier() -> int:
	return Data.balance.speed_options[speed_index]


func speed_unlocked(index: int) -> bool:
	return SpeedRules.is_unlocked(_ascensions(), index, Data.balance)


## Holds the chosen speed to what the run has unlocked (after a load, a reset, or a new run).
func fit_speed() -> void:
	var index := SpeedRules.clamp_index(_ascensions(), speed_index, Data.balance)
	if index != speed_index:
		speed_index = index
		Events.speed_changed.emit(speed_multiplier())


## Why speed `index` cannot be picked yet ("2x unlocks at Ascension 1."), or "" when it can.
func speed_lock_text(index: int) -> String:
	if manual and index > 0 and index < Data.balance.speed_options.size():
		return MANUAL_SPEED_TEXT
	if index < 0 or index >= Data.balance.speed_options.size() or speed_unlocked(index):
		return ""
	return SPEED_LOCK_TEXT % [Data.balance.speed_options[index], SpeedRules.unlock_at(index, Data.balance)]


## The slowest speed still locked, as speed_lock_text() names it, or "" when all are unlocked.
func next_speed_lock_text() -> String:
	return speed_lock_text(SpeedRules.next_locked(_ascensions(), Data.balance))


func _ascensions() -> int:
	return state.lifetime_ascensions() if state != null else 0


# --- Commands from views -------------------------------------------------------------

## Puts the bag piece `uid` on roster unit `unit_index` (EquipRules: the piece must still be in
## the bag; the worn piece it replaces goes back to the bag, so the bag never overflows). Returns
## whether it moved; a second call with the same uid finds it gone and does nothing.
func equip(unit_index: int, uid: int) -> bool:
	if not EquipRules.equip(state, unit_index, uid):
		return false
	Events.state_changed.emit()
	return true


func set_auto_equip(enabled: bool) -> void:
	state.auto_equip = enabled
	if enabled:
		EquipRules.auto_equip(state, Data.catalog, Data.balance)
	Events.state_changed.emit()


## Auto-sell toggles (from auto_sell_ascensions; StageLoop sells as drops land). Turning one on
## also sells what it covers now. Does nothing before the unlock.
func set_auto_sell_junk(enabled: bool) -> void:
	if enabled and not Selling.auto_sell_unlocked(state, Data.balance):
		return
	state.auto_sell_junk = enabled
	if enabled:
		_report_sale(Selling.sell_junk(state, Data.catalog, Data.balance), BattleEvent.FLAG_AUTO)
	Events.state_changed.emit()


func set_auto_sell_artifacts(enabled: bool) -> void:
	if enabled and not Selling.auto_sell_unlocked(state, Data.balance):
		return
	state.auto_sell_artifacts = enabled
	if enabled:
		_report_sale(Selling.sell_artifacts(state, Data.catalog, Data.balance), BattleEvent.FLAG_AUTO | BattleEvent.FLAG_ARTIFACT)
	Events.state_changed.emit()


## Records that a one-time hint has been shown, so it never shows again (saved with the run).
func mark_hint(id: StringName) -> void:
	if state == null or state.hints_seen.has(id):
		return
	state.hints_seen[id] = true
	SaveService.save_now()


## Hires a unit (Recruiting checks the price, roster room, and that it is not hired yet, then
## pays once) and saves at once. Returns the result; anything but OK changes nothing.
func recruit(def_id: StringName) -> Recruiting.Result:
	var cost := Recruiting.next_cost(state, Data.balance)
	var result := Recruiting.hire(state, def_id, Data.catalog, Data.balance)
	if result != Recruiting.Result.OK:
		return result
	if state.auto_equip:
		EquipRules.auto_equip(state, Data.catalog, Data.balance)
	var ev := BattleEvent.make(BattleEvent.RECRUIT, loop.total_ticks, state.roster.size() - 1, BattleEvent.NONE, cost, 0)
	ev[BattleEvent.KEY_DEF] = def_id
	Events.sim_event.emit(ev)
	Events.state_changed.emit()
	SaveService.save_now()
	return result


## Sells every junk piece in the bag (see Selling).
func sell_junk() -> void:
	_report_sale(Selling.sell_junk(state, Data.catalog, Data.balance), 0)


## Sells every artifact in the bag (worn ones stay on).
func sell_artifacts() -> void:
	_report_sale(Selling.sell_artifacts(state, Data.catalog, Data.balance), BattleEvent.FLAG_ARTIFACT)


## Protects or unprotects one piece, worn or in the bag (GearItem.protected), and saves at once.
## Returns whether the piece was found.
func set_protected(uid: int, on: bool) -> bool:
	var item := Artifacts.find_piece(state, uid)
	if item == null:
		return false
	if item.protected != on:
		item.protected = on
		Events.state_changed.emit()
		SaveService.save_now()
	return true


## Sells one bag piece by hand (Selling.sell_one: never a relic; a protected piece only once
## `confirmed` says the player agreed to sell that piece) and saves at once. Returns the answer.
func sell_item(uid: int, confirmed: bool = false) -> Selling.One:
	var item := state.inventory.find(uid)
	var flags := BattleEvent.FLAG_ARTIFACT if item != null and item.special else 0
	var result := Selling.sell_one(state, uid, Data.catalog, Data.balance, confirmed)
	if result[0] != Selling.One.SOLD:
		return result[0] as Selling.One
	_report_sale(PackedInt32Array([1, result[1]]), flags)
	SaveService.save_now()
	return Selling.One.SOLD


## A confirmed bulk sale from the Gear screen: sells exactly the bag pieces `uids` (junk, or
## with `artifacts_only` bag artifacts), credits the gold once, and saves at once. Returns false
## and sells nothing when any confirmed piece left the bag or stopped being eligible since the
## player confirmed (Selling.sell_confirmed); the screen then asks again with the new figures.
func sell_confirmed(uids: PackedInt32Array, artifacts_only: bool) -> bool:
	var result := Selling.sell_confirmed(state, uids, artifacts_only, Data.catalog, Data.balance)
	if result[0] < 0:
		return false
	_report_sale(result, BattleEvent.FLAG_ARTIFACT if artifacts_only else 0)
	SaveService.save_now()
	return true


func _report_sale(result: PackedInt32Array, flags: int) -> void:
	if result[0] == 0:
		return
	Events.sim_event.emit(BattleEvent.make(BattleEvent.SELL, loop.total_ticks, result[0], BattleEvent.NONE, result[1], flags))
	Events.state_changed.emit()


## Buys one level of a permanent upgrade (Upgrades checks the exact price and pays it once) and
## saves at once. Returns the result; anything but OK changes nothing.
## Buys one consumable with gold (Supplies.buy).
func buy_supply(id: StringName) -> Supplies.Buy:
	var def := Data.catalog.find_consumable(id)
	if def == null or state == null:
		return Supplies.Buy.FULL
	var result := Supplies.buy(state, def)
	if result == Supplies.Buy.OK:
		Events.state_changed.emit()
		SaveService.save_now()
	return result


## A boss beaten while the player is here may leave supplies (Supplies.roll_drop). Called
## only for events of live play: catch-up never comes through here, and a game left open and
## untouched past the grace earns none.
func _roll_supplies(victory: Dictionary) -> void:
	if state == null or is_catching_up() or not ActivePlay.is_active():
		return
	for def: ConsumableDef in Supplies.roll_drop(state, Data.catalog, Data.balance, BattleEvent.has_flag(victory, BattleEvent.FLAG_SUPER)):
		if Supplies.add(state, def) > 0:
			Events.supply_found.emit(def.id)


## A mythic killed again while the player is here leaves Mythic Echoes (MythicRules.grant_echoes).
## Like supplies, only events of live play come through: time away and an untouched game earn none.
func _grant_echoes(shards: Dictionary) -> void:
	if state == null or is_catching_up() or not ActivePlay.is_active():
		return
	var mythic := MythicRules.roster_find(Data.catalog, shards.get(BattleEvent.KEY_DEF, &""))
	if mythic != null:
		Events.echoes_found.emit(mythic.id, MythicRules.grant_echoes(state, mythic, Data.catalog))


## The squad's mastery for `seconds` of active play (MasteryRules.grant; ActivePlay calls this
## with the whole seconds its clock handed out, so nothing arrives while the player is away).
## A season run's squad earns for the main save: mastery is the unit's, not the run's.
func gain_mastery(seconds: int) -> void:
	if state == null or loop == null or seconds <= 0:
		return
	var main := main_state()
	var rose := MasteryRules.grant(main, MasteryRules.fielded(state), seconds, Data.balance)
	for id: StringName in rose:
		Events.mastery_reached.emit(id, MasteryRules.level(main, id, Data.balance))
	if not rose.is_empty():
		sync_lore()
		Events.state_changed.emit()
		SaveService.save_now()


## Unlocks the lore the main save has earned (LoreRules.sync). Never inside catch-up: what time
## away earned is unlocked when it ends and counted in the return summary. While the player is
## here each new entry is announced; an entry unlocked with nobody watching only waits, unread.
func sync_lore() -> void:
	if state == null or is_catching_up():
		return
	var fresh := LoreRules.sync(main_state(), Data.catalog, Data.balance)
	if fresh.is_empty():
		return
	if ActivePlay.is_active():
		for id: StringName in fresh:
			Events.lore_unlocked.emit(id)
	SaveService.save_now()


## Marks the lore log read (the Lore screen calls this when it opens).
func read_lore() -> void:
	if state != null and LoreRules.read_all(main_state()) > 0:
		Events.state_changed.emit()
		SaveService.save_now()


## Salvages one bag piece into materials (ForgeRules.salvage_one) and saves at once. Returns
## the answer; anything but DONE changed nothing.
func salvage_one(uid: int, confirmed: bool = false) -> ForgeRules.Salvage:
	var answer := ForgeRules.check_salvage(state, uid, confirmed)
	if answer != ForgeRules.Salvage.DONE:
		return answer
	var gain := ForgeRules.salvage_one(state, uid, Data.balance, confirmed)
	Events.gear_salvaged.emit(1, gain)
	Events.state_changed.emit()
	SaveService.save_now()
	return answer


## Salvages every junk piece in the bag (never a protected one) and saves at once. Returns the
## number of pieces.
func salvage_junk() -> int:
	var done := ForgeRules.salvage_junk(state, Data.catalog, Data.balance)
	if done[0] > 0:
		Events.gear_salvaged.emit(done[0], PackedInt32Array([done[1], done[2], done[3]]))
		Events.state_changed.emit()
		SaveService.save_now()
	return done[0]


## One forge action on one piece (ForgeRules.apply: checked again, paid once) and a save.
func forge(uid: int, action: ForgeRules.Action, lock: int = ForgeRules.NO_LOCK) -> ForgeRules.Result:
	var result := ForgeRules.apply(state, uid, action, lock, Data.catalog, Data.balance)
	if result == ForgeRules.Result.OK:
		Events.gear_forged.emit(uid, int(action))
		Events.state_changed.emit()
		SaveService.save_now()
	return result


## Moves the main save's expeditions on by `seconds` of active play (ExpeditionRules.advance;
## ActivePlay calls this with the whole seconds its clock handed out, so they stand still while
## the player is away). They are the main save's also while a season run is in play.
func advance_expeditions(seconds: int) -> void:
	if state == null or loop == null or seconds <= 0:
		return
	var main := main_state()
	var back := ExpeditionRules.advance(main, seconds)
	for index: int in back:
		var trip := main.expeditions[index]
		Events.expedition_returned.emit(StringName(str(trip[ExpeditionRules.KEY_DEST])), StringName(str(trip[ExpeditionRules.KEY_UNIT])))
	if not back.is_empty():
		Events.state_changed.emit()
		SaveService.save_now()


## Sends a reserve unit of the main save on an expedition and saves at once.
func send_expedition(dest_id: StringName, roster_index: int) -> ExpeditionRules.Result:
	var result := ExpeditionRules.send(main_state(), dest_id, roster_index, Data.catalog, Data.balance)
	if result == ExpeditionRules.Result.OK:
		Events.state_changed.emit()
		SaveService.save_now()
	return result


## Pays out expedition `index` (null unless it is back) and saves at once.
func claim_expedition(index: int) -> ExpeditionRules.Outcome:
	var outcome := ExpeditionRules.claim(main_state(), index, Data.catalog, Data.balance)
	if outcome != null:
		Events.expedition_claimed.emit(outcome.dest, outcome.unit, outcome.success)
		Events.state_changed.emit()
		SaveService.save_now()
	return outcome


## Calls expedition `index` home with nothing and saves at once.
func recall_expedition(index: int) -> ExpeditionRules.Result:
	var result := ExpeditionRules.recall(main_state(), index)
	if result == ExpeditionRules.Result.OK:
		Events.state_changed.emit()
		SaveService.save_now()
	return result


## Awakens a relic one tier (MythicRules.awaken checks the price again and spends it once) and
## saves at once. The wearer fights with it from the next battle.
func awaken_relic(id: StringName) -> MythicRules.Awaken:
	var result := MythicRules.awaken(state, id, Data.catalog)
	if result != MythicRules.Awaken.OK:
		return result
	Events.relic_awakened.emit(id, MythicRules.tier(state, id))
	Events.state_changed.emit()
	SaveService.save_now()
	return result


func buy_upgrade(id: StringName) -> Upgrades.Result:
	var result := Upgrades.buy(state, id, Data.catalog)
	if result != Upgrades.Result.OK:
		return result
	Events.state_changed.emit()
	SaveService.save_now()
	return result


## Starts a brand-new run with the unit the player picked on the title screen, replacing any
## save. The battle scene picks it up through start().
func begin_new_run(starter_id: StringName, seed_number: int) -> void:
	SaveService.delete_save()
	var b := Data.balance
	var ids: Array[StringName] = [starter_id]
	state = GameState.create(b, seed_number, ids)
	loop = StageLoop.new(b, Data.catalog, state)
	speed_index = 0
	intro_seen = false
	auto_blitz = false
	_catchup_left = 0
	release_hold()
	EnvDirector.reset()
	SaveService.save_now()


## Saves and drops the run so the title screen can show. Continue reloads it from the save,
## and the time spent away is caught up like any other absence.
func leave_run() -> void:
	if state != null:
		SaveService.save_now()
	running = false
	state = null
	loop = null
	_catchup_left = 0
	release_hold()
	_beats.clear()
	_wait_for_show = false
	_sync_blitz()
	EnvDirector.reset()


## The units a new game offers for `seed_number`.
func starter_choices(seed_number: int) -> Array[StringName]:
	return Recruiting.starter_choices(Data.catalog, seed_number, Data.balance)


## True when run-setup dev arguments (DEV_ARGS) ask for a direct jump into a battle (skips the
## title screen). Whether the launch is a dev run at all is DevRun's to say.
func has_dev_run_args() -> bool:
	return _has_dev_args()


## Erases the save and starts a brand-new run at the default speed (a new run has no faster
## one unlocked). Player preferences (sound, look) are kept.
func reset_run() -> void:
	SaveService.delete_save()
	_catchup_left = 0
	release_hold()
	_new_run()
	speed_index = 0
	Events.speed_changed.emit(speed_multiplier())
	intro_seen = false
	auto_blitz = false
	Events.run_reset.emit()
	_flush()
	Events.state_changed.emit()
	SaveService.save_now()


## Offline catch-up cap: offline_cap_s plus the Long Watch perk and the Long Watch stars.
func offline_cap_seconds() -> int:
	var hours := 0 if state == null else RiftPerks.bonus(state, Data.catalog, DefEnums.PerkEffect.OFFLINE_HOURS) \
		+ Constellation.amount(main_state(), Data.catalog, StarNodeDef.Kind.OFFLINE_HOURS)
	return offline_cap_for(hours)


## The offline catch-up cap with `hours` of Long Watch (the Ascension screen shows the next level's).
func offline_cap_for(hours: int) -> int:
	return Data.balance.offline_cap_s + hours * SECONDS_PER_HOUR


## Buys one level of a Rift Perk (RiftPerks.buy checks the price again and spends it once) and
## saves at once, since shards are hard to earn. Returns the result.
func buy_perk(id: StringName) -> RiftPerks.Result:
	var result := RiftPerks.buy(state, id, Data.catalog)
	if result != RiftPerks.Result.OK:
		return result
	Events.state_changed.emit()
	SaveService.save_now()
	return result


## What ascending now would do, in plain numbers (AscensionRules.plan): what a confirmation
## shows, and what ascend() then applies.
func ascension_plan() -> AscensionPlan:
	return AscensionRules.plan(state, Data.balance, Data.catalog)


## Ascends once. `expected` is the signature of the plan the player confirmed
## (AscensionPlan.signature): when the run no longer matches it (a second press of the same
## confirmation, or loot that landed meanwhile), nothing happens and this returns false. An
## empty `expected` ascends on the current plan (dev tools). The ascension itself is one
## transaction: plan, apply, save.
func ascend(expected: String = "") -> bool:
	if in_season or rift != null or gauntlet != null: # Not from inside a mode.
		return false
	if _ascending:
		return false
	var made := ascension_plan()
	if not made.allowed or (not expected.is_empty() and made.signature() != expected):
		return false
	_ascending = true
	stop_blitz() # A rush ends with its run.
	AscensionRules.apply(state, made)
	var shards := made.shards
	var sale := made.bag_sold
	var sale_gold := made.sale_gold
	loop.outbox.clear()
	release_hold()
	_wait_for_show = false
	_show_all(_beats.flush())
	loop.restart_battle()
	Events.sim_event.emit(BattleEvent.make(BattleEvent.ASCEND, loop.total_ticks, shards, BattleEvent.NONE, state.ascension.count, 0))
	if not sale.is_empty():
		Events.sim_event.emit(BattleEvent.make(BattleEvent.SELL, loop.total_ticks, sale.size(), BattleEvent.NONE, sale_gold, BattleEvent.FLAG_ASCEND))
	_flush()
	Events.state_changed.emit()
	SaveService.save_now()
	_ascending = false
	return true


## What transcending now would do, in plain numbers (TranscendRules.plan): what its
## confirmation shows, and what transcend() then applies.
func transcend_plan() -> TranscendPlan:
	return TranscendRules.plan(main_state(), Data.balance, Data.catalog)


## Transcends once, as ascend() ascends: `expected` is the signature of the plan the player
## confirmed, and a run that no longer matches it (a second press, loot that landed) is left
## alone. One transaction: plan, apply, save.
func transcend(expected: String = "") -> bool:
	if in_season or rift != null or gauntlet != null: # Not from inside a mode.
		return false
	if _transcending or _ascending:
		return false
	var made := transcend_plan()
	if not made.allowed or (not expected.is_empty() and made.signature() != expected):
		return false
	_transcending = true
	stop_blitz() # A rush ends with its run.
	TranscendRules.apply(state, made)
	loop.outbox.clear()
	release_hold()
	_wait_for_show = false
	_show_all(_beats.flush())
	loop.restart_battle()
	Events.sim_event.emit(BattleEvent.make(BattleEvent.TRANSCEND, loop.total_ticks, made.fragments, BattleEvent.NONE, state.transcends, 0))
	if not made.sold.is_empty():
		Events.sim_event.emit(BattleEvent.make(BattleEvent.SELL, loop.total_ticks, made.sold.size(), BattleEvent.NONE, made.sale_gold, BattleEvent.FLAG_ASCEND))
	_flush()
	Events.state_changed.emit()
	check_achievements()
	SaveService.save_now()
	_transcending = false
	return true


## Buys a star of the Constellation (Constellation.buy checks the price again and spends it
## once) and saves at once. A star that changes the squad's numbers takes effect from the next
## battle. Stars belong to the main save: none is bought from inside a season run.
func buy_star(id: StringName) -> Constellation.Result:
	if in_season:
		return Constellation.Result.LOCKED
	var result := Constellation.buy(state, id, Data.catalog)
	if result != Constellation.Result.OK:
		return result
	Events.state_changed.emit()
	SaveService.save_now()
	return result


## Chooses the save's doctrine, once and for good (Doctrines), and saves at once. It takes
## effect from the next battle. Returns false when it may not be chosen.
func choose_doctrine(id: StringName) -> bool:
	if not Doctrines.choose(state, id, Data.catalog, Data.balance):
		return false
	Events.state_changed.emit()
	SaveService.save_now()
	check_achievements()
	return true


## Changes the doctrine with the Second Thought star's one change of this transcendence
## (Doctrines.respec), and saves at once. It takes effect from the next battle.
func respec_doctrine(id: StringName) -> bool:
	if in_season or not Doctrines.respec(state, id, Data.catalog):
		return false
	Events.state_changed.emit()
	SaveService.save_now()
	return true


## Starts a blitz rush to the next boss, or stops the one running (the BLITZ button). Stopping
## a rush also turns auto blitz off, or it would start the next one at once.
func toggle_blitz() -> void:
	if is_blitzing():
		auto_blitz = false
		stop_blitz()
		Events.state_changed.emit()
	else:
		start_blitz()


## Claims the next reached step of the rift reward track (RiftRules.claim). An accent scheme
## it unlocks can be picked in Settings at once.
func claim_rift_step() -> RiftTrackStep:
	if state == null:
		return null
	var step := RiftRules.claim(state, Data.catalog)
	if step != null:
		if step.kind == RiftTrackStep.Kind.SCHEME:
			UiTheme.apply() # A scheme picked before it was earned shows now.
		Events.state_changed.emit()
		SaveService.save_now()
	return step


## Enters the open rift at `tier` (RiftRules.begin), under set `choice` of its modifiers when
## the Fork in the Rift offers two. The player must be here; a rush ends.
## The stage loop waits until the rift is over. Returns whether the rift was entered.
func enter_rift(tier: int, choice: int = 0) -> bool:
	if in_season or rift != null or gauntlet != null or loop == null or state == null or is_catching_up() or not ActivePlay.is_active():
		return false
	var run := RiftRules.begin(state, Data.catalog, Data.balance, tier, choice)
	if run == null:
		return false
	if is_blitzing():
		stop_blitz()
	_flush()
	run.set_manual(manual, Settings.get_int(Settings.COMBAT_STYLE) == Settings.STYLE_ACTIVE)
	_main_loop = loop
	rift = run
	loop = run
	release_hold()
	_flush()
	Events.rift_changed.emit()
	Events.state_changed.emit()
	return true


## The player walks out of the rift, keeping what it earned.
func leave_rift() -> void:
	if rift == null:
		return
	rift.leave()
	_end_rift()


## The main run's state, whether or not a season run is on screen. (save_state() also folds the
## season run in; this only looks.)
func main_state() -> GameState:
	return _season_main if in_season else state


## Brings the main save's season to this week (SeasonRules.sync_week), for a screen about to
## show it. Nothing moves while a season run is in play or the clock is behind.
func sync_season(now_unix: float = -1.0) -> void:
	if in_season or state == null:
		return
	if SeasonRules.sync_week(state, Data.catalog, Data.balance, Time.get_unix_time_from_system() if now_unix < 0.0 else now_unix):
		Events.state_changed.emit()


## The state the save file holds: the main run, with the season run in play folded into it as
## it stands. Outside a season this is simply `state`.
func save_state() -> GameState:
	if not in_season:
		return state
	_season_main.season_run = state.to_dict()
	SeasonRules.record(_season_main, Data.catalog, Data.balance, state.best_stage)
	return _season_main


## Starts this week's season run, or picks it up where it was put down. The week is brought
## up to `now_unix` first (the system clock when it is not given). The player must be here.
## From here `state` is the season's until leave_season(). Returns whether it is now in play.
func enter_season(now_unix: float = -1.0) -> bool:
	if in_season or rift != null or gauntlet != null or loop == null or state == null or is_catching_up() or not ActivePlay.is_active():
		return false
	var b := Data.balance
	SeasonRules.sync_week(state, Data.catalog, b, Time.get_unix_time_from_system() if now_unix < 0.0 else now_unix)
	if state.season_done or SeasonRules.seconds_left(state, b) <= 0:
		return false
	if is_blitzing():
		stop_blitz()
	_flush()
	var run := GameState.from_dict(state.season_run) if not state.season_run.is_empty() else SeasonRules.new_run(state.season_week, Data.catalog, b)
	_season_main = state
	_season_main_loop = loop
	in_season = true
	state = run
	loop = StageLoop.new(b, Data.catalog, state)
	loop.set_manual(manual, Settings.get_int(Settings.COMBAT_STYLE) == Settings.STYLE_ACTIVE)
	release_hold()
	_wait_for_show = false
	Events.run_swapped.emit()
	_flush()
	Events.rift_changed.emit()
	Events.state_changed.emit()
	return true


## Puts the season run down: it is kept in the main save with its score, and the main run
## comes back as it was left. Going away does this by itself; so does running out of time.
func leave_season() -> void:
	if not in_season:
		return
	_flush()
	var main := save_state() # Folds the run and its score into the main save.
	if SeasonRules.seconds_left(main, Data.balance, state) <= 0:
		main.season_done = true
	_swap_back_from_season()
	release_hold()
	_wait_for_show = false
	loop.set_manual(manual, Settings.get_int(Settings.COMBAT_STYLE) == Settings.STYLE_ACTIVE)
	Events.run_swapped.emit()
	loop.restart_battle()
	loop.announce_stage()
	_flush()
	Events.rift_changed.emit()
	Events.state_changed.emit()
	SaveService.save_now()


func _swap_back_from_season() -> void:
	state = _season_main
	loop = _season_main_loop
	_season_main = null
	_season_main_loop = null
	in_season = false


## Starts a new Gauntlet run, or with `pick_up` resumes the one that was put down. The player
## must be here; a rush ends; the stage loop waits. Returns whether a run is now being fought.
func start_gauntlet(pick_up: bool = false) -> bool:
	if in_season or rift != null or gauntlet != null or loop == null or state == null or is_catching_up() or not ActivePlay.is_active():
		return false
	if is_blitzing():
		stop_blitz()
	_flush()
	var run := GauntletRules.resume(state, Data.catalog, Data.balance) if pick_up else GauntletRules.begin(state, Data.catalog, Data.balance)
	if run == null:
		return false
	run.set_manual(manual, Settings.get_int(Settings.COMBAT_STYLE) == Settings.STYLE_ACTIVE)
	_main_loop = loop
	gauntlet = run
	loop = run
	release_hold()
	_flush()
	Events.rift_changed.emit()
	Events.state_changed.emit()
	return true


## Puts the Gauntlet run down: it stays in the save at the start of its current wave, and the
## stages resume. Going away does this by itself.
func pause_gauntlet() -> void:
	if gauntlet == null:
		return
	_hand_back()


## Gives the Gauntlet run up for good (its best wave is already on record).
func abandon_gauntlet() -> void:
	if gauntlet != null:
		gauntlet.abandon()
		_hand_back()
	elif state != null and GauntletRules.has_run(state):
		state.gauntlet_run = {}
		Events.rift_changed.emit()
		Events.state_changed.emit()
		SaveService.save_now()


## Hands the screen back to the stage loop once the rift is over: its last events are shown,
## and the stage's battle starts afresh.
func _end_rift() -> void:
	if rift == null or not rift.done:
		return
	_hand_back()


## A mode (a rift, the Gauntlet) gives the screen back: its last events are shown, the stage
## loop returns, and the stage's battle starts afresh.
func _hand_back() -> void:
	if _main_loop == null:
		return
	_flush()
	loop = _main_loop
	_main_loop = null
	rift = null
	gauntlet = null
	release_hold()
	_wait_for_show = false
	loop.set_manual(manual, Settings.get_int(Settings.COMBAT_STYLE) == Settings.STYLE_ACTIVE)
	loop.restart_battle()
	loop.announce_stage()
	_flush()
	Events.rift_changed.emit()
	Events.state_changed.emit()
	SaveService.save_now()


## Moves the rift schedule on (RiftRules.update) on a live frame with the player here, and says
## so when a rift opens or closes.
func _update_rifts() -> void:
	if in_season or rift != null or gauntlet != null or state == null or not ActivePlay.is_active():
		return
	if RiftRules.update(state, Data.catalog, Data.balance) != RiftRules.Change.NONE:
		Events.rift_changed.emit()


## Turns manual command on or off. On needs the player here (ActivePlay) and a live battle
## loop, and ends a blitz rush; it runs at 1x. Returns whether the mode is now `on`.
func set_manual(on: bool) -> bool:
	if on == manual:
		return true
	if on and (loop == null or is_catching_up() or not ActivePlay.is_active()):
		return false
	if on and is_blitzing():
		stop_blitz()
	manual = on
	if loop != null:
		loop.set_manual(on, Settings.get_int(Settings.COMBAT_STYLE) == Settings.STYLE_ACTIVE)
		_flush()
	Events.state_changed.emit()
	return true


## Going away (focus lost, the page hidden, or idle past the grace) drops back to AUTO.
func _on_active_changed(active: bool) -> void:
	if not active:
		set_manual(false)
		leave_rift() # A rift is fought only while the player is here; what it earned is kept.
		pause_gauntlet() # The Gauntlet waits in the save for the player to come back.
		# A season run is not put down here: that would boot the player out of it on the
		# briefest focus loss (alt-tab, clicking another browser tab). It stays in place and
		# keeps ticking; only a real absence (the catch-up path, gated by offline_min_s) or the
		# week's clock running out puts it down.


func toggle_manual() -> bool:
	return set_manual(not manual)


## The player's command for a ready unit (Battle.command). Refused outside manual mode.
func command(unit_id: int, kind: Battle.Command, target_id: int = BattleEvent.NONE, skill_index: int = 0, item_id: StringName = &"") -> Battle.Refusal:
	if not manual or loop == null:
		return Battle.Refusal.NOT_READY
	var result := loop.command(unit_id, kind, target_id, skill_index, item_id)
	if result == Battle.Refusal.OK:
		_flush()
	return result


## Turns auto blitz on, starting a rush at once when one can start, or off (a rush already
## running still goes on to its boss). Does nothing before blitz_auto_ascensions.
func set_auto_blitz(on: bool) -> void:
	if on and not Blitz.is_auto_unlocked(state, Data.balance):
		return
	if on:
		set_manual(false) # A rush and manual command do not mix.
	auto_blitz = on
	if on and not is_blitzing():
		start_blitz()
	Events.state_changed.emit()


## Starts a rush to the next boss when blitz_check() allows it; returns its answer.
func start_blitz() -> Blitz.Result:
	var result := blitz_check()
	if result == Blitz.Result.OK:
		set_manual(false) # A rush and manual command do not mix.
		loop.start_blitz()
		_flush()
	return result


## Ends the rush early; play returns to the chosen speed at once.
func stop_blitz() -> void:
	if not is_blitzing():
		return
	loop.stop_blitz(Blitz.End.STOPPED)
	_tick_budget = 0.0
	_flush()


## Moves a roster unit into or out of the active party (Recruiting: never past party_size, never
## the last active unit). Takes effect from the next battle. Returns whether it changed.
func set_active(roster_index: int, active: bool) -> bool:
	var changed := Recruiting.set_active(state, roster_index, active, Data.balance, Data.catalog)
	Events.state_changed.emit()
	return changed


# --- Read-only queries for menus ------------------------------------------------------

func is_blitzing() -> bool:
	return loop != null and loop.blitz != null


## Whether a blitz rush could start now. WAIT while a boss's fall and fanfare hold the next
## stage, or while time away is caught up.
func blitz_check() -> Blitz.Result:
	if state == null or loop == null or rift != null or gauntlet != null:
		return Blitz.Result.LOCKED
	var result := Blitz.check(state, Data.balance, loop.blitz)
	if result == Blitz.Result.OK and (is_holding() or is_catching_up()):
		return Blitz.Result.WAIT
	return result


## The tick multiplier the driver runs at: blitz_speed during a rush, else the chosen speed.
func tick_multiplier() -> int:
	if manual or in_season: # A season is a run at 1x.
		return MANUAL_SPEED
	return Data.balance.blitz_speed if is_blitzing() else speed_multiplier()


## Flavor text shown before ascension number n (1-based).
func ascension_lore(n: int) -> String:
	var lines := Data.catalog.ascension_lore
	return lines[clampi(n - 1, 0, lines.size() - 1)] if not lines.is_empty() else ""


## Auto-equip score of a bag or worn item for a roster unit (computed by core rules).
func item_score(unit_index: int, item: GearItem) -> int:
	var def := Data.catalog.find_unit(state.roster[unit_index].def_id)
	return GearMath.item_score(item, def.channel, Data.balance)


# --- Tick driver ------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not running or paused:
		return
	var b := Data.balance
	_show_all(_beats.advance(delta))
	if _catchup_left > 0:
		var deadline := Time.get_ticks_usec() + b.offline_frame_budget_ms * USEC_PER_MS
		while _catchup_left > 0 and Time.get_ticks_usec() < deadline:
			_run_catch_up_chunk(b.offline_chunk_ticks)
		return
	if delta > b.catchup_gap_s:
		# A brief tab switch or alt-tab stalls a frame without the player really leaving: only a
		# gap long enough to count as offline (away.played, gated by offline_min_s) is worth
		# folding a season/gauntlet/rift run back into the main save for. Anything shorter just
		# ticks the current run forward like a normal frame, so a quick glance elsewhere never
		# bumps the player out of what they were playing.
		if (in_season or gauntlet != null or rift != null) and delta < float(b.offline_min_s):
			delta = float(b.catchup_gap_s)
		else:
			begin_catch_up(delta)
			return
	if is_holding():
		_hold_left = maxf(0.0, _hold_left - delta)
		_cover_left = maxf(0.0, _cover_left - delta)
		if not is_holding():
			Events.state_changed.emit() # What waited on the hold (the BLITZ button) can act again.
		return
	# The rest of a hold_through() wait runs out under the intermission.
	_cover_left = maxf(0.0, _cover_left - delta)
	if _wait_for_show:
		if not _beats.is_empty():
			return
		_wait_for_show = false
	_auto_blitz()
	_tick_budget = minf(_tick_budget + delta * b.ticks_per_second * tick_multiplier(), b.max_ticks_per_frame)
	if manual and loop.phase == StageLoop.Phase.BATTLE:
		if loop.battle.is_waiting():
			_tick_budget = 0.0 # The fight stands still until the player chooses.
		elif Settings.get_int(Settings.COMBAT_STYLE) == Settings.STYLE_TURN_BASED and _beats.is_empty():
			_tick_budget = float(b.max_ticks_per_frame) # Turn-based: no time passes between turns.
	var ran: bool = false
	while _tick_budget >= 1.0:
		if manual and loop.phase == StageLoop.Phase.BATTLE and loop.battle.is_waiting():
			_tick_budget = 0.0
			break
		var fighting := loop.phase == StageLoop.Phase.BATTLE
		var rushing := loop.blitz != null
		loop.tick()
		_tick_budget -= 1.0
		ran = true
		# A boss win stops the frame (the hold may follow); so does a rush's end, so no tick
		# after it runs at blitz speed; so does a boss battle's start, so the view can hold the
		# fight for the boss's entrance before a blow lands.
		var boss_moment := (fighting and _won_boss()) or (not fighting and _boss_begins())
		if boss_moment or (rushing and loop.blitz == null):
			_tick_budget = 0.0
			_wait_for_show = boss_moment # Its events are shown before the next tick.
			break
	if ran:
		_flush()
	if rift != null and rift.done:
		_end_rift()
	if gauntlet != null and gauntlet.done:
		_hand_back()
	if in_season and SeasonRules.seconds_left(_season_main, Data.balance, state) <= 0:
		leave_season() # The week's time is used up: the score stands.
	_update_rifts()


## Auto blitz: a rush starts by itself whenever one can, but only once a battle is under way,
## never in an intermission, so a broken rush's card and a boss's fanfare get their moment.
func _auto_blitz() -> void:
	if manual or not auto_blitz or is_blitzing() or loop.phase != StageLoop.Phase.BATTLE:
		return
	if Blitz.is_auto_unlocked(state, Data.balance) and blitz_check() == Blitz.Result.OK:
		start_blitz()


## True right after the tick that started a boss battle.
func _boss_begins() -> bool:
	return loop.phase == StageLoop.Phase.BATTLE and loop.battle.is_boss and loop.battle.tick == 0


## True right after the tick that won a boss battle.
func _won_boss() -> bool:
	return loop.phase == StageLoop.Phase.INTERMISSION and loop.battle.is_boss and loop.battle.outcome == Battle.Outcome.VICTORY


func _run_catch_up_chunk(max_ticks: int) -> void:
	var count := mini(max_ticks, _catchup_left)
	for _i: int in count:
		loop.tick()
		for ev: Dictionary in loop.outbox:
			_summary.add(ev)
		loop.outbox.clear()
	_catchup_left -= count
	# A catch-up too short to report (under offline_min_s) runs unseen. Its progress would open
	# the return screen, and no summary would come to fill it.
	if _catchup_report:
		Events.offline_progress.emit(_catchup_total - _catchup_left, _catchup_total)
	if _catchup_left > 0:
		return
	if _summary.end_stage == 0:
		_summary.end_stage = state.stage.stage
	_last_summary = _summary.to_dict()
	_last_summary["seconds"] = _catchup_seconds
	# How long the player was really away, whether the cap cut it short, and what the cap is.
	_last_summary["away_seconds"] = _catchup_away.away if _catchup_away != null else _catchup_seconds
	_last_summary["capped"] = _catchup_away != null and _catchup_away.capped
	_last_summary["cap_seconds"] = offline_cap_seconds()
	# Ascension opened while away (it was not open before).
	_last_summary["ascension_ready"] = not _catchup_ready_before and AscensionRules.can_ascend(state, Data.balance)
	_last_summary["highest_level"] = state.highest_level()
	_last_summary["lore"] = LoreRules.sync(main_state(), Data.catalog, Data.balance).size() # What the time away earned waits here.
	loop.restart_battle()
	_flush()
	Events.state_changed.emit()
	check_achievements() # What the time away earned shows with the summary.
	if _catchup_report:
		Events.offline_finished.emit(_last_summary)
	SaveService.save_now()


func _flush() -> void:
	var changed: bool = false
	var won: bool = false
	for ev: Dictionary in loop.outbox:
		Events.sim_event.emit(ev)
		changed = changed or _changes_menus(ev[BattleEvent.KEY_KIND])
		won = won or ev[BattleEvent.KEY_KIND] == BattleEvent.FIRST_TRY
		if ev[BattleEvent.KEY_KIND] == BattleEvent.VICTORY and BattleEvent.has_flag(ev, BattleEvent.FLAG_BOSS):
			_roll_supplies(ev)
		elif ev[BattleEvent.KEY_KIND] == BattleEvent.MYTHIC_SHARDS and BattleEvent.has_flag(ev, BattleEvent.FLAG_REPEAT):
			_grant_echoes(ev)
	loop.outbox.clear()
	if won:
		_note_first_try_boss()
	if changed:
		check_achievements()
		sync_lore()
	Events.atb_updated.emit(loop.battle.atb_snapshot)
	if changed:
		Events.state_changed.emit()
	_sync_blitz()


## Publishes Events.blitz_changed when a rush has started or ended since the last call, even
## one that ended inside catch-up, an ascension, or a new run.
func _sync_blitz() -> void:
	var on := is_blitzing()
	if on != _blitz_on:
		_blitz_on = on
		Events.blitz_changed.emit(on)


func _changes_menus(kind: StringName) -> bool:
	return kind in [BattleEvent.GOLD, BattleEvent.DROP, BattleEvent.EQUIP, BattleEvent.LEVEL_UP, BattleEvent.STAGE]


func _new_run() -> void:
	var b := Data.balance
	var ids: Array[StringName] = [b.starting_unit_id]
	# One more than party_size may be asked for: it fights with the Fifth Seat (--stars), and waits in reserve without.
	var wanted: int = clampi(_arg_int(PARTY_ARG, ids.size()), ids.size(), b.party_size + CombatantFactory.EXTRA_PARTY_SLOTS)
	for def: UnitDef in Data.catalog.units:
		if ids.size() >= wanted:
			break
		if def.id != b.starting_unit_id:
			ids.append(def.id)
	state = GameState.create(b, _arg_int(SEED_ARG, randi()), ids)
	state.stage.stage = maxi(b.start_stage, _arg_int(STAGE_ARG, b.start_stage))
	state.best_stage = state.stage.stage
	state.run_best_stage = state.stage.stage
	state.gold = _arg_int(GOLD_ARG, 0)
	state.stage.regroup_left = _arg_int(REGROUP_ARG, 0)
	state.ascension.count = maxi(0, _arg_int(ASCENSIONS_ARG, 0))
	state.shards = maxi(0, _arg_int(SHARDS_ARG, 0))
	state.transcends = maxi(0, _arg_int(TRANSCENDS_ARG, 0))
	state.ascensions_banked = state.transcends * b.transcend_min_ascensions
	state.star_fragments = maxi(0, _arg_int(FRAGMENTS_ARG, 0))
	state.star_fragments_earned = state.star_fragments
	state.transcend_best_stage = state.stage.stage
	for def: StarNodeDef in Data.catalog.constellation.nodes:
		if dev_arg(STARS_ARG) == "all" or dev_arg(STARS_ARG).split(",").has(String(def.id)):
			state.constellation.append(def.id)
	while state.party.size() < mini(state.roster.size(), Constellation.party_cap(state, Data.catalog, b)):
		state.party.append(state.party.size())
	_set_dev_perks(dev_arg(PERKS_ARG))
	for unit: Unit in state.roster:
		unit.level = maxi(b.start_level, _arg_int(LEVEL_ARG, b.start_level))
	_add_dev_artifacts(_arg_int(ARTIFACTS_ARG, 0))
	_add_dev_relics(_arg_int(RELICS_ARG, 0))
	_set_dev_mythics()
	MythicRules.forced = StringName(dev_arg(MYTHIC_ARG))
	loop = StageLoop.new(b, Data.catalog, state)


## Dev-only: puts `count` artifacts (one per gear def in turn) in the bag, at the stage's item
## level, and has the first unit wear the first one, so the gear screen shows both cases.
func _add_dev_artifacts(count: int) -> void:
	var catalog := Data.catalog
	var artifact: RarityDef = null
	for rarity: RarityDef in catalog.rarities:
		if rarity.has_special_effect:
			artifact = rarity
	if artifact == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i: int in count:
		var item := LootRoller.make_item(catalog.gear[i % catalog.gear.size()], artifact, state.stage.stage, state.next_item_uid, rng, Data.balance)
		if not catalog.artifact_effects.is_empty():
			item.effect = catalog.artifact_effects[i % catalog.artifact_effects.size()].id
		Artifacts.note_found(state, item)
		state.next_item_uid += 1
		state.inventory.add(item, Data.balance.inventory_max, Data.balance)
		if i == 0:
			EquipRules.equip(state, 0, item.uid)


## Dev-only: the first `count` relics of the mythic roster, worn by unit 0 where its slot is
## free and otherwise in the bag.
func _add_dev_relics(count: int) -> void:
	var roster := Data.catalog.mythic_roster
	if roster == null:
		return
	var relics: Array[RelicDef] = []
	for mythic: MythicDef in roster.mythics:
		relics.append_array(mythic.relics)
	for i: int in mini(count, relics.size()):
		var item := MythicRules.make_relic(relics[i], state.best_stage, state.next_item_uid, Data.catalog, Data.balance)
		state.next_item_uid += 1
		state.inventory.items.append(item)
		if state.roster[0].gear[item.slot] == null or not state.roster[0].gear[item.slot].relic:
			EquipRules.equip(state, 0, item.uid)


## Dev-only: awakening tiers, Echoes, Void Cores and codex kills (AWAKEN_ARG and the rest),
## and every unit's mastery (MASTERY_ARG).
func _set_dev_mythics() -> void:
	var mastery := _arg_int(MASTERY_ARG, 0)
	if mastery > 0:
		for def: UnitDef in Data.catalog.units:
			state.mastery[def.id] = MasteryRules.xp_for(mastery, Data.balance)
	for grade: int in Materials.GRADES:
		Materials.add(state, grade, _arg_int(MATERIALS_ARG, 0))
	var trips := dev_arg(EXPEDITIONS_ARG)
	if trips != "":
		for env: EnvironmentDef in Data.catalog.environments:
			if not state.unlocked_envs.has(env.id):
				state.unlocked_envs.append(env.id) # Every destination is open for the capture.
		var sent: int = 0
		for index: int in state.roster.size():
			if sent >= trips.to_int() or sent >= Data.catalog.expeditions.size():
				break
			if ExpeditionRules.send(state, Data.catalog.expeditions[sent].id, index, Data.catalog, Data.balance) == ExpeditionRules.Result.OK:
				sent += 1
		if trips.ends_with("back"):
			ExpeditionRules.advance(state, 1 << 30)
	var roster := Data.catalog.mythic_roster
	if roster == null:
		return
	var tier := clampi(_arg_int(AWAKEN_ARG, 0), 0, roster.max_tier())
	if tier > 0:
		for item: GearItem in MythicRules.owned_relics(state):
			state.relic_tiers[item.def_id] = tier
	state.echoes = maxi(state.echoes, _arg_int(ECHOES_ARG, 0))
	state.echoes_earned = maxi(state.echoes_earned, state.echoes)
	if dev_arg(CORES_ARG) != "":
		state.void_cores = maxi(0, _arg_int(CORES_ARG, 0))
		state.void_cores_earned = maxi(state.void_cores_earned, state.void_cores)
	var spec := dev_arg(MYTHIC_KILLS_ARG)
	if spec.get_slice(":", 0).is_valid_int() and spec.get_slice(":", 1).is_valid_int():
		for i: int in mini(spec.get_slice(":", 0).to_int(), roster.mythics.size()):
			state.mythic_kills[roster.mythics[i].id] = maxi(1, spec.get_slice(":", 1).to_int())
			state.mythic_fastest[roster.mythics[i].id] = 180 + 45 * i


## Dev-only: Rift Perk levels from "id:level,id:level" (unknown ids are skipped, levels capped).
func _set_dev_perks(spec: String) -> void:
	for part: String in spec.split(",", false):
		var def := Data.catalog.find_perk(StringName(part.get_slice(":", 0)))
		if def == null or not part.get_slice(":", 1).is_valid_int():
			continue
		var level := maxi(0, part.get_slice(":", 1).to_int())
		state.perks[def.id] = mini(level, def.max_level) if def.max_level > 0 else level


## Dev-only: value of a `--name=value` user arg, or "".
func dev_arg(prefix: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(prefix):
			return arg.trim_prefix(prefix)
	return ""


## Whether a run-setup argument (DEV_ARGS) is on the command line.
func _has_dev_args() -> bool:
	for arg: String in OS.get_cmdline_user_args():
		for prefix: String in DEV_ARGS:
			if arg.begins_with(prefix):
				return true
	return false


func _arg_int(prefix: String, fallback: int) -> int:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(prefix) and arg.trim_prefix(prefix).is_valid_int():
			return arg.trim_prefix(prefix).to_int()
	return fallback
