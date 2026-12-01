class_name TranscendConfirm
extends OverlayPanel
## Confirms a transcendence (ARCHITECTURE.md section 21, change 80), in plain numbers: the Star
## Fragments it pays, everything it takes back (ascensions and their bonus, shards, perks,
## levels, the stage, and all gear but relics, which is sold), what Rift Pressure becomes, and
## what stays. Every figure is read from one TranscendPlan (Game.transcend_plan), the same plan
## Game.transcend() then applies, so what is shown is what happens.
##
## Confirm transcends once: it hands Game.transcend() the signature of the plan on screen, and
## a second press, or a save that changed since the figures were drawn, does nothing (the
## dialog then shows the new figures to confirm again). Cancel, Esc, or B close it and change
## nothing. Keys start on Cancel. The Constellation adds it beside itself in Overlays.

signal transcended

const FRAME: Vector2 = Vector2(1040, 860)
const HEIGHT_SHARE: float = 0.9
const TITLE_TEXT: String = "CONFIRM TRANSCENDENCE"
const GAIN_FRAGMENTS: String = "+%s Star Fragments (%d for ascensions spent, %d for reaching stage %s)"
const GAIN_HELD: String = "Star Fragments on hand: %s  to  %s"
const GAIN_SALE: String = "+%s gold from selling %d piece%s of gear (gold: %s  to  %s)"
const RESET_ASCENSIONS: String = "Ascensions: %d back to 0. All stats %s  to  %s, XP bonus %s  to  %s."
const RESET_SHARDS: String = "Rift Shards: %s lost. Rift Perks: %s rank%s lost."
const RESET_LEVELS: String = "Levels: %d unit%s restart at level %d. %s level%s lost in all; the highest was %d."
const RESET_GEAR: String = "Gear: all %d piece%s that are not relics are sold."
const RESET_GEAR_NONE: String = "Gear: there is none to sell."
const RESET_ARTIFACTS: String = "Of those, %d %s."
const RESET_PROTECTED: String = "Protection does not survive a transcendence: %d protected piece%s %s sold too."
const RESET_STAGE: String = "Stage: from stage %s back to stage %d (%s stage%s)."
const PRESSURE_TEXT: String = "Rift Pressure: enemies have %s HP and attack now, and %s when the next run starts. Each of the first %d transcendences adds to it for good."
const PRESSURE_CAPPED: String = "Rift Pressure: enemies have %s HP and attack now, and %s when the next run starts. This transcendence adds none: the first %d already count."
const KEEPS_TEXT: String = "Roster: %d unit%s  ·  Gold  ·  Upgrade levels: %s  ·  Environments: %d  ·  Relics: %d  ·  Void Cores: %s  ·  Stars: %d  ·  Achievements, records, journal, supplies, cosmetics  ·  Every unlock (speeds, blitz, auto-sell, the Gauntlet)"
const KEEPS_DOCTRINE: String = "  ·  Doctrine: %s"
const CHANGED_TITLE: String = "THE RUN CHANGED"
const CHANGED_TEXT: String = "Something changed while this was open, so nothing happened. These are the new figures: confirm again."
const CANCEL_TEXT: String = "CANCEL"
const CONFIRM_TEXT: String = "TRANSCEND NOW"

var _from: Label
var _to: Label
var _gains: VBoxContainer
var _resets: VBoxContainer
var _keeps: Label
var _pressure: Label
var _cancel: Button
var _confirm: Button
var _changed: PanelContainer
var _done: bool = false
## The signature of the plan on screen (TranscendPlan.signature): what Confirm agrees to.
var _shown: String = ""


func title() -> String:
	return TITLE_TEXT


func frame_size() -> Vector2:
	var view := Layout.viewport_size() if is_inside_tree() else Vector2(1920, 1080)
	return Vector2(FRAME.x, minf(FRAME.y, floorf(view.y * HEIGHT_SHARE)))


func scrolls_on_desktop() -> bool:
	return true


func frame_surface() -> Control:
	var surface := Panel.new()
	surface.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_BG, 1.0),
		RiftStyle.color(Palette.RIFT_VIOLET, 0.7), 1, RiftStyle.BEVEL_FRAME))
	return surface


func default_focus() -> Control:
	return _cancel


func confirm_button() -> Button:
	return _confirm


func cancel_button() -> Button:
	return _cancel


func build() -> void:
	close_button().accessibility_name = "Cancel transcendence"
	body.add_theme_constant_override(&"separation", 18)
	var numerals := HBoxContainer.new()
	numerals.alignment = BoxContainer.ALIGNMENT_CENTER
	numerals.add_theme_constant_override(&"separation", 20)
	_from = RiftStyle.text("", RiftStyle.HEADING, 46, RiftStyle.color(Palette.RIFT_TEXT_2))
	numerals.add_child(_from)
	var arrow := RiftStyle.icon("arrow.svg", 36.0, RiftStyle.color(Palette.RIFT_TEXT_2))
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	numerals.add_child(arrow)
	_to = RiftStyle.text("", RiftStyle.HEADING, 46, RiftStyle.color(Palette.RIFT_VIOLET))
	numerals.add_child(_to)
	body.add_child(numerals)
	_gains = _section("YOU GAIN", "shard.svg", Palette.RIFT_VIOLET)
	_resets = _section("RESETS", "reset.svg", Palette.RIFT_AMBER)
	var keeps := _section("KEEPS", "layers.svg", Palette.RIFT_TEAL)
	_keeps = RiftStyle.para("", 20, RiftStyle.color(Palette.RIFT_TEXT))
	keeps.add_child(_keeps)
	var note := PanelContainer.new()
	note.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_AMBER, 0.08),
		RiftStyle.color(Palette.RIFT_AMBER, 0.7), 1, RiftStyle.BEVEL_CARD, 14.0))
	var note_row := HBoxContainer.new()
	note_row.add_theme_constant_override(&"separation", 12)
	var mark := RiftStyle.icon("warning.svg", 34.0, RiftStyle.color(Palette.RIFT_AMBER))
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	note_row.add_child(mark)
	_pressure = RiftStyle.para("", 19, RiftStyle.color(Palette.RIFT_TEXT))
	_pressure.name = "Pressure"
	note_row.add_child(_pressure)
	note.add_child(note_row)
	body.add_child(note)
	_changed = RiftKit.notice("warning.svg", Palette.RIFT_AMBER)
	_changed.name = "Changed"
	RiftKit.set_notice(_changed, "warning.svg", Palette.RIFT_AMBER, CHANGED_TITLE, CHANGED_TEXT)
	_changed.visible = false
	body.add_child(_changed)
	# Cancel and Confirm sit under the scrolling figures, outside them, always in view.
	var actions := flow_box(Flow.STACK_NARROW, 16)
	actions.name = "Actions"
	(body.get_parent().get_parent() as Control).add_child(actions)
	_cancel = Button.new()
	_cancel.name = "Cancel"
	_cancel.text = CANCEL_TEXT
	_cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RiftStyle.style_button(_cancel, Palette.RIFT_TEXT_2, 22)
	_cancel.pressed.connect(Audio.play_sfx.bind(&"click"))
	_cancel.pressed.connect(close)
	actions.add_child(_cancel)
	_confirm = Button.new()
	_confirm.name = "Confirm"
	_confirm.text = CONFIRM_TEXT
	_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RiftStyle.style_button(_confirm, Palette.RIFT_VIOLET, 26, RiftStyle.HEADING)
	_confirm.pressed.connect(_on_confirm)
	actions.add_child(_confirm)
	var pair: Array[Control] = [_cancel, _confirm]
	UiNav.link_row(pair, false)


func apply_layout() -> void:
	title_label().add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_VIOLET))
	RiftStyle.refit(self)
	for button: Button in [_cancel, _confirm]:
		Layout.set_min(button, Vector2(0, maxf(64.0, Layout.touch_primary())))


func open() -> void:
	_done = false
	_changed.visible = false
	super.open()


## The signature of the plan on screen (for tests).
func shown_signature() -> String:
	return _shown


func refresh() -> void:
	# One plan: every figure below is read from it, and Confirm applies this very plan.
	var plan := Game.transcend_plan()
	_shown = plan.signature()
	_from.text = RiftStyle.roman(plan.from_count)
	_to.text = RiftStyle.roman(plan.to_count)
	_fill(_gains, gain_lines(plan, Data.balance))
	_fill(_resets, loss_lines(plan))
	_keeps.text = keep_line(plan)
	_pressure.text = pressure_line(plan, Data.balance)
	_confirm.disabled = not plan.allowed or _done
	_confirm.accessibility_description = "Resets ascensions, perks and the run, and pays %s Star Fragments." % UiFormat.int_text(plan.fragments)


## What the transcendence pays, one line each.
static func gain_lines(plan: TranscendPlan, b: BalanceConfig) -> Array[String]:
	var for_ascensions := plan.ascensions_spent * b.transcend_fragments_per_ascension
	var out: Array[String] = [
		GAIN_FRAGMENTS % [UiFormat.short_text(plan.fragments), for_ascensions, plan.fragments - for_ascensions, UiFormat.int_text(plan.best_stage)],
		GAIN_HELD % [UiFormat.short_text(plan.fragments_after - plan.fragments), UiFormat.short_text(plan.fragments_after)]]
	if not plan.sold.is_empty():
		out.append(GAIN_SALE % [UiFormat.short_text(plan.sale_gold), plan.sold.size(), "" if plan.sold.size() == 1 else "s",
			UiFormat.short_text(plan.gold_after - plan.sale_gold), UiFormat.short_text(plan.gold_after)])
	return out


## What the transcendence takes, in numbers.
static func loss_lines(plan: TranscendPlan) -> Array[String]:
	var out: Array[String] = [
		RESET_ASCENSIONS % [plan.ascensions_spent, _pct(plan.stat_pct_from), _pct(plan.stat_pct_to), _pct(plan.xp_pct_from), _pct(plan.xp_pct_to)],
		RESET_SHARDS % [UiFormat.short_text(plan.shards_lost), UiFormat.int_text(plan.perk_ranks_lost), "" if plan.perk_ranks_lost == 1 else "s"],
		RESET_LEVELS % [plan.units, "" if plan.units == 1 else "s", plan.start_level,
			UiFormat.int_text(plan.levels_lost), "" if plan.levels_lost == 1 else "s", plan.highest_level]]
	if plan.sold.is_empty():
		out.append(RESET_GEAR_NONE)
	else:
		var gear := RESET_GEAR % [plan.sold.size(), "" if plan.sold.size() == 1 else "s"]
		if plan.artifacts_sold > 0:
			gear += " " + RESET_ARTIFACTS % [plan.artifacts_sold, "is an artifact" if plan.artifacts_sold == 1 else "are artifacts"]
		out.append(gear)
	var stages := plan.stages_lost()
	out.append(RESET_STAGE % [UiFormat.int_text(plan.stage_from), plan.start_stage, UiFormat.int_text(stages), "" if stages == 1 else "s"])
	if plan.protected_sold > 0:
		out.append(RESET_PROTECTED % [plan.protected_sold, "" if plan.protected_sold == 1 else "s", "is" if plan.protected_sold == 1 else "are"])
	return out


## What stays, with its figures.
static func keep_line(plan: TranscendPlan) -> String:
	var out := KEEPS_TEXT % [plan.units, "" if plan.units == 1 else "s", UiFormat.int_text(plan.upgrade_levels), plan.environments,
		plan.kept.size(), UiFormat.short_text(plan.void_cores), plan.nodes]
	var doctrine := Data.catalog.find_doctrine(plan.doctrine)
	if doctrine != null:
		out += KEEPS_DOCTRINE % doctrine.display_name
	return out


## What Rift Pressure is now and at the start of the next run, and whether this one adds to it.
static func pressure_line(plan: TranscendPlan, b: BalanceConfig) -> String:
	var template := PRESSURE_TEXT if plan.from_count < b.transcend_pressure_cap else PRESSURE_CAPPED
	return template % [_pct(plan.pressure_pct_from), _pct(plan.pressure_pct_to), b.transcend_pressure_cap]


## Transcends once, on the plan shown: the first press locks the button, and Game.transcend
## refuses a plan that is no longer the save's. Then the new figures show, to be confirmed again.
func _on_confirm() -> void:
	if _done:
		return
	_done = true
	_confirm.disabled = true
	if not Game.transcend(_shown):
		_done = false
		_changed.visible = TranscendRules.can_transcend(Game.state, Data.balance)
		refresh()
		return
	close()
	transcended.emit()


func _section(word: String, file: String, token: StringName) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 10)
	var mark := RiftStyle.icon(file, 24.0, RiftStyle.color(token))
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(mark)
	head.add_child(RiftStyle.text(word, RiftStyle.CAPS, 18, RiftStyle.color(token)))
	box.add_child(head)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", 2)
	box.add_child(lines)
	body.add_child(box)
	return lines


func _fill(box: VBoxContainer, lines: Array[String]) -> void:
	while box.get_child_count() < lines.size():
		box.add_child(RiftStyle.para("", 20, RiftStyle.color(Palette.RIFT_TEXT)))
	for i: int in box.get_child_count():
		var label := box.get_child(i) as Label
		label.visible = i < lines.size()
		if i < lines.size():
			label.text = lines[i]


static func _pct(pct: int) -> String:
	return "+%s%%" % UiFormat.short_text(pct - IntMath.PERCENT)
