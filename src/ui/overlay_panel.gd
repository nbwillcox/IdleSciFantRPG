class_name OverlayPanel
extends Control
## A menu screen over the running battle (or the title screen): a light dim, a holo glass
## frame with a title, an accent rule, and a close button. Subclasses fill `body` in build()
## and update it in refresh(). On Events.state_changed while open, the panel rebuilds only
## when content_key() changes (so hovered rows and their tooltips survive the constant gold
## ticks); otherwise it calls the cheap refresh_light().

signal closed

const FRAME_SIZE: Vector2 = Vector2(1560, 860)
const FRAME_MARGIN: int = 30
const BODY_GAP: int = 14
const CLOSE_ICON: Texture2D = preload("res://assets/ui/icons/close.svg")
const CLOSE_TIP: String = "Close (Esc)"
const OPEN_SECONDS: float = 0.14
const OPEN_SCALE: float = 0.985

var body: VBoxContainer
var _title: Label
var _frame: Control
var _last_key: String = ""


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
	_frame = Control.new()
	_frame.custom_minimum_size = frame_size()
	center.add_child(_frame)
	GlassPanel.attach(_frame)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, FRAME_MARGIN)
	_frame.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", BODY_GAP)
	margin.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	_title = Label.new()
	_title.theme_type_variation = &"HeaderLabel"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	var close_button := Button.new()
	close_button.theme_type_variation = &"NavButton"
	close_button.icon = CLOSE_ICON
	close_button.tooltip_text = CLOSE_TIP
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	close_button.pressed.connect(Audio.play_sfx.bind(&"click"))
	header.add_child(close_button)
	column.add_child(HoloRule.new())
	body = VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", BODY_GAP)
	column.add_child(body)
	_title.text = title()
	build()
	Events.state_changed.connect(_on_state_changed)
	visible = false


func open() -> void:
	visible = true
	_last_key = content_key()
	refresh()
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
	closed.emit()


## Override: the glass frame's size.
func frame_size() -> Vector2:
	return FRAME_SIZE


## Override: the panel title.
func title() -> String:
	return ""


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
		refresh()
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
