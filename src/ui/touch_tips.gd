class_name TouchTips
extends Control
## Touch help (ARCHITECTURE.md section 12), owned by Layout and drawn on its own layer over
## everything.
##
## Long-press tooltips: hover does not exist on a phone, so holding a finger on any control that
## has a tooltip (a unit, a gear row, a dock button) shows that tooltip above the finger until
## it lifts. A press that showed a tip does not also click the button under it.
##
## Drag to scroll: a finger dragged up or down over a list scrolls it, wherever the drag starts
## (the engine only scrolls when the drag starts on bare list background, and every row here is a
## card or a button), and the list keeps gliding after a flick. A drag that scrolled does not
## click what it started on.

const LAYER: int = 110
const HOLD_SECONDS: float = 0.45
## A finger that moves this far is scrolling, not holding.
const SLOP_PX: float = 14.0
const MAX_WIDTH: float = 460.0
const FINGER_GAP: float = 56.0
const PADDING: float = 14.0
## A flick keeps the list moving: it starts above FLING_MIN px/s, slows by FLING_DECAY per
## second (exponential), and stops under FLING_STOP px/s.
const FLING_MIN: float = 140.0
const FLING_DECAY: float = 4.5
const FLING_STOP: float = 24.0

var _panel: Panel
var _label: Label
var _finger: int = -1
var _press_at: Vector2 = Vector2.ZERO
var _held: float = 0.0
var _target: Control
var _scroll: ScrollContainer
var _scrolling: bool = false
var _moved: bool = false
var _carry: float = 0.0
var _velocity: float = 0.0
var _fling: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	# A plain panel sized by hand: a wrapping label only knows its height once it has its width.
	_panel = Panel.new()
	_panel.theme_type_variation = &"TooltipPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	add_child(_panel)
	_label = Label.new()
	_label.theme_type_variation = &"TooltipLabel"
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_label)
	set_process(false)


func is_showing() -> bool:
	return _panel.visible


func tip_text() -> String:
	return _label.text if _panel.visible else ""


## True while a finger drags a list.
func is_scrolling() -> bool:
	return _scrolling


## True while a flicked list still glides.
func is_gliding() -> bool:
	return _fling != 0.0


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch != null:
		if touch.pressed and _finger < 0:
			_finger = touch.index
			_press_at = touch.position
			_held = 0.0
			_fling = 0.0
			_carry = 0.0
			_velocity = 0.0
			_scrolling = false
			_moved = false
			_target = control_at(get_tree().root, touch.position)
			_scroll = scroll_for(_target)
			set_process(true)
		elif not touch.pressed and touch.index == _finger:
			var fling := _velocity if _scrolling else 0.0
			_cancel()
			if absf(fling) >= FLING_MIN:
				_fling = fling
				set_process(true)
		return
	var drag := event as InputEventScreenDrag
	if drag == null or drag.index != _finger or _panel.visible:
		return
	var moved := drag.position - _press_at
	if not _scrolling and not _moved and moved.length() > SLOP_PX:
		# Past the slop the press is a drag: no tip, and up or down over a list it scrolls.
		_moved = true
		if is_instance_valid(_scroll) and absf(moved.y) >= absf(moved.x):
			_scrolling = true
			_cancel_click(_target)
	if _scrolling and is_instance_valid(_scroll):
		_push(-drag.relative.y)
		_velocity = drag.velocity.y
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _fling != 0.0:
		if not is_instance_valid(_scroll) or not _scroll.is_visible_in_tree():
			_fling = 0.0
		else:
			_push(-_fling * delta)
			_fling *= exp(-FLING_DECAY * delta)
			if absf(_fling) < FLING_STOP:
				_fling = 0.0
	var holding := _finger >= 0 and not _panel.visible and not _moved
	if holding:
		_held += delta
		if _held >= HOLD_SECONDS:
			holding = false
			show_at(_press_at)
	set_process(holding or _fling != 0.0)


## Scrolls the list by `px` (whole pixels now, the rest carried to the next call).
func _push(px: float) -> void:
	_carry += px
	var whole := int(_carry)
	if whole == 0:
		return
	_carry -= whole
	var before := _scroll.scroll_vertical
	_scroll.scroll_vertical = before + whole
	if _scroll.scroll_vertical == before:
		_fling = 0.0 # The end of the list.


func _cancel() -> void:
	_finger = -1
	_scrolling = false
	_panel.visible = false
	set_process(false)


## The nearest list above `control` that can scroll up or down right now, or null.
static func scroll_for(control: Control) -> ScrollContainer:
	var walk: Node = control
	while walk != null:
		var scroll := walk as ScrollContainer
		if scroll != null and scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
			var bar := scroll.get_v_scroll_bar()
			if bar.max_value > bar.page:
				return scroll
		walk = walk.get_parent()
	return null


## Shows the tooltip of whatever is under `point` (viewport coordinates). False when nothing
## there has one.
func show_at(point: Vector2) -> bool:
	var target := control_at(get_tree().root, point)
	var text := ""
	var walk := target
	while walk != null and text.is_empty():
		text = walk.get_tooltip(walk.get_global_transform().affine_inverse() * point)
		walk = walk.get_parent_control()
	if text.is_empty():
		return false
	_cancel_click(target)
	_label.text = text
	var safe := Layout.safe_rect().grow(-Layout.margin())
	var font := _label.get_theme_font(&"font")
	var font_px := _label.get_theme_font_size(&"font_size")
	var room := minf(MAX_WIDTH, safe.size.x) - PADDING * 2.0
	# As wide as its longest line needs (up to the room), then as tall as the wrapped text.
	var inner := minf(room, ceilf(font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x) + 2.0)
	var text_size := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, inner, font_px)
	var width := inner + PADDING * 2.0
	_label.position = Vector2(PADDING, PADDING)
	_label.size = Vector2(inner, ceilf(text_size.y))
	_panel.size = Vector2(width, minf(ceilf(text_size.y) + PADDING * 2.0, safe.size.y))
	var at := Vector2(point.x - width * 0.5, point.y - FINGER_GAP - _panel.size.y)
	if at.y < safe.position.y:
		at.y = point.y + FINGER_GAP
	at.x = clampf(at.x, safe.position.x, maxf(safe.position.x, safe.end.x - width))
	at.y = clampf(at.y, safe.position.y, maxf(safe.position.y, safe.end.y - _panel.size.y))
	_panel.position = at
	_panel.visible = true
	Layout.haptic(Layout.HAPTIC_TICK)
	return true


## A long press is not a click: drop the pending press of the button under the finger.
func _cancel_click(target: Control) -> void:
	var walk := target
	while walk != null:
		var button := walk as BaseButton
		if button != null and not button.disabled:
			button.disabled = true
			button.disabled = false
			return
		walk = walk.get_parent_control()


## The topmost visible control at `point` that takes the pointer, searching `node`'s subtree
## the way the engine does (later siblings first, clipped parents hide what they clip).
static func control_at(node: Node, point: Vector2) -> Control:
	for i: int in range(node.get_child_count() - 1, -1, -1):
		var child := node.get_child(i)
		var item := child as CanvasItem
		if item != null and not item.visible:
			continue
		if child is TouchTips or (child is CanvasLayer and not (child as CanvasLayer).visible):
			continue
		var control := child as Control
		if control != null and control.clip_contents and not control.get_global_rect().has_point(point):
			continue
		var hit := control_at(child, point)
		if hit != null:
			return hit
		if control != null and control.mouse_filter != Control.MOUSE_FILTER_IGNORE and control.get_global_rect().has_point(point):
			return control
	return null
