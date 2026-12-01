class_name SeasonBoard
extends OverlayPanel
## The local season board (ARCHITECTURE.md section 21, change 78): this save's best score for
## each of the last weeks that has one, newest first. The Records screen opens it (SEASONS) and
## adds it beside itself in Overlays on first use. Reads only; the scores are SeasonRules'.

const FRAME: Vector2 = Vector2(760, 760)
const HEIGHT_SHARE: float = 0.92
const TITLE_TEXT: String = "SEASON BOARD"
const LOCAL_NOTE: String = "Scores are kept on this device only: this build has no online services, so there is no shared leaderboard."
const EMPTY_TEXT: String = "No season played yet. A week's season run starts in MODES."
const ROW_TEXT: String = "%s"
const SCORE_TEXT: String = "STAGE %d"
const THIS_WEEK: String = "%s  (this week)"
const BADGES_TEXT: String = "SEASON BADGES  %d"
const MONTHS: PackedStringArray = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

var _note: Label
var _badges: Label
var _empty: Label
var _rows: VBoxContainer


func title() -> String:
	return TITLE_TEXT


func frame_size() -> Vector2:
	var view := Layout.viewport_size() if is_inside_tree() else Vector2(1920, 1080)
	return Vector2(minf(FRAME.x, floorf(view.x * HEIGHT_SHARE)), minf(FRAME.y, floorf(view.y * HEIGHT_SHARE)))


func scrolls_on_desktop() -> bool:
	return true


func frame_surface() -> Control:
	var surface := Panel.new()
	surface.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_BG, 1.0),
		RiftStyle.color(Palette.RIFT_TEAL, 0.55), 1, RiftStyle.BEVEL_FRAME))
	return surface


func build() -> void:
	body.add_theme_constant_override(&"separation", 10)
	_note = RiftStyle.para(LOCAL_NOTE, 18, RiftStyle.color(Palette.RIFT_TEXT_2))
	_note.name = "LocalNote"
	body.add_child(_note)
	_badges = RiftStyle.text("", RiftStyle.CAPS, 19, RiftStyle.color(Palette.RIFT_AMBER))
	body.add_child(_badges)
	_empty = RiftStyle.para(EMPTY_TEXT, 19, RiftStyle.color(Palette.RIFT_TEXT))
	body.add_child(_empty)
	_rows = VBoxContainer.new()
	_rows.name = "Rows"
	_rows.add_theme_constant_override(&"separation", 4)
	body.add_child(_rows)


## A week as a date a person reads: "Week of 30 Nov 2026" (its Monday, UTC).
static func week_text(week: int) -> String:
	var date := Time.get_date_dict_from_unix_time(SeasonRules.week_start_unix(week))
	return "Week of %d %s %d" % [int(date["day"]), MONTHS[int(date["month"]) - 1], int(date["year"])]


func content_key() -> String:
	var state := Game.main_state()
	return "" if state == null else "%d:%d:%d" % [state.season_week, state.season_best.hash(), state.season_badges]


func refresh() -> void:
	var state := Game.main_state()
	if state == null or _rows == null:
		return
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var board := SeasonRules.board(state, Data.balance)
	_empty.visible = board.is_empty()
	_badges.visible = state.season_badges > 0
	_badges.text = BADGES_TEXT % state.season_badges
	for entry: Vector2i in board:
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 12)
		var label := week_text(entry.x)
		var when := RiftStyle.text((THIS_WEEK % label) if entry.x == state.season_week else label, RiftStyle.BODY, 18, RiftStyle.color(Palette.RIFT_TEXT))
		when.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		when.clip_text = true
		row.add_child(when)
		row.add_child(RiftStyle.text(SCORE_TEXT % entry.y, RiftStyle.CAPS, 18, RiftStyle.color(Palette.RIFT_TEAL)))
		_rows.add_child(row)
	RiftStyle.refit(self)


func apply_layout() -> void:
	title_label().add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_TEXT))
	RiftStyle.refit(self)


func row_count() -> int:
	return _rows.get_child_count()


func note_text() -> String:
	return _note.text
