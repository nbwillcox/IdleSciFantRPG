class_name OverlayPanel
extends Control
## A menu screen over the running battle (or the title screen): a light dim, a holo glass
## frame with a title, an accent rule, and a close button. Subclasses fill `body` in build()
## and update it in refresh(). On Events.state_changed while open, the panel rebuilds only
## when content_key() changes (so hovered rows and their tooltips survive the constant gold
## ticks); otherwise it calls the cheap refresh_light(). Each open panel is a UiNav scope: in key
## mode it focuses default_focus() on open, keeps focus on the same row across rebuilds, and
## hands focus back to its opener on close.
##
## On the mobile layout (Layout) the frame fills the safe area, the whole body scrolls as one
## page (drag to scroll), and rows made with flow_box() stack into columns. Subclasses move
## their own pieces in apply_layout().

signal closed

## How a flow_box() turns with the layout.
enum Flow {
	STACK_NARROW, ## A row; a column when the layout is narrow (a phone held upright).
	STACK_MOBILE, ## A row; a column on any mobile layout.
	ROW_MOBILE, ## A column; a row on any mobile layout.
}

const FRAME_SIZE: Vector2 = Vector2(1560, 860)
const FRAME_MARGIN: int = 30
## Mobile layout: the gap around the frame, its inner margin, and its title size.
const MOBILE_GAP: float = 8.0
const MOBILE_MARGIN: int = 16
const MOBILE_TITLE_SIZE: int = 26
const MOBILE_ICON_PX: int = 36
const SCROLL_DEADZONE: int = 14
const FLOW_META: StringName = &"flow"
const BODY_GAP: int = 14
## Gaps between the pieces of a chip_row().
const CHIP_GAP: int = 28
const CHIP_LINE_GAP: int = 2
const CLOSE_ICON: Texture2D = preload("res://assets/ui/icons/close.svg")
const CLOSE_TIP: String = "Close (Esc)"
const OPEN_SECONDS: float = 0.14
const OPEN_SCALE: float = 0.985

var body: VBoxContainer
var _title: Label
var _header_row: HBoxContainer
var _frame: Control
var _close_button: Button
var _last_key: String = ""
var _center: CenterContainer
var _margin: MarginContainer
var _scroll: ScrollContainer
var _flows: Array[BoxContainer] = []
var _lists: Array[ScrollContainer] = []
## True once _ready has finished (apply_layout also runs before, while the panel is being built).
var _built: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := Panel.new()
	dim.theme_type_variation = &"DimPanel"
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_center = center
	_frame = Control.new()
	_frame.custom_minimum_size = frame_size()
	center.add_child(_frame)
	var surface := frame_surface()
	if surface == null:
		GlassPanel.attach(_frame)
	else:
		surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_frame.add_child(surface)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin = margin
	_frame.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", BODY_GAP)
	margin.add_child(column)
	var header := HBoxContainer.new()
	_header_row = header
	column.add_child(header)
	_title = Label.new()
	_title.theme_type_variation = &"HeaderLabel"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	_close_button = Button.new()
	_close_button.theme_type_variation = &"NavButton"
	_close_button.icon = CLOSE_ICON
	_close_button.tooltip_text = CLOSE_TIP
	_close_button.pressed.connect(close)
	_close_button.pressed.connect(Audio.play_sfx.bind(&"click"))
	header.add_child(_close_button)
	column.add_child(HoloRule.new())
	# The body's page scroll: off on desktop (the body is laid out as if it were not there), on
	# for the mobile layout.
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.scroll_deadzone = SCROLL_DEADZONE
	_scroll.clip_contents = false
	column.add_child(_scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", BODY_GAP)
	_scroll.add_child(body)
	_title.text = title()
	build()
	_fit_layout()
	Layout.changed.connect(_fit_layout)
	Events.state_changed.connect(_on_state_changed)
	visible = false
	_built = true


func open() -> void:
	# Showing a panel can hide its opener (the title menu hides), so note the opener first.
	var opener := get_viewport().gui_get_focus_owner()
	visible = true
	_last_key = content_key()
	_scroll.scroll_vertical = 0
	refresh()
	UiNav.enter(self, opener)
	if Settings.get_bool(Settings.REDUCE_MOTION):
		return
	_frame.pivot_offset = _frame.custom_minimum_size * 0.5
	_frame.modulate.a = 0.0
	_frame.scale = Vector2(OPEN_SCALE, OPEN_SCALE)
	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_frame, "modulate:a", 1.0, OPEN_SECONDS)
	tween.tween_property(_frame, "scale", Vector2.ONE, OPEN_SECONDS)


func close() -> void:
	visible = false
	UiNav.leave(self)
	closed.emit()


## The control key-mode focus starts on: the first focusable control in the body, or Close.
## Override to pick another.
func default_focus() -> Control:
	var list := UiNav.focusables(body)
	return list[0] if not list.is_empty() else _close_button


## The header's close button.
func close_button() -> Button:
	return _close_button


## The header row (title, then close). Subclasses may add to it in build().
func header() -> HBoxContainer:
	return _header_row


## The header's title label.
func title_label() -> Label:
	return _title


## refresh(), keeping key-mode focus on the same row (nav_key metadata) or in the same place.
func rebuild() -> void:
	var held := UiNav.hold_focus(self)
	refresh()
	UiNav.restore_focus(self, held)


## Override: the glass frame's size.
func frame_size() -> Vector2:
	return FRAME_SIZE


## Override: a background for the frame instead of the holo glass (null keeps the glass). It
## fills the frame and ignores the mouse.
func frame_surface() -> Control:
	return null


## Override: the frame's inner margin on desktop.
func frame_margin() -> int:
	return FRAME_MARGIN


## Override: true lets the body scroll on desktop too, when it is taller than the frame.
func scrolls_on_desktop() -> bool:
	return false


## Override: the panel title.
func title() -> String:
	return ""


## Override: move or resize the panel's own pieces for the current layout (Layout.mobile,
## Layout.narrow()). Runs after build() and on every layout change.
func apply_layout() -> void:
	pass


## A box that is a row or a column depending on the layout (see Flow). Add it to the body.
func flow_box(mode: Flow = Flow.STACK_NARROW, separation: int = 4) -> BoxContainer:
	var box := BoxContainer.new()
	box.add_theme_constant_override(&"separation", separation)
	box.set_meta(FLOW_META, mode)
	_flows.append(box)
	_turn(box)
	return box


## A vertical list that scrolls on its own on desktop; on the mobile layout it grows to its
## content and the page scrolls instead (nested scrolling fights the thumb).
func list_scroll() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_lists.append(scroll)
	return scroll


## A row of short labels that wraps between them, never inside one. Give each label that
## shows a number room for its widest value (UiFormat.reserve_width) and a changing number
## never reflows the row or moves what is under it, as one wrapping label would.
static func chip_row() -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", CHIP_GAP)
	row.add_theme_constant_override(&"v_separation", CHIP_LINE_GAP)
	return row


## Lets a label wrap inside its column instead of widening the panel past the screen edge.
static func wrapped(label: Label) -> Label:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


## True while the body scrolls as one page (the mobile layout).
func scrolls_as_page() -> bool:
	return _scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED


## The glass frame (for layout checks).
func frame() -> Control:
	return _frame


func _turn(box: BoxContainer) -> void:
	match int(box.get_meta(FLOW_META, Flow.STACK_NARROW)):
		Flow.STACK_NARROW:
			box.vertical = Layout.narrow()
		Flow.STACK_MOBILE:
			box.vertical = Layout.mobile
		Flow.ROW_MOBILE:
			box.vertical = not Layout.mobile


## Sizes the frame for the layout: the fixed desktop frame, or the whole safe area on the
## mobile layout, with the body scrolling as one page.
func _fit_layout() -> void:
	var mobile := Layout.mobile
	var inset := Layout.insets if mobile else Vector4.ZERO
	_center.offset_left = inset.x
	_center.offset_top = inset.y
	_center.offset_right = -inset.z
	_center.offset_bottom = -inset.w
	_frame.custom_minimum_size = (Layout.safe_rect().size - Vector2.ONE * MOBILE_GAP * 2.0) if mobile else frame_size()
	for side: String in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		_margin.add_theme_constant_override(side, MOBILE_MARGIN if mobile else frame_margin())
	var page := mobile or scrolls_on_desktop()
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if page else ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.clip_contents = page
	for list: ScrollContainer in _lists:
		list.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if mobile else ScrollContainer.SCROLL_MODE_AUTO
	for box: BoxContainer in _flows:
		_turn(box)
	_title.clip_text = mobile
	_close_button.icon = Layout.sharp_icon(CLOSE_ICON)
	_close_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if mobile else HORIZONTAL_ALIGNMENT_LEFT
	if mobile:
		_title.add_theme_font_size_override(&"font_size", MOBILE_TITLE_SIZE)
		_close_button.add_theme_constant_override(&"icon_max_width", MOBILE_ICON_PX)
	else:
		_title.remove_theme_font_size_override(&"font_size")
		_close_button.remove_theme_constant_override(&"icon_max_width")
	apply_layout()


## Override: create the panel's controls once.
func build() -> void:
	pass


## Override: update controls from Game.
func refresh() -> void:
	pass


## Override: a string that changes whenever refresh() would build different content.
## "" (the default) means rebuild on every state change.
func content_key() -> String:
	return ""


## Override: cheap in-place updates (such as a gold total) when the content key is unchanged.
func refresh_light() -> void:
	pass


func _on_state_changed() -> void:
	if not visible:
		return
	var key := content_key()
	if key.is_empty() or key != _last_key:
		_last_key = key
		rebuild()
	else:
		refresh_light()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## Removes every child of a container (used when rebuilding lists).
static func clear_children(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()
