class_name RosterTile
extends PanelContainer
## One owned unit on the Upgrades screen: its sprite, full name, level, role and style, and a
## party button that shows its state in words: ACTIVE or RESERVE. Pressing it moves the unit
## out of or into the active party through Game.set_active (Recruiting's rules: never past the
## party size, never the last active unit); those cases disable the button and say why in its
## tooltip and description. Changes apply from the next battle.
## Under that, the unit's mastery (MasteryRules): its level, a bar toward the next one, what
## the next unlock is by name, and a DETAILS toggle that opens its skills and mastery in place.

signal party_pressed(index: int, active: bool)
signal details_toggled(index: int, open: bool)

const THUMB: Vector2 = Vector2(56, 72)
const ACTIVE_TEXT: String = "ACTIVE"
const RESERVE_TEXT: String = "RESERVE"
const AWAY_TEXT: String = "AWAY" ## Out on an expedition (ExpeditionRules): it cannot be fielded until it is claimed or recalled.
const AWAY_REASON: String = "On an expedition. Claim or recall it in EXPEDITIONS first."
const LAST_REASON: String = "At least one unit stays in the active party."
const FULL_REASON: String = "The active party is full: move an active unit to reserve first."

var index: int = -1
var _thumb: TextureRect
var _name: Label
var _level: Label
var _role: Label
var _party: Button
var _active: bool = false
var _def: UnitDef
var _mastery: Label
var _meter: RiftMeter
var _next: Label
var _details_button: Button
var _details: VBoxContainer
var _details_key: String = ""


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.96), RiftStyle.color(Palette.RIFT_BORDER), 1, RiftStyle.BEVEL_CARD, 10.0))
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	add_child(column)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	column.add_child(row)
	_thumb = TextureRect.new()
	_thumb.custom_minimum_size = THUMB
	_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_thumb)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override(&"separation", 0)
	row.add_child(words)
	# Name and level wrap onto two lines where the tile is narrow; the name is never cut.
	var top := HFlowContainer.new()
	top.add_theme_constant_override(&"h_separation", 12)
	top.add_theme_constant_override(&"v_separation", 0)
	words.add_child(top)
	_name = RiftStyle.text("", RiftStyle.NAME, 24, RiftStyle.color(Palette.RIFT_TEXT))
	top.add_child(_name)
	_level = RiftStyle.text("", RiftStyle.CAPS, 17, RiftStyle.color(Palette.RIFT_TEAL))
	_level.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_level)
	_role = RiftStyle.para("", 19, RiftStyle.color(Palette.RIFT_TEXT_2))
	words.add_child(_role)
	_party = RiftKit.tab_button(RESERVE_TEXT, null, 18)
	_party.clip_text = false
	_party.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_party.name = "Party"
	_party.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_party.pressed.connect(func() -> void: party_pressed.emit(index, not _active))
	row.add_child(_party)
	var mastery_row := HBoxContainer.new()
	mastery_row.add_theme_constant_override(&"separation", 12)
	column.add_child(mastery_row)
	_mastery = RiftStyle.text("", RiftStyle.CAPS, 17, RiftStyle.color(Palette.RIFT_TEAL))
	_mastery.name = "Mastery"
	_mastery.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mastery_row.add_child(_mastery)
	_meter = RiftMeter.new()
	_meter.name = "MasteryMeter"
	_meter.custom_minimum_size = Vector2(40, 6)
	_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mastery_row.add_child(_meter)
	_details_button = Button.new()
	_details_button.name = "Details"
	_details_button.toggle_mode = true
	_details_button.icon = IconSources.texture("info.svg", 1.0)
	_details_button.expand_icon = true
	_details_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_details_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	RiftStyle.style_button(_details_button, Palette.RIFT_TEAL, 16)
	_details_button.add_theme_constant_override(&"icon_max_width", 22)
	_details_button.toggled.connect(_on_details)
	mastery_row.add_child(_details_button)
	_next = RiftStyle.para("", 17, RiftStyle.color(Palette.RIFT_TEXT_2))
	_next.name = "MasteryNext"
	column.add_child(_next)
	_details = VBoxContainer.new()
	_details.name = "DetailText"
	_details.add_theme_constant_override(&"separation", 4)
	_details.visible = false
	column.add_child(_details)


func _ready() -> void:
	UiFormat.reserve_width(_party, [ACTIVE_TEXT, RESERVE_TEXT, AWAY_TEXT])
	Layout.set_min(_party, Vector2(_party.custom_minimum_size.x, 48))
	Layout.set_min(_details_button, Vector2(40, 40))
	UiFormat.reserve_width(_mastery, [UnitText.MASTERY_TITLE % 10, UnitText.AWAKENED_TITLE])


func party_button() -> Button:
	return _party


func details_button() -> Button:
	return _details_button


func details_open() -> bool:
	return _details.visible


func mastery_label() -> Label:
	return _mastery


func mastery_meter() -> RiftMeter:
	return _meter


func next_label() -> Label:
	return _next


## Every line the open details show, top to bottom.
func detail_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in _details.get_children():
		out.append((child as Label).text)
	return out


## Fills the tile for roster unit `roster_index`.
func show_unit(state: GameState, roster_index: int, catalog: Catalog, b: BalanceConfig) -> void:
	index = roster_index
	name = "Unit_%d" % roster_index
	var unit := state.roster[roster_index]
	var def := catalog.find_unit(unit.def_id)
	if def != _def:
		_details_button.set_pressed_no_signal(false) # A tile reused for another unit starts closed.
		_details.visible = false
	_def = def
	_active = state.party.has(roster_index)
	_thumb.texture = def.sprite
	_name.text = def.display_name
	_level.text = "LV %s" % UiFormat.short_text(unit.level)
	_role.text = "%s  ·  %s" % [UiFormat.channel_name(def.channel), UiFormat.flavor_name(def.flavor)]
	var away := not _active and ExpeditionRules.is_out(state, def.id)
	_party.text = ACTIVE_TEXT if _active else (AWAY_TEXT if away else RESERVE_TEXT)
	_party.set_pressed_no_signal(_active)
	_party.set_meta(UiNav.KEY_META, "party:%d" % roster_index)
	var reason := ""
	if _active and state.party.size() <= 1:
		reason = LAST_REASON
	elif away:
		reason = AWAY_REASON
	elif not _active and state.party.size() >= Constellation.party_cap(state, Data.catalog, b):
		reason = FULL_REASON
	_party.disabled = not reason.is_empty()
	var action := "Press to move to reserve." if _active else "Press to add to the active party."
	_party.tooltip_text = "%s. %s Changes apply from the next battle." % ["Active" if _active else ("Away" if away else "Reserve"), reason if not reason.is_empty() else action]
	_party.accessibility_name = "%s: %s" % [def.display_name, "active" if _active else ("away on an expedition" if away else "reserve")]
	_party.accessibility_description = _party.tooltip_text
	_details_button.tooltip_text = "Details: %s" % def.display_name
	_details_button.accessibility_name = "Details for %s" % def.display_name
	_details_button.set_meta(UiNav.KEY_META, "roster_details:%d" % roster_index)
	show_mastery(b)
	tooltip_text = UnitText.unit_tooltip(def, unit.level, b, MasteryRules.level(Game.main_state(), def.id, b))


## The mastery line, bar and next unlock, from the main save (mastery is the unit's, whatever
## run is on). Cheap enough to call every second: nothing is rebuilt unless a level changed.
func show_mastery(b: BalanceConfig) -> void:
	if _def == null:
		return
	var main := Game.main_state()
	var mastery := MasteryRules.level(main, _def.id, b)
	var awake := MasteryRules.is_awakened(mastery, b)
	_mastery.text = UnitText.mastery_title(mastery, b)
	_mastery.add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_AMBER if awake else Palette.RIFT_TEAL))
	var progress := MasteryRules.progress(main, _def.id, b)
	_meter.fill = Palette.RIFT_AMBER if awake else Palette.RIFT_TEAL
	_meter.set_values(progress[0], progress[1])
	_meter.queue_redraw()
	_next.text = UnitText.mastery_next(_def, mastery, b)
	var key := "%s:%d:%s" % [_def.id, mastery, Game.in_season]
	if key == _details_key:
		return
	_details_key = key
	for child: Node in _details.get_children():
		_details.remove_child(child)
		child.queue_free()
	if not _def.flavor_text.is_empty():
		_details.add_child(RiftStyle.para(_def.flavor_text, 18, RiftStyle.color(Palette.RIFT_TEXT)))
	for skill: SkillDef in _def.skills:
		_details.add_child(RiftStyle.para("%s: %s" % [skill.display_name, skill.description], 17, RiftStyle.color(Palette.RIFT_TEXT_2)))
	for line: String in UnitText.mastery_lines(_def, mastery, b):
		_details.add_child(RiftStyle.para(line, 17, RiftStyle.color(Palette.RIFT_TEXT_2)))
	if Game.in_season:
		_details.add_child(RiftStyle.para(UnitText.SEASON_REST, 17, RiftStyle.color(Palette.RIFT_AMBER)))


func _on_details(open: bool) -> void:
	_details.visible = open
	details_toggled.emit(index, open)


func is_active() -> bool:
	return _active
