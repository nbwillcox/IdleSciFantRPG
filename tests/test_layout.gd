extends "res://tests/test_case.gd"
## The responsive layout (ARCHITECTURE.md section 12): Layout classifies the window, phones and
## tablets get the mobile layout, and on it every screen keeps its controls thumb-sized, apart
## from each other, readable, and inside the safe area. Desktop stays as it was.
##
## Tests that wait for a frame are coroutines (the runner awaits them): containers and
## Layout's touch sizing settle at the end of the frame.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const TITLE_SCENE: String = "res://src/scenes/title.tscn"
## Page sizes in CSS pixels: phones upright and on their side, then tablets.
const PHONES: Array[Vector2] = [Vector2(360, 640), Vector2(390, 844), Vector2(412, 915),
	Vector2(640, 360), Vector2(844, 390), Vector2(915, 412)]
const TABLETS: Array[Vector2] = [Vector2(768, 1024), Vector2(1024, 768)]
const DESKTOP: Vector2 = Vector2(1920, 1080)
## A notched phone's safe area in CSS pixels (left, top, right, bottom), upright and sideways.
const NOTCH_UPRIGHT: Vector4 = Vector4(0, 47, 0, 34)
const NOTCH_SIDEWAYS: Vector4 = Vector4(47, 0, 47, 21)
const PANELS: Array[String] = ["Gear", "Recruit", "Ascension", "Settings", "Records", "Backup", "Controls",
	"Intro", "Pause"]
const MIN_TOUCH_CSS: float = 48.0
const MIN_FONT_CSS: float = 14.0
const NARROWEST_CSS: float = 360.0
const SLACK: float = 1.0


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for _i: int in count:
		await _tree().process_frame


func _open(path: String) -> Control:
	# Past the welcome panel, whatever an earlier test file left: it opens over a fresh run and
	# would sit on top of everything measured here. (The Intro panel is checked by opening it.)
	Game.intro_seen = true
	var scene: PackedScene = load(path)
	var view: Control = scene.instantiate()
	_tree().root.add_child(view)
	return view


func _close(view: Control) -> void:
	Game.stop()
	Game.paused = false
	view.get_parent().remove_child(view)
	view.free()
	UiNav.reset()
	Layout.reset()


func _all_sizes() -> Array[Vector2]:
	return PHONES + TABLETS


func _insets_for(css: Vector2) -> Vector4:
	return NOTCH_UPRIGHT if css.y > css.x else NOTCH_SIDEWAYS


## Fills the field: a full party and every enemy slot.
func _fill_field() -> void:
	Events.sim_event.emit(BattleEvent.make(BattleEvent.BATTLE_START, 0, BattleEvent.NONE, BattleEvent.NONE, 12, 0))
	var ids := first_ids(balance.party_size)
	for slot: int in ids.size():
		var ev := BattleEvent.make(BattleEvent.SPAWN, 0, slot, slot, 100, 0)
		ev[BattleEvent.KEY_DEF] = ids[slot]
		Events.sim_event.emit(ev)
	var enemy: StringName = catalog.enemies[0].id
	for slot: int in balance.enemy_count_max:
		var ev := BattleEvent.make(BattleEvent.SPAWN, 0, balance.party_size + slot, slot, 100, BattleEvent.FLAG_ENEMY)
		ev[BattleEvent.KEY_DEF] = enemy
		Events.sim_event.emit(ev)


## Every visible control under `root`, skipping hidden subtrees.
func _visible(root: Node, out: Array[Control]) -> void:
	for child: Node in root.get_children():
		var item := child as CanvasItem
		if item != null and not item.visible:
			continue
		var control := child as Control
		if control != null:
			out.append(control)
		_visible(child, out)


func _taps(root: Node) -> Array[Control]:
	var all: Array[Control] = []
	_visible(root, all)
	var out: Array[Control] = []
	for control: Control in all:
		if control is BaseButton or control is Slider:
			out.append(control)
	return out


## True when the control sits in a list that scrolls (it may be off screen until scrolled to).
func _scrolls(control: Control) -> bool:
	var walk := control.get_parent()
	while walk != null:
		var scroll := walk as ScrollContainer
		if scroll != null and scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
			return true
		walk = walk.get_parent()
	return false


func _label(css: Vector2, what: String) -> String:
	return "%dx%d %s" % [int(css.x), int(css.y), what]


## Thumb-sized, inside `area` (sideways always; up and down unless it scrolls), and apart.
func _check_taps(root: Node, area: Rect2, css: Vector2, where: String) -> void:
	var taps := _taps(root)
	var side := Layout.touch_min()
	var bounds := area.grow(SLACK)
	for control: Control in taps:
		var rect := control.get_global_rect()
		var name := "%s %s" % [where, control.name if not (control is Button) or (control as Button).text.is_empty() else (control as Button).text]
		check(rect.size.y >= side - SLACK, _label(css, "%s is %d tall, needs %d" % [name, rect.size.y, side]))
		if control is BaseButton:
			check(rect.size.x >= side - SLACK, _label(css, "%s is %d wide, needs %d" % [name, rect.size.x, side]))
		check(rect.position.x >= bounds.position.x and rect.end.x <= bounds.end.x, _label(css, "%s leaves the safe area sideways (%s)" % [name, rect]))
		if not _scrolls(control):
			check(rect.position.y >= bounds.position.y and rect.end.y <= bounds.end.y, _label(css, "%s leaves the safe area (%s)" % [name, rect]))
	for i: int in taps.size():
		for j: int in range(i + 1, taps.size()):
			if taps[i].is_ancestor_of(taps[j]) or taps[j].is_ancestor_of(taps[i]):
				continue
			var a := taps[i].get_global_rect().grow(-SLACK)
			check(not a.intersects(taps[j].get_global_rect().grow(-SLACK)), _label(css, "%s: %s overlaps %s" % [where, taps[i].name, taps[j].name]))


## No label on screen is smaller than the font floor.
func _check_fonts(root: Node, css: Vector2, where: String) -> void:
	var all: Array[Control] = []
	_visible(root, all)
	var floor_px := Layout.token(&"font_min")
	for control: Control in all:
		var px := floor_px
		if control is Label or control is Button:
			px = control.get_theme_font_size(&"font_size")
		elif control is RichTextLabel:
			px = control.get_theme_font_size(&"normal_font_size")
		else:
			continue
		var drawn := px * control.get_global_transform().get_scale().y
		check(drawn >= floor_px - 0.5, _label(css, "%s text '%s' draws at %.1f px, floor %d" % [where, control.name, drawn, floor_px]))


func test_classifies_phones_tablets_and_desktop() -> void:
	for css: Vector2 in PHONES:
		var phone := Layout.classify(css, true, "")
		check(phone["mobile"], _label(css, "is mobile"))
		check_eq(phone["size_class"], Layout.SizeClass.COMPACT, _label(css, "is compact"))
		check_eq(phone["portrait"], css.y > css.x, _label(css, "orientation"))
		check(Layout.classify(css, false, "")["mobile"], _label(css, "is mobile even with a mouse (a tiny window)"))
	for css: Vector2 in TABLETS:
		var tablet := Layout.classify(css, true, "")
		check(tablet["mobile"], _label(css, "touch tablet is mobile"))
		check_eq(tablet["size_class"], Layout.SizeClass.REGULAR, _label(css, "is regular"))
		check(not Layout.classify(css, false, "")["mobile"], _label(css, "same size with a mouse stays desktop"))
	for css: Vector2 in [DESKTOP, Vector2(1280, 720), Vector2(1366, 768), Vector2(2560, 1080), Vector2(1280, 560)]:
		check(not Layout.classify(css, false, "")["mobile"], _label(css, "desktop"))
		check_eq(Layout.classify(css, false, "")["size_class"], Layout.SizeClass.LARGE, _label(css, "is large"))
	check(not Layout.classify(DESKTOP, true, "")["mobile"], "a big touch screen stays desktop")
	check(Layout.classify(DESKTOP, false, Layout.FORCE_MOBILE)["mobile"], "forced mobile")
	check(not Layout.classify(PHONES[0], true, Layout.FORCE_DESKTOP)["mobile"], "forced desktop")
	check(not Layout.classify(PHONES[0], true, "", false)["mobile"], "desktop builds never switch on their own")
	check(Layout.classify(PHONES[0], true, Layout.FORCE_MOBILE, false)["mobile"], "but can be forced")


func test_tokens_meet_the_touch_and_text_minimums() -> void:
	var per_css := NARROWEST_CSS / Layout.token(&"compact_base")
	check(Layout.token(&"touch_min") * per_css >= MIN_TOUCH_CSS, "touch_min is at least 48 CSS px on the narrowest phone")
	check(Layout.token(&"touch_primary") * per_css >= 56.0, "primary actions are at least 56 CSS px")
	check(Layout.token(&"font_min") * per_css >= MIN_FONT_CSS, "font_min is at least 14 CSS px on the narrowest phone")
	check(Layout.token(&"regular_base") > Layout.token(&"compact_base"), "tablets get more room than phones")


func test_desktop_keeps_its_canvas_and_theme() -> void:
	var root := _tree().root
	check(not Layout.mobile, "tests start on the desktop layout")
	check_eq(root.content_scale_size, Vector2i(1920, 1080), "desktop canvas")
	check_eq(Palette.THEME.get_font_size(&"font_size", &"NavButton"), 20, "desktop nav font")
	check_eq(Layout.touch_min(), 0.0, "no touch minimum on desktop")
	check_eq(Layout.insets, Vector4.ZERO, "no insets on desktop")
	var view := _open(BATTLE_SCENE)
	Game.stop()
	var field: Control = view.get_node("Field")
	check_eq(field.scale, Vector2.ONE, "field unscaled")
	check_eq(field.offset_left, -960.0, "field centered")
	check_eq((view.get_node("TopBar") as Control).offset_bottom, 84.0, "top bar height")
	check_eq((view.get_node("TopBar/MenuBar") as Control).offset_left, -1100.0, "menu bar where the scene put it")
	check(not (view.call("pause_button") as Button).visible, "no pause button on desktop")
	check((view.get_node("TopBar/MenuBar/SettingsButton") as Button).visible, "settings stays in the top bar")
	check((view.get_node("TopBar/MenuBar/RecordsButton") as Button).visible, "records stays in the top bar")
	check(not (view.get_node("TopBar/MenuBar/SpeedBar") as SpeedBar).is_compact(), "three speed buttons")
	check_eq((view.get_node("TopBar/MenuBar/GearButton") as Button).theme_type_variation, &"NavButton", "nav buttons keep their style")
	var records: OverlayPanel = view.get_node("Overlays/Records")
	check(not records.scrolls_as_page(), "desktop panels do not page-scroll")
	check_eq(records.frame().custom_minimum_size, records.frame_size(), "desktop frame size")
	# The Ascension family (Gear, Upgrades): 90% of the window up to RiftPanel.MAX_FRAME, and
	# the page scrolls only when the window is too short for it.
	for name: String in ["Gear", "Recruit"]:
		var rift: OverlayPanel = view.get_node("Overlays/" + name)
		check_eq(rift.frame().custom_minimum_size, RiftPanel.MAX_FRAME, "%s frame size at 1920x1080" % name)
	_close(view)


func test_mobile_layout_raises_fonts_and_grows_buttons() -> void:
	var root := _tree().root
	Layout.simulate(Vector2(390, 844))
	check(Layout.mobile and Layout.portrait, "a phone held upright")
	check_eq(Layout.viewport_size().x, float(Layout.token(&"compact_base")), "the phone canvas is compact_base wide")
	check_eq(Palette.THEME.get_font_size(&"font_size", &"NavButton"), Layout.token(&"font_min"), "small theme fonts rise to the floor")
	check_eq(Palette.THEME.get_font_size(&"font_size", &"HeaderLabel"), 34, "larger fonts are left alone")
	var button := Button.new()
	button.custom_minimum_size = Vector2(10, 20)
	var slider := HSlider.new()
	root.add_child(button)
	root.add_child(slider)
	await _frames(1)
	check_eq(button.custom_minimum_size, Vector2.ONE * Layout.touch_min(), "buttons grow to the touch minimum")
	check_eq(slider.custom_minimum_size.y, Layout.touch_min(), "sliders grow as tall")
	Layout.simulate(Vector2(844, 390), true, NOTCH_SIDEWAYS)
	check(Layout.mobile and not Layout.portrait, "the same phone on its side")
	check(Layout.insets.x > 0.0 and Layout.insets.z > 0.0, "the notch insets arrive in logical pixels")
	check(is_equal_approx(Layout.safe_rect().size.x, Layout.viewport_size().x - Layout.insets.x - Layout.insets.z), "safe rect leaves the notch out")
	check(not Layout.narrow() and not Layout.upright(), "a big phone on its side has room for two columns")
	Layout.simulate(Vector2(640, 360), true, NOTCH_SIDEWAYS)
	check(Layout.narrow() and not Layout.upright(), "a small notched phone on its side does not")
	Layout.reset()
	check(not Layout.mobile, "back to desktop")
	check_eq(root.content_scale_size, Vector2i(1920, 1080), "desktop canvas restored")
	check_eq(Palette.THEME.get_font_size(&"font_size", &"NavButton"), 20, "desktop fonts restored")
	check_eq(button.custom_minimum_size, Vector2(10, 20), "the button gets its own size back")
	check_eq(slider.custom_minimum_size.y, 0.0, "so does the slider")
	root.remove_child(button)
	root.remove_child(slider)
	button.free()
	slider.free()


func test_battle_fits_phones_and_tablets() -> void:
	for css: Vector2 in _all_sizes():
		Layout.simulate(css, true, _insets_for(css))
		var view := _open(BATTLE_SCENE)
		Game.stop()
		_fill_field()
		await _frames()
		var safe := Layout.safe_rect()
		_check_taps(view, safe, css, "battle")
		check((view.call("pause_button") as Button).visible, _label(css, "pause button shows"))
		check((view.get_node("TopBar/MenuBar/SpeedBar") as SpeedBar).is_compact(), _label(css, "one speed button"))
		check(not (view.get_node("TopBar/MenuBar/SettingsButton") as Button).visible, _label(css, "settings moves to the pause menu"))
		var top: float = view.call("bar_bottom")
		var log_panel: Control = view.get_node("LogPanel")
		var bottom := log_panel.get_global_rect().position.y
		check(log_panel.get_global_rect().end.y <= safe.end.y + SLACK or Layout.upright(), _label(css, "ticker inside the safe area"))
		var menu: Control = view.get_node("TopBar/MenuBar")
		if Layout.upright():
			check(menu.get_global_rect().position.y >= log_panel.get_global_rect().end.y - SLACK, _label(css, "dock sits under the ticker"))
		else:
			check(menu.get_global_rect().end.y <= top + SLACK, _label(css, "actions sit in the top bar"))
		var slots: Array[UnitSlotView] = []
		slots.append_array(view.call("party_slots"))
		slots.append_array(view.call("enemy_slots"))
		var floor_px := Layout.token(&"font_min")
		var field_scale: float = (view.get_node("Field") as Control).scale.x
		for slot: UnitSlotView in slots:
			var art := slot.sprite.get_global_rect()
			check(slot.visible, _label(css, "%s shown" % slot.name))
			check(art.position.y >= top - SLACK and art.end.y <= bottom + SLACK, _label(css, "%s art between the bars (%s, room %d..%d)" % [slot.get_path(), art, top, bottom]))
			check(art.position.x >= -SLACK and art.end.x <= Layout.viewport_size().x + SLACK, _label(css, "%s art on screen (%s)" % [slot.get_path(), art]))
			var name_label: Label = slot.get_node("NameLabel")
			check(name_label.get_theme_font_size(&"font_size") * field_scale >= floor_px - 0.5, _label(css, "%s name is readable" % slot.name))
			check(slot.get_node("AtbBar").get_global_rect().end.y <= bottom + SLACK, _label(css, "%s bars above the ticker" % slot.get_path()))
		# Party below the enemies when upright; left of them on its side.
		var party: Array[UnitSlotView] = view.call("party_slots")
		var enemies: Array[UnitSlotView] = view.call("enemy_slots")
		if Layout.upright():
			check(party[0].global_position.y > enemies[0].global_position.y, _label(css, "party stands below the enemies"))
		else:
			check(party[0].global_position.x < enemies[0].global_position.x, _label(css, "party stands left of the enemies"))
		for label_path: String in ["TopBar/StageLabel", "TopBar/GoldLabel"]:
			var label: Control = view.get_node(label_path)
			check(safe.grow(SLACK).encloses(Rect2(label.global_position, label.get_minimum_size())), _label(css, "%s inside the safe area" % label_path))
		_close(view)


func test_panels_fit_phones_and_tablets() -> void:
	for css: Vector2 in _all_sizes():
		Layout.simulate(css, true, _insets_for(css))
		var view := _open(BATTLE_SCENE)
		Game.stop()
		var rng := RandomNumberGenerator.new()
		for n: int in 3:
			Game.state.inventory.items.append(LootRoller.make_item(catalog.find_gear(&"arc_blade"), catalog.rarity(6), 40, 9100 + n, rng, balance))
		var safe := Layout.safe_rect()
		for id: String in PANELS:
			var panel: OverlayPanel = view.get_node("Overlays/" + id)
			panel.open()
			await _frames(3)
			var frame := panel.frame().get_global_rect()
			check(safe.grow(SLACK).encloses(frame), _label(css, "%s frame inside the safe area (%s in %s)" % [id, frame, safe]))
			check(panel.scrolls_as_page(), _label(css, "%s scrolls as one page" % id))
			_check_taps(panel, frame, css, id)
			_check_fonts(panel, css, id)
			var all: Array[Control] = []
			_visible(panel.body, all)
			for control: Control in all:
				var rect := control.get_global_rect()
				check(rect.position.x >= frame.position.x - SLACK and rect.end.x <= frame.end.x + SLACK, _label(css, "%s: %s runs off the side (%s, frame %s)" % [id, control.get_path(), rect, frame]))
			check(panel.close_button().get_global_rect().end.y <= safe.end.y, _label(css, "%s close button reachable" % id))
			panel.close()
		_close(view)


func test_title_and_starter_pick_fit_phones_and_tablets() -> void:
	for css: Vector2 in _all_sizes():
		Layout.simulate(css, true, _insets_for(css))
		var title := _open(TITLE_SCENE)
		await _frames(3)
		var safe := Layout.safe_rect()
		_check_taps(title, safe, css, "title")
		_check_fonts(title, css, "title")
		var all: Array[Control] = []
		_visible(title, all)
		for control: Control in all:
			if control is Label or control is Button:
				check(safe.grow(SLACK).encloses(control.get_global_rect()), _label(css, "title: %s inside the safe area (%s)" % [control.name, control.get_global_rect()]))
		var starters: StarterSelect = null
		for child: Node in title.get_children():
			if child is StarterSelect:
				starters = child
		starters.show_choices(Game.starter_choices(7))
		await _frames(3)
		_check_taps(starters, safe, css, "starter pick")
		_check_fonts(starters, css, "starter pick")
		var shown: Array[Control] = []
		_visible(starters, shown)
		for control: Control in shown:
			var rect := control.get_global_rect()
			if control is Label or control is PanelContainer:
				check(rect.position.x >= safe.position.x - SLACK and rect.end.x <= safe.end.x + SLACK, _label(css, "starter pick: %s runs off the side (%s)" % [control.get_path(), rect]))
		starters.select(1)
		check_eq(starters.selected_id(), Game.starter_choices(7)[1], _label(css, "a card can be picked"))
		_close(title)


func test_pause_menu_stops_the_fight_and_leads_to_the_stowed_screens() -> void:
	Layout.simulate(Vector2(390, 844))
	var view := _open(BATTLE_SCENE)
	await _frames()
	var pause: Button = view.call("pause_button")
	var panel: PauseView = view.call("pause_panel")
	for _i: int in 30:
		Game._process(0.1)
	var before := Game.loop.total_ticks
	check(before > 0, "the fight runs")
	pause.pressed.emit()
	check(panel.visible and Game.paused, "the pause menu opens and the fight waits")
	for _i: int in 30:
		Game._process(0.1)
	check_eq(Game.loop.total_ticks, before, "no ticks while paused")
	panel.button(PauseView.RESUME).pressed.emit()
	check(not panel.visible and not Game.paused, "Resume closes it")
	for _i: int in 30:
		Game._process(0.1)
	check(Game.loop.total_ticks > before, "the fight goes on")
	for entry: Array in [[PauseView.GEAR, "Gear"], [PauseView.RECORDS, "Records"], [PauseView.SETTINGS, "Settings"], [PauseView.CONTROLS, "Controls"]]:
		pause.pressed.emit()
		panel.button(entry[0]).pressed.emit()
		var target: OverlayPanel = view.get_node("Overlays/" + str(entry[1]))
		check(target.visible, "%s opens from the pause menu" % entry[1])
		check(not Game.paused, "and the fight resumes behind it")
		target.close()
	_close(view)


func test_dock_speed_button_cycles_and_ticker_opens() -> void:
	Layout.simulate(Vector2(390, 844))
	var view := _open(BATTLE_SCENE)
	await _frames()
	var speed: SpeedBar = view.get_node("TopBar/MenuBar/SpeedBar")
	var cycle := speed.cycle_button()
	check(cycle != null and cycle.visible, "the dock has one speed button")
	var ascensions := Game.state.ascension.count
	var log: BattleLog = view.get_node("LogPanel/BattleLog")
	# Nothing faster unlocked yet: the button carries a lock, and a tap says when 2x comes.
	Game.state.ascension.count = 0
	Game.set_speed(0)
	Events.state_changed.emit()
	check_eq(cycle.text, "%dx" % balance.speed_options[0], "it shows the speed")
	check(cycle.icon != null, "a lock shows while a speed is locked")
	check(cycle.tooltip_text.contains(Game.speed_lock_text(1)), "its tip names the next unlock")
	cycle.pressed.emit()
	check_eq(Game.speed_index, 0, "a tap cannot reach a locked speed")
	check_eq(log.get_parsed_text(), Game.speed_lock_text(1), "the ticker says when it unlocks")
	# Every speed unlocked: a tap steps through them all and the lock is gone.
	Game.state.ascension.count = SpeedRules.unlock_at(balance.speed_options.size() - 1, balance)
	Events.state_changed.emit()
	check(cycle.icon == null, "no lock once every speed is unlocked")
	for step: int in balance.speed_options.size():
		cycle.pressed.emit()
		check_eq(Game.speed_index, (step + 1) % balance.speed_options.size(), "a tap steps to the next speed")
	Game.state.ascension.count = ascensions
	Game.fit_speed()
	for n: int in 3:
		log.push_line("line %d" % n)
	check_eq(log.get_parsed_text(), "line 2", "the ticker shows the newest line")
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	view.call("_on_log_input", tap)
	check(view.call("is_log_open"), "a tap opens the log")
	check(log.get_parsed_text().contains("line 0"), "the open log shows every line")
	view.call("_on_log_input", tap)
	check(not view.call("is_log_open"), "another tap closes it")
	_close(view)


func test_turning_the_phone_keeps_the_fight_and_desktop_comes_back() -> void:
	Layout.simulate(Vector2(390, 844))
	var view := _open(BATTLE_SCENE)
	Game.stop()
	_fill_field()
	await _frames()
	var party: Array[UnitSlotView] = view.call("party_slots")
	var upright := party[0].position
	Layout.simulate(Vector2(844, 390))
	await _frames()
	check(party[0].combatant_id == 0 and party[0].visible, "the party is still on the field")
	check(party[0].position != upright, "in the sideways formation")
	check_eq(view.call("enemy_slots")[balance.enemy_count_max - 1].combatant_id, balance.party_size + balance.enemy_count_max - 1, "the enemies too")
	Layout.reset()
	await _frames()
	var field: Control = view.get_node("Field")
	check_eq(field.scale, Vector2.ONE, "desktop field scale")
	check_eq(field.offset_left, -960.0, "desktop field place")
	check_eq(party[0].position, Vector2(560, 130), "desktop formation")
	check_eq((view.get_node("TopBar") as Control).offset_bottom, 84.0, "desktop top bar")
	check_eq((view.get_node("TopBar/MenuBar") as Control).offset_left, -1100.0, "desktop menu bar")
	check_eq((view.get_node("LogPanel") as Control).offset_right, 940.0, "desktop log panel")
	check(not (view.call("pause_button") as Button).visible, "no pause button")
	check_eq((party[0].get_node("NameLabel") as Control).offset_top, 192.0, "slot labels back in place")
	_close(view)


func test_long_press_shows_the_tooltip_of_what_is_under_the_finger() -> void:
	Layout.simulate(Vector2(390, 844))
	var view := _open(BATTLE_SCENE)
	Game.stop()
	_fill_field()
	await _frames()
	var tips := Layout.tips
	var gear: Button = view.get_node("TopBar/MenuBar/GearButton")
	var at := gear.get_global_rect().get_center()
	check_eq(TouchTips.control_at(_tree().root, at), gear, "the finger finds the dock button")
	check(tips.show_at(at), "a long press shows a tip")
	check(tips.tip_text().begins_with("Gear"), "the button's own tooltip")
	var tip: Control = tips.get_child(0)
	check(Layout.safe_rect().grow(SLACK).encloses(tip.get_global_rect()), "the tip stays on screen")
	check(tip.size.y < 140.0 and tip.size.x > 100.0, "sized to its one line of text (%s)" % tip.size)
	var slot: UnitSlotView = view.call("party_slots")[0]
	check(tips.show_at(slot.sprite.get_global_rect().get_center()), "units have tips too")
	check(not tips.tip_text().is_empty(), "with the unit's stats")
	check(tip.size.y < Layout.viewport_size().y * 0.5, "a long tip still leaves the screen visible (%s)" % tip.size)
	check(not tips.show_at(Vector2(4, Layout.viewport_size().y * 0.5)), "nothing to show over the bare field")
	tips._cancel()
	check(not tips.is_showing(), "lifting the finger hides it")
	_close(view)


func test_dragging_a_list_scrolls_it_glides_and_does_not_click() -> void:
	Layout.simulate(Vector2(390, 844))
	var view := _open(BATTLE_SCENE)
	Game.stop()
	var panel: OverlayPanel = view.get_node("Overlays/Recruit")
	panel.open()
	await _frames(3)
	var tips := Layout.tips
	var buy: Button = (panel.call("card", catalog.upgrades[0].id) as UpgradeCard).buy_button()
	var at := buy.get_global_rect().get_center()
	var scroll := TouchTips.scroll_for(buy)
	check(scroll != null, "the panel's page can scroll")
	var levels_before := Upgrades.level(Game.state, catalog.upgrades[0].id)
	var press := InputEventScreenTouch.new()
	press.index = 0
	press.position = at
	press.pressed = true
	tips._input(press)
	for step: int in 6:
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.relative = Vector2(0, -30)
		drag.position = at + Vector2(0, -30.0 * (step + 1))
		drag.velocity = Vector2(0, -900)
		tips._input(drag)
	check(tips.is_scrolling(), "a drag over a button scrolls the list")
	check(scroll.scroll_vertical >= 120, "the list follows the finger (%d)" % scroll.scroll_vertical)
	var release := InputEventScreenTouch.new()
	release.index = 0
	release.position = at + Vector2(0, -180)
	release.pressed = false
	tips._input(release)
	check(tips.is_gliding(), "a flick keeps the list moving")
	var after_drag := scroll.scroll_vertical
	tips._process(0.1)
	check(scroll.scroll_vertical > after_drag, "and it glides on")
	check_eq(Upgrades.level(Game.state, catalog.upgrades[0].id), levels_before, "the drag bought nothing")
	tips._input(press)
	check(not tips.is_gliding(), "a new touch stops the glide")
	release.position = at
	tips._input(release)
	check(not tips.is_showing() and not tips.is_scrolling(), "a plain tap neither scrolls nor shows a tip")
	_close(view)


func test_icon_sources_match_the_icon_files_and_redraw_sharper() -> void:
	var dir := "res://assets/ui/icons/"
	var files := 0
	for file: String in DirAccess.get_files_at(dir):
		if not file.ends_with(".svg"):
			continue
		files += 1
		check(IconSources.SVG.has(file), "%s has its SVG text in IconSources" % file)
		check_eq(IconSources.SVG.get(file, ""), FileAccess.get_file_as_string(dir + file).strip_edges(), "%s text matches its file" % file)
	check_eq(IconSources.SVG.size(), files, "no entry without a file")
	var icon: Texture2D = load(dir + "gear.svg")
	check_eq(Layout.sharp_icon(icon), icon, "desktop keeps the imported icon")
	Layout.simulate(Vector2(390, 844))
	var sharp := Layout.sharp_icon(icon)
	check(sharp != icon and sharp.get_width() == roundi(icon.get_width() * Layout.ICON_SCALE), "the mobile layout redraws it larger (%d px)" % sharp.get_width())
	check_eq(Layout.sharp_icon(icon), sharp, "and keeps the redrawn copy")
	Layout.reset()


func test_gear_sell_buttons_show_without_scrolling_on_phones() -> void:
	for css: Vector2 in PHONES:
		Layout.simulate(css, true, _insets_for(css))
		var view := _open(BATTLE_SCENE)
		Game.stop()
		var rng := RandomNumberGenerator.new()
		for n: int in 12:
			Game.state.inventory.items.append(LootRoller.make_item(catalog.find_gear(&"arc_blade"), catalog.rarity(6), 40, 9200 + n, rng, balance))
		var panel: OverlayPanel = view.get_node("Overlays/Gear")
		panel.open()
		await _frames(3)
		var block: Control = panel.call("management")
		var tabs: Control = panel.get("_tabs")
		var frame := panel.frame().get_global_rect()
		check_eq(block.get_index(), tabs.get_index() + 1, _label(css, "the management block sits right under the unit tabs"))
		var controls: Array[Control] = [panel.call("auto_equip_switch"), panel.call("auto_junk_switch"), panel.call("auto_artifacts_switch"),
			panel.call("sell_junk_button"), panel.call("sell_artifacts_button")]
		for control: Control in controls:
			if not control.visible:
				# Locked auto-sell switches give their room up on phones; the scope line says when.
				check(str((panel.get("_automation_label") as Label).text).contains("UNLOCKS AT ASCENSION"), _label(css, "%s is hidden only while locked" % control.name))
				continue
			check(frame.grow(SLACK).encloses(control.get_global_rect()), _label(css, "%s shows without scrolling (%s in %s)" % [control.name, control.get_global_rect(), frame]))
		# Selling artifacts asks first; the dialog and its buttons fit the phone.
		var artifacts_before := Selling.artifacts(Game.state).size()
		(panel.call("sell_artifacts_button") as Button).pressed.emit()
		await _frames()
		var confirm: SellConfirm = panel.call("confirm_panel")
		check(confirm.visible and Selling.artifacts(Game.state).size() == artifacts_before, _label(css, "Sell Artifacts asks first and sells nothing yet"))
		var safe := Layout.safe_rect().grow(SLACK)
		for button: Button in [confirm.cancel_button(), confirm.confirm_button()]:
			check(safe.encloses(button.get_global_rect()), _label(css, "%s fits on screen (%s in %s)" % [button.text, button.get_global_rect(), safe]))
		confirm.close()
		var bag: Control = null
		for control: Control in _taps(panel.body):
			if control is Button and (control as Button).text == "EQUIP" and bag == null:
				bag = control
		check(bag != null and bag.global_position.y > block.get_global_rect().end.y, _label(css, "the bag comes after the management block"))
		_close(view)
	var desktop := _open(BATTLE_SCENE)
	Game.stop()
	# Earlier tests may have left gear on the first unit: start it bare.
	for slot: int in DefEnums.GearSlot.size():
		Game.state.roster[0].gear[slot] = null
	var gear: OverlayPanel = desktop.get_node("Overlays/Gear")
	gear.open()
	await _frames()
	var footer: Control = gear.call("management")
	var desktop_frame := gear.frame().get_global_rect()
	check_eq(footer.get_index(), gear.body.get_child_count() - 1, "desktop: the management footer comes last")
	for control: Control in [gear.call("auto_equip_switch"), gear.call("sell_junk_button"), gear.call("sell_artifacts_button")]:
		check(desktop_frame.encloses(control.get_global_rect()), "desktop: %s inside the frame" % control.name)
	# Worn artifacts' wrapped stat lines never push the panel past its frame: the worn pieces
	# scroll inside their column.
	var rng := RandomNumberGenerator.new()
	var unit := Game.state.roster[0]
	unit.gear[DefEnums.GearSlot.WEAPON] = LootRoller.make_item(catalog.find_gear(&"arc_blade"), catalog.rarity(6), 300, 9300, rng, balance)
	unit.gear[DefEnums.GearSlot.ARMOR] = LootRoller.make_item(catalog.find_gear(&"plated_coat"), catalog.rarity(6), 300, 9301, rng, balance)
	unit.gear[DefEnums.GearSlot.ACCESSORY] = LootRoller.make_item(catalog.find_gear(&"ember_sigil"), catalog.rarity(6), 300, 9302, rng, balance)
	Events.state_changed.emit()
	await _frames(4)
	desktop_frame = gear.frame().get_global_rect()
	var room: float = gear.frame_size().y - 2.0 * gear.frame_margin()
	check(gear.body.get_combined_minimum_size().y <= room, "desktop: worn artifacts keep the panel inside its frame (%d <= %d)" % [gear.body.get_combined_minimum_size().y, room])
	check(footer.get_global_rect().end.y <= desktop_frame.end.y + SLACK, "desktop: the footer stays inside the frame (%s in %s)" % [footer.get_global_rect(), desktop_frame])
	for slot: int in DefEnums.GearSlot.size():
		unit.gear[slot] = null
	_close(desktop)

