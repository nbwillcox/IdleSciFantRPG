extends OverlayPanel
## Sound settings: music and effects volume (sent to the Audio autoload), plus a guarded
## reset-save button: the first press arms it, a second press within ARM_SECONDS erases the run.

const SMALL_FRAME: Vector2 = Vector2(760, 480)
const SLIDER_STEP: float = 5.0
const ARM_SECONDS: float = 4.0
const RESET_TEXT: String = "RESET SAVE"
const ARMED_TEXT: String = "PRESS AGAIN TO ERASE EVERYTHING"

var _music: HSlider
var _sfx: HSlider
var _reset: Button
var _armed: bool = false
var _arm_serial: int = 0


func title() -> String:
	return "SOUND"


func frame_size() -> Vector2:
	return SMALL_FRAME


func build() -> void:
	_music = _slider_row("Music")
	_sfx = _slider_row("Effects")
	_music.value_changed.connect(_on_changed)
	_sfx.value_changed.connect(_on_changed)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(spacer)
	var note := Label.new()
	note.theme_type_variation = &"Small"
	note.text = "Reset erases your roster, gold, gear, and upgrades and starts over at stage 1."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(note)
	_reset = Button.new()
	_reset.focus_mode = Control.FOCUS_NONE
	_reset.pressed.connect(_on_reset_pressed)
	body.add_child(_reset)
	closed.connect(_disarm)
	_disarm()


func refresh() -> void:
	_music.set_value_no_signal(Audio.music_volume_pct)
	_sfx.set_value_no_signal(Audio.sfx_volume_pct)


func _on_changed(_value: float) -> void:
	Audio.set_volumes(int(_music.value), int(_sfx.value))
	Audio.play_sfx(&"click")


func _on_reset_pressed() -> void:
	Audio.play_sfx(&"click")
	if not _armed:
		_armed = true
		_arm_serial += 1
		_reset.text = ARMED_TEXT
		_reset.add_theme_color_override(&"font_color", Palette.color(Palette.MAGENTA))
		var serial := _arm_serial
		get_tree().create_timer(ARM_SECONDS).timeout.connect(func() -> void:
			if _armed and serial == _arm_serial:
				_disarm())
		return
	_disarm()
	close()
	Game.reset_run()


func _disarm() -> void:
	_armed = false
	_reset.text = RESET_TEXT
	_reset.remove_theme_color_override(&"font_color")


func is_armed() -> bool:
	return _armed


func _slider_row(label_text: String) -> HSlider:
	var row := HBoxContainer.new()
	body.add_child(row)
	var label := Label.new()
	label.theme_type_variation = &"SubHeader"
	label.text = label_text
	label.custom_minimum_size = Vector2(180, 0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = IntMath.PERCENT
	slider.step = SLIDER_STEP
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	row.add_child(slider)
	return slider
