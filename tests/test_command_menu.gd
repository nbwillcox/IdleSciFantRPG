extends "res://tests/test_case.gd"
## The manual-command window on the battle screen (ARCHITECTURE.md section 21, change 70).

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const STAGE: int = 21
const PHONES: Array[Vector2] = [Vector2(360, 640), Vector2(390, 844), Vector2(844, 390)]

var _saved_state: GameState
var _saved_loop: StageLoop


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for _i: int in count:
		await _tree().process_frame


## The battle screen over a run of `units` level-30 units at `stage`, the driver stopped (so
## events show at once) and manual command on.
func _open(units: int = 2, stage: int = STAGE) -> Control:
	_saved_state = Game.state
	_saved_loop = Game.loop
	ActivePlay.reset()
	UiNav.reset()
	Game.state = make_state(first_ids(units), 30, stage, 4)
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	Game.stop()
	Game.call("_flush")
	return view


func _close(view: Control) -> void:
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	Game.state = _saved_state
	Game.loop = _saved_loop
	UiNav.reset()
	ActivePlay.reset()
	Layout.reset()


func _menu(view: Control) -> CommandMenu:
	return view.call("command_menu")


func _manual_button(view: Control) -> Button:
	return view.get_node("TopBar/MenuBar/ManualButton")


## Runs the sim until a unit waits for its command, showing every event.
func _until_ready() -> void:
	var guard := 0
	while not Game.loop.battle.is_waiting() and guard < 2000:
		Game.loop.tick()
		guard += 1
	Game.call("_flush")


func _press(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.physical_keycode = keycode
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _button(menu: CommandMenu, text: String) -> Button:
	for node: Node in menu.find_children("*", "Button", true, false):
		if (node as Button).text.begins_with(text) and (node as Button).is_visible_in_tree():
			return node
	return null


func _marks(view: Control, kind: SlotMark.Kind) -> int:
	var count := 0
	for slot: UnitSlotView in (view.call("party_slots") as Array) + (view.call("enemy_slots") as Array):
		if slot.mark_kind() == kind:
			count += 1
	return count


func test_the_toggle_turns_manual_on_and_the_window_opens_for_a_ready_unit() -> void:
	var view := _open()
	var menu := _menu(view)
	check(not menu.visible, "the window is hidden in AUTO")
	check(Bindings.BATTLE.has(Bindings.MANUAL), "manual command is a rebindable battle action")
	check_eq(Bindings.DEFAULT_KEYS[Bindings.MANUAL], KEY_M, "on M by default")
	check_eq(Bindings.DEFAULT_BUTTONS[Bindings.MANUAL], JOY_BUTTON_LEFT_SHOULDER, "and the left shoulder button")
	_manual_button(view).pressed.emit()
	check(Game.manual, "the MANUAL button turns the mode on")
	check(_manual_button(view).button_pressed, "and shows as pressed")
	check(_manual_button(view).tooltip_text.contains("ON"), "saying so in words")
	check(menu.visible, "the window shows")
	check_eq(Game.speed_lock_text(1), Game.MANUAL_SPEED_TEXT, "faster speeds are locked with the reason")
	check_eq(Game.speed_lock_text(0), "", "1x is not")
	_until_ready()
	check_eq(menu.mode, CommandMenu.Mode.MENU, "a ready unit opens its command list")
	check_eq(menu.unit_id, Game.loop.battle.ready[0].id, "for the unit that waits in the sim")
	check(_button(menu, "ATTACK") != null and _button(menu, "DEFEND") != null and _button(menu, "FLEE") != null and _button(menu, "AUTO") != null, "with Attack, Defend, Flee and Auto")
	check_eq(_marks(view, SlotMark.Kind.ACTIVE), 1, "the unit is marked on the field")
	var unit := Game.loop.battle.ready[0]
	var skill := _button(menu, unit.active_skill.display_name.to_upper())
	check(skill != null and skill.disabled, "its skill is listed, greyed while it cools down")
	check(skill.tooltip_text.contains("Ready in"), "and says when it is ready")
	check(not _button(menu, "FLEE").disabled, "a normal wave can be fled")
	check(UiNav.top_scope() == menu, "the window takes the keys")
	_manual_button(view).pressed.emit()
	check(not Game.manual and not menu.visible, "the button turns it off again and the window goes")
	check_eq(_marks(view, SlotMark.Kind.ACTIVE), 0, "with its marks")
	check_eq(Game.speed_lock_text(1) == Game.MANUAL_SPEED_TEXT, false, "and the speed lock")
	check(UiNav.top_scope() != menu, "and gives the keys back")
	_close(view)


func test_attack_moves_a_cursor_over_the_enemies_and_confirm_strikes() -> void:
	var view := _open(2, STAGE)
	var menu := _menu(view)
	_manual_button(view).pressed.emit()
	_until_ready()
	var foes: Array[int] = []
	for c: Combatant in Game.loop.battle.combatants:
		if c.side == DefEnums.Side.ENEMY:
			foes.append(c.id)
	_button(menu, "ATTACK").pressed.emit()
	check_eq(menu.mode, CommandMenu.Mode.TARGET, "Attack asks for a target")
	check_eq(_marks(view, SlotMark.Kind.TARGET), 1, "one enemy is marked as the target")
	var info: String = (menu.get("_info") as Label).text
	check(info.contains("HP ") and info.contains("about "), "the target's HP and the expected damage are said (%s)" % info.get_slice("\n", 0))
	check(_button(menu, "CONFIRM") != null and _button(menu, "BACK") != null, "with buttons for a thumb")
	var first: int = (menu.get("_targets") as PackedInt32Array)[int(menu.get("_target_at"))]
	if foes.size() > 1:
		_press(KEY_RIGHT)
		var second: int = (menu.get("_targets") as PackedInt32Array)[int(menu.get("_target_at"))]
		check(second != first, "Right moves the cursor to another enemy")
		check_eq(_marks(view, SlotMark.Kind.TARGET), 1, "and only that one is marked")
		_press(KEY_LEFT)
	_press(KEY_ESCAPE)
	check_eq(menu.mode, CommandMenu.Mode.MENU, "Back returns to the commands")
	check_eq(_marks(view, SlotMark.Kind.TARGET), 0, "and clears the target mark")
	check(Game.loop.battle.is_waiting(), "nothing was spent")
	_button(menu, "ATTACK").pressed.emit()
	var unit_id := menu.unit_id
	var events := Game.loop.battle.events.size()
	_press(KEY_ENTER)
	var struck := BattleEvent.NONE
	for i: int in range(events, Game.loop.battle.events.size()):
		var ev := Game.loop.battle.events[i]
		if ev[BattleEvent.KEY_KIND] in [BattleEvent.HIT, BattleEvent.DODGE, BattleEvent.ABSORB] and int(ev[BattleEvent.KEY_SRC]) == unit_id and struck == BattleEvent.NONE:
			struck = int(ev[BattleEvent.KEY_DST])
	check_eq(struck, first, "Confirm strikes the enemy under the cursor")
	check(menu.unit_id != unit_id or menu.mode == CommandMenu.Mode.IDLE, "and the unit's turn is over")
	# A tap on a unit moves the cursor; a second tap confirms.
	_until_ready()
	_button(menu, "ATTACK").pressed.emit()
	var targets: PackedInt32Array = menu.get("_targets")
	var pick := targets[targets.size() - 1]
	menu.tap_unit(pick)
	check_eq((menu.get("_targets") as PackedInt32Array)[int(menu.get("_target_at"))], pick, "a tap moves the cursor to that unit")
	menu.tap_unit(pick)
	check(menu.mode != CommandMenu.Mode.TARGET, "a second tap on it confirms")
	_close(view)


func test_defend_auto_and_flee_go_through_the_sim_and_the_log() -> void:
	var view := _open(2, STAGE)
	var menu := _menu(view)
	var log_view: BattleLog = view.get_node("LogPanel/BattleLog")
	_manual_button(view).pressed.emit()
	_until_ready()
	var unit := Game.loop.battle.ready[0]
	_button(menu, "DEFEND").pressed.emit()
	check(unit.defending, "Defend reaches the sim")
	check(log_view.get_parsed_text().contains("defends."), "and the log says who defended")
	_until_ready()
	var turns := Game.loop.battle.ready[0].turns
	var auto_unit := Game.loop.battle.ready[0]
	_button(menu, "AUTO").pressed.emit()
	check_eq(auto_unit.turns, turns + 1, "Auto lets the unit take its own turn")
	_until_ready()
	_button(menu, "FLEE").pressed.emit()
	check_eq(Game.loop.battle.outcome, Battle.Outcome.FLED, "Flee ends the fight")
	check_eq(Game.state.stage.stage, STAGE - 1, "one stage back")
	check_eq(menu.mode, CommandMenu.Mode.IDLE, "the window goes back to waiting")
	check(log_view.get_parsed_text().contains("falls back"), "and the log says the squad fell back")
	_close(view)
	var boss := _open(2, 20)
	_manual_button(boss).pressed.emit()
	_until_ready()
	var flee := _button(_menu(boss), "FLEE")
	check(flee.disabled, "Flee is greyed in a boss fight")
	check_eq(flee.tooltip_text, CommandMenu.NO_FLEE_TIP, "with the reason")
	_close(boss)


func test_manual_needs_the_player_here_and_drops_when_they_leave() -> void:
	var view := _open()
	var log_view: BattleLog = view.get_node("LogPanel/BattleLog")
	ActivePlay.set_focused(false)
	_manual_button(view).pressed.emit()
	check(not Game.manual, "manual does not turn on while away")
	check(not _manual_button(view).button_pressed, "the button stays up")
	check(log_view.get_parsed_text().contains("needs you here"), "and the log says why")
	ActivePlay.set_focused(true)
	view.call("_on_hotkey", Bindings.MANUAL, null)
	check(Game.manual, "the hotkey turns it on")
	view.call("_on_pause_choice", PauseView.MANUAL)
	check(not Game.manual, "and the pause menu's entry toggles it too")
	check(PauseView.ENTRIES.any(func(entry: Array) -> bool: return entry[0] == PauseView.MANUAL), "the pause menu lists it")
	_close(view)


func test_the_settings_button_steps_the_combat_style() -> void:
	var view := _open()
	var settings: OverlayPanel = view.get_node("Overlays/Settings")
	settings.open()
	var button: Button = settings.find_child("CombatStyle", true, false)
	check(button != null and button.text.ends_with("WAIT"), "Settings shows the combat style, Wait by default")
	button.pressed.emit()
	check_eq(Settings.get_int(Settings.COMBAT_STYLE), Settings.STYLE_ACTIVE, "a press steps to Active")
	check(button.text.ends_with("ACTIVE"), "and says so")
	button.pressed.emit()
	check_eq(Settings.get_int(Settings.COMBAT_STYLE), Settings.STYLE_TURN_BASED, "then Turn-based")
	button.pressed.emit()
	check_eq(Settings.get_int(Settings.COMBAT_STYLE), Settings.STYLE_WAIT, "then Wait again")
	settings.close()
	Settings.set_value(Settings.COMBAT_STYLE, Settings.STYLE_ACTIVE)
	_manual_button(view).pressed.emit()
	check(Game.loop.battle.manual_active, "the Active style reaches the battle")
	Settings.set_value(Settings.COMBAT_STYLE, Settings.STYLE_WAIT)
	_close(view)


func test_the_window_fits_the_screen_on_desktop_and_phones() -> void:
	var view := _open(4, STAGE)
	var menu := _menu(view)
	_manual_button(view).pressed.emit()
	_until_ready()
	await _frames()
	var screen := Rect2(Vector2.ZERO, Layout.viewport_size())
	var rect := menu.get_global_rect()
	check(screen.encloses(rect), "desktop: the window is on the screen (%s)" % rect)
	for slot: UnitSlotView in (view.call("party_slots") as Array) + (view.call("enemy_slots") as Array):
		if slot.visible and slot.combatant_id != BattleEvent.NONE:
			check(not rect.intersects(slot.sprite.get_global_rect()), "desktop: it covers no unit (%s)" % slot.display_name)
	for css: Vector2 in PHONES:
		Layout.simulate(css, true)
		await _frames(4)
		var where := "%dx%d" % [int(css.x), int(css.y)]
		var safe := Layout.safe_rect()
		rect = menu.get_global_rect()
		check(safe.grow(1.0).encloses(rect), "%s: the window is inside the safe area (%s in %s)" % [where, rect, safe])
		if true:
			for slot: UnitSlotView in (view.call("party_slots") as Array) + (view.call("enemy_slots") as Array):
				if slot.visible and slot.combatant_id != BattleEvent.NONE:
					check(not rect.intersects(slot.sprite.get_global_rect()), "%s: it covers no unit (%s)" % [where, slot.display_name])
		var log_top := (view.get_node("LogPanel") as Control).get_global_rect().position.y
		check(rect.end.y <= log_top + 1.0, "%s: it sits above the ticker" % where)
		for name: String in ["ATTACK", "DEFEND", "FLEE", "AUTO"]:
			var b := _button(menu, name)
			check(b != null and b.size.x >= Layout.touch_min() - 1.0 and b.size.y >= Layout.touch_min() - 1.0, "%s: %s is thumb-sized" % [where, name])
			check(b != null and safe.grow(1.0).encloses(b.get_global_rect()), "%s: %s is on the screen" % [where, name])
		for node: Node in menu.find_children("*", "Button", true, false):
			var any := node as Button
			if any.is_visible_in_tree():
				check(safe.grow(1.0).encloses(any.get_global_rect()), "%s: every command is on the screen (%s)" % [where, any.text])
		_button(menu, "ATTACK").pressed.emit()
		await _frames(2)
		for name: String in ["PREV", "CONFIRM", "NEXT", "BACK"]:
			var b := _button(menu, name)
			check(b != null and b.size.y >= Layout.touch_min() - 1.0 and safe.grow(1.0).encloses(b.get_global_rect()), "%s: %s is thumb-sized and on the screen" % [where, name])
		_button(menu, "BACK").pressed.emit()
		Layout.reset()
		await _frames(2)
	_close(view)
