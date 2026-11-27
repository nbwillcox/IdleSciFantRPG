class_name BossCard
extends Control
## The boss intro card (ARCHITECTURE.md section 12): when a boss spawns, a banner fades in over
## the upper field with the stage, the boss's name, and its flavor line, framed by magenta
## hairlines, then fades out. It never blocks input and never pauses the fight.

const WARNING_TEXT: String = "WARNING  //  STAGE %d BOSS"
const NAME_FONT_SIZE: int = 72
const TOP_SHARE: float = 0.36 ## Banner top, as a share of the control's height.
const WIDTH: float = 1100.0
const HEIGHT: float = 220.0
const LINE_GAP: int = 6
const RULE_INSET: float = 40.0
const RULE_WIDTH: float = 2.0
const BAND_ALPHA: float = 0.7
const IN_SECONDS: float = 0.25
const OUT_SECONDS: float = 0.45
const SLIDE_PX: float = 60.0

var _box: VBoxContainer
var _warning: Label
var _name: Label
var _flavor: Label
var _tween: Tween
var _hold_seconds: float = 1.6


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_box = VBoxContainer.new()
	_box.add_theme_constant_override(&"separation", LINE_GAP)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_warning = _label(&"BossLabel")
	_warning.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_name = _label(&"TitleLabel")
	_name.add_theme_font_size_override(&"font_size", NAME_FONT_SIZE)
	_flavor = _label(&"SubHeader")
	_flavor.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_flavor.custom_minimum_size = Vector2(WIDTH, 0.0)


func setup(hold_seconds: float) -> void:
	_hold_seconds = hold_seconds


func is_showing() -> bool:
	return visible


func boss_name() -> String:
	return _name.text


## Shows the card for `def` on `stage`, replacing any card still on screen.
func show_boss(def: EnemyDef, stage: int) -> void:
	_warning.text = WARNING_TEXT % stage
	_name.text = def.display_name.to_upper()
	_flavor.text = def.flavor_text
	_flavor.visible = not def.flavor_text.is_empty()
	_layout()
	if _tween != null:
		_tween.kill()
	visible = true
	modulate.a = 0.0
	var still := Settings.get_bool(Settings.REDUCE_MOTION)
	var home := _box.position
	if not still:
		_box.position.x -= SLIDE_PX
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "modulate:a", 1.0, IN_SECONDS)
	if not still:
		_tween.tween_property(_box, "position:x", home.x, IN_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.chain().tween_interval(_hold_seconds)
	_tween.chain().tween_property(self, "modulate:a", 0.0, OUT_SECONDS)
	_tween.chain().tween_callback(hide)


## Hides the card at once (a new battle started).
func dismiss() -> void:
	if _tween != null:
		_tween.kill()
	visible = false


## Centers the text block inside the band (sized to its content, so it never drifts).
func _layout() -> void:
	_box.reset_size()
	_box.size = Vector2(WIDTH, _box.get_combined_minimum_size().y)
	_box.position = Vector2((size.x - WIDTH) * 0.5, size.y * TOP_SHARE + (HEIGHT - _box.size.y) * 0.5)
	queue_redraw()


func _draw() -> void:
	var top := size.y * TOP_SHARE
	var band := Palette.color(Palette.INK)
	band.a = BAND_ALPHA
	draw_rect(Rect2(0.0, top, size.x, HEIGHT), band)
	var rule := Palette.color(Palette.MAGENTA)
	for y: float in [top, top + HEIGHT]:
		draw_line(Vector2(RULE_INSET, y), Vector2(size.x - RULE_INSET, y), rule, RULE_WIDTH)


func _label(variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(label)
	return label
