extends OverlayPanel
## Save backup and restore (ARCHITECTURE.md section 14): the save as one line of text to copy
## somewhere safe, and a box to paste one back. Restoring replaces the current run (two
## presses) and returns to the title screen, where Continue loads it. Keys skip the read-only
## box (Copy covers it); Tab and Shift+Tab leave the paste box.

signal restored

const FRAME: Vector2 = Vector2(1180, 700)
const BOX_HEIGHT: float = 150.0
const ARM_SECONDS: float = 4.0
const RESTORE_TEXT: String = "RESTORE THIS BACKUP"
const ARMED_TEXT: String = "PRESS AGAIN TO REPLACE YOUR RUN"

var _export: TextEdit
var _import: TextEdit
var _status: Label
var _restore: Button
var _armed: bool = false
var _arm_serial: int = 0


func title() -> String:
	return "BACKUP AND RESTORE"


func frame_size() -> Vector2:
	return FRAME


func build() -> void:
	body.add_child(_caption("YOUR SAVE  ·  COPY THIS LINE AND KEEP IT SOMEWHERE SAFE"))
	_export = _box(false)
	body.add_child(_export)
	var copy := Button.new()
	copy.text = "COPY TO CLIPBOARD"
	copy.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	copy.pressed.connect(_on_copy)
	body.add_child(copy)
	body.add_child(HoloRule.new())
	body.add_child(_caption("RESTORE  ·  PASTE A BACKUP LINE (CTRL+V)"))
	_import = _box(true)
	_import.gui_input.connect(_on_import_input)
	body.add_child(_import)
	var row := HBoxContainer.new()
	body.add_child(row)
	_restore = Button.new()
	_restore.pressed.connect(_on_restore)
	row.add_child(_restore)
	_status = Label.new()
	_status.theme_type_variation = &"Small"
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_status)
	closed.connect(_disarm)


func refresh() -> void:
	_export.text = SaveService.export_text()
	_status.text = "" if not _export.text.is_empty() else "No run to back up yet."
	_disarm()


func _on_copy() -> void:
	DisplayServer.clipboard_set(_export.text)
	_status.text = "Copied."
	Audio.play_sfx(&"click")


func _on_restore() -> void:
	Audio.play_sfx(&"click")
	var data := SaveService.import_text(_import.text)
	if data.is_empty():
		_status.text = "That is not a valid backup."
		return
	if not _armed:
		_armed = true
		_arm_serial += 1
		_restore.text = ARMED_TEXT
		_restore.add_theme_color_override(&"font_color", Palette.color(Palette.MAGENTA))
		var serial := _arm_serial
		get_tree().create_timer(ARM_SECONDS).timeout.connect(func() -> void:
			if _armed and serial == _arm_serial:
				_disarm())
		return
	_disarm()
	SaveService.write_data(data)
	_import.text = ""
	close()
	restored.emit()


## Tab would type a tab; in a one-line box it moves focus instead.
func _on_import_input(event: InputEvent) -> void:
	var forward := event.is_action_pressed(&"ui_focus_next", true, true)
	if not forward and not event.is_action_pressed(&"ui_focus_prev", true, true):
		return
	var next := _import.find_next_valid_focus() if forward else _import.find_prev_valid_focus()
	if next != null:
		next.grab_focus()
	_import.accept_event()


func _disarm() -> void:
	_armed = false
	_restore.text = RESTORE_TEXT
	_restore.remove_theme_color_override(&"font_color")


func _caption(text: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"SubHeader"
	label.text = text
	return label


func _box(editable: bool) -> TextEdit:
	var box := TextEdit.new()
	box.custom_minimum_size = Vector2(0, BOX_HEIGHT)
	box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	box.editable = editable
	box.context_menu_enabled = true
	# The read-only box is for mouse selection; keys use Copy instead.
	box.focus_mode = Control.FOCUS_ALL if editable else Control.FOCUS_CLICK
	return box
