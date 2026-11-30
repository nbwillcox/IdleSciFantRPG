class_name ActiveDot
extends Control
## The small mark beside the stage: a filled dot while the player is here (ActivePlay), a
## hollow ring when away. Shape as well as brightness, never colour alone.

const DIAMETER: float = 10.0
const RING_WIDTH: float = 1.5
const AWAY_ALPHA: float = 0.55
const HERE_TIP: String = "You are here: rifts and events move while you play."
const AWAY_TIP: String = "Away: your squad fights on, but rifts and events wait for you."

var active: bool = true:
	set(value):
		active = value
		tooltip_text = HERE_TIP if active else AWAY_TIP
		queue_redraw()


func _ready() -> void:
	custom_minimum_size = Vector2(DIAMETER, DIAMETER)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_PASS
	active = ActivePlay.is_active()
	ActivePlay.active_changed.connect(_on_active_changed)


func _on_active_changed(now_active: bool) -> void:
	active = now_active


func _draw() -> void:
	var center := size * 0.5
	var radius := DIAMETER * 0.5
	if active:
		draw_circle(center, radius, Palette.color(Palette.LIME))
	else:
		var dim := Palette.color(Palette.TEXT_2)
		dim.a = AWAY_ALPHA
		draw_arc(center, radius - RING_WIDTH * 0.5, 0.0, TAU, 24, dim, RING_WIDTH, true)
