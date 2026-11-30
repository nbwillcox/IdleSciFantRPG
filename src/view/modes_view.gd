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
const ENTER_TEXT: String = "ENTER THE RIFT"
const LEAVE_TEXT: String = "LEAVE THE RIFT"
const LEAVE_TIP: String = "Walk out now and keep what the rift has paid so far."
const AWAY_TIP: String = "Press a key or tap first: a rift is entered only while you are here."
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
var _track_caption: Label
var _claim: Button
var _steps: VBoxContainer
var _step_states: Array[Label] = []
var _tier: int = 1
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
	_rule = RiftStyle.para("", 18, RiftStyle.color(Palette.RIFT_TEXT_2))
	_rule.name = "Rule"
	body.add_child(_rule)
	_tier_row = flow_box(Flow.STACK_NARROW, 8)
	body.add_child(_tier_row)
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


## Minutes and seconds, as a clock reads.
static func clock_text(seconds: int) -> String:
	return "%d:%02d" % [seconds / SECONDS_PER_MINUTE, seconds % SECONDS_PER_MINUTE]


func content_key() -> String:
	return "modes"


func refresh() -> void:
	var state := Game.state
	if state != null:
		_tier = RiftRules.max_tier(state, Data.balance)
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
	elif open:
		var rules := RiftRules.offered(state, Data.catalog, b, _tier)
		_status.text = OPEN_TEXT % _names(rules)
		_rule.text = "%s\n%s" % [_rules(rules), WINDOW_TEXT % clock_text(RiftRules.seconds_left(state))]
		_tier_label.text = TIER_TEXT % _tier
		_tier_label.tooltip_text = TIER_TIP % b.rift_second_modifier_tier
		_tier_down.disabled = _tier <= 1
		_tier_up.disabled = _tier >= RiftRules.max_tier(state, b)
		_enter.disabled = not ActivePlay.is_active()
		_enter.tooltip_text = AWAY_TIP if _enter.disabled else ""
	else:
		var wait := RiftRules.seconds_to_next(state)
		_status.text = (CLOSED_TEXT % clock_text(wait)) if state.rift_next_at > 0 else UNSCHEDULED_TEXT
	_refresh_track(state)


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


func _step_tier(by: int) -> void:
	_tier += by
	Audio.play_sfx(&"click")
	refresh_light()


func _on_enter() -> void:
	Audio.play_sfx(&"click")
	if Game.enter_rift(_tier):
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
