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

var _grid: GridContainer
var _values: Dictionary[String, Label] = {}
var _tiles: Array[Control] = []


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


func refresh() -> void:
	if Game.state == null:
		return
	var rows := _rows()
	for key: String in rows:
		_values[key].text = rows[key]


func _rows() -> Dictionary[String, String]:
	var state := Game.state
	var r := state.records
	var seconds: int = r.get(Records.TICKS, 0) / Data.balance.ticks_per_second
	var minutes := seconds / SECONDS_PER_MINUTE
	return {
		"TIME IN THE RIFT": "%dh %02dm" % [minutes / MINUTES_PER_HOUR, minutes % MINUTES_PER_HOUR],
		"DEEPEST STAGE": UiFormat.int_text(state.best_stage),
		"THIS RUN": "stage %d  (from %d)" % [state.run_best_stage, state.run_start_stage],
		"ENEMIES DEFEATED": UiFormat.int_text(r.get(Records.KILLS, 0)),
		"BOSSES DEFEATED": UiFormat.int_text(r.get(Records.BOSSES, 0)),
		"VICTORIES / WIPES": "%s / %s" % [UiFormat.int_text(r.get(Records.VICTORIES, 0)), UiFormat.int_text(r.get(Records.WIPES, 0))],
		"GOLD EARNED": UiFormat.int_text(r.get(Records.GOLD, 0)),
		"GEAR FOUND": "%s  (%d artifacts)" % [UiFormat.int_text(r.get(Records.DROPS, 0)), r.get(Records.ARTIFACTS, 0)],
		"SKILLS USED": UiFormat.int_text(r.get(Records.SKILLS, 0)),
		"ASCENSIONS": str(state.ascension.count),
		"RIFT SHARDS": UiFormat.int_text(state.shards),
		"ROSTER": "%d / %d" % [state.roster.size(), Data.balance.roster_max],
	}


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
	var value := wrapped(Label.new())
	value.theme_type_variation = &"StageLabel"
	value.add_theme_font_size_override(&"font_size", 30)
	column.add_child(value)
	_values[key] = value
	_tiles.append(card)
	return card
