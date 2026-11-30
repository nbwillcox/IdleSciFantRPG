class_name BlitzCallout
extends Control
## The blitz callouts over the top of the field (ARCHITECTURE.md section 12). A rush opens with
## BLITZ and its goal (RUSH TO THE STAGE 30 BOSS); the goal then stays as a small chip that
## counts the stages to go (AUTO BLITZ while auto blitz is on). The rush closes with BLITZ
## COMPLETE and what it won, or with
## BLITZ BROKEN after a wipe; a rush the player stops just fades. Reads events only and never
## blocks input. Reduce motion drops the slide and the settle.

## A sound to play (the view sends it to Audio).
signal cue(sfx: StringName)

const START_SFX: StringName = &"skill_sweep"
const TITLE_TEXT: String = "BLITZ"
const DONE_TEXT: String = "BLITZ COMPLETE"
const BROKEN_TEXT: String = "BLITZ BROKEN"
const GOAL_TEXT: String = "RUSH TO THE STAGE %d BOSS"
const TO_GO_TEXT: String = "%s  »  STAGE %d BOSS  ·  %d TO GO"
const NARROW_TO_GO_TEXT: String = "STAGE %d BOSS  ·  %d TO GO" ## A phone held upright has no room for the name.
const AUTO_TEXT: String = "AUTO BLITZ" ## The chip's name for a rush while auto blitz is on.
const SUMMARY_TEXT: String = "%d WINS  ·  %d LEVEL-UPS  ·  %d S"
const WIPED_TEXT: String = "WIPED AT STAGE %d"
const TITLE_FONT_SIZE: int = 84
const TITLE_FONT_MIN: int = 34 ## The mobile layout shrinks the title to the screen, never below this.
const TOP_SHARE: float = 0.105 ## The block's top, as a share of the height (under the top bar).
const LINE_GAP: int = 4
const TITLE_HOLD_S: float = 0.8
const END_HOLD_S: float = 1.6
const IN_S: float = 0.2
const OUT_S: float = 0.4
const SLIDE_PX: float = 240.0 ## The opening title rushes in from the right by this much.
const SETTLE_SCALE: float = 1.22 ## The closing title settles from this scale.
const MS_PER_SECOND: int = 1000

var _box: VBoxContainer
var _title: Label
var _chip: Label
var _tween: Tween
var _running: bool = false
var _target: int = 0
var _stage: int = 0
var _started_ms: int = 0
## The block never sits above this y (the mobile layout's top strip is taller than the share).
var min_top: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_box = VBoxContainer.new()
	_box.add_theme_constant_override(&"separation", LINE_GAP)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_title = Label.new()
	_title.theme_type_variation = &"TitleLabel"
	_title.add_theme_font_size_override(&"font_size", TITLE_FONT_SIZE)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_title)
	_chip = Label.new()
	_chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_chip)
	Events.show_event.connect(_on_sim_event)
	Events.blitz_changed.connect(sync)
	resized.connect(_on_resized)


## A callout on screen follows the window (a phone turned mid-rush).
func _on_resized() -> void:
	if visible:
		_layout()


func is_showing() -> bool:
	return visible


## True from a rush's start to its end.
func is_running() -> bool:
	return _running


func title_text() -> String:
	return _title.text if _title.visible else ""


func chip_text() -> String:
	return _chip.text if _chip.visible else ""


func _on_sim_event(ev: Dictionary) -> void:
	match ev[BattleEvent.KEY_KIND]:
		BattleEvent.BATTLE_START:
			_stage = ev[BattleEvent.KEY_VALUE]
			if _running and not _title.visible:
				_show_to_go()
		BattleEvent.BLITZ:
			_start(ev[BattleEvent.KEY_VALUE])
		BattleEvent.BLITZ_END:
			_finish(ev)


## Follows Events.blitz_changed: covers a rush that ended without a blitz_end reaching the view
## (inside catch-up, or with the run) or began before this callout existed.
func sync(active: bool) -> void:
	if active and not _running and Game.loop != null and Game.loop.blitz != null:
		_running = true
		_target = Game.loop.blitz.target
		_stage = Game.state.stage.stage
		_started_ms = Time.get_ticks_msec()
		_title.visible = false
		_show_to_go()
		_appear()
	elif not active and _running:
		_running = false
		_fade_out()


func _start(target: int) -> void:
	_running = true
	_target = target
	if Game.state != null:
		_stage = Game.state.stage.stage
	_started_ms = Time.get_ticks_msec()
	_style(Palette.CYAN, &"RegroupLabel")
	_title.text = TITLE_TEXT
	_title.visible = true
	_chip.text = GOAL_TEXT % target
	_chip.visible = true
	_layout()
	cue.emit(START_SFX)
	_kill_tween()
	visible = true
	modulate.a = 0.0
	_title.scale = Vector2.ONE
	var still := Settings.get_bool(Settings.REDUCE_MOTION)
	var home := _box.position
	if not still:
		_box.position.x += SLIDE_PX
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "modulate:a", 1.0, IN_S)
	if not still:
		_tween.tween_property(_box, "position:x", home.x, IN_S * 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.chain().tween_interval(TITLE_HOLD_S)
	_tween.chain().tween_callback(_settle_to_chip)


## After the opening title: only the goal chip stays, counting the stages to go.
func _settle_to_chip() -> void:
	if not _running:
		return
	_title.visible = false
	_show_to_go()


func _show_to_go() -> void:
	_chip.text = TO_GO_TEXT % [AUTO_TEXT if Game.auto_blitz else TITLE_TEXT, _target, maxi(1, _target - _stage)]
	if Layout.upright():
		_chip.text = NARROW_TO_GO_TEXT % [_target, maxi(1, _target - _stage)]
	_chip.visible = true
	_layout()


func _finish(ev: Dictionary) -> void:
	_running = false
	var summary: Dictionary = ev.get(BattleEvent.KEY_SUMMARY, {})
	match int(ev[BattleEvent.KEY_SRC]):
		Blitz.End.BOSS:
			var seconds := roundi(float(Time.get_ticks_msec() - _started_ms) / MS_PER_SECOND)
			_style(Palette.CYAN, &"RegroupLabel")
			_title.text = DONE_TEXT
			_chip.text = SUMMARY_TEXT % [int(summary.get("stages_cleared", 0)), int(summary.get("level_ups", 0)), seconds]
		Blitz.End.WIPE:
			_style(Palette.MAGENTA, &"BossLabel")
			_title.text = BROKEN_TEXT
			_chip.text = WIPED_TEXT % int(ev[BattleEvent.KEY_DST])
		_:
			_fade_out()
			return
	_title.visible = true
	_chip.visible = true
	_layout()
	_kill_tween()
	visible = true
	modulate.a = 0.0
	var still := Settings.get_bool(Settings.REDUCE_MOTION)
	_title.pivot_offset = Vector2(_box.size.x, _title.get_combined_minimum_size().y) * 0.5
	_title.scale = Vector2.ONE * (1.0 if still else SETTLE_SCALE)
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "modulate:a", 1.0, IN_S)
	if not still:
		_tween.tween_property(_title, "scale", Vector2.ONE, IN_S * 2.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.chain().tween_interval(END_HOLD_S)
	_tween.chain().tween_property(self, "modulate:a", 0.0, OUT_S)
	_tween.chain().tween_callback(hide)


func _appear() -> void:
	_kill_tween()
	visible = true
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, IN_S)


func _fade_out() -> void:
	_kill_tween()
	if not visible:
		return
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, OUT_S)
	_tween.tween_callback(hide)


func _kill_tween() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null


## The title's color and the chip's style: the accent for a rush, magenta when it broke.
func _style(token: StringName, chip_type: StringName) -> void:
	_title.add_theme_color_override(&"font_color", Palette.color(token))
	_chip.theme_type_variation = chip_type


## Centers the block across the top of the field (sized to its content).
func _layout() -> void:
	var title_size := TITLE_FONT_SIZE
	if Layout.mobile:
		var room := size.x - 2.0 * Layout.margin()
		var wide := _title.get_theme_font(&"font").get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_FONT_SIZE).x
		if wide > room:
			title_size = maxi(TITLE_FONT_MIN, int(floorf(TITLE_FONT_SIZE * room / wide)))
	_title.add_theme_font_size_override(&"font_size", title_size)
	_box.reset_size()
	_box.size = _box.get_combined_minimum_size()
	_box.position = Vector2((size.x - _box.size.x) * 0.5, maxf(size.y * TOP_SHARE, min_top))
