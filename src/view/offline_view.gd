extends OverlayPanel
## Offline catch-up: a progress bar while the sim fast-forwards, then the summary: how long
## the player was away and, when the cap cut that short, how much was played; the gains (stages,
## kills, gold, gear, level-ups, wipes); and what happened that matters (bosses beaten and
## where, artifacts found and which, pieces put on, sold, or thrown away by a full bag, and
## whether ascension opened). Every number comes from Game's summary (OfflineSummary).

const BAR_HEIGHT: float = 28.0
const FRAME: Vector2 = Vector2(1200, 720) ## Sized to the summary, not the full menu frame.
const SECONDS_PER_MINUTE: int = 60
const MINUTES_PER_HOUR: int = 60
const HOURS_PER_DAY: int = 24
const AWAY_TEXT: String = "Away for %s. Your party kept fighting."
const CAPPED_TEXT: String = "Away for %s. Offline progress is capped at %s, so %s of fighting was counted."
const NOTABLE_TEXT: String = "WHAT HAPPENED"
const BOSSES_TEXT: String = "Bosses defeated: %s%s"
const SUPER_TEXT: String = "Super bosses among them: %s"
const MYTHIC_TEXT: String = "Mythic bosses defeated: %s"
const ARTIFACTS_TEXT: String = "Artifacts found: %s%s"
const EQUIPS_TEXT: String = "Upgrades put on by auto-equip: %s"
const SOLD_TEXT: String = "Auto-sold: %s piece%s for %s gold"
const DISCARDED_TEXT: String = "Thrown away by a full bag: %s piece%s. Sell junk or protect what matters."
const ASCEND_TEXT: String = "Ascension is ready: a unit reached level %d."
const LORE_TEXT: String = "%d new lore entr%s in RECORDS"
const QUIET_TEXT: String = "Nothing out of the ordinary."

var _status: Label
var _bar: StatBar
var _lines: VBoxContainer


func title() -> String:
	return "WHILE YOU WERE AWAY"


func frame_size() -> Vector2:
	var view := Layout.viewport_size() if is_inside_tree() else Vector2(1920, 1080)
	return Vector2(FRAME.x, minf(FRAME.y, floorf(view.y * 0.9)))


func scrolls_on_desktop() -> bool:
	return true


## The summary's lines, top to bottom (for tests).
func line_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in _lines.get_children():
		if child is Label and not child.is_queued_for_deletion():
			out.append((child as Label).text)
	return out


func status_text() -> String:
	return _status.text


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
	_status.text = status_line(summary)
	clear_children(_lines)
	_line("Stages cleared: %s  (from stage %d, now stage %d)" % [UiFormat.short_text(summary["stages_cleared"]), summary["start_stage"], summary["end_stage"]], Palette.color(Palette.TEXT), int(summary["stages_cleared"]))
	_line("Enemies defeated: %s" % UiFormat.short_text(summary["kills"]), Palette.color(Palette.TEXT), int(summary["kills"]))
	_line("Gold earned: %s" % UiFormat.short_text(summary["gold"]), Palette.color(Palette.AMBER), int(summary["gold"]))
	_line("Gear found: %s%s" % [UiFormat.short_text(summary["drops"]), _tier_text(summary["drops_by_tier"])], Palette.color(Palette.TEXT), int(summary["drops"]))
	_line("Level-ups: %s" % UiFormat.short_text(summary["level_ups"]), Palette.color(Palette.TEXT), int(summary["level_ups"]))
	_line("Wipes: %s" % UiFormat.short_text(summary["wipes"]), Palette.color(Palette.TEXT), int(summary["wipes"]))
	if int(summary.get("unlocks", 0)) > 0:
		_line("New environments: %d" % int(summary["unlocks"]), Palette.color(Palette.CYAN))
	var head := Label.new()
	head.theme_type_variation = &"CapsLabel"
	head.text = NOTABLE_TEXT
	head.add_theme_color_override(&"font_color", Palette.color(Palette.TEXT_2))
	_lines.add_child(head)
	var notable := notable_lines(summary)
	for entry: Array in notable:
		_line(str(entry[0]), Palette.color(entry[1] as StringName), int(entry[2]))
	if notable.is_empty():
		_line(QUIET_TEXT, Palette.color(Palette.TEXT_2))


## "Away for 2h 05m..." or, when more time passed than the cap allows, how long the player was
## away, what the cap is, and how much was counted.
static func status_line(summary: Dictionary) -> String:
	var played := int(summary.get("seconds", 0))
	var away := int(summary.get("away_seconds", played))
	if bool(summary.get("capped", false)):
		return CAPPED_TEXT % [_duration(away), _duration(int(summary.get("cap_seconds", played))), _duration(played)]
	return AWAY_TEXT % _duration(away)


## What happened that matters, one [text, color token, figure] entry per line.
static func notable_lines(summary: Dictionary) -> Array[Array]:
	var out: Array[Array] = []
	var bosses := int(summary.get("boss_wins", 0))
	if bosses > 0:
		out.append([BOSSES_TEXT % [UiFormat.short_text(bosses), _stage_text(summary.get("boss_stages", []), int(summary.get("boss_stage_count", bosses)))], Palette.CYAN, bosses])
	if int(summary.get("super_wins", 0)) > 0:
		out.append([SUPER_TEXT % UiFormat.short_text(int(summary["super_wins"])), Palette.CYAN, int(summary["super_wins"])])
	if int(summary.get("mythic_wins", 0)) > 0:
		out.append([MYTHIC_TEXT % UiFormat.short_text(int(summary["mythic_wins"])), Palette.CYAN, int(summary["mythic_wins"])])
	var artifacts := int(summary.get("artifacts", 0))
	if artifacts > 0:
		out.append([ARTIFACTS_TEXT % [UiFormat.short_text(artifacts), _find_text(summary.get("artifact_finds", []), artifacts)], Palette.MAGENTA, artifacts])
	if int(summary.get("equips", 0)) > 0:
		out.append([EQUIPS_TEXT % UiFormat.short_text(int(summary["equips"])), Palette.TEXT, int(summary["equips"])])
	var sold := int(summary.get("sold", 0))
	if sold > 0:
		out.append([SOLD_TEXT % [UiFormat.short_text(sold), "" if sold == 1 else "s", UiFormat.short_text(int(summary.get("sold_gold", 0)))], Palette.AMBER, int(summary.get("sold_gold", 0))])
	var discarded := int(summary.get("discarded", 0))
	if discarded > 0:
		out.append([DISCARDED_TEXT % [UiFormat.short_text(discarded), "" if discarded == 1 else "s"], Palette.AMBER, discarded])
	if bool(summary.get("ascension_ready", false)):
		out.append([ASCEND_TEXT % Data.balance.ascension_min_level, Palette.CYAN, 0])
	var lore := int(summary.get("lore", 0)) # Last: the fights and what they opened come first.
	if lore > 0:
		out.append([LORE_TEXT % [lore, "y" if lore == 1 else "ies"], Palette.AMBER, lore])
	return out


## "  (stages 10, 20, 30)" or, past the listed ones, "  (stages 10, 20, 30 and 4 more)". `total`
## is how many different stages there were: a stage is named once however often its boss fell.
static func _stage_text(stages: Variant, total: int) -> String:
	var parts := PackedStringArray()
	if stages is Array:
		for stage: Variant in stages:
			parts.append(str(int(stage)))
	if parts.is_empty():
		return ""
	var more := total - parts.size()
	return "  (stage%s %s%s)" % ["" if parts.size() == 1 and more <= 0 else "s", ", ".join(parts), " and %d more" % more if more > 0 else ""]


## ": Glowing Arc Blade (Aegis), ..." for the artifacts kept by name.
static func _find_text(finds: Variant, total: int) -> String:
	var parts := PackedStringArray()
	if finds is Array:
		for find: Variant in finds:
			if not find is Dictionary:
				continue
			var gear := Data.catalog.find_gear(StringName(str((find as Dictionary).get("def", ""))))
			var effect := Data.catalog.find_artifact_effect(StringName(str((find as Dictionary).get("effect", ""))))
			var name := gear.display_name if gear != null else "a piece"
			parts.append("%s (%s)" % [name, effect.display_name] if effect != null else name)
	if parts.is_empty():
		return ""
	var more := total - parts.size()
	return ": %s%s" % [", ".join(parts), " and %d more" % more if more > 0 else ""]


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
	var days := hours / HOURS_PER_DAY
	if days > 0:
		return "%dd %dh" % [days, hours % HOURS_PER_DAY]
	if hours > 0:
		return "%dh %02dm" % [hours, minutes % MINUTES_PER_HOUR]
	return "%dm" % maxi(1, minutes)
