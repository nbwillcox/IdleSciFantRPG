class_name StarButton
extends Button
## One star on the Constellation's map (StarMap), drawn in code: a lit amber disc when owned,
## a teal ring when it can be reached (the star it hangs from is owned), a dim ring when it
## cannot yet. A keystone is a diamond, and larger. A star not yet owned shows its price. The
## chosen star and the focused one wear an outer ring, so shape and ring, not color alone,
## say what a star is.

const SIDE: float = 56.0 ## The hit area on desktop; a thumb's size on the mobile layout.
const DISC: float = 0.34 ## A star's radius, as a share of the side.
const KEYSTONE_DISC: float = 0.44
const OWNED_WORD: String = "owned"
const OPEN_WORD: String = "can be bought"
const LOCKED_WORD: String = "locked"

var def: StarNodeDef
var owned: bool = false
var reachable: bool = false
var chosen: bool = false


func _init(star: StarNodeDef) -> void:
	def = star
	name = "Star_%s" % star.id
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for box: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus", &"hover_pressed"]:
		add_theme_stylebox_override(box, StyleBoxEmpty.new())
	set_meta(UiNav.KEY_META, "star:%s" % star.id)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


## Shows the star as the save has it. `line` is what it does, for the tooltip and screen readers.
func set_state(is_owned: bool, is_reachable: bool, is_chosen: bool, line: String) -> void:
	owned = is_owned
	reachable = is_reachable
	chosen = is_chosen
	var word := OWNED_WORD if owned else (OPEN_WORD if reachable else LOCKED_WORD)
	tooltip_text = "%s (%s)\n%s" % [def.display_name, word, line]
	accessibility_name = "%s, %s" % [def.display_name, word]
	accessibility_description = line
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var side := minf(size.x, size.y)
	var radius := side * (KEYSTONE_DISC if def.keystone else DISC)
	var amber := RiftStyle.color(Palette.RIFT_AMBER)
	var teal := RiftStyle.color(Palette.RIFT_TEAL)
	var violet := RiftStyle.color(Palette.RIFT_VIOLET)
	var dim := RiftStyle.color(Palette.RIFT_TEXT_2)
	var ink := RiftStyle.color(Palette.RIFT_BG)
	var edge := amber if owned else ((violet if def.keystone else teal) if reachable else Color(dim, 0.55))
	if owned:
		draw_circle(center, radius + side * 0.14, Color(amber, 0.14))
		draw_circle(center, radius + side * 0.07, Color(amber, 0.22))
	elif reachable and (is_hovered() or has_focus()):
		draw_circle(center, radius + side * 0.1, Color(edge, 0.18))
	var shape := _shape(center, radius)
	draw_colored_polygon(shape, Color(amber, 0.92) if owned else ink) # The paths run under a star, not through it.
	shape.append(shape[0])
	draw_polyline(shape, edge, 3.0 if owned or reachable else 2.0, true)
	if not owned:
		var font := get_theme_font(&"font")
		var px := int(maxf(14.0, radius * 0.95))
		var words := str(def.cost)
		var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
		draw_string(font, Vector2(center.x - width * 0.5, center.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5), words,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, RiftStyle.color(Palette.RIFT_TEXT) if reachable else dim)
	if chosen or has_focus():
		draw_arc(center, side * 0.5 - 1.5, 0.0, TAU, 48, RiftStyle.color(Palette.RIFT_TEXT), 2.0 if chosen else 1.5, true)


## A disc, or a keystone's diamond, as points.
func _shape(center: Vector2, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if def.keystone:
		for corner: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
			out.append(center + corner * radius)
		return out
	for i: int in 28:
		out.append(center + Vector2.from_angle(TAU * i / 28.0) * radius)
	return out
