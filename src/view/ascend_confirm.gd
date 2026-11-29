class_name AscendConfirm
extends OverlayPanel
## Confirms an ascension (ARCHITECTURE.md section 8): what it pays, what resets (with where the
## new run starts, from RiftPerks), what stays, and the artifact rule in force (worn artifacts
## reset before keep_artifacts_ascensions; from then on they stay and the bag's artifacts and junk
## sell first, with the figure). Confirm calls Game.ascend() once (a second press does nothing)
## and emits ascended; Cancel, Esc, or B close it and change nothing. Keys start on Cancel.
## The Ascension chamber adds it beside itself in Overlays on first use.

signal ascended

const FRAME: Vector2 = Vector2(980, 760)
const HEIGHT_SHARE: float = 0.9
const TITLE_TEXT: String = "CONFIRM ASCENSION"
const GAIN_SHARDS: String = "+%s Rift Shards"
const GAIN_STATS: String = "All stats %s  to  %s"
const GAIN_XP: String = "XP bonus %s  to  %s"
const GAIN_SALE: String = "+%s gold from selling %d bag piece%s first"
const RESET_LEVELS: String = "Unit levels and XP: every unit restarts at level %d"
const RESET_GEAR: String = "Gear: every worn piece and everything in the bag"
const RESET_GEAR_KEEPING: String = "Gear: everything but worn artifacts; the bag is emptied"
const RESET_STAGE: String = "Stage: the new run starts at stage %d"
const KEEPS_TEXT: String = "Roster, environments, gold, upgrades, Rift Perks and shards, and every ascension bonus."
const KEEPS_KEEPING_TEXT: String = "Roster, worn artifacts, environments, gold, upgrades, Rift Perks and shards, and every ascension bonus."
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
var _done: bool = false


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
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(spacer)
	var actions := flow_box(Flow.STACK_NARROW, 16)
	body.add_child(actions)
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
	super.open()


func refresh() -> void:
	var state := Game.state
	var b := Data.balance
	var catalog := Data.catalog
	var count := state.ascension.count
	var ready := AscensionRules.can_ascend(state, b)
	_from.text = RiftStyle.roman(count)
	_to.text = RiftStyle.roman(count + 1)
	var keeping := Selling.keeps_artifacts(state, b)
	var sale := Selling.ascension_sale(state, catalog, b)
	var sale_gold := Selling.total_value(sale, catalog, b)
	var gains: Array[String] = [GAIN_SHARDS % UiFormat.short_text(RiftPerks.shards_for_ascending(state, b)),
		GAIN_STATS % [_pct(AscensionRules.stat_pct(count, b)), _pct(AscensionRules.stat_pct(count + 1, b))],
		GAIN_XP % [_pct(AscensionRules.xp_pct(count, b)), _pct(AscensionRules.xp_pct(count + 1, b))]]
	if keeping and not sale.is_empty():
		gains.append(GAIN_SALE % [UiFormat.short_text(sale_gold), sale.size(), "" if sale.size() == 1 else "s"])
	_fill(_gains, gains)
	var resets: Array[String] = [RESET_LEVELS % RiftPerks.run_start_level(state, catalog, b),
		RESET_GEAR_KEEPING if keeping else RESET_GEAR,
		RESET_STAGE % RiftPerks.run_start_stage(state, catalog, b)]
	_fill(_resets, resets)
	_keeps.text = KEEPS_KEEPING_TEXT if keeping else KEEPS_TEXT
	if keeping:
		var sold := SALE_TEXT % [sale.size(), "" if sale.size() == 1 else "s", UiFormat.short_text(sale_gold)] if not sale.is_empty() else NO_SALE_TEXT
		_artifacts.text = ARTIFACTS_KEEP % sold
	else:
		_artifacts.text = ARTIFACTS_LATER % [b.keep_artifacts_ascensions, count]
	_confirm.disabled = not ready or _done
	_confirm.accessibility_description = "Resets this run and pays %s Rift Shards." % UiFormat.int_text(RiftPerks.shards_for_ascending(state, b))


## Ascends once: the first press locks the button; the rules check the level again.
func _on_confirm() -> void:
	if _done:
		return
	if not AscensionRules.can_ascend(Game.state, Data.balance):
		refresh()
		return
	_done = true
	_confirm.disabled = true
	var before := Game.state.ascension.count
	Game.ascend()
	var ok := Game.state.ascension.count == before + 1
	close()
	if ok:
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
