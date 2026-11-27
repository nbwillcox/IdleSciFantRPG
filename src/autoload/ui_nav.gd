extends Node
## Keyboard and gamepad menu navigation (ARCHITECTURE.md section 12). Builds on Godot's ui_*
## actions: arrows, Tab, Enter, Space, and Esc on the keyboard; d-pad and left stick on a
## gamepad. Godot's defaults leave the gamepad out of ui_accept and ui_cancel, so A and B are
## added here.
##
## Pointer mode (mouse or touch, the default) holds no key focus, as when menu buttons were
## FOCUS_NONE: clicks never leave a focus look behind, and Space or Enter never re-press the
## last clicked button. Text boxes keep focus while typing. Key mode starts with the first
## navigation or confirm press (keys or gamepad) or any gamepad button. That first press only
## wakes focus, where the player left off or on the screen's default control, and FocusRing
## marks the focused control in the accent color. The next mouse move, click, or touch ends
## key mode and drops focus. Esc alone does not start key mode, so mouse players who close
## panels with Esc never see a ring.
##
## Screens and panels register as scopes, topmost last. Only the top scope can take focus.
## Entering a scope focuses its default control (its default_focus() method, or the first
## focusable control inside it); leaving one hands focus back to whatever had it when the
## scope was entered. Scopes must not contain each other.

signal mode_changed(keyboard: bool)

## A press of one of these (keys or gamepad) starts key mode or moves focus.
const NAV_ACTIONS: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right",
	&"ui_focus_next", &"ui_focus_prev", &"ui_accept"]
const PAD_ACCEPT: JoyButton = JOY_BUTTON_A
const PAD_BACK: JoyButton = JOY_BUTTON_B
const ALL_DEVICES: int = -1
const RING_LAYER: int = 120
## Rebuilt rows carry this metadata so focus finds the same row after a rebuild.
const KEY_META: StringName = &"nav_key"
## Dev-only `--nav=wake,down,accept,...`: frames before the first step and between steps.
const DEV_ARG: String = "--nav="
const DEV_START_FRAMES: int = 12
const DEV_STEP_FRAMES: int = 4
const DEV_STEPS: Dictionary[String, StringName] = {"up": &"ui_up", "down": &"ui_down",
	"left": &"ui_left", "right": &"ui_right", "tab": &"ui_focus_next", "accept": &"ui_accept",
	"cancel": &"ui_cancel"}

## True while the player navigates with keys or a gamepad (the focus ring shows).
var keyboard: bool = false
var ring: FocusRing
var _scopes: Array[Control] = []
var _openers: Array[WeakRef] = []
var _resume: WeakRef = null
## A click's focus drop waits for the end of the frame (tests run it with flush_focus_drop()).
var focus_drop_queued: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_pad_button(&"ui_accept", PAD_ACCEPT)
	add_pad_button(&"ui_cancel", PAD_BACK)
	Bindings.install()
	var layer := CanvasLayer.new()
	layer.layer = RING_LAYER
	add_child(layer)
	ring = FocusRing.new()
	layer.add_child(ring)
	_run_dev_plan.call_deferred()


## Adds a gamepad button to an action unless it is already bound.
static func add_pad_button(action: StringName, button: JoyButton) -> void:
	for ev: InputEvent in InputMap.action_get_events(action):
		var pad := ev as InputEventJoypadButton
		if pad != null and pad.button_index == button:
			return
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.device = ALL_DEVICES
	InputMap.action_add_event(action, ev)


func _input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		if motion.relative != Vector2.ZERO:
			_to_pointer()
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		_to_pointer()
		# A click gives the clicked control hidden focus; drop it once the click is handled.
		if drops_focus_after(event):
			_queue_focus_drop()
		return
	if not _is_nav(event):
		var pad := event as InputEventJoypadButton
		if pad != null and pad.pressed:
			_set_keyboard(true)
		return
	var viewport := get_viewport()
	var focused := viewport.gui_get_focus_owner()
	if focused != null and _is_text(focused):
		_set_keyboard(true)
		return
	var top := top_scope()
	if keyboard and focused != null and (top == null or _focusable_in(focused, top)):
		return
	# The first press only wakes focus; it does not also move or confirm.
	_set_keyboard(true)
	if wake():
		viewport.set_input_as_handled()


func _queue_focus_drop() -> void:
	if focus_drop_queued:
		return
	focus_drop_queued = true
	flush_focus_drop.call_deferred()


## Drops a clicked control's focus, if a click queued that; runs at the end of the frame.
func flush_focus_drop() -> void:
	if not focus_drop_queued:
		return
	focus_drop_queued = false
	_drop_focus(null)


## True for the release that ends a click or touch. Only then may the clicked control's focus go:
## a Button that loses focus between press and release cancels the press, so dropping focus
## after the press made every menu button ignore clicks.
static func drops_focus_after(event: InputEvent) -> bool:
	var click := event as InputEventMouseButton
	if click != null:
		return not click.pressed
	var touch := event as InputEventScreenTouch
	return touch != null and not touch.pressed


func _is_nav(event: InputEvent) -> bool:
	for action: StringName in NAV_ACTIONS:
		if event.is_action_pressed(action, true):
			return true
	return false


## Starts key mode without moving focus (a gamepad hotkey about to open a panel).
func use_keys() -> void:
	_set_keyboard(true)


func _set_keyboard(on: bool) -> void:
	if keyboard == on:
		return
	keyboard = on
	ring.set_active(on)
	mode_changed.emit(on)


func _to_pointer() -> void:
	if not keyboard:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and not _is_text(focused):
		_resume = weakref(focused)
		focused.release_focus()
	_set_keyboard(false)


## Pointer mode holds no focus outside text boxes (and none outside `scope`, when given).
func _drop_focus(scope: Control) -> void:
	if keyboard:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused == null:
		return
	if not _is_text(focused) or (scope != null and not scope.is_ancestor_of(focused)):
		focused.release_focus()


## Focuses where key mode left off, or the top scope's default control. False if neither exists.
func wake() -> bool:
	var scope := top_scope()
	var target := _ref(_resume)
	_resume = null
	if not _focusable_in(target, scope):
		target = default_focus(scope)
	if target == null:
		return false
	target.grab_focus()
	return true


## A screen or panel opened: it owns focus until it leaves. Pass `opener` when showing the
## scope hides the control that opened it (focus is gone by the time enter() runs).
func enter(scope: Control, opener_hint: Control = null) -> void:
	_prune()
	var at := _scopes.find(scope)
	var opener: WeakRef = null
	if at >= 0:
		opener = _openers[at]
		_scopes.remove_at(at)
		_openers.remove_at(at)
	else:
		var focused := opener_hint if is_instance_valid(opener_hint) else get_viewport().gui_get_focus_owner()
		opener = weakref(focused) if focused != null else _resume
	_scopes.append(scope)
	_openers.append(opener)
	_contain()
	if not keyboard:
		_resume = null
		_drop_focus(scope)
		return
	var focused_now := get_viewport().gui_get_focus_owner()
	if _focusable_in(focused_now, scope):
		return
	var target := default_focus(scope)
	if target != null:
		target.grab_focus()
	else:
		get_viewport().gui_release_focus()


## A screen or panel closed: focus goes back to whatever opened it.
func leave(scope: Control) -> void:
	var at := _scopes.find(scope)
	if at < 0:
		return
	var opener := _ref(_openers[at])
	_scopes.remove_at(at)
	_openers.remove_at(at)
	if is_instance_valid(scope):
		scope.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_contain()
	var top := top_scope()
	var target := opener if _focusable_in(opener, top) else default_focus(top)
	if not keyboard:
		_resume = weakref(target) if target != null else null
		return
	if target != null:
		target.grab_focus()
	else:
		get_viewport().gui_release_focus()


## The topmost visible scope, or null.
func top_scope() -> Control:
	_prune()
	for i: int in range(_scopes.size() - 1, -1, -1):
		if _scopes[i].is_visible_in_tree():
			return _scopes[i]
	return null


## The control a scope focuses first.
func default_focus(scope: Control) -> Control:
	if scope == null:
		return null
	if scope.has_method(&"default_focus"):
		var chosen: Control = scope.call(&"default_focus")
		if _focusable_in(chosen, scope):
			return chosen
	var list := focusables(scope)
	return list[0] if not list.is_empty() else null


## Where focus sits inside `root` before a rebuild: its row key (nav_key metadata) and place.
func hold_focus(root: Control) -> Dictionary:
	var focused := get_viewport().gui_get_focus_owner()
	if focused == null or not root.is_ancestor_of(focused):
		return {}
	return {"key": str(focused.get_meta(KEY_META, "")), "index": focusables(root).find(focused)}


## After a rebuild, puts focus back on the same row, or on the control now in its place.
func restore_focus(root: Control, held: Dictionary) -> void:
	if held.is_empty() or not keyboard:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and root.is_ancestor_of(focused):
		return
	var list := focusables(root)
	if list.is_empty():
		return
	var key: String = held["key"]
	if not key.is_empty():
		for control: Control in list:
			if str(control.get_meta(KEY_META, "")) == key:
				control.grab_focus()
				return
	list[clampi(int(held["index"]), 0, list.size() - 1)].grab_focus()


## Test helper: pointer mode, no scopes, no focus.
func reset() -> void:
	for scope: Control in _scopes:
		if is_instance_valid(scope):
			scope.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_scopes.clear()
	_openers.clear()
	_resume = null
	focus_drop_queued = false
	_set_keyboard(false)
	get_viewport().gui_release_focus()


## Visible, keyboard-focusable controls under `root`, in tree order.
static func focusables(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	_collect(root, out)
	return out


static func _collect(node: Node, out: Array[Control]) -> void:
	for child: Node in node.get_children():
		var control := child as Control
		if control == null or not control.visible:
			continue
		if control.focus_mode == Control.FOCUS_ALL:
			out.append(control)
		_collect(control, out)


## Left and right neighbors along `controls` (hidden ones skipped), wrapping at the ends.
static func link_row(controls: Array[Control], wrap: bool = true) -> void:
	_link(controls, wrap, SIDE_LEFT, SIDE_RIGHT)


## Up and down neighbors along `controls` (hidden ones skipped), wrapping at the ends.
static func link_column(controls: Array[Control], wrap: bool = true) -> void:
	_link(controls, wrap, SIDE_TOP, SIDE_BOTTOM)


static func _link(controls: Array[Control], wrap: bool, back: Side, forward: Side) -> void:
	var shown: Array[Control] = []
	for control: Control in controls:
		if control.visible:
			shown.append(control)
	var n := shown.size()
	for i: int in n:
		var control := shown[i]
		var has_back := n > 1 and (i > 0 or wrap)
		var has_forward := n > 1 and (i < n - 1 or wrap)
		control.set_focus_neighbor(back, control.get_path_to(shown[(i - 1 + n) % n]) if has_back else NodePath())
		control.set_focus_neighbor(forward, control.get_path_to(shown[(i + 1) % n]) if has_forward else NodePath())


func _contain() -> void:
	var top := top_scope()
	for scope: Control in _scopes:
		scope.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED if scope == top else Control.FOCUS_BEHAVIOR_DISABLED


func _prune() -> void:
	for i: int in range(_scopes.size() - 1, -1, -1):
		if not is_instance_valid(_scopes[i]) or not _scopes[i].is_inside_tree():
			_scopes.remove_at(i)
			_openers.remove_at(i)


static func _focusable_in(control: Control, scope: Control) -> bool:
	return is_instance_valid(control) and is_instance_valid(scope) and control.is_inside_tree() \
		and control.is_visible_in_tree() and control.focus_mode == Control.FOCUS_ALL \
		and scope.is_ancestor_of(control)


static func _is_text(control: Control) -> bool:
	return control is TextEdit or control is LineEdit


static func _ref(ref: WeakRef) -> Control:
	if ref == null:
		return null
	var obj: Object = ref.get_ref()
	return obj as Control if is_instance_valid(obj) else null


## Sends an action press and release through Input, as a key or button would.
static func press(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _run_dev_plan() -> void:
	var plan := Game.dev_arg(DEV_ARG)
	if plan.is_empty():
		return
	for _i: int in DEV_START_FRAMES:
		await get_tree().process_frame
	for step: String in plan.split(",", false):
		if step == "wake":
			_set_keyboard(true)
			wake()
		elif DEV_STEPS.has(step):
			press(DEV_STEPS[step])
		for _i: int in DEV_STEP_FRAMES:
			await get_tree().process_frame
