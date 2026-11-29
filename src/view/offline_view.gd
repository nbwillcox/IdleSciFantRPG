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
	_line("Stages cleared: %s  (from stage %d, now stage %d)" % [UiFormat.short_text(summary["stages_cleared"]), summary["start_stage"], summary["end_stage"]], Palette.color(Palette.TEXT), int(summary["stages_cleared"]))
	_line("Enemies defeated: %s" % UiFormat.short_text(summary["kills"]), Palette.color(Palette.TEXT), int(summary["kills"]))
	_line("Gold earned: %s" % UiFormat.short_text(summary["gold"]), Palette.color(Palette.AMBER), int(summary["gold"]))
	_line("Gear found: %s%s" % [UiFormat.short_text(summary["drops"]), _tier_text(summary["drops_by_tier"])], Palette.color(Palette.TEXT), int(summary["drops"]))
	_line("Level-ups: %s" % UiFormat.short_text(summary["level_ups"]), Palette.color(Palette.TEXT), int(summary["level_ups"]))
	_line("Wipes: %s" % UiFormat.short_text(summary["wipes"]), Palette.color(Palette.TEXT), int(summary["wipes"]))
	if int(summary["unlocks"]) > 0:
		_line("New environments: %d" % int(summary["unlocks"]), Palette.color(Palette.CYAN))


func _tier_text(by_tier: Dictionary) -> String:
	var parts := PackedStringArray()
	for rarity: RarityDef in Data.catalog.rarities:
		var n: int = int(by_tier.get(rarity.tier, 0))
		if n > 0:
			parts.append("%d %s" % [n, rarity.display_name.to_lower()])
	return "  (" + ", ".join(parts) + ")" if not parts.is_empty() else ""


## A summary line. A line with a short number (`figure`, at or past UiFormat.SHORT_FROM) gives
## the full figure in its tooltip.
func _line(text: String, color: Color = Palette.color(Palette.TEXT), figure: int = 0) -> void:
	var label := wrapped(Label.new())
	label.theme_type_variation = &"NameLabel"
	label.text = text
	label.add_theme_color_override(&"font_color", color)
	if absi(figure) >= UiFormat.SHORT_FROM:
		label.tooltip_text = UiFormat.int_text(figure)
		label.mouse_filter = Control.MOUSE_FILTER_PASS
	_lines.add_child(label)


static func _duration(seconds: int) -> String:
	var minutes := seconds / SECONDS_PER_MINUTE
	var hours := minutes / MINUTES_PER_HOUR
	if hours > 0:
		return "%dh %02dm" % [hours, minutes % MINUTES_PER_HOUR]
	return "%dm" % maxi(1, minutes)
