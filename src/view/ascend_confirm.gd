class_name AscendConfirm
extends OverlayPanel
## Confirms an ascension (ARCHITECTURE.md section 8), in plain numbers: what it pays, what is
## lost (how many levels, stages, and pieces, and whether any of them are artifacts or
## protected), what stays, and the artifact rule in force (worn artifacts reset before
## keep_artifacts_ascensions; from then on they stay and the bag's artifacts and junk sell
## first, with the figure). Every figure is read from one AscensionPlan (Game.ascension_plan),
## the same plan Game.ascend() then applies, so what is shown is what happens.
##
## Confirm ascends once: it hands Game.ascend() the signature of the plan on screen, and a
## second press, or a run that changed since the figures were drawn, does nothing (the dialog
## then shows the new figures to confirm again). Cancel, Esc, or B close it and change nothing.
## Keys start on Cancel. The Ascension chamber adds it beside itself in Overlays on first use.

signal ascended

const FRAME: Vector2 = Vector2(1040, 840)
const HEIGHT_SHARE: float = 0.9
const TITLE_TEXT: String = "CONFIRM ASCENSION"
const GAIN_SHARDS: String = "+%s Rift Shards"
const GAIN_STATS: String = "All stats %s  to  %s"
const GAIN_XP: String = "XP bonus %s  to  %s"
const GAIN_PRESSURE: String = "Rift Pressure: enemies %s  to  %s HP and attack"
const GAIN_HELD: String = "Rift Shards on hand: %s  to  %s"
const GAIN_SALE: String = "+%s gold from selling %d bag piece%s first (gold: %s  to  %s)"
const RESET_LEVELS: String = "Levels: %d unit%s restart at level %d. %s level%s lost in all; the highest was %d."
const RESET_GEAR: String = "Gear: %d worn piece%s and %d bag piece%s are lost."
const RESET_GEAR_NONE: String = "Gear: no piece is lost."
const RESET_ARTIFACTS: String = "Of those, %d %s."
const RESET_PROTECTED: String = "Protection does not survive an ascension: %d protected piece%s %s lost too."
const SOLD_PROTECTED: String = "%d protected bag piece%s %s sold with the rest."
const RESET_STAGE: String = "Stage: from stage %s back to stage %d (%s stage%s)."
const KEEPS_TEXT: String = "Roster: %d unit%s  ·  Gold: %s  ·  Upgrade levels: %s  ·  Rift Perk ranks: %s  ·  Environments: %d  ·  Every ascension bonus"
const KEEPS_WORN: String = "  ·  Worn pieces that stay: %d"
const KEEPS_RELICS: String = "  ·  Bag relics: %d"
const KEEPS_DOCTRINE: String = "  ·  Doctrine: %s"
const CHANGED_TITLE: String = "THE RUN CHANGED"
const CHANGED_TEXT: String = "Something changed while this was open, so nothing happened. These are the new figures: confirm again."
const ARTIFACTS_LATER: String = "Artifacts reset with the rest of your gear. Keeping worn artifacts starts once you have ascended %d times (%d so far)."
const ARTIFACTS_KEEP: String = "Worn artifacts stay on their units. %s"
const SALE_TEXT: String = "First, %d bag piece%s (artifacts and junk) sell for %s gold."
const NO_SALE_TEXT: String = "Nothing in the bag to sell."
const CANCEL_TEXT: String = "CANCEL"
const CONFIRM_TEXT: String = "ASCEND NOW"

var _from: Label
var _to: Label
var _gains: VBoxContainer
var _resets: VBoxContainer
var _keeps: Label
var _artifacts: Label
var _cancel: Button
var _confirm: Button
var _changed: PanelContainer
var _done: bool = false
## The signature of the plan on screen (AscensionPlan.signature): what Confirm agrees to.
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
		RiftStyle.color(Palette.RIFT_TEAL, 0.6), 1, RiftStyle.BEVEL_FRAME))
	return surface


func default_focus() -> Control:
	return _cancel


func confirm_button() -> Button:
	return _confirm


func cancel_button() -> Button:
	return _cancel


func build() -> void:
	close_button().accessibility_name = "Cancel ascension"
	body.add_theme_constant_override(&"separation", 18)
	var numerals := HBoxContainer.new()
	numerals.alignment = BoxContainer.ALIGNMENT_CENTER
	numerals.add_theme_constant_override(&"separation", 20)
	_from = RiftStyle.text("", RiftStyle.HEADING, 46, RiftStyle.color(Palette.RIFT_TEXT_2))
	numerals.add_child(_from)
	var arrow := RiftStyle.icon("arrow.svg", 36.0, RiftStyle.color(Palette.RIFT_TEXT_2))
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	numerals.add_child(arrow)
	_to = RiftStyle.text("", RiftStyle.HEADING, 46, RiftStyle.color(Palette.RIFT_TEAL))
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
	var laurel := RiftStyle.icon("laurel.svg", 34.0, RiftStyle.color(Palette.RIFT_AMBER))
	laurel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	note_row.add_child(laurel)
	_artifacts = RiftStyle.para("", 19, RiftStyle.color(Palette.RIFT_TEXT))
	note_row.add_child(_artifacts)
	note.add_child(note_row)
	body.add_child(note)
	_changed = RiftKit.notice("warning.svg", Palette.RIFT_AMBER)
	_changed.name = "Changed"
	RiftKit.set_notice(_changed, "warning.svg", Palette.RIFT_AMBER, CHANGED_TITLE, CHANGED_TEXT)
	_changed.visible = false
	body.add_child(_changed)
	# Cancel and Confirm sit under the scrolling figures, outside them: however long the list
	# of what is lost, the two buttons stay in view and cover none of it.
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
	RiftStyle.style_button(_confirm, Palette.RIFT_TEAL, 26, RiftStyle.HEADING)
	_confirm.pressed.connect(_on_confirm)
	actions.add_child(_confirm)
	var pair: Array[Control] = [_cancel, _confirm]
	UiNav.link_row(pair, false)


func apply_layout() -> void:
	var title_node := title_label()
	title_node.add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_TEAL))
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
	var b := Data.balance
	# One plan: every figure below is read from it, and Confirm applies this very plan.
	var plan := Game.ascension_plan()
	_shown = plan.signature()
	_from.text = RiftStyle.roman(plan.from_count)
	_to.text = RiftStyle.roman(plan.to_count)
	_fill(_gains, gain_lines(plan))
	_fill(_resets, loss_lines(plan))
	_keeps.text = keep_line(plan)
	if plan.keeps_artifacts:
		var sold := SALE_TEXT % [plan.bag_sold.size(), "" if plan.bag_sold.size() == 1 else "s", UiFormat.short_text(plan.sale_gold)] \
			if not plan.bag_sold.is_empty() else NO_SALE_TEXT
		_artifacts.text = ARTIFACTS_KEEP % sold
	else:
		_artifacts.text = ARTIFACTS_LATER % [b.keep_artifacts_ascensions, plan.from_count]
	_confirm.disabled = not plan.allowed or _done
	_confirm.accessibility_description = "Resets this run and pays %s Rift Shards." % UiFormat.int_text(plan.shards)


## What the ascension pays, one line each.
static func gain_lines(plan: AscensionPlan) -> Array[String]:
	var out: Array[String] = [GAIN_SHARDS % UiFormat.short_text(plan.shards),
		GAIN_HELD % [UiFormat.short_text(plan.shards_after - plan.shards), UiFormat.short_text(plan.shards_after)],
		GAIN_STATS % [_pct(plan.stat_pct_from), _pct(plan.stat_pct_to)],
		GAIN_XP % [_pct(plan.xp_pct_from), _pct(plan.xp_pct_to)],
		GAIN_PRESSURE % [_pct(plan.pressure_pct_from), _pct(plan.pressure_pct_to)]]
	if not plan.bag_sold.is_empty():
		out.append(GAIN_SALE % [UiFormat.short_text(plan.sale_gold), plan.bag_sold.size(), "" if plan.bag_sold.size() == 1 else "s",
			UiFormat.short_text(plan.gold_kept), UiFormat.short_text(plan.gold_after)])
	return out


## What the ascension takes, in numbers: levels, stages, pieces, and of those the artifacts
## and the protected ones.
static func loss_lines(plan: AscensionPlan) -> Array[String]:
	var out: Array[String] = [RESET_LEVELS % [plan.units, "" if plan.units == 1 else "s", plan.start_level,
		UiFormat.int_text(plan.levels_lost), "" if plan.levels_lost == 1 else "s", plan.highest_level]]
	if plan.pieces_lost() > 0:
		var gear := RESET_GEAR % [plan.worn_lost.size(), "" if plan.worn_lost.size() == 1 else "s",
			plan.bag_lost.size(), "" if plan.bag_lost.size() == 1 else "s"]
		if plan.artifacts_lost > 0:
			gear += " " + RESET_ARTIFACTS % [plan.artifacts_lost, "is an artifact" if plan.artifacts_lost == 1 else "are artifacts"]
		out.append(gear)
	else:
		out.append(RESET_GEAR_NONE)
	var stages := plan.stages_lost()
	out.append(RESET_STAGE % [UiFormat.int_text(plan.stage_from), plan.start_stage, UiFormat.int_text(stages), "" if stages == 1 else "s"])
	if plan.protected_lost > 0:
		out.append(RESET_PROTECTED % [plan.protected_lost, "" if plan.protected_lost == 1 else "s", "is" if plan.protected_lost == 1 else "are"])
	if plan.protected_sold > 0:
		out.append(SOLD_PROTECTED % [plan.protected_sold, "" if plan.protected_sold == 1 else "s", "is" if plan.protected_sold == 1 else "are"])
	return out


## What stays, with its figures.
static func keep_line(plan: AscensionPlan) -> String:
	var out := KEEPS_TEXT % [plan.units, "" if plan.units == 1 else "s", UiFormat.short_text(plan.gold_kept),
		UiFormat.int_text(plan.upgrade_levels), UiFormat.int_text(plan.perk_ranks), plan.environments]
	if not plan.worn_kept.is_empty():
		out += KEEPS_WORN % plan.worn_kept.size()
	if not plan.bag_kept.is_empty():
		out += KEEPS_RELICS % plan.bag_kept.size()
	var doctrine := Data.catalog.find_doctrine(plan.doctrine)
	if doctrine != null:
		out += KEEPS_DOCTRINE % doctrine.display_name
	return out


## Ascends once, on the plan shown: the first press locks the button, and Game.ascend refuses a
## plan that is no longer the run's. Then the new figures show, to be confirmed again.
func _on_confirm() -> void:
	if _done:
		return
	_done = true
	_confirm.disabled = true
	if not Game.ascend(_shown):
		_done = false
		_changed.visible = AscensionRules.can_ascend(Game.state, Data.balance)
		refresh()
		return
	close()
	ascended.emit()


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
