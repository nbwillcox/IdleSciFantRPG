class_name StatBar
extends Control
## A slim rounded bar in a palette color with a soft glow and a highlight line.
## Redraws only when its values (or the theme) change.

const TRACK_ALPHA: float = 0.55
const GLOW_ALPHA: float = 0.22
const GLOW_PX: float = 2.0
const SHINE_ALPHA: float = 0.45

@export var fill_token: StringName = Palette.CYAN

var value: int = 0
var max_value: int = 1

var _box: StyleBoxFlat = StyleBoxFlat.new()


func set_values(current: int, maximum: int) -> void:
	if current == value and maximum == max_value:
		return
	value = current
	max_value = maxi(1, maximum)
	queue_redraw()


func set_fill_token(token: StringName) -> void:
	if token != fill_token:
		fill_token = token
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _draw() -> void:
	var radius := int(size.y * 0.5)
	_box.set_corner_radius_all(radius)
	_box.anti_aliasing_size = 0.6
	var track := Palette.color(Palette.INK)
	track.a = TRACK_ALPHA
	_box.bg_color = track
	_box.draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
	var ratio := float(clampi(value, 0, max_value)) / float(max_value)
	if ratio <= 0.0:
		return
	var fill := Palette.color(fill_token)
	var fill_rect := Rect2(Vector2.ZERO, Vector2(maxf(size.y, size.x * ratio), size.y))
	var glow := fill
	glow.a = GLOW_ALPHA
	_box.bg_color = glow
	_box.set_corner_radius_all(radius + int(GLOW_PX))
	_box.draw(get_canvas_item(), fill_rect.grow(GLOW_PX))
	_box.bg_color = fill
	_box.set_corner_radius_all(radius)
	_box.draw(get_canvas_item(), fill_rect)
	var shine := Color(1, 1, 1, SHINE_ALPHA)
	draw_line(Vector2(radius, 1.0), Vector2(fill_rect.size.x - radius, 1.0), shine, 1.0)
