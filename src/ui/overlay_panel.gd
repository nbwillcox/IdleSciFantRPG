class_name OverlayPanel
extends Control
## A menu screen over the running battle: dimmed backdrop, framed panel, title, close button.
## Subclasses fill `body` in build() and update it in refresh(). Re-reads state on
## Events.state_changed while open.

signal closed

const FRAME_SIZE: Vector2 = Vector2(1560, 860)
const CLOSE_TEXT: String = "CLOSE"

var body: VBoxContainer
var _title: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := Panel.new()
	dim.theme_type_variation = &"DimPanel"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"FramePanel"
	frame.custom_minimum_size = frame_size()
	center.add_child(frame)
	var column := VBoxContainer.new()
	frame.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	_title = Label.new()
	_title.theme_type_variation = &"HeaderLabel"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	var close_button := Button.new()
	close_button.text = CLOSE_TEXT
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	header.add_child(close_button)
	body = VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	_title.text = title()
	build()
	Events.state_changed.connect(_on_state_changed)
	visible = false


func open() -> void:
	visible = true
	refresh()


func close() -> void:
	visible = false
	closed.emit()


## Override: the framed panel's minimum size.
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


func _on_state_changed() -> void:
	if visible:
		refresh()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## Removes every child of a container (used when rebuilding lists).
static func clear_children(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()
