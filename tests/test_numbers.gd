extends "res://tests/test_case.gd"
## Short numbers (ARCHITECTURE.md section 12): every on-screen quantity goes through
## UiFormat.short_text, full figures go in tooltips, and a number growing from 0 to 1e12 never
## moves, resizes, or rewraps anything around it, on desktop or on a phone.
##
## Tests that wait for a frame are coroutines (the runner awaits them).

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
## The thresholds the layout must hold still across.
const THRESHOLDS: Array[int] = [0, 999, 1000, 99999, 100000, 999999, 1000000, 1000000000000]
const PHONE: Vector2 = Vector2(390, 844)
const PHONE_SIDEWAYS: Vector2 = Vector2(844, 390)
const PANELS: Array[String] = ["Recruit", "Ascension", "Gear", "Records"]
const INT64_MAX: int = 9223372036854775807
const PERK_LEVEL_CAP: int = 400
const UPGRADE_LEVEL_CAP: int = 200
const HIRE_CAP: int = 40


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for _i: int in count:
		await _tree().process_frame


func _open() -> Control:
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	return view


func _close(view: Control) -> void:
	Game.stop()
	Game.paused = false
	view.get_parent().remove_child(view)
	view.free()
	UiNav.reset()
	Layout.reset()


func test_short_text_follows_the_rules() -> void:
	var cases: Dictionary[int, String] = {
		0: "0", 7: "7", 999: "999", 1000: "1,000", 12345: "12,345", 99999: "99,999",
		100000: "100K", 123456: "123K", 999999: "999K",
		1000000: "1.0M", 1234567: "1.2M", 1999999: "1.9M", 12345678: "12.3M", 99999999: "99.9M",
		100000000: "100M", 999999999: "999M",
		1000000000: "1.0B", 98765432100: "98.7B", 1000000000000: "1.0T", 999999999999999: "999T",
		1000000000000000: "1.0e15", 1234567890123456789: "1.2e18", INT64_MAX: "9.2e18",
		-5: "-5", -99999: "-99,999", -100000: "-100K", -1234567: "-1.2M", -INT64_MAX - 1: "-9.2e18",
	}
	for value: int in cases:
		check_eq(UiFormat.short_text(value), cases[value], "short %d" % value)


func test_full_figures_keep_every_digit() -> void:
	check_eq(UiFormat.int_text(1234567), "1,234,567", "grouped")
	check_eq(UiFormat.int_text(-1000), "-1,000", "negative")
	check_eq(UiFormat.int_text(-INT64_MAX - 1), "-9,223,372,036,854,775,808", "int64's lowest")
	for value: int in THRESHOLDS:
		if value < UiFormat.SHORT_FROM:
			check_eq(UiFormat.short_text(value), UiFormat.int_text(value), "%d reads the same either way" % value)


## The widest string is wider than any short number in the fonts numbers use.
func test_widest_short_covers_every_value() -> void:
	var theme := ThemeDB.get_project_theme()
	var fonts: Array[Font] = [theme.get_font(&"font", &"GoldLabel"), theme.get_font(&"font", &"Button"),
		theme.get_font(&"font", &"StageLabel"), theme.get_font(&"font", &"SubHeader")]
	var values: Array[int] = []
	var unit := 1
	for digits: int in 18: # Repdigits from 0-9 up to 18 digits (19 would pass int64's top).
		for d: int in 10:
			values.append(d * unit + (unit - 1) / 9 * d)
		unit *= 10
	values.append(INT64_MAX)
	for font: Font in fonts:
		var widest := font.get_string_size(UiFormat.widest_short(font, 30), HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var over := 0
		for value: int in values:
			if font.get_string_size(UiFormat.short_text(value), HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x > widest + 0.01:
				over += 1
		check_eq(over, 0, "%s: no short number is wider than the widest" % font.resource_path.get_file())


func test_reserved_width_never_grows() -> void:
	var label := Label.new()
	label.theme_type_variation = &"GoldLabel"
	var early := UiFormat.reserve_width(label, ["%s"])
	check_eq(early, 0.0, "outside the tree it waits")
	_tree().root.add_child(label)
	var width := label.custom_minimum_size.x
	check(width > 0.0, "measured on entering the tree")
	check_eq(UiFormat.reserve_width(label, ["%s"]), width, "the same width again")
	for value: int in THRESHOLDS + [INT64_MAX]:
		label.text = UiFormat.short_text(value)
		check_eq(label.get_combined_minimum_size().x, width, "%s fits the box" % label.text)
	var button := Button.new()
	_tree().root.add_child(button)
	var both := UiFormat.reserve_width(button, ["BUY  %s", "A MUCH LONGER BUTTON TEXT"])
	button.text = "A MUCH LONGER BUTTON TEXT"
	check_eq(both, ceilf(button.get_minimum_size().x), "the widest format wins")
	label.queue_free()
	button.queue_free()


## Puts gold, shards, records, and the next costs at about `value` (display checks only).
func _set_values(value: int) -> void:
	var state := Game.state
	state.gold = value
	state.shards = value
	for def: UpgradeDef in catalog.upgrades:
		var n := 0
		while n < UPGRADE_LEVEL_CAP and Upgrades.cost_at(def, n) < value:
			n += 1
		state.upgrades[def.id] = n
	state.hires = 0
	while state.hires < HIRE_CAP and Recruiting.next_cost(state, balance) < value:
		state.hires += 1
	for def: RiftPerkDef in catalog.perks:
		var n := 0
		var cap := def.max_level - 1 if def.max_level > 0 else PERK_LEVEL_CAP
		while n < cap and RiftPerks.cost_at(def, n) < value:
			n += 1
		state.perks[def.id] = n
	for record: StringName in [Records.GOLD, Records.KILLS, Records.BOSSES, Records.VICTORIES, Records.WIPES,
			Records.DROPS, Records.SKILLS, Records.TICKS]:
		state.records[record] = value


## Every visible control under `node` with its rect, keyed by child-index path (rebuilt rows get
## new names but keep their place).
func _rects(node: Node, path: String, out: Dictionary[String, Rect2]) -> void:
	for i: int in node.get_child_count():
		var control := node.get_child(i) as Control
		if control == null or not control.is_visible_in_tree():
			continue
		var here := "%s/%d:%s" % [path, i, control.get_class()]
		out[here] = Rect2(control.get_global_rect().position.round(), control.get_global_rect().size.round())
		_rects(control, here, out)


## Opens `panel` ("" for none) and checks that no control under `root_path` moves or resizes
## between the thresholds.
func _holds_still(view: Control, panel: String, where: String) -> void:
	var first: Dictionary[String, Rect2] = {}
	var moved := PackedStringArray()
	if panel.is_empty():
		# A control the bar lets grow keeps its size when its number shrinks again: lay the bar
		# out afresh at the smallest value, so growth from there shows.
		_set_values(THRESHOLDS[0])
		Events.state_changed.emit()
		view.call(&"_apply_layout")
		await _frames()
	for value: int in THRESHOLDS:
		_set_values(value)
		Events.state_changed.emit()
		await _frames()
		var target: Node = view.get_node("TopBar") if panel.is_empty() else (view.get_node("Overlays/" + panel) as OverlayPanel).body
		var rects: Dictionary[String, Rect2] = {}
		_rects(target, "", rects)
		if first.is_empty():
			first = rects
			continue
		for key: String in first:
			if rects.has(key) and rects[key] != first[key] and moved.size() < 3:
				moved.append("%s %s -> %s at %d" % [key.get_slice(":", key.get_slice_count(":") - 1), first[key], rects[key], value])
		check_eq(rects.size(), first.size(), "%s %s: same controls at %d" % [where, panel, value])
	check(moved.is_empty(), "%s %s holds still from 0 to 1e12 %s" % [where, panel if not panel.is_empty() else "top bar", moved])


func _check_screens(view: Control, where: String) -> void:
	await _holds_still(view, "", where)
	for panel: String in PANELS:
		var overlay := view.get_node("Overlays/" + panel) as OverlayPanel
		overlay.open()
		await _holds_still(view, panel, where)
		overlay.close()


## What _set_values() changes, to put back afterwards (Game.state is shared by the tests).
func _snapshot() -> Dictionary:
	var state := Game.state
	return {"gold": state.gold, "shards": state.shards, "hires": state.hires, "upgrades": state.upgrades.duplicate(),
		"perks": state.perks.duplicate(), "records": state.records.duplicate()}


func _restore(snapshot: Dictionary) -> void:
	var state := Game.state
	state.gold = snapshot["gold"]
	state.shards = snapshot["shards"]
	state.hires = snapshot["hires"]
	state.upgrades.assign(snapshot["upgrades"])
	state.perks.assign(snapshot["perks"])
	state.records.assign(snapshot["records"])


func test_screens_hold_still_as_numbers_grow() -> void:
	var view := _open()
	Game.stop()
	var saved := _snapshot()
	await _frames()
	await _check_screens(view, "desktop")
	Layout.simulate(PHONE)
	await _frames()
	await _check_screens(view, "phone")
	Layout.simulate(PHONE_SIDEWAYS)
	await _frames()
	await _holds_still(view, "", "phone sideways")
	_restore(saved)
	_close(view)


func test_one_number_reads_the_same_everywhere() -> void:
	var view := _open()
	Game.stop()
	var saved := _snapshot()
	var state := Game.state
	state.gold = 1234567
	state.records[Records.GOLD] = 1234567
	Events.state_changed.emit()
	var gold_label := view.get_node("TopBar/GoldLabel") as Label
	check_eq(gold_label.text, "1.2M", "top bar")
	check(gold_label.tooltip_text.contains("1,234,567"), "the tooltip has the full figure")
	check(gold_label.mouse_filter != Control.MOUSE_FILTER_IGNORE, "and the readout takes the pointer to show it")
	var upgrades := view.get_node("Overlays/Recruit") as OverlayPanel
	upgrades.open()
	check(str(upgrades.call(&"summary_text")).contains("1.2M GOLD"), "Upgrades summary")
	check((upgrades.call(&"amount_label") as Label).tooltip_text.contains("1,234,567"), "the Upgrades readout's tooltip has the full figure")
	upgrades.close()
	var records := view.get_node("Overlays/Records") as OverlayPanel
	records.open()
	var values: Dictionary = records.get(&"_values")
	check_eq((values["GOLD EARNED"] as Label).text, "1.2M", "Records")
	records.close()
	var damage := view.get_node("DamageNumbers") as DamageNumberPool
	check(damage != null, "floating numbers exist")
	_restore(saved)
	_close(view)
