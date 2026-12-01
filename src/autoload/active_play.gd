extends Node
## The away rule's service (ARCHITECTURE.md section 21, change 68): says whether the player is
## here, and runs the active-play clock every new endgame system keeps its time on. Feeds an
## ActiveClock from the engine: window focus, page visibility on the web, and input.
##
## The clock is the save's `active_seconds`. It runs only on a frame where a run is on, the
## game is not paused or catching up on time away, and the frame was not a long gap (a tab
## that slept): time away never reaches it. A game left open and untouched keeps fighting, but
## after active_idle_grace_s without input it counts as away here.

signal active_changed(active: bool)

## Stick drift must not keep a player "here".
const AXIS_DEADZONE: float = 0.5
const VISIBILITY_JS: String = "document.hidden?0:1"

var clock: ActiveClock

var _was_active: bool = true
var _visibility_callback: JavaScriptObject ## Kept, or the engine frees the callback.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reset()
	get_tree().root.window_input.connect(_on_window_input)
	if OS.has_feature("web"):
		_visibility_callback = JavaScriptBridge.create_callback(_on_visibility_change)
		var document := JavaScriptBridge.get_interface("document")
		if document != null:
			document.addEventListener("visibilitychange", _visibility_callback)


## A fresh clock: focused, visible, input just now. Tests call it between cases.
func reset() -> void:
	clock = ActiveClock.new(float(Data.balance.active_idle_grace_s))
	_was_active = true


func is_active() -> bool:
	return clock.is_active()


## Seconds of active play this save has seen (0 with no run).
func active_seconds() -> int:
	return Game.state.active_seconds if Game.state != null else 0


func note_input() -> void:
	clock.note_input()
	_refresh()


func set_focused(focused: bool) -> void:
	clock.focused = focused
	_refresh()


func set_page_visible(page_visible: bool) -> void:
	clock.visible = page_visible
	_refresh()


## Moves the clock on by one frame of `delta` seconds.
func advance(delta: float) -> void:
	var playing := Game.state != null and Game.running and not Game.paused and not Game.is_catching_up() \
		and delta <= float(Data.balance.catchup_gap_s)
	var gained := clock.advance(delta, playing)
	if gained > 0:
		Game.state.active_seconds += gained
		Game.gain_mastery(gained)
		Game.advance_expeditions(gained)
	_refresh()


## Whether an input event means the player is here: a key, a button, a touch, a click, or a
## stick pushed past its dead zone. Mouse movement and drags alone do not count.
static func counts_as_input(event: InputEvent) -> bool:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton:
		return event.is_pressed() and not event.is_echo()
	if event is InputEventJoypadMotion:
		return absf((event as InputEventJoypadMotion).axis_value) > AXIS_DEADZONE
	return false


func _process(delta: float) -> void:
	advance(delta)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			if clock != null:
				set_focused(false)
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			if clock != null:
				set_focused(true)


func _on_window_input(event: InputEvent) -> void:
	if counts_as_input(event):
		note_input()


func _on_visibility_change(_args: Array) -> void:
	set_page_visible(int(JavaScriptBridge.eval(VISIBILITY_JS)) == 1)


func _refresh() -> void:
	var active := clock.is_active()
	if active != _was_active:
		_was_active = active
		active_changed.emit(active)
