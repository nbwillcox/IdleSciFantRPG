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
const RESTORE_CAPTION: String = "RESTORE  ·  PASTE A BACKUP LINE (CTRL+V)"
const MOBILE_RESTORE_CAPTION: String = "RESTORE  ·  PASTE A BACKUP LINE"
const PASTE_TEXT: String = "PASTE FROM CLIPBOARD"
## The page's clipboard read lands in this window variable (null while it is still pending).
const PASTE_JS: String = "window.__idlePaste=null;navigator.clipboard.readText().then(function(t){window.__idlePaste=t}).catch(function(){window.__idlePaste=''})"
const PASTE_POLL_S: float = 0.15
const PASTE_TRIES: int = 40

var _export: TextEdit
var _import: TextEdit
var _status: Label
var _restore: Button
var _restore_caption: Label
var _paste: Button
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
	_restore_caption = _caption(RESTORE_CAPTION)
	body.add_child(_restore_caption)
	_import = _box(true)
	_import.gui_input.connect(_on_import_input)
	body.add_child(_import)
	# A phone has no Ctrl+V: the mobile layout reads the clipboard with a button instead.
	_paste = Button.new()
	_paste.text = PASTE_TEXT
	_paste.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_paste.pressed.connect(_on_paste)
	body.add_child(_paste)
	var row := flow_box()
	body.add_child(row)
	_restore = Button.new()
	_restore.pressed.connect(_on_restore)
	row.add_child(_restore)
	_status = wrapped(Label.new())
	_status.theme_type_variation = &"Small"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_status)
	closed.connect(_disarm)


func apply_layout() -> void:
	var touch := Layout.mobile
	_paste.visible = touch and OS.has_feature("web")
	_restore_caption.text = MOBILE_RESTORE_CAPTION if touch else RESTORE_CAPTION
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if Layout.narrow() else HORIZONTAL_ALIGNMENT_RIGHT


## Asks the page for the clipboard (the browser may ask the player first), then fills the box.
func _on_paste() -> void:
	Audio.play_sfx(&"click")
	JavaScriptBridge.eval(PASTE_JS)
	_status.text = "Reading the clipboard..."
	for _i: int in PASTE_TRIES:
		await get_tree().create_timer(PASTE_POLL_S).timeout
		var got: Variant = JavaScriptBridge.eval("window.__idlePaste")
		if got == null:
			continue
		var text := str(got).strip_edges()
		_import.text = text
		_status.text = "Pasted." if not text.is_empty() else "Nothing to paste (or the browser said no)."
		return
	_status.text = "The browser did not answer."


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
	var label := wrapped(Label.new())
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
