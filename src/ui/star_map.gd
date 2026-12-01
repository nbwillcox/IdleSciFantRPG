class_name StarMap
extends Control
## One constellation as a star map (ARCHITECTURE.md section 21, change 80): a StarButton per
## star at its place (StarNodeDef.at), and the paths between them drawn in code, in Rift colors:
## amber where both ends are owned, teal where the next star can be reached, a dim broken line
## where it cannot yet. The map is as tall as it is wide (within MIN and MAX) when `square`.

signal star_pressed(id: StringName)

const MIN_HEIGHT: float = 320.0
const MAX_HEIGHT: float = 620.0
const SHARE: float = 0.92 ## Height as a share of width, when `square`.
const PAD: float = 8.0
const DUST: int = 46 ## Faint background specks, placed by a fixed rule.
const BACKDROP: Texture2D = preload("res://assets/bg/extra/constellation_backdrop.webp")
const BACKDROP_ALPHA: float = 0.7
const DASH: float = 9.0

## Fit the height to the width (the mobile layout); otherwise the height is whatever it is given.
var square: bool = false:
	set(value):
		square = value
		_fit_height()

var _defs: Array[StarNodeDef] = []
var _buttons: Dictionary[StringName, StarButton] = {}
var _owned: Dictionary[StringName, bool] = {}


func _init() -> void:
	name = "StarMap"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true
	# A thumb that starts on the sky between the stars still scrolls the page under it.
	mouse_filter = Control.MOUSE_FILTER_PASS


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_fit_height()
		_place()
		queue_redraw()


## Shows these stars (one constellation). Buttons are made again only when the set changes.
func show_stars(defs: Array[StarNodeDef]) -> void:
	if defs == _defs:
		return
	_defs = defs
	for id: StringName in _buttons:
		var old := _buttons[id]
		remove_child(old)
		old.queue_free()
	_buttons.clear()
	for def: StarNodeDef in defs:
		var star := StarButton.new(def)
		star.pressed.connect(func() -> void: star_pressed.emit(def.id))
		add_child(star)
		_buttons[def.id] = star
	_place()
	queue_redraw()


## Updates every star from the save: owned, reachable, and which one is chosen.
func show_state(state: GameState, selected: StringName, b: BalanceConfig) -> void:
	_owned.clear()
	for def: StarNodeDef in _defs:
		var has := Constellation.owns(state, def.id)
		_owned[def.id] = has
		var reachable := not has and (def.requires == &"" or Constellation.owns(state, def.requires))
		_buttons[def.id].set_state(has, reachable, def.id == selected, Constellation.effect_text(def, b))
	queue_redraw()


func button(id: StringName) -> StarButton:
	return _buttons.get(id)


func buttons() -> Array[StarButton]:
	var out: Array[StarButton] = []
	for id: StringName in _buttons:
		out.append(_buttons[id])
	return out


func _side() -> float:
	return maxf(StarButton.SIDE, Layout.touch_min())


## Where a star's center sits, for its place on the map.
func _spot(at: Vector2) -> Vector2:
	var pad := Vector2.ONE * (_side() * 0.5 + PAD)
	return pad + at * (size - pad * 2.0)


func _place() -> void:
	var side := Vector2.ONE * _side()
	for id: StringName in _buttons:
		var star := _buttons[id]
		star.size = side
		star.position = (_spot(star.def.at) - side * 0.5).round()


func _fit_height() -> void:
	if not square or size.x <= 0.0:
		return
	var wanted := clampf(roundf(size.x * SHARE), MIN_HEIGHT, MAX_HEIGHT)
	if absf(custom_minimum_size.y - wanted) > 1.0:
		custom_minimum_size.y = wanted


func _draw() -> void:
	var teal := RiftStyle.color(Palette.RIFT_TEAL)
	var amber := RiftStyle.color(Palette.RIFT_AMBER)
	var dim := RiftStyle.color(Palette.RIFT_TEXT_2)
	draw_rect(Rect2(Vector2.ZERO, size), RiftStyle.color(Palette.RIFT_PANEL, 0.55))
	var sky := BACKDROP.get_size() # Deep space behind the stars, covering the map and kept dim.
	var fit := maxf(size.x / sky.x, size.y / sky.y)
	draw_texture_rect_region(BACKDROP, Rect2(Vector2.ZERO, size), Rect2((sky - size / fit) * 0.5, size / fit), Color(1, 1, 1, BACKDROP_ALPHA))
	draw_rect(Rect2(Vector2.ZERO, size), RiftStyle.color(Palette.RIFT_BORDER), false, 1.0)
	for i: int in DUST: # Specks by a fixed rule: the same sky every time, no random stream used.
		var at := Vector2(fposmod(i * 0.6180339, 1.0), fposmod(i * i * 0.0731 + 0.13, 1.0))
		draw_circle(at * size, 1.0 + float(i % 3) * 0.5, Color(dim, 0.10 + 0.05 * float(i % 4)))
	for def: StarNodeDef in _defs:
		if def.requires == &"" or not _buttons.has(def.requires):
			continue
		var from := _spot(_buttons[def.requires].def.at)
		var to := _spot(def.at)
		if _owned.get(def.id, false):
			draw_line(from, to, Color(amber, 0.25), 7.0, true)
			draw_line(from, to, Color(amber, 0.95), 3.0, true)
		elif _owned.get(def.requires, false):
			draw_line(from, to, Color(teal, 0.8), 2.0, true)
		else:
			draw_dashed_line(from, to, Color(dim, 0.45), 2.0, DASH, true, true)
