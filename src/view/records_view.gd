extends OverlayPanel
## Records: lifetime numbers (GameState.records, kept through ascension) and this run's, then
## the local achievements (Achievements): each with its title, what earns it, and EARNED or
## LOCKED in words (with the count so far for the counted ones). Reads state only.

const FRAME: Vector2 = Vector2(1180, 900)
const HEIGHT_SHARE: float = 0.92
const ACHIEVEMENTS_TEXT: String = "ACHIEVEMENTS  %d / %d"
const EARNED_TEXT: String = "EARNED"
const SEASONS_TEXT: String = "SEASONS"
const SEASONS_TIP: String = "The season board: your best score for each of the last weeks, kept on this device."
const TROPHIES_TEXT: String = "TROPHIES"
const TROPHIES_TIP: String = "The trophy shelf: every boss you have beaten, on a pedestal. Opens with the Gauntlet's first milestone."
const MYTHICS_TEXT: String = "MYTHICS"
const LORE_TEXT: String = "LORE"
const LORE_NEW_TEXT: String = "LORE  ·  %d NEW"
const LORE_TIP: String = "The lore log: what the squad has learned about the rift, the wardens and the mythics."
const MYTHICS_TIP: String = "The Mythic Codex: every mythic boss you have met, its relics, and their awakening."
const LOCKED_TEXT: String = "LOCKED"
const LOCKED_PROGRESS_TEXT: String = "LOCKED  %s"
const ACHIEVEMENT_COLUMNS: int = 2
const ACHIEVEMENT_LIST_MIN: float = 150.0
const SECONDS_PER_MINUTE: int = 60
const MINUTES_PER_HOUR: int = 60
const COLUMNS: int = 3
const NARROW_COLUMNS: int = 2
const TILE_SIZE: Vector2 = Vector2(340, 104)
const CAPTIONS: Array[String] = ["TIME IN THE RIFT", "DEEPEST STAGE", "THIS RUN", "ENEMIES DEFEATED",
	"BOSSES DEFEATED", "VICTORIES / WIPES", "GOLD EARNED", "GEAR FOUND", "SKILLS USED", "ASCENSIONS",
	"RIFT SHARDS", "ROSTER"]
## A value keeps a fixed number of lines in its tile (one; two for the two-part values on a
## narrow layout): a long one steps its font down from VALUE_SIZE to VALUE_MIN_SIZE (never
## under the layout's font floor), then trims, so a tile never grows and the grid never moves.
## Each tile's tooltip has the full figures.
const VALUE_SIZE: int = 30
const VALUE_MIN_SIZE: int = 20
const TWO_PART_VALUES: Array[String] = ["THIS RUN", "VICTORIES / WIPES", "GEAR FOUND"]
const NARROW_LINES: int = 2
const LINES_META: StringName = &"two_part"
const TIP_TEXT: String = "%s: %s"
const NBSP: String = " " ## Keeps "stage 40" and "(3 artifacts)" on one line when a value wraps.

var _grid: GridContainer
var _values: Dictionary[String, Label] = {}
var _tiles: Array[Control] = []
var _tile_for: Dictionary[String, Control] = {}
var _achievements_head: Label
var _trophies_button: Button
var _trophy_shelf: TrophyShelf
var _seasons_button: Button
var _season_board: SeasonBoard
var _mythics_button: Button
var _links: GridContainer ## TROPHIES, SEASONS, MYTHICS, LORE: in the header, or two rows of their own on a narrow screen.
var _mythic_codex: MythicCodex
var _lore_button: Button
var _lore_view: LoreView
var _achievements: GridContainer
var _achievement_scroll: ScrollContainer
var _achievement_rows: Dictionary[StringName, PanelContainer] = {}


func title() -> String:
	return "RECORDS"


func frame_size() -> Vector2:
	var view := Layout.viewport_size() if is_inside_tree() else Vector2(1920, 1080)
	return Vector2(FRAME.x, minf(FRAME.y, floorf(view.y * HEIGHT_SHARE)))


func achievements_caption() -> String:
	return _achievements_head.text


## An achievement's row as words: its title, what earns it, and EARNED or LOCKED (for tests).
func achievement_text(id: StringName) -> String:
	var out := PackedStringArray()
	if _achievement_rows.has(id):
		for label: Node in _achievement_rows[id].find_children("*", "Label", true, false):
			out.append((label as Label).text)
	return "\n".join(out)


func achievement_row(id: StringName) -> Control:
	return _achievement_rows.get(id)


func build() -> void:
	_trophies_button = Button.new()
	_trophies_button.name = "Trophies"
	_trophies_button.text = TROPHIES_TEXT
	_trophies_button.tooltip_text = TROPHIES_TIP
	_trophies_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_trophies_button.pressed.connect(_open_trophies)
	_links = GridContainer.new()
	_links.name = "Links"
	_links.columns = 4
	_links.add_theme_constant_override(&"h_separation", 8)
	_links.add_theme_constant_override(&"v_separation", 8)
	header().add_child(_links)
	header().move_child(_links, close_button().get_index())
	_links.add_child(_trophies_button)
	_seasons_button = Button.new()
	_seasons_button.name = "Seasons"
	_seasons_button.text = SEASONS_TEXT
	_seasons_button.tooltip_text = SEASONS_TIP
	_seasons_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_seasons_button.pressed.connect(_open_seasons)
	_links.add_child(_seasons_button)
	_mythics_button = Button.new()
	_mythics_button.name = "Mythics"
	_mythics_button.text = MYTHICS_TEXT
	_mythics_button.tooltip_text = MYTHICS_TIP
	_mythics_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mythics_button.pressed.connect(_open_mythics)
	_links.add_child(_mythics_button)
	_lore_button = Button.new()
	_lore_button.name = "Lore"
	_lore_button.text = LORE_TEXT
	_lore_button.tooltip_text = LORE_TIP
	_lore_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_lore_button.pressed.connect(_open_lore)
	_links.add_child(_lore_button)
	Events.state_changed.connect(_refresh_lore_button)
	closed.connect(_close_trophies)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override(&"h_separation", 16)
	_grid.add_theme_constant_override(&"v_separation", 16)
	body.add_child(_grid)
	for key: String in CAPTIONS:
		_grid.add_child(_tile(key))
	_achievements_head = Label.new()
	_achievements_head.name = "AchievementsHead"
	_achievements_head.theme_type_variation = &"SubHeader"
	body.add_child(_achievements_head)
	# Their own list: it scrolls inside the frame on desktop; on the mobile layout it grows and
	# the page scrolls instead.
	_achievement_scroll = list_scroll()
	_achievement_scroll.name = "AchievementScroll"
	_achievement_scroll.custom_minimum_size = Vector2(0, ACHIEVEMENT_LIST_MIN)
	body.add_child(_achievement_scroll)
	_achievements = GridContainer.new()
	_achievements.name = "Achievements"
	_achievements.columns = ACHIEVEMENT_COLUMNS
	_achievements.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_achievements.add_theme_constant_override(&"h_separation", 16)
	_achievements.add_theme_constant_override(&"v_separation", 10)
	_achievement_scroll.add_child(_achievements)
	for def: AchievementDef in Data.catalog.achievements:
		var row := _achievement_tile(def)
		_achievements.add_child(row)
		_achievement_rows[def.id] = row


func _open_trophies() -> void:
	Audio.play_sfx(&"click")
	trophy_shelf().open()


func _close_trophies() -> void:
	if _trophy_shelf != null and _trophy_shelf.visible:
		_trophy_shelf.close()
	if _season_board != null and _season_board.visible:
		_season_board.close()
	if _mythic_codex != null and _mythic_codex.visible:
		_mythic_codex.close()
	if _lore_view != null and _lore_view.visible:
		_lore_view.close()


## LORE, with how many entries are unread.
func _refresh_lore_button() -> void:
	var unread := Game.main_state().lore_unread.size() if Game.main_state() != null else 0
	_lore_button.text = LORE_NEW_TEXT % unread if unread > 0 else LORE_TEXT


func _open_lore() -> void:
	Audio.play_sfx(&"click")
	lore_view().open()


## The lore log (made on first use, beside this panel in Overlays).
func lore_view() -> LoreView:
	if _lore_view == null:
		_lore_view = LoreView.new()
		_lore_view.name = "LoreView"
		get_parent().add_child(_lore_view)
	return _lore_view


func lore_button() -> Button:
	return _lore_button


func _open_mythics() -> void:
	Audio.play_sfx(&"click")
	mythic_codex().open()


## The Mythic Codex (made on first use, beside this panel in Overlays).
func mythic_codex() -> MythicCodex:
	if _mythic_codex == null:
		_mythic_codex = MythicCodex.new()
		_mythic_codex.name = "MythicCodex"
		get_parent().add_child(_mythic_codex)
	return _mythic_codex


func mythics_button() -> Button:
	return _mythics_button


func _open_seasons() -> void:
	Audio.play_sfx(&"click")
	Game.sync_season()
	season_board().open()


## The season board (made on first use, beside this panel in Overlays).
func season_board() -> SeasonBoard:
	if _season_board == null:
		_season_board = SeasonBoard.new()
		_season_board.name = "SeasonBoard"
		get_parent().add_child(_season_board)
	return _season_board


func seasons_button() -> Button:
	return _seasons_button


## The trophy shelf (made on first use, beside this panel in Overlays).
func trophy_shelf() -> TrophyShelf:
	if _trophy_shelf == null:
		_trophy_shelf = TrophyShelf.new()
		_trophy_shelf.name = "TrophyShelf"
		get_parent().add_child(_trophy_shelf)
	return _trophy_shelf


func trophies_button() -> Button:
	return _trophies_button


## The mobile layout lets the tiles share the width (two a row on a phone held upright).
func apply_layout() -> void:
	var mobile := Layout.mobile
	# Three buttons leave the title no room on a phone held upright: there they get their own row.
	var home: Node = body if Layout.narrow() else header()
	if _links.get_parent() != home:
		_links.get_parent().remove_child(_links)
		home.add_child(_links)
		home.move_child(_links, 0 if home == body else close_button().get_index())
	_links.columns = 2 if Layout.narrow() else 4
	_refresh_lore_button()
	for link: Button in [_trophies_button, _seasons_button, _mythics_button, _lore_button]:
		link.size_flags_horizontal = Control.SIZE_EXPAND_FILL if Layout.narrow() else Control.SIZE_FILL
	_grid.columns = NARROW_COLUMNS if Layout.narrow() else COLUMNS
	_achievements.columns = 1 if Layout.narrow() else ACHIEVEMENT_COLUMNS
	_achievement_scroll.custom_minimum_size = Vector2(0, 0.0 if mobile else ACHIEVEMENT_LIST_MIN)
	_achievement_scroll.size_flags_vertical = Control.SIZE_FILL if mobile else Control.SIZE_EXPAND_FILL
	# EARNED, LOCKED, or LOCKED with a count: the column is as wide as its widest, so earning
	# one never moves its row.
	for id: StringName in _achievement_rows:
		var def := Data.catalog.find_achievement(id)
		var status := _achievement_rows[id].get_node("Row/Status") as Label
		var font := status.get_theme_font(&"font")
		var px := status.get_theme_font_size(&"font_size")
		var widest := 0.0
		for text: String in [EARNED_TEXT, LOCKED_TEXT, LOCKED_PROGRESS_TEXT % ("%d / %d" % [def.amount, def.amount])]:
			widest = maxf(widest, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		status.custom_minimum_size.x = ceilf(widest) + 2.0
	for tile: Control in _tiles:
		tile.custom_minimum_size = Vector2(0.0 if mobile else TILE_SIZE.x, TILE_SIZE.y)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL if mobile else Control.SIZE_FILL
	for value: Label in _values.values():
		_fit_value(value)


func refresh() -> void:
	if Game.state == null:
		return
	_refresh_lore_button()
	var rows := _rows(false)
	var full := _rows(true)
	for key: String in rows:
		_values[key].text = rows[key]
		_tile_for[key].tooltip_text = TIP_TEXT % [key.capitalize(), full[key]]
		_fit_value(_values[key])
	var state := Game.state
	var defs := Data.catalog.achievements
	_achievements_head.text = ACHIEVEMENTS_TEXT % [Achievements.earned_count(state, Data.catalog), defs.size()]
	for def: AchievementDef in defs:
		var earned := Achievements.is_earned(state, def.id)
		var row := _achievement_rows[def.id]
		var status := row.get_node("Row/Status") as Label
		var progress := Achievements.progress_text(state, def, Data.balance)
		status.text = EARNED_TEXT if earned else (LOCKED_PROGRESS_TEXT % progress if not progress.is_empty() else LOCKED_TEXT)
		status.add_theme_color_override(&"font_color", Palette.color(Palette.CYAN if earned else Palette.TEXT_2))
		(row.get_node("Row/Words/Title") as Label).add_theme_color_override(&"font_color", Palette.color(Palette.TEXT if earned else Palette.TEXT_2))
		row.tooltip_text = "%s: %s %s." % [def.title, def.description, "Earned" if earned else "Not earned yet"]


## One achievement: its title and what earns it, and beside them EARNED or LOCKED.
func _achievement_tile(def: AchievementDef) -> PanelContainer:
	var box := PanelContainer.new()
	box.name = "Achievement_%s" % def.id
	box.theme_type_variation = &"CardPanel" # The record tiles' own frame.
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	var row := HBoxContainer.new()
	row.name = "Row"
	row.add_theme_constant_override(&"separation", 14)
	box.add_child(row)
	var words := VBoxContainer.new()
	words.name = "Words"
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override(&"separation", 0)
	row.add_child(words)
	var title_label := Label.new()
	title_label.name = "Title"
	title_label.theme_type_variation = &"NameLabel"
	title_label.text = def.title
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(title_label)
	var what := Label.new()
	what.theme_type_variation = &"Small"
	what.text = def.description
	what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(what)
	var status := Label.new()
	status.name = "Status"
	status.theme_type_variation = &"CapsLabel"
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(status)
	return box


## Each record as shown: short numbers (UiFormat.short_text), or `full` figures for tooltips.
func _rows(full: bool) -> Dictionary[String, String]:
	var state := Game.state
	var r := state.records
	var seconds: int = r.get(Records.TICKS, 0) / Data.balance.ticks_per_second
	var minutes := seconds / SECONDS_PER_MINUTE
	return {
		"TIME IN THE RIFT": "%sh %02dm" % [_number(minutes / MINUTES_PER_HOUR, full), minutes % MINUTES_PER_HOUR],
		"DEEPEST STAGE": _number(state.best_stage, full),
		"THIS RUN": "stage%s%s  (from%s%s)" % [NBSP, _number(state.run_best_stage, full), NBSP, _number(state.run_start_stage, full)],
		"ENEMIES DEFEATED": _number(r.get(Records.KILLS, 0), full),
		"BOSSES DEFEATED": _number(r.get(Records.BOSSES, 0), full),
		"VICTORIES / WIPES": "%s / %s" % [_number(r.get(Records.VICTORIES, 0), full), _number(r.get(Records.WIPES, 0), full)],
		"GOLD EARNED": _number(r.get(Records.GOLD, 0), full),
		"GEAR FOUND": "%s  (%s%sartifacts)" % [_number(r.get(Records.DROPS, 0), full), _number(r.get(Records.ARTIFACTS, 0), full), NBSP],
		"SKILLS USED": _number(r.get(Records.SKILLS, 0), full),
		"ASCENSIONS": _number(state.lifetime_ascensions(), full),
		"RIFT SHARDS": _number(state.shards, full),
		"ROSTER": "%d / %d" % [state.roster.size(), Data.balance.roster_max],
	}


static func _number(value: int, full: bool) -> String:
	return UiFormat.int_text(value) if full else UiFormat.short_text(value)


## Keeps a value on one line inside its tile (see VALUE_SIZE).
func _fit_value(label: Label) -> void:
	var lines := NARROW_LINES if Layout.narrow() and label.has_meta(LINES_META) else 1
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if lines > 1 else TextServer.AUTOWRAP_OFF
	label.max_lines_visible = lines
	var room := label.size.x - label.get_theme_constant(&"outline_size")
	if room <= 0.0:
		return
	var font := label.get_theme_font(&"font")
	var floor_px := Layout.font(VALUE_MIN_SIZE)
	var px := Layout.font(VALUE_SIZE)
	# The lines keep their full-size height, so a smaller font never shortens the tile.
	label.custom_minimum_size.y = ceilf(font.get_height(px) * lines + label.get_theme_constant(&"line_spacing") * (lines - 1))
	while px > floor_px and not _fits(font, label.text, room, px, lines):
		px -= 1
	if label.get_theme_font_size(&"font_size") != px:
		label.add_theme_font_size_override(&"font_size", px)


static func _fits(font: Font, text: String, room: float, px: int, lines: int) -> bool:
	if lines == 1:
		return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= room
	var size := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, room, px)
	return size.x <= room and size.y <= font.get_height(px) * lines + 0.5


func _tile(key: String) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = &"CardPanel"
	card.custom_minimum_size = TILE_SIZE
	var column := VBoxContainer.new()
	card.add_child(column)
	var caption := wrapped(Label.new())
	caption.theme_type_variation = &"SubHeader"
	caption.text = key
	column.add_child(caption)
	var value := Label.new()
	value.theme_type_variation = &"StageLabel"
	value.add_theme_font_size_override(&"font_size", VALUE_SIZE)
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.resized.connect(_fit_value.bind(value))
	if TWO_PART_VALUES.has(key):
		value.set_meta(LINES_META, true)
	column.add_child(value)
	_values[key] = value
	_tiles.append(card)
	_tile_for[key] = card
	return card

