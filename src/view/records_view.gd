extends OverlayPanel
## Records: lifetime numbers (GameState.records, kept through ascension) and this run's.
## Reads state only.

const FRAME: Vector2 = Vector2(1180, 640)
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


func title() -> String:
	return "RECORDS"


func frame_size() -> Vector2:
	return FRAME


func build() -> void:
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override(&"h_separation", 16)
	_grid.add_theme_constant_override(&"v_separation", 16)
	body.add_child(_grid)
	for key: String in CAPTIONS:
		_grid.add_child(_tile(key))


## The mobile layout lets the tiles share the width (two a row on a phone held upright).
func apply_layout() -> void:
	var mobile := Layout.mobile
	_grid.columns = NARROW_COLUMNS if Layout.narrow() else COLUMNS
	for tile: Control in _tiles:
		tile.custom_minimum_size = Vector2(0.0 if mobile else TILE_SIZE.x, TILE_SIZE.y)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL if mobile else Control.SIZE_FILL
	for value: Label in _values.values():
		_fit_value(value)


func refresh() -> void:
	if Game.state == null:
		return
	var rows := _rows(false)
	var full := _rows(true)
	for key: String in rows:
		_values[key].text = rows[key]
		_tile_for[key].tooltip_text = TIP_TEXT % [key.capitalize(), full[key]]
		_fit_value(_values[key])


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
		"ASCENSIONS": _number(state.ascension.count, full),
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

