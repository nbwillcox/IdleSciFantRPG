class_name MythicVictory
extends Control
## The mythic victory screen. When a mythic boss's fall ends, this takes the whole field
## instead of the boss victory card: the field dims, light rays turn behind the relic it
## dropped, fireworks burst and confetti falls while the fanfare plays, and the card names
## the fallen mythic, the relic (with its power) and the Rift Shards it paid. It never blocks
## input and fades by itself; BattleView holds the next battle until it has (duration()).
## Reduce motion keeps the card and the rays still and skips the confetti and the fireworks.

const TAG_TEXT: String = "MYTHIC SLAIN  //  ONE OF %s"
const COUNT_WORDS: PackedStringArray = ["NONE", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN"]
const TITLE_TEXT: String = "%s FALLS"
const RELIC_TAG_TEXT: String = "MYTHIC RELIC  //  %s  //  PERMANENT"
const POWER_TEXT: String = "Power: %s"
const SET_DONE_TEXT: String = "Its relics are all yours. It will remember."
const SHARDS_TEXT: String = "+%d RIFT SHARDS"
const IN_S: float = 0.6
const HOLD_S: float = 7.0
const OUT_S: float = 0.8
const DIM_ALPHA: float = 0.74
const ICON_PX: float = 168.0
const CARD_WIDTH: float = 1180.0
const TOP_CLEAR: float = 96.0 ## The card stays below the battle's top bar.
const TITLE_FONT_SIZE: int = 88
const TITLE_FONT_MIN: int = 34
const TITLE_GROW: float = 1.35 ## The title slams down from this scale.
const RELIC_DELAY_S: float = 0.9 ## The relic is revealed this long after the title.
const RAY_COUNT: int = 14
const RAY_TURN_PER_S: float = 0.25
const RAY_LENGTH: float = 620.0
const RAY_ALPHA: float = 0.16
const FIREWORK_EVERY_S: float = 0.42
const FIREWORKS_UNTIL_S: float = 5.2
const FIREWORK_SPARKS: int = 48
const FIREWORK_SPEED: float = 380.0
const SPARK_LIFE_S: float = 1.3
const GRAVITY: float = 260.0
const CONFETTI_COUNT: int = 140
const CONFETTI_FALL: Vector2 = Vector2(30.0, 170.0)
const MAX_SOUNDS: int = 6 ## Firework pops with a sound (the rest are silent).
const COLORS: Array[StringName] = [Palette.MAGENTA, Palette.AMBER, Palette.CYAN, Palette.LIME]

signal cue(sfx_name: StringName)

var _dim: ColorRect
var _box: VBoxContainer
var _tag: Label
var _title: Label
var _subtitle: Label
var _icon: ItemIcon
var _relic_tag: Label
var _relic_name: Label
var _power: Label
var _power_text: Label
var _shards: Label
var _tween: Tween
var _time: float = 0.0
var _still: bool = false
var _next_firework: float = 0.0
var _sounds: int = 0
var _sparks: Array[Dictionary] = [] ## {pos, vel, color, life}
var _confetti: Array[Dictionary] = [] ## {pos, vel, color, spin, angle, size}
var _rng := RandomNumberGenerator.new()
var _relic_shown: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(false)
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.0, 0.05, DIM_ALPHA)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	_box = VBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override(&"separation", 8)
	add_child(_box)
	_tag = _label(&"BossLabel")
	_tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_title = _label(&"TitleLabel")
	_subtitle = _label(&"SubHeader")
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 18.0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(gap)
	_icon = ItemIcon.new(ICON_PX)
	_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_icon)
	_relic_tag = _label(&"BossLabel")
	_relic_tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_relic_name = _label(&"TitleLabel")
	_relic_name.add_theme_font_size_override(&"font_size", 40)
	_power = _label(&"SubHeader")
	_power_text = _label(&"SubHeader")
	_power_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shards = _label(&"BossLabel")
	_shards.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_chip(_tag, Palette.color(Palette.MAGENTA))
	_chip(_shards, Palette.color(Palette.CYAN))
	resized.connect(_layout)


## How long the screen stays up, in real seconds (BattleView holds the next battle for it).
static func duration() -> float:
	return IN_S + HOLD_S + OUT_S


func is_showing() -> bool:
	return visible


func relic_shown() -> bool:
	return _relic_shown


func title_text() -> String:
	return _title.text


func relic_text() -> String:
	return _relic_name.text if _relic_shown else ""


func active_sparks() -> int:
	return _sparks.size()


func active_confetti() -> int:
	return _confetti.size()


## Shows the screen for `mythic`, with the relic it dropped (null when the player had the whole
## set) and the Rift Shards it paid.
func show_mythic(mythic: MythicDef, relic: GearItem, shards: int) -> void:
	_still = Settings.get_bool(Settings.REDUCE_MOTION)
	_tag.text = TAG_TEXT % count_word(Data.catalog.mythic_roster.mythics.size())
	_title.text = TITLE_TEXT % mythic.enemy.display_name.to_upper()
	_subtitle.text = mythic.title
	_shards.text = SHARDS_TEXT % shards
	_shards.visible = shards > 0
	set_relic(relic)
	_rng.seed = hash(mythic.id)
	_time = 0.0
	_next_firework = 0.15
	_sounds = 0
	_sparks.clear()
	_confetti.clear()
	if not _still:
		for _i: int in CONFETTI_COUNT:
			_confetti.append(_new_confetti(true))
	visible = true
	modulate.a = 0.0
	_layout()
	if _tween != null:
		_tween.kill()
	_title.pivot_offset = _title.size * 0.5
	_title.scale = Vector2.ONE * (1.0 if _still else TITLE_GROW)
	for part: Control in _relic_parts():
		part.modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, IN_S)
	if not _still:
		_tween.parallel().tween_property(_title, "scale", Vector2.ONE, IN_S).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	_tween.tween_callback(func() -> void: cue.emit(&"boss_explode"))
	_tween.tween_interval(RELIC_DELAY_S - IN_S * 0.5)
	_tween.tween_callback(func() -> void: cue.emit(&"artifact"))
	for part: Control in _relic_parts():
		_tween.parallel().tween_property(part, "modulate:a", 1.0, 0.5)
	_tween.tween_interval(HOLD_S - RELIC_DELAY_S)
	_tween.tween_property(self, "modulate:a", 0.0, OUT_S)
	_tween.tween_callback(dismiss)
	set_process(true)


## Fills in (or replaces) the relic part: its icon, name, slot and power. null shows that
## the set was already complete.
func set_relic(relic: GearItem) -> void:
	_relic_shown = relic != null
	_icon.visible = _relic_shown
	_power.visible = _relic_shown
	_power_text.visible = _relic_shown
	if relic == null:
		_relic_tag.text = "SET COMPLETE"
		_relic_name.text = SET_DONE_TEXT
		_relic_name.remove_theme_color_override(&"font_color")
		_chip(_relic_tag, Palette.color(Palette.AMBER))
		_layout()
		return
	var def := MythicRules.find_relic(Data.catalog, relic.def_id)
	var color := GearText.rarity_color(relic.tier, Data.catalog)
	_icon.show_item(relic, Data.catalog)
	_relic_tag.text = RELIC_TAG_TEXT % _slot_name(relic.slot)
	_relic_name.text = def.display_name if def != null else String(relic.def_id)
	_relic_name.add_theme_color_override(&"font_color", color)
	_chip(_relic_tag, color)
	if def != null and def.power != null:
		_power.text = POWER_TEXT % def.power.display_name
		_power_text.text = def.power.description
	_layout()


func dismiss() -> void:
	if _tween != null:
		_tween.kill()
	visible = false
	set_process(false)
	_sparks.clear()
	_confetti.clear()


func _process(delta: float) -> void:
	_time += delta
	if not _still:
		if _time >= _next_firework and _time < FIREWORKS_UNTIL_S:
			_next_firework += FIREWORK_EVERY_S
			_firework()
		for i: int in range(_sparks.size() - 1, -1, -1):
			var s: Dictionary = _sparks[i]
			s.life -= delta
			if s.life <= 0.0:
				_sparks.remove_at(i)
				continue
			s.vel += Vector2(0.0, GRAVITY) * delta
			s.vel *= 1.0 - 0.9 * delta
			s.pos += s.vel * delta
		for c: Dictionary in _confetti:
			c.pos += c.vel * delta
			c.angle += c.spin * delta
			if c.pos.y > size.y + 20.0:
				var fresh := _new_confetti(false)
				c.merge(fresh, true)
	queue_redraw()


func _draw() -> void:
	var center := _icon_center()
	var turn := 0.0 if _still else _time * RAY_TURN_PER_S
	var gold := Palette.color(Palette.AMBER)
	for i: int in RAY_COUNT:
		var a := turn + TAU * i / RAY_COUNT
		var half := PI / RAY_COUNT * 0.45
		var p1 := center + Vector2.from_angle(a - half) * RAY_LENGTH
		var p2 := center + Vector2.from_angle(a + half) * RAY_LENGTH
		draw_colored_polygon(PackedVector2Array([center, p1, p2]), Color(gold, RAY_ALPHA * (1.0 if i % 2 == 0 else 0.6)))
	draw_circle(center, ICON_PX * 0.75, Color(Palette.color(Palette.MAGENTA), 0.18))
	draw_circle(center, ICON_PX * 0.55, Color(gold, 0.16))
	for s: Dictionary in _sparks:
		var fade := clampf(s.life / SPARK_LIFE_S, 0.0, 1.0)
		var col: Color = s.color
		draw_circle(s.pos, 7.0 + 6.0 * fade, Color(col, 0.18 * fade))
		draw_circle(s.pos, 2.5 + 3.5 * fade, Color(col.lightened(0.3), fade))
		draw_line(s.pos, s.pos - s.vel * 0.06, Color(col, fade * 0.7), 3.0)
	for c: Dictionary in _confetti:
		var col: Color = c.color
		var xf := Transform2D(c.angle, c.pos)
		draw_set_transform_matrix(xf)
		draw_rect(Rect2(-c.size * 0.5, c.size), col)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _firework() -> void:
	var at := Vector2(_rng.randf_range(0.1, 0.9) * size.x, _rng.randf_range(0.08, 0.5) * size.y)
	var color := Palette.color(COLORS[_rng.randi_range(0, COLORS.size() - 1)])
	for i: int in FIREWORK_SPARKS:
		var a := TAU * i / FIREWORK_SPARKS + _rng.randf_range(-0.08, 0.08)
		var speed := FIREWORK_SPEED * _rng.randf_range(0.55, 1.0)
		_sparks.append({"pos": at, "vel": Vector2.from_angle(a) * speed, "color": color.lightened(_rng.randf_range(0.0, 0.4)), "life": SPARK_LIFE_S * _rng.randf_range(0.7, 1.0)})
	if _sounds < MAX_SOUNDS:
		_sounds += 1
		cue.emit(&"boss_burst")


func _new_confetti(anywhere: bool) -> Dictionary:
	var w := maxf(size.x, 1.0)
	var h := maxf(size.y, 1.0)
	return {
		"pos": Vector2(_rng.randf() * w, _rng.randf() * h * 0.9 - h * 0.3 if anywhere else -20.0),
		"vel": Vector2(_rng.randf_range(-CONFETTI_FALL.x, CONFETTI_FALL.x), CONFETTI_FALL.y * _rng.randf_range(0.6, 1.3)),
		"color": Palette.color(COLORS[_rng.randi_range(0, COLORS.size() - 1)]),
		"spin": _rng.randf_range(-6.0, 6.0),
		"angle": _rng.randf() * TAU,
		"size": Vector2(_rng.randf_range(6.0, 11.0), _rng.randf_range(3.0, 6.0)),
	}


func _relic_parts() -> Array[Control]:
	return [_icon, _relic_tag, _relic_name, _power, _power_text, _shards]


func _icon_center() -> Vector2:
	if _icon.visible:
		return _box.position + _icon.position + _icon.size * 0.5
	return size * 0.5


func _layout() -> void:
	if _box == null:
		return
	var width := minf(CARD_WIDTH, size.x - 2.0 * Layout.margin())
	var font := TITLE_FONT_SIZE
	var wide := _title.get_theme_font(&"font").get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_FONT_SIZE).x
	if wide > width:
		font = maxi(TITLE_FONT_MIN, int(floorf(TITLE_FONT_SIZE * width / wide)))
	_title.add_theme_font_size_override(&"font_size", font)
	_title.add_theme_color_override(&"font_color", Palette.color(Palette.AMBER))
	_icon.set_px(ICON_PX if size.y > 700.0 else ICON_PX * 0.7)
	_power_text.custom_minimum_size = Vector2(width * 0.8, 0.0)
	_box.reset_size()
	_box.size = Vector2(width, _box.get_combined_minimum_size().y)
	var top := TOP_CLEAR + Layout.margin()
	_box.position = Vector2((size.x - width) * 0.5, maxf(top, top + (size.y - top - _box.size.y) * 0.4))
	_title.pivot_offset = _title.size * 0.5


func _label(variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(label)
	return label


static func _chip(label: Label, color: Color) -> void:
	label.add_theme_color_override(&"font_color", color)
	var chip := StyleBoxFlat.new()
	chip.bg_color = Color(color, 0.16)
	chip.border_color = Color(color, 0.8)
	chip.set_border_width_all(1)
	chip.set_corner_radius_all(2)
	chip.content_margin_left = 12.0
	chip.content_margin_right = 12.0
	chip.content_margin_top = 2.0
	chip.content_margin_bottom = 2.0
	label.add_theme_stylebox_override(&"normal", chip)


static func _slot_name(slot: int) -> String:
	match slot:
		DefEnums.GearSlot.WEAPON:
			return "WEAPON"
		DefEnums.GearSlot.ARMOR:
			return "ARMOR"
	return "ACCESSORY"


## How many mythics exist, in a word for the banners ("SIX").
static func count_word(count: int) -> String:
	return COUNT_WORDS[count] if count >= 0 and count < COUNT_WORDS.size() else str(count)
