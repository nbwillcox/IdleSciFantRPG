extends "res://tests/test_case.gd"
## Short numbers (ARCHITECTURE.md section 12): UiFormat.short_text, the form every on-screen
## quantity takes, the full figures for tooltips, and boxes that keep the widest value's width.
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
