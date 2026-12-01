class_name RosterTile
extends PanelContainer
## One owned unit on the Upgrades screen: its sprite, full name, level, role and style, and a
## party button that shows its state in words: ACTIVE or RESERVE. Pressing it moves the unit
## out of or into the active party through Game.set_active (Recruiting's rules: never past the
## party size, never the last active unit); those cases disable the button and say why in its
## tooltip and description. Changes apply from the next battle.

signal party_pressed(index: int, active: bool)

const THUMB: Vector2 = Vector2(56, 72)
const ACTIVE_TEXT: String = "ACTIVE"
const RESERVE_TEXT: String = "RESERVE"
const LAST_REASON: String = "At least one unit stays in the active party."
const FULL_REASON: String = "The active party is full: move an active unit to reserve first."

var index: int = -1
var _thumb: TextureRect
var _name: Label
var _level: Label
var _role: Label
var _party: Button
var _active: bool = false


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.96), RiftStyle.color(Palette.RIFT_BORDER), 1, RiftStyle.BEVEL_CARD, 10.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	add_child(row)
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


func _ready() -> void:
	UiFormat.reserve_width(_party, [ACTIVE_TEXT, RESERVE_TEXT])
	Layout.set_min(_party, Vector2(_party.custom_minimum_size.x, 48))


func party_button() -> Button:
	return _party


## Fills the tile for roster unit `roster_index`.
func show_unit(state: GameState, roster_index: int, catalog: Catalog, b: BalanceConfig) -> void:
	index = roster_index
	name = "Unit_%d" % roster_index
	var unit := state.roster[roster_index]
	var def := catalog.find_unit(unit.def_id)
	_active = state.party.has(roster_index)
	_thumb.texture = def.sprite
	_name.text = def.display_name
	_level.text = "LV %s" % UiFormat.short_text(unit.level)
	_role.text = "%s  ·  %s" % [UiFormat.channel_name(def.channel), UiFormat.flavor_name(def.flavor)]
	_party.text = ACTIVE_TEXT if _active else RESERVE_TEXT
	_party.set_pressed_no_signal(_active)
	_party.set_meta(UiNav.KEY_META, "party:%d" % roster_index)
	var reason := ""
	if _active and state.party.size() <= 1:
		reason = LAST_REASON
	elif not _active and state.party.size() >= Constellation.party_cap(state, Data.catalog, b):
		reason = FULL_REASON
	_party.disabled = not reason.is_empty()
	var action := "Press to move to reserve." if _active else "Press to add to the active party."
	_party.tooltip_text = "%s. %s Changes apply from the next battle." % ["Active" if _active else "Reserve", reason if not reason.is_empty() else action]
	_party.accessibility_name = "%s: %s" % [def.display_name, "active" if _active else "reserve"]
	_party.accessibility_description = _party.tooltip_text
	tooltip_text = UnitText.unit_tooltip(def, unit.level, b)


func is_active() -> bool:
	return _active
