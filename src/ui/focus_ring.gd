class_name FocusRing
extends Control
## The key-mode focus ring (ARCHITECTURE.md section 12): theme type FocusRing drawn around the
## focused control, so it follows the accent scheme. After the tooltip delay it also shows the
## focused control's tooltip (or its card's, for a button inside a card), styled like a hover
## tooltip. Owned by UiNav, which turns it on only in key mode.

const STYLE_TYPE: StringName = &"FocusRing"
const STYLE_NAME: StringName = &"panel"
const TIP_GAP: float = 14.0
const TIP_MARGIN: float = 12.0
## How far up from the focused control to look for a tooltip (a button inside a card row).
const TIP_DEPTH: int = 4

var _target: Control = null
var _tip: PanelContainer
var _tip_label: Label
var _tip_wait: float = 0.0
var _tip_tried: bool = false
var _tip_delay: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip = PanelContainer.new()
	_tip.theme_type_variation = &"TooltipPanel"
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tip)
	_tip_label = Label.new()
	_tip_label.theme_type_variation = &"TooltipLabel"
	_tip.add_child(_tip_label)
	_tip_delay = float(ProjectSettings.get_setting("gui/timers/tooltip_delay_sec"))
	set_active(false)


## Follows focus while key mode is on; hidden otherwise.
func set_active(on: bool) -> void:
	set_process(on)
	if not on:
		_target = null
		_tip.visible = false
		visible = false


## The control the ring is drawn around, or null.
func target() -> Control:
	return _target


## The tooltip text on show, or "".
func tip_text() -> String:
	return _tip_label.text if _tip.visible else ""


func _process(delta: float) -> void:
	sync(delta)


## Tracks the focus owner; `delta` counts toward the tooltip delay.
func sync(delta: float) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and not focused.is_visible_in_tree():
		focused = null
	if focused != _target:
		_target = focused
		_tip_wait = 0.0
		_tip_tried = false
		_tip.visible = false
	visible = _target != null
	if _target == null:
		return
	_tip_wait += delta
	if not _tip_tried and _tip_wait >= _tip_delay:
		_tip_tried = true
		_show_tip()
	if _tip.visible:
		_place_tip()
	queue_redraw()


func _draw() -> void:
	if is_instance_valid(_target):
		draw_style_box(get_theme_stylebox(STYLE_NAME, STYLE_TYPE), target_rect())


## The focused control's rectangle in this layer's coordinates.
func target_rect() -> Rect2:
	return _target.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, _target.size)


func _show_tip() -> void:
	var text := tip_for(_target)
	if text.is_empty():
		return
	_tip_label.text = text
	_tip.visible = true
	_place_tip()


## Beside the ring (right if it fits, else left), kept on screen.
func _place_tip() -> void:
	var rect := target_rect()
	var area := get_viewport_rect().size
	var tip_size := _tip.get_combined_minimum_size()
	_tip.size = tip_size
	var x := rect.end.x + TIP_GAP
	if x + tip_size.x > area.x - TIP_MARGIN:
		x = rect.position.x - TIP_GAP - tip_size.x
	_tip.position = Vector2(
		clampf(x, TIP_MARGIN, maxf(TIP_MARGIN, area.x - TIP_MARGIN - tip_size.x)),
		clampf(rect.position.y, TIP_MARGIN, maxf(TIP_MARGIN, area.y - TIP_MARGIN - tip_size.y)))


## The tooltip of `control`, or of the nearest ancestor (within TIP_DEPTH) that has one.
static func tip_for(control: Control) -> String:
	var node: Node = control
	for _i: int in TIP_DEPTH:
		var current := node as Control
		if current == null or current is OverlayPanel:
			break
		if not current.tooltip_text.is_empty():
			return current.tooltip_text
		node = current.get_parent()
	return ""
