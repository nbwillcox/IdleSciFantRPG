class_name ModesView
extends OverlayPanel
## MODES (ARCHITECTURE.md section 21, change 74): the ways to play beside the stages. For now
## that is Rift Incursions: whether a rift is open and under what rule, the tier to enter at,
## ENTER or LEAVE, Void Cores, and the reward track with its CLAIM button. Rules: RiftRules and
## Game; this only shows and asks.

const FRAME: Vector2 = Vector2(1100, 900)
const HEIGHT_SHARE: float = 0.94
const TITLE_TEXT: String = "MODES"
const RIFT_TITLE: String = "RIFT INCURSIONS"
const RIFT_CAPTION: String = "A rift opens now and then while you play. Short, under its own rule, for Void Cores."
const RIFT_BUSY_TIP: String = "Pause the Gauntlet first."
const CORES_TEXT: String = "VOID CORES  %s"
const RECORD_TEXT: String = "Highest tier cleared: %s    Clears: %d    Fastest: %s"
const NONE_TEXT: String = "none"
const CLOSED_TEXT: String = "No rift is open. The next opens after about %s more of play."
const UNSCHEDULED_TEXT: String = "No rift is open. Rifts only open while you are playing."
const OPEN_TEXT: String = "A RIFT IS OPEN: %s"
const WINDOW_TEXT: String = "It closes after %s more of play."
const INSIDE_TEXT: String = "IN THE RIFT: tier %d, %s, wave %d of %d"
const TIER_TEXT: String = "TIER %d"
const TIER_TIP: String = "Tiers unlock by clearing the one before. Each adds enemy power and Void Cores; from tier %d a rift is fought under two modifiers."
const FORK_TEXT: String = "OTHER MODIFIERS"
const FORK_TIP: String = "The Fork in the Rift star: this rift offers two sets of modifiers. Shows the other one."
const FORK_LINE: String = "Fork in the Rift: set %d of %d."
const ENTER_TEXT: String = "ENTER THE RIFT"
const LEAVE_TEXT: String = "LEAVE THE RIFT"
const LEAVE_TIP: String = "Walk out now and keep what the rift has paid so far."
const AWAY_TIP: String = "Press a key or tap first: a rift is entered only while you are here."
const GAUNTLET_TITLE: String = "THE GAUNTLET"
const GAUNTLET_CAPTION: String = "Every boss back to back, each a step stronger. HP carries from fight to fight; every tenth wave is a super boss and pays Void Cores."
const G_LOCKED_TEXT: String = "Locked: ascend %d times, or beat %d different bosses (%d so far)."
const G_IDLE_TEXT: String = "Best wave: %s"
const G_BEST_TEXT: String = "%d of %d in %s"
const G_PAUSED_TEXT: String = "A run waits at wave %d of %d.    Best wave: %s"
const G_INSIDE_TEXT: String = "IN THE GAUNTLET: wave %d of %d, %s"
const G_START_TEXT: String = "START A RUN"
const G_RESTART_TEXT: String = "START OVER"
const G_RESUME_TEXT: String = "RESUME AT WAVE %d"
const G_PAUSE_TEXT: String = "PAUSE THE RUN"
const G_PAUSE_TIP: String = "Put the run down and go back to the stages. It waits at the start of this wave."
const G_ABANDON_TEXT: String = "ABANDON THE RUN"
const G_ABANDON_CONFIRM: String = "PRESS AGAIN TO ABANDON"
const G_BUSY_TIP: String = "Leave the rift first."
const SEASON_TITLE: String = "WEEKLY SEASON"
const SEASON_CAPTION: String = "One rule set a week, the same for everyone: a fixed starter, banned units, and modifiers. A fresh run from stage 1 at 1x; your score is the deepest stage in %d hours of play. Your main run waits untouched."
const S_RULES_TEXT: String = "%s    Starter: %s    Banned: %s"
const S_IDLE_TEXT: String = "Best this week: %s    Time left: %s"
const S_DONE_TEXT: String = "This week's time is used up. Best: stage %d. A new season starts on Monday (UTC)."
const S_INSIDE_TEXT: String = "IN THE SEASON RUN: stage %d, %s left"
const S_STAGE_TEXT: String = "stage %d"
const S_PAY_TEXT: String = "Stage %d: %d Void Cores%s%s"
const S_PAY_TOP: String = ", accent color %s, and a season badge"
const S_PAID: String = " (paid)"
const S_START_TEXT: String = "START THE SEASON RUN"
const S_RESUME_TEXT: String = "RESUME THE SEASON RUN"
const S_LEAVE_TEXT: String = "LEAVE THE SEASON RUN"
const S_LEAVE_TIP: String = "Put the run down and go back to your main run. It keeps its place and its time."
const S_BUSY_TIP: String = "Leave the rift or pause the Gauntlet first."
const SECONDS_PER_HOUR: int = 3600
const TRACK_TITLE: String = "REWARD TRACK"
const TRACK_CAPTION: String = "%d of %d claimed    %s Void Cores earned in all"
const CLAIM_TEXT: String = "CLAIM: %s"
const CLAIM_NEXT: String = "NEXT: %s at %s Void Cores"
const CLAIM_DONE: String = "Every reward is claimed."
const STEP_TEXT: String = "%d.  %s"
const STEP_AT: String = "%s cores"
const CLAIMED_TEXT: String = "CLAIMED"
const READY_TEXT: String = "READY"
const SECONDS_PER_MINUTE: int = 60

var _rule_icons: HBoxContainer
var _rule_icons_key: String = ""
var _cores: Label
var _record: Label
var _status: Label
var _rule: Label
var _tier_row: BoxContainer
var _tier_down: Button
var _tier_label: Label
var _tier_up: Button
var _enter: Button
var _leave: Button
var _g_status: Label
var _g_start: Button
var _g_resume: Button
var _g_pause: Button
var _g_abandon: Button
var _abandon_armed: bool = false ## ABANDON asks for a second press.
var _s_rules: Label
var _s_status: Label
var _s_pay: Label
var _s_button: Button
var _track_caption: Label
var _claim: Button
var _steps: VBoxContainer
var _step_states: Array[Label] = []
var _tier: int = 1
var _choice: int = 0 ## Which set of modifiers to fight under, when the Fork in the Rift offers two.
var _fork: Button
var _shown_second: int = -1


func title() -> String:
	return TITLE_TEXT


func frame_size() -> Vector2:
	var view := Layout.viewport_size() if is_inside_tree() else Vector2(1920, 1080)
	return Vector2(minf(FRAME.x, floorf(view.x * HEIGHT_SHARE)), minf(FRAME.y, floorf(view.y * HEIGHT_SHARE)))


func scrolls_on_desktop() -> bool:
	return true


func frame_surface() -> Control:
	var surface := Panel.new()
	surface.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_BG, 1.0),
		RiftStyle.color(Palette.RIFT_VIOLET, 0.55), 1, RiftStyle.BEVEL_FRAME))
	return surface


func build() -> void:
	body.add_theme_constant_override(&"separation", 10)
	body.add_child(RiftKit.section_head("layers.svg", RIFT_TITLE, "", Palette.RIFT_VIOLET))
	body.add_child(RiftStyle.para(RIFT_CAPTION, 17, RiftStyle.color(Palette.RIFT_TEXT_2))) # A wrapped line: a head's caption does not wrap.
	_cores = RiftStyle.text("", RiftStyle.CAPS, 22, RiftStyle.color(Palette.RIFT_VIOLET))
	_cores.name = "Cores"
	body.add_child(_cores)
	_record = RiftStyle.para("", 17, RiftStyle.color(Palette.RIFT_TEXT_2))
	body.add_child(_record)
	_status = RiftStyle.para("", 21, RiftStyle.color(Palette.RIFT_TEXT))
	_status.name = "Status"
	body.add_child(_status)
	_rule_icons = PaintedIcons.strip([], 44.0)
	_rule_icons.name = "RuleIcons"
	body.add_child(_rule_icons)
	_rule = RiftStyle.para("", 18, RiftStyle.color(Palette.RIFT_TEXT_2))
	_rule.name = "Rule"
	body.add_child(_rule)
	_tier_row = flow_box(Flow.STACK_NARROW, 8)
	body.add_child(_tier_row)
	_fork = _plain_button(FORK_TEXT, _on_fork, Palette.RIFT_AMBER)
	_fork.name = "Fork"
	_fork.tooltip_text = FORK_TIP
	_tier_row.add_child(_fork)
	_tier_down = _plain_button("LOWER", _step_tier.bind(-1))
	_tier_row.add_child(_tier_down)
	_tier_label = RiftStyle.text("", RiftStyle.CAPS, 22, RiftStyle.color(Palette.RIFT_TEXT))
	_tier_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_tier_label.custom_minimum_size.x = 110.0
	_tier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tier_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tier_row.add_child(_tier_label)
	_tier_up = _plain_button("HIGHER", _step_tier.bind(1))
	_tier_row.add_child(_tier_up)
	_enter = _plain_button(ENTER_TEXT, _on_enter, Palette.RIFT_VIOLET)
	_enter.name = "Enter"
	_enter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tier_row.add_child(_enter)
	_leave = _plain_button(LEAVE_TEXT, _on_leave, Palette.RIFT_AMBER)
	_leave.name = "Leave"
	_leave.tooltip_text = LEAVE_TIP
	body.add_child(_leave)
	body.add_child(RiftStyle.rule())
	body.add_child(RiftKit.section_head("layers.svg", GAUNTLET_TITLE, "", Palette.RIFT_TEAL))
	body.add_child(RiftStyle.para(GAUNTLET_CAPTION, 17, RiftStyle.color(Palette.RIFT_TEXT_2)))
	_g_status = RiftStyle.para("", 21, RiftStyle.color(Palette.RIFT_TEXT))
	_g_status.name = "GauntletStatus"
	body.add_child(_g_status)
	var g_row := flow_box(Flow.STACK_NARROW, 8)
	body.add_child(g_row)
	_g_start = _plain_button(G_START_TEXT, _on_gauntlet_start)
	_g_start.name = "GauntletStart"
	g_row.add_child(_g_start)
	_g_resume = _plain_button("", _on_gauntlet_resume, Palette.RIFT_VIOLET)
	_g_resume.name = "GauntletResume"
	g_row.add_child(_g_resume)
	_g_pause = _plain_button(G_PAUSE_TEXT, _on_gauntlet_pause)
	_g_pause.name = "GauntletPause"
	_g_pause.tooltip_text = G_PAUSE_TIP
	g_row.add_child(_g_pause)
	_g_abandon = _plain_button(G_ABANDON_TEXT, _on_gauntlet_abandon, Palette.RIFT_AMBER)
	_g_abandon.name = "GauntletAbandon"
	g_row.add_child(_g_abandon)
	closed.connect(func() -> void: _abandon_armed = false)
	body.add_child(RiftStyle.rule())
	body.add_child(RiftKit.section_head("layers.svg", SEASON_TITLE, "", Palette.RIFT_AMBER))
	body.add_child(RiftStyle.para(SEASON_CAPTION % Data.balance.season_active_hours, 17, RiftStyle.color(Palette.RIFT_TEXT_2)))
	_s_rules = RiftStyle.para("", 18, RiftStyle.color(Palette.RIFT_TEXT))
	_s_rules.name = "SeasonRules"
	body.add_child(_s_rules)
	_s_status = RiftStyle.para("", 21, RiftStyle.color(Palette.RIFT_TEXT))
	_s_status.name = "SeasonStatus"
	body.add_child(_s_status)
	_s_pay = RiftStyle.para("", 17, RiftStyle.color(Palette.RIFT_TEXT_2))
	_s_pay.name = "SeasonPay"
	body.add_child(_s_pay)
	_s_button = _plain_button("", _on_season, Palette.RIFT_AMBER)
	_s_button.name = "SeasonButton"
	body.add_child(_s_button)
	body.add_child(RiftStyle.para(SeasonBoard.LOCAL_NOTE, 15, RiftStyle.color(Palette.RIFT_TEXT_2)))
	body.add_child(RiftStyle.rule())
	body.add_child(RiftKit.section_head("layers.svg", TRACK_TITLE, "", Palette.RIFT_AMBER))
	_track_caption = RiftStyle.para("", 17, RiftStyle.color(Palette.RIFT_TEXT_2))
	body.add_child(_track_caption)
	_claim = _plain_button("", _on_claim, Palette.RIFT_AMBER)
	_claim.name = "Claim"
	_claim.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART # Its text names a reward and can be long.
	body.add_child(_claim)
	_steps = VBoxContainer.new()
	_steps.name = "Steps"
	_steps.add_theme_constant_override(&"separation", 2)
	body.add_child(_steps)
	var track := Data.catalog.rift_track
	if track != null:
		for index: int in track.steps.size():
			_steps.add_child(_step_row(index, track.steps[index]))
	Events.rift_changed.connect(_on_rift_changed)


func _plain_button(text: String, action: Callable, accent: StringName = Palette.RIFT_TEAL) -> Button:
	var b := Button.new()
	b.text = text
	RiftStyle.style_button(b, accent, 19)
	Layout.set_min(b, Vector2(150, 48))
	b.pressed.connect(action)
	return b


func _step_row(index: int, step: RiftTrackStep) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	var what := RiftStyle.text(STEP_TEXT % [index + 1, step_text(step)], RiftStyle.BODY, 17, RiftStyle.color(Palette.RIFT_TEXT))
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	what.clip_text = true
	row.add_child(what)
	row.add_child(RiftStyle.text(STEP_AT % UiFormat.short_text(step.cores), RiftStyle.BODY, 16, RiftStyle.color(Palette.RIFT_TEXT_2)))
	var state := RiftStyle.text("", RiftStyle.CAPS, 15, RiftStyle.color(Palette.RIFT_TEXT_2))
	state.custom_minimum_size.x = 92.0
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(state)
	_step_states.append(state)
	return row


## A track step's reward in words.
static func step_text(step: RiftTrackStep) -> String:
	match step.kind:
		RiftTrackStep.Kind.SUPPLIES:
			var def := Data.catalog.find_consumable(step.id)
			return "%d x %s" % [step.amount, def.display_name if def != null else String(step.id)]
		RiftTrackStep.Kind.GOLD_PCT:
			return "+%d%% gold from kills, for good" % step.amount
		RiftTrackStep.Kind.XP_PCT:
			return "+%d%% XP, for good" % step.amount
		RiftTrackStep.Kind.CORES_PCT:
			return "+%d%% Void Cores, for good" % step.amount
		RiftTrackStep.Kind.SCHEME:
			return "Accent color %s (Settings)" % String(step.id)
	return ""


## Hours, minutes, and seconds, for a season's three hours.
static func long_clock_text(seconds: int) -> String:
	return "%d:%02d:%02d" % [seconds / SECONDS_PER_HOUR, (seconds % SECONDS_PER_HOUR) / SECONDS_PER_MINUTE, seconds % SECONDS_PER_MINUTE]


## Minutes and seconds, as a clock reads.
static func clock_text(seconds: int) -> String:
	return "%d:%02d" % [seconds / SECONDS_PER_MINUTE, seconds % SECONDS_PER_MINUTE]


func content_key() -> String:
	return "modes"


func refresh() -> void:
	Game.sync_season() # A new week may have begun since the panel was last open.
	var state := Game.state
	if state != null:
		_tier = RiftRules.max_tier(state, Data.balance)
		_choice = 0
	refresh_light()


func _on_rift_changed() -> void:
	if visible:
		refresh()


func refresh_light() -> void:
	var state := Game.state
	if state == null or _cores == null:
		return
	var b := Data.balance
	_cores.text = CORES_TEXT % UiFormat.short_text(state.void_cores)
	_cores.tooltip_text = UiFormat.int_text(state.void_cores)
	_record.text = RECORD_TEXT % [str(state.rift_tier) if state.rift_tier > 0 else NONE_TEXT, state.rift_clears,
		clock_text(state.rift_best_ticks / b.ticks_per_second) if state.rift_best_ticks > 0 else NONE_TEXT]
	var inside := Game.rift != null
	var open := RiftRules.is_open(state)
	_tier = clampi(_tier, 1, RiftRules.max_tier(state, b))
	_leave.visible = inside
	_tier_row.visible = open and not inside
	_rule.visible = open or inside
	if inside:
		_status.text = INSIDE_TEXT % [Game.rift.tier, _names(Game.rift.modifiers), Game.rift.wave, Game.rift.waves + 1]
		_rule.text = _rules(Game.rift.modifiers)
		_show_rule_icons(Game.rift.modifiers)
	elif open:
		var sets := RiftRules.choices(state)
		_choice = clampi(_choice, 0, sets - 1)
		_fork.visible = sets > 1
		var rules := RiftRules.offered(state, Data.catalog, b, _tier, _choice)
		_status.text = OPEN_TEXT % _names(rules)
		_rule.text = "%s\n%s" % [_rules(rules), WINDOW_TEXT % clock_text(RiftRules.seconds_left(state))]
		_show_rule_icons(rules)
		if sets > 1:
			_rule.text = "%s\n%s" % [FORK_LINE % [_choice + 1, sets], _rule.text]
		_tier_label.text = TIER_TEXT % _tier
		_tier_label.tooltip_text = TIER_TIP % b.rift_second_modifier_tier
		_tier_down.disabled = _tier <= 1
		_tier_up.disabled = _tier >= RiftRules.max_tier(state, b)
		_enter.disabled = not ActivePlay.is_active() or Game.gauntlet != null
		_enter.tooltip_text = RIFT_BUSY_TIP if Game.gauntlet != null else (AWAY_TIP if _enter.disabled else "")
	else:
		var wait := RiftRules.seconds_to_next(state)
		_status.text = (CLOSED_TEXT % clock_text(wait)) if state.rift_next_at > 0 else UNSCHEDULED_TEXT
	_refresh_gauntlet(state)
	_refresh_season()
	_refresh_track(Game.main_state())


func _refresh_gauntlet(state: GameState) -> void:
	var b := Data.balance
	var open := GauntletRules.is_unlocked(state, Data.catalog, b)
	var inside := Game.gauntlet != null
	var waiting := GauntletRules.has_run(state) and not inside
	var best := NONE_TEXT
	if state.gauntlet_best_wave > 0:
		best = G_BEST_TEXT % [state.gauntlet_best_wave, b.gauntlet_waves, clock_text(state.gauntlet_best_ticks / b.ticks_per_second)]
	if not open:
		_g_status.text = G_LOCKED_TEXT % [b.gauntlet_unlock_ascensions, b.gauntlet_unlock_bosses, GauntletRules.distinct_bosses(state, Data.catalog, b)]
	elif inside:
		_g_status.text = G_INSIDE_TEXT % [Game.gauntlet.wave, Game.gauntlet.waves, Game.gauntlet.boss.display_name if Game.gauntlet.boss != null else ""]
	elif waiting:
		_g_status.text = G_PAUSED_TEXT % [GauntletRules.paused_wave(state), b.gauntlet_waves, best]
	else:
		_g_status.text = G_IDLE_TEXT % best
	var here := ActivePlay.is_active()
	var busy := Game.rift != null
	var tip := G_BUSY_TIP if busy else ("" if here else AWAY_TIP)
	_g_start.visible = open and not inside
	_g_start.text = G_RESTART_TEXT if waiting else G_START_TEXT
	_g_start.disabled = busy or not here
	_g_start.tooltip_text = tip
	_g_resume.visible = open and waiting
	_g_resume.text = G_RESUME_TEXT % GauntletRules.paused_wave(state)
	_g_resume.disabled = busy or not here
	_g_resume.tooltip_text = tip
	_g_pause.visible = inside
	_g_abandon.visible = inside or waiting
	_g_abandon.text = G_ABANDON_CONFIRM if _abandon_armed else G_ABANDON_TEXT


## The week's rules and where the save stands in it. The season lives on the main save even
## while its run is the one on screen.
func _refresh_season() -> void:
	var main := Game.main_state()
	if main == null or _s_rules == null:
		return
	var b := Data.balance
	var week := main.season_week
	_s_button.visible = week > 0
	if week <= 0:
		_s_rules.text = ""
		_s_status.text = ""
		_s_pay.text = ""
		return
	var set := SeasonRules.rules(week, Data.catalog, b)
	var banned := PackedStringArray()
	for id: StringName in set.banned:
		banned.append(Data.catalog.find_unit(id).display_name)
	_s_rules.text = "%s\n%s" % [S_RULES_TEXT % [SeasonBoard.week_text(week), Data.catalog.find_unit(set.starter).display_name, ", ".join(banned)], _rules(set.modifiers)]
	var best := SeasonRules.score(main, week)
	var inside := Game.in_season
	var left := SeasonRules.seconds_left(main, b, Game.state if inside else null)
	if inside:
		_s_status.text = S_INSIDE_TEXT % [Game.state.stage.stage, long_clock_text(left)]
	elif main.season_done or left <= 0:
		_s_status.text = S_DONE_TEXT % best
	else:
		_s_status.text = S_IDLE_TEXT % [(S_STAGE_TEXT % best) if best > 0 else NONE_TEXT, long_clock_text(left)]
	var lines := PackedStringArray()
	var claimed := int(main.season_claimed.get(week, 0))
	for index: int in b.season_thresholds.size():
		var top := index == b.season_thresholds.size() - 1
		lines.append(S_PAY_TEXT % [b.season_thresholds[index], b.season_threshold_cores * (index + 1), (S_PAY_TOP % String(set.theme)) if top else "", S_PAID if index < claimed else ""])
	_s_pay.text = "\n".join(lines)
	var busy := Game.rift != null or Game.gauntlet != null
	var here := ActivePlay.is_active()
	_s_button.text = S_LEAVE_TEXT if inside else (S_RESUME_TEXT if not main.season_run.is_empty() else S_START_TEXT)
	_s_button.visible = inside or not (main.season_done or left <= 0)
	_s_button.disabled = not inside and (busy or not here)
	_s_button.tooltip_text = S_LEAVE_TIP if inside else (S_BUSY_TIP if busy else ("" if here else AWAY_TIP))


func _on_season() -> void:
	Audio.play_sfx(&"click")
	if Game.in_season:
		Game.leave_season()
		refresh_light()
	elif Game.enter_season():
		close()
	else:
		refresh_light()


func season_status() -> String:
	return _s_status.text


func season_rules_text() -> String:
	return _s_rules.text


func season_button() -> Button:
	return _s_button


func _on_gauntlet_start() -> void:
	Audio.play_sfx(&"click")
	_abandon_armed = false
	if Game.start_gauntlet():
		close()
	else:
		refresh_light()


func _on_gauntlet_resume() -> void:
	Audio.play_sfx(&"click")
	_abandon_armed = false
	if Game.start_gauntlet(true):
		close()
	else:
		refresh_light()


func _on_gauntlet_pause() -> void:
	Audio.play_sfx(&"click")
	Game.pause_gauntlet()
	refresh_light()


## The first press arms the button; the second gives the run up.
func _on_gauntlet_abandon() -> void:
	Audio.play_sfx(&"click")
	if not _abandon_armed:
		_abandon_armed = true
	else:
		_abandon_armed = false
		Game.abandon_gauntlet()
	refresh_light()


func gauntlet_status() -> String:
	return _g_status.text


func gauntlet_button(which: StringName) -> Button:
	return get(which) as Button


func _refresh_track(state: GameState) -> void:
	var track := Data.catalog.rift_track
	if track == null:
		return
	var steps := track.steps
	var reached := RiftRules.steps_reached(state, Data.catalog)
	_track_caption.text = TRACK_CAPTION % [state.rift_track_claimed, steps.size(), UiFormat.short_text(state.void_cores_earned)]
	for index: int in _step_states.size():
		var label := _step_states[index]
		if index < state.rift_track_claimed:
			label.text = CLAIMED_TEXT
		elif index < reached:
			label.text = READY_TEXT
		else:
			label.text = ""
	var can := RiftRules.can_claim(state, Data.catalog)
	_claim.disabled = not can
	if state.rift_track_claimed >= steps.size():
		_claim.text = CLAIM_DONE
	elif can:
		_claim.text = CLAIM_TEXT % step_text(steps[state.rift_track_claimed])
	else:
		var next := steps[state.rift_track_claimed]
		_claim.text = CLAIM_NEXT % [step_text(next), UiFormat.short_text(next.cores)]


## The painted icon of each rule in play, in order (rebuilt only when the rules change).
func _show_rule_icons(rules: Array[RiftModifierDef]) -> void:
	var ids: Array[StringName] = []
	for rule: RiftModifierDef in rules:
		ids.append(rule.id)
	if str(ids) != _rule_icons_key:
		_rule_icons_key = str(ids)
		PaintedIcons.fill(_rule_icons, ids, 44.0)


func rule_icons() -> HBoxContainer:
	return _rule_icons


func _names(rules: Array[RiftModifierDef]) -> String:
	var names := PackedStringArray()
	for rule: RiftModifierDef in rules:
		names.append(rule.display_name)
	return " + ".join(names) if not names.is_empty() else "no modifier"


func _rules(rules: Array[RiftModifierDef]) -> String:
	var lines := PackedStringArray()
	for rule: RiftModifierDef in rules:
		lines.append("%s: %s" % [rule.display_name, rule.text()])
	return "\n".join(lines)


## The Fork in the Rift: shows the other set of modifiers, which ENTER then fights under.
func _on_fork() -> void:
	_choice += 1
	if _choice >= RiftRules.choices(Game.state):
		_choice = 0
	Audio.play_sfx(&"click")
	refresh_light()


func fork_button() -> Button:
	return _fork


func rift_choice() -> int:
	return _choice


func _step_tier(by: int) -> void:
	_tier += by
	Audio.play_sfx(&"click")
	refresh_light()


func _on_enter() -> void:
	Audio.play_sfx(&"click")
	if Game.enter_rift(_tier, _choice):
		close()
	else:
		refresh_light()


func _on_leave() -> void:
	Audio.play_sfx(&"click")
	Game.leave_rift()
	refresh_light()


func _on_claim() -> void:
	if Game.claim_rift_step() != null:
		Audio.play_sfx(&"click")
	refresh_light()


func apply_layout() -> void:
	title_label().add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_TEXT))
	RiftStyle.refit(self)


func enter_button() -> Button:
	return _enter


func leave_button() -> Button:
	return _leave


func claim_button() -> Button:
	return _claim


func status_text() -> String:
	return _status.text


## The window's countdown is on the active clock: redraw when its second changes.
func _process(_delta: float) -> void:
	if not visible or Game.state == null:
		return
	var second := Game.state.active_seconds
	if second != _shown_second:
		_shown_second = second
		refresh_light()
