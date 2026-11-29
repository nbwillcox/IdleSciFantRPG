class_name RiftSwitch
extends CheckButton
## An on/off setting in the chamber's colors: the setting's name, then its state in words (ON or
## OFF) beside a pill with a knob, so the state never rests on color alone. It is a CheckButton,
## so its checked value is what assistive tech and keys see; its accessible description says the
## state and the scope. A locked switch reads LOCKED and says why in its description.

const PILL: Vector2 = Vector2(58, 30)
const STATE_GAP: float = 12.0
const MARGIN: float = 10.0
const ON_TEXT: String = "ON"
const OFF_TEXT: String = "OFF"
const LOCKED_TEXT: String = "LOCKED"

## What the setting covers, in words ("Whole squad"); read out with the state.
var scope: String = ""
## Set while the setting cannot change yet; the reason is read out instead of the state.
var locked_reason: String = ""
var _px: int = 20
var _blank: ImageTexture
var _state_width: float = 0.0


func _init(label: String, px: int = 20) -> void:
	text = label
	_px = px
	accessibility_name = label.capitalize()
	RiftStyle.style_button(self, Palette.RIFT_TEAL, px)
	var flat := StyleBoxEmpty.new()
	flat.set_content_margin_all(MARGIN)
	var hover := RiftStyle.box(RiftStyle.color(Palette.RIFT_TEAL, 0.08), RiftStyle.color(Palette.RIFT_TEAL, 0.35), 1, RiftStyle.BEVEL_BUTTON, MARGIN)
	for key: StringName in [&"normal", &"pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(key, flat)
	for key: StringName in [&"hover", &"hover_pressed"]:
		add_theme_stylebox_override(key, hover)
	add_theme_color_override(&"font_hover_color", RiftStyle.color(Palette.RIFT_TEXT))
	add_theme_color_override(&"font_pressed_color", RiftStyle.color(Palette.RIFT_TEXT))
	add_theme_color_override(&"font_hover_pressed_color", RiftStyle.color(Palette.RIFT_TEXT))
	add_theme_constant_override(&"h_separation", 18)
	toggled.connect(_on_toggled)


func _ready() -> void:
	refit()


## Sizes the drawn state word and pill for the current font (the mobile layout raises it).
func refit() -> void:
	RiftStyle.refit(self)
	var font := get_theme_font(&"font")
	var size_px := get_theme_font_size(&"font_size")
	_state_width = 0.0
	for word: String in [ON_TEXT, OFF_TEXT, LOCKED_TEXT]:
		_state_width = maxf(_state_width, ceilf(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x))
	var room := Vector2i(int(_state_width + STATE_GAP + PILL.x), int(maxf(PILL.y, float(size_px))))
	if _blank == null or _blank.get_size() != Vector2(room):
		var image := Image.create_empty(room.x, room.y, false, Image.FORMAT_RGBA8)
		_blank = ImageTexture.create_from_image(image)
	for key: StringName in [&"checked", &"unchecked", &"checked_disabled", &"unchecked_disabled",
			&"checked_mirrored", &"unchecked_mirrored", &"checked_disabled_mirrored", &"unchecked_disabled_mirrored"]:
		add_theme_icon_override(key, _blank)
	_sync_access()
	queue_redraw()


## Shows the state without emitting toggled (refreshes from the game state).
func show_state(on: bool, reason_locked: String = "") -> void:
	locked_reason = reason_locked
	disabled = not reason_locked.is_empty()
	set_pressed_no_signal(on)
	_sync_access()
	queue_redraw()


## The state word shown: ON, OFF, or LOCKED.
func state_text() -> String:
	if not locked_reason.is_empty():
		return LOCKED_TEXT
	return ON_TEXT if button_pressed else OFF_TEXT


func _on_toggled(_on: bool) -> void:
	_sync_access()
	queue_redraw()


func _sync_access() -> void:
	var parts := PackedStringArray([state_text().capitalize()])
	if not locked_reason.is_empty():
		parts.append(locked_reason)
	if not scope.is_empty():
		parts.append(scope)
	accessibility_description = ". ".join(parts) + "."


func _draw() -> void:
	if _blank == null:
		return
	var font := get_theme_font(&"font")
	var size_px := get_theme_font_size(&"font_size")
	var room := Vector2(_blank.get_size())
	var origin := Vector2(size.x - MARGIN - room.x, (size.y - room.y) * 0.5)
	var on := button_pressed and locked_reason.is_empty()
	var teal := RiftStyle.color(Palette.RIFT_TEAL)
	var word_color := teal if on else RiftStyle.color(Palette.RIFT_TEXT_2, 0.85 if disabled else 1.0)
	var ascent := font.get_ascent(size_px)
	var descent := font.get_descent(size_px)
	var baseline := origin.y + room.y * 0.5 + (ascent - descent) * 0.5
	draw_string(font, Vector2(origin.x, baseline), state_text(), HORIZONTAL_ALIGNMENT_RIGHT, _state_width, size_px, word_color)
	var pill := Rect2(origin + Vector2(_state_width + STATE_GAP, (room.y - PILL.y) * 0.5), PILL)
	var track := StyleBoxFlat.new()
	track.set_corner_radius_all(int(PILL.y * 0.5))
	track.anti_aliasing_size = 0.8
	track.set_border_width_all(1)
	if on:
		track.bg_color = Color(teal, 0.85)
		track.border_color = teal
	else:
		track.bg_color = RiftStyle.color(Palette.RIFT_BG, 1.0)
		track.border_color = RiftStyle.color(Palette.RIFT_TEXT_2, 0.4 if disabled else 0.7)
	draw_style_box(track, pill)
	var knob_r := PILL.y * 0.5 - 4.0
	var knob_x := pill.end.x - 4.0 - knob_r if on else pill.position.x + 4.0 + knob_r
	var knob_color := RiftStyle.color(Palette.RIFT_BG) if on else RiftStyle.color(Palette.RIFT_TEXT_2, 0.5 if disabled else 0.95)
	draw_circle(Vector2(knob_x, pill.get_center().y), knob_r, knob_color, true, -1.0, true)
	if not locked_reason.is_empty():
		var lock := IconSources.texture("lock.svg", 1.0)
		var lock_side := knob_r * 1.5
		draw_texture_rect(lock, Rect2(Vector2(knob_x, pill.get_center().y) - Vector2.ONE * lock_side * 0.5, Vector2.ONE * lock_side),
			false, RiftStyle.color(Palette.RIFT_BG))
