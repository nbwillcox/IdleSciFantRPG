class_name OverlayPanel
extends Control
## A menu screen over the running battle: dimmed backdrop, framed panel, title, close button.
## Subclasses fill `body` in build() and update it in refresh(). On Events.state_changed
## while open, the panel rebuilds only when content_key() changes (so hovered rows and their
## tooltips survive the constant gold ticks); otherwise it calls the cheap refresh_light().

signal closed

const FRAME_SIZE: Vector2 = Vector2(1560, 860)
const CLOSE_TEXT: String = "CLOSE"

var body: VBoxContainer
var _title: Label
var _last_key: String = ""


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
	_last_key = content_key()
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
