class_name TrophyShelf
extends OverlayPanel
## The trophy shelf (ARCHITECTURE.md section 21, change 76): every boss and super boss on a
## pedestal, shown once the save has beaten it (in the stage run or the Gauntlet), with how
## often. It opens with the Gauntlet's first milestone; before that it says how to open it.
## The Records screen opens it (TROPHIES) and adds it beside itself in Overlays on first use.
## Reads only: the counting is GameState.boss_kills.

const FRAME: Vector2 = Vector2(1240, 900)
const HEIGHT_SHARE: float = 0.94
const TITLE_TEXT: String = "TROPHY SHELF"
const LOCKED_TEXT: String = "Win wave %d of the Gauntlet (MODES) to open the shelf. Every boss you have beaten will stand here."
const COUNT_TEXT: String = "%d of %d bosses beaten"
const KILLS_ONCE: String = "Beaten once"
const KILLS_TEXT: String = "Beaten %s times"
const UNKNOWN_NAME: String = "NOT YET BEATEN"
const TILE: Vector2 = Vector2(176, 214)
const ART: Vector2 = Vector2(160, 150)

var _note: Label
var _count: Label
var _shelf: HFlowContainer
var _shown_key: String = ""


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
		RiftStyle.color(Palette.RIFT_AMBER, 0.55), 1, RiftStyle.BEVEL_FRAME))
	return surface


func build() -> void:
	body.add_theme_constant_override(&"separation", 12)
	_note = RiftStyle.para("", 20, RiftStyle.color(Palette.RIFT_TEXT_2))
	_note.name = "Note"
	body.add_child(_note)
	_count = RiftStyle.text("", RiftStyle.CAPS, 19, RiftStyle.color(Palette.RIFT_AMBER))
	_count.name = "Count"
	body.add_child(_count)
	_shelf = HFlowContainer.new()
	_shelf.name = "Shelf"
	_shelf.add_theme_constant_override(&"h_separation", 10)
	_shelf.add_theme_constant_override(&"v_separation", 10)
	body.add_child(_shelf)


## Every boss the shelf has a place for: the roster, then the super bosses.
static func roster() -> Array[EnemyDef]:
	var out: Array[EnemyDef] = Data.catalog.boss_enemies().duplicate()
	out.append_array(Data.catalog.super_boss_enemies())
	return out


func content_key() -> String:
	var state := Game.state
	if state == null:
		return ""
	return "%s:%d" % [GauntletRules.shelf_unlocked(state, Data.balance), state.boss_kills.hash()]


func refresh() -> void:
	var state := Game.state
	if state == null or _shelf == null:
		return
	var key := content_key()
	if key == _shown_key and _shelf.get_child_count() > 0:
		return
	_shown_key = key
	var open := GauntletRules.shelf_unlocked(state, Data.balance)
	_note.visible = not open
	_note.text = LOCKED_TEXT % (Data.balance.gauntlet_milestones[0] if not Data.balance.gauntlet_milestones.is_empty() else 0)
	_count.visible = open
	_shelf.visible = open
	for child: Node in _shelf.get_children():
		_shelf.remove_child(child)
		child.queue_free()
	if not open:
		return
	var defs := roster()
	var beaten := 0
	for def: EnemyDef in defs:
		var kills := int(state.boss_kills.get(def.id, 0))
		beaten += int(kills > 0)
		_shelf.add_child(_tile(def, kills))
	_count.text = COUNT_TEXT % [beaten, defs.size()]
	RiftStyle.refit(self)


func _tile(def: EnemyDef, kills: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = String(def.id)
	card.custom_minimum_size = TILE
	card.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.9),
		RiftStyle.color(Palette.RIFT_AMBER if def.is_super and kills > 0 else Palette.RIFT_BORDER)))
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 2)
	card.add_child(column)
	var stand := UnitPedestal.new()
	stand.custom_minimum_size = ART
	stand.texture = def.sprite if kills > 0 else null # An empty pedestal until the boss is beaten.
	column.add_child(stand)
	var known := kills > 0
	var name_label := RiftStyle.text(def.display_name if known else UNKNOWN_NAME, RiftStyle.NAME, 16, RiftStyle.color(Palette.RIFT_TEXT if known else Palette.RIFT_TEXT_2))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	column.add_child(name_label)
	var kills_label := RiftStyle.text(tile_text(kills), RiftStyle.BODY, 14, RiftStyle.color(Palette.RIFT_TEXT_2))
	kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(kills_label)
	card.tooltip_text = def.display_name if known else UNKNOWN_NAME
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	return card


static func tile_text(kills: int) -> String:
	if kills <= 0:
		return ""
	return KILLS_ONCE if kills == 1 else KILLS_TEXT % UiFormat.short_text(kills)


func apply_layout() -> void:
	title_label().add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_TEXT))
	RiftStyle.refit(self)


func count_text() -> String:
	return _count.text


func note_text() -> String:
	return _note.text if _note.visible else ""


## How many pedestals carry a boss.
func shown() -> int:
	var total := 0
	for node: Node in _shelf.find_children("*", "UnitPedestal", true, false):
		total += int((node as UnitPedestal).texture != null)
	return total
