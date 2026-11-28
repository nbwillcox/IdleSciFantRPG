extends OverlayPanel
## Offline catch-up: a progress bar while the sim fast-forwards, then the summary
## (kills, gold, drops, stages cleared, level-ups). Every number comes from Game's summary.

const BAR_HEIGHT: float = 28.0
const FRAME: Vector2 = Vector2(1200, 560) ## Sized to the summary, not the full menu frame.
const SECONDS_PER_MINUTE: int = 60
const MINUTES_PER_HOUR: int = 60

var _status: Label
var _bar: StatBar
var _lines: VBoxContainer


func title() -> String:
	return "WHILE YOU WERE AWAY"


func frame_size() -> Vector2:
	return FRAME


func build() -> void:
	_status = wrapped(Label.new())
	_status.theme_type_variation = &"SubHeader"
	body.add_child(_status)
	_bar = StatBar.new()
	_bar.fill_token = Palette.CYAN
	_bar.custom_minimum_size = Vector2(0, BAR_HEIGHT)
	body.add_child(_bar)
	_lines = VBoxContainer.new()
	body.add_child(_lines)
	Events.offline_progress.connect(_on_progress)
	Events.offline_finished.connect(_on_finished)


func _on_progress(done: int, total: int) -> void:
	if not visible and done < total:
		visible = true
		UiNav.enter(self)
		clear_children(_lines)
	_bar.set_values(done, total)
	_status.text = "Catching up on offline time...  %d%%" % (done * IntMath.PERCENT / maxi(1, total))


func _on_finished(summary: Dictionary) -> void:
	visible = true
	UiNav.enter(self)
	_bar.set_values(1, 1)
	_status.text = "Away for %s. Your party kept fighting." % _duration(int(summary["seconds"]))
	clear_children(_lines)
	_line("Stages cleared: %s  (from stage %d, now stage %d)" % [UiFormat.int_text(summary["stages_cleared"]), summary["start_stage"], summary["end_stage"]])
	_line("Enemies defeated: %s" % UiFormat.int_text(summary["kills"]))
	_line("Gold earned: %s" % UiFormat.int_text(summary["gold"]), Palette.color(Palette.AMBER))
	_line("Gear found: %s%s" % [UiFormat.int_text(summary["drops"]), _tier_text(summary["drops_by_tier"])])
	_line("Level-ups: %s" % UiFormat.int_text(summary["level_ups"]))
	_line("Wipes: %s" % UiFormat.int_text(summary["wipes"]))
	if int(summary["unlocks"]) > 0:
		_line("New environments: %d" % int(summary["unlocks"]), Palette.color(Palette.CYAN))


func _tier_text(by_tier: Dictionary) -> String:
	var parts := PackedStringArray()
	for rarity: RarityDef in Data.catalog.rarities:
		var n: int = int(by_tier.get(rarity.tier, 0))
		if n > 0:
			parts.append("%d %s" % [n, rarity.display_name.to_lower()])
	return "  (" + ", ".join(parts) + ")" if not parts.is_empty() else ""


func _line(text: String, color: Color = Palette.color(Palette.TEXT)) -> void:
	var label := wrapped(Label.new())
	label.theme_type_variation = &"NameLabel"
	label.text = text
	label.add_theme_color_override(&"font_color", color)
	_lines.add_child(label)


static func _duration(seconds: int) -> String:
	var minutes := seconds / SECONDS_PER_MINUTE
	var hours := minutes / MINUTES_PER_HOUR
	if hours > 0:
		return "%dh %02dm" % [hours, minutes % MINUTES_PER_HOUR]
	return "%dm" % maxi(1, minutes)
