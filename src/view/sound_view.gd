extends OverlayPanel
## Sound settings: music and effects volume. Sends the values to the Audio autoload.

const SMALL_FRAME: Vector2 = Vector2(760, 360)
const SLIDER_STEP: float = 5.0

var _music: HSlider
var _sfx: HSlider


func title() -> String:
	return "SOUND"


func frame_size() -> Vector2:
	return SMALL_FRAME


func build() -> void:
	_music = _slider_row("Music")
	_sfx = _slider_row("Effects")
	_music.value_changed.connect(_on_changed)
	_sfx.value_changed.connect(_on_changed)


func refresh() -> void:
	_music.set_value_no_signal(Audio.music_volume_pct)
	_sfx.set_value_no_signal(Audio.sfx_volume_pct)


func _on_changed(_value: float) -> void:
	Audio.set_volumes(int(_music.value), int(_sfx.value))
	Audio.play_sfx(&"click")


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
