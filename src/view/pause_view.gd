class_name PauseView
extends OverlayPanel
## The pause menu of the mobile layout (ARCHITECTURE.md section 12), opened by the pause button
## in the battle's top strip. The fight waits while it is open (Game.paused: the tick driver
## stops, results are unchanged), and it leads to everything the phone layout keeps off the
## battle screen: Records, Settings, Controls, and Save and Exit.

## A menu entry was chosen (the menu has already closed). One of the ids below.
signal chosen(id: StringName)

const FRAME: Vector2 = Vector2(620, 760)
const RESUME: StringName = &"resume"
const GEAR: StringName = &"gear"
const RECORDS: StringName = &"records"
const SETTINGS: StringName = &"settings"
const CONTROLS: StringName = &"controls"
const MANUAL: StringName = &"manual"
const MODES: StringName = &"modes"
const MAIN_MENU: StringName = &"main_menu"
const ARCADE: StringName = &"arcade"
const ENTRIES: Array[Array] = [
	[RESUME, "RESUME"],
	[GEAR, "GEAR"],
	[MANUAL, "MANUAL COMMAND"],
	[MODES, "MODES AND RIFTS"],
	[RECORDS, "RECORDS"],
	[SETTINGS, "SETTINGS"],
	[CONTROLS, "KEYBOARD AND CONTROLLER"],
	[MAIN_MENU, "SAVE AND EXIT TO MAIN MENU"],
]
const BUTTON_GAP: int = 12

var _buttons: Dictionary[StringName, Button] = {}


func title() -> String:
	return "PAUSED"


func frame_size() -> Vector2:
	return FRAME


func build() -> void:
	body.add_theme_constant_override(&"separation", BUTTON_GAP)
	var column: Array[Control] = []
	var entries: Array[Array] = ENTRIES.duplicate()
	if ArcadeLink.embedded():
		entries.append([ARCADE, ArcadeLink.BUTTON_TEXT])
	for entry: Array in entries:
		var button := Button.new()
		button.text = entry[1]
		button.clip_text = true
		button.pressed.connect(_on_pressed.bind(entry[0]))
		body.add_child(button)
		_buttons[entry[0]] = button
		column.append(button)
	UiNav.link_column(column)
	closed.connect(_on_closed)


## Resume is the primary action.
func apply_layout() -> void:
	Layout.set_min(_buttons[RESUME], Vector2(0, Layout.touch_primary()))


func open() -> void:
	Game.paused = true
	super.open()


func button(id: StringName) -> Button:
	return _buttons[id]


func _on_closed() -> void:
	Game.paused = false


func _on_pressed(id: StringName) -> void:
	Audio.play_sfx(&"click")
	close()
	chosen.emit(id)


func _exit_tree() -> void:
	Game.paused = false
