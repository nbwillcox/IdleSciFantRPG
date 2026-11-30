extends Node
## Player preferences, kept apart from the run save (user://settings.cfg) so the title screen,
## a fresh install, and a reset run all keep them. Views read values here and call set_value();
## `changed` tells Audio, UiTheme, and the window to apply them.

signal changed(key: StringName)

const PATH: String = "user://settings.cfg"
const SECTION: String = "settings"
## Dev-only preview of a scheme (--scheme=VIOLET): applied in memory, never saved.
const SCHEME_ARG: String = "--scheme="

const MUSIC_PCT: StringName = &"music_pct"
const SFX_PCT: StringName = &"sfx_pct"
const SCHEME: StringName = &"scheme"
const GLASS_PCT: StringName = &"glass_pct"
const FULLSCREEN: StringName = &"fullscreen"
## Light shake of the battlefield on heavy hits (boss blows, a boss falling). Off by default; a
## new key, so the old always-on "screen_shake" (which only jiggled the struck sprite) is dropped.
const SCREEN_SHAKE: StringName = &"heavy_hit_shake"
const DAMAGE_NUMBERS: StringName = &"damage_numbers"
const REDUCE_MOTION: StringName = &"reduce_motion"
## Cheaper drawing for weak phones: menus use the plain glass (no blur), and weather and blitz
## streaks are off. Phones start with it on (Layout decides on first launch).
const REDUCE_EFFECTS: StringName = &"reduce_effects"
## Short vibrations on taps and big moments, where the device can vibrate.
const HAPTICS: StringName = &"haptics"
## Keyboard and controller bindings that differ from the defaults (Bindings), as
## {"action/key" or "action/pad": encoded input}.
const BINDINGS: StringName = &"bindings"
## Manual command's turn model: 0 Wait (the fight waits for each command), 1 Active (enemies
## keep acting), 2 Turn-based (nothing moves between turns).
const COMBAT_STYLE: StringName = &"combat_style"
const STYLE_WAIT: int = 0
const STYLE_ACTIVE: int = 1
const STYLE_TURN_BASED: int = 2

## Off in tests: values still change in memory, but nothing is read from or written to disk.
## Off in a dev run too, once the file has been read (apply_dev_args).
var persist: bool = true

var _values: Dictionary[StringName, Variant] = {}
var _had_file: bool = false


func _ready() -> void:
	reset_to_defaults()
	load_file()
	apply_dev_args(OS.get_cmdline_user_args())


## A dev run (DevRun: a launch with any `--` user argument, --save= included) plays with the
## player's settings but never writes the settings file: what it changes (volumes, the scheme,
## key bindings) stays in memory. --scheme=VIOLET previews a scheme the same way.
func apply_dev_args(args: PackedStringArray) -> void:
	if not DevRun.from_args(args).keeps_settings():
		persist = false
	for arg: String in args:
		if arg.begins_with(SCHEME_ARG):
			_values[SCHEME] = StringName(arg.trim_prefix(SCHEME_ARG))


func defaults() -> Dictionary[StringName, Variant]:
	var b := Data.balance
	return {
		MUSIC_PCT: b.music_volume_pct, SFX_PCT: b.sfx_volume_pct, SCHEME: b.default_scheme,
		GLASS_PCT: b.default_glass_pct, FULLSCREEN: false, SCREEN_SHAKE: false,
		DAMAGE_NUMBERS: true, REDUCE_MOTION: false, BINDINGS: {},
		REDUCE_EFFECTS: false, HAPTICS: true, COMBAT_STYLE: STYLE_WAIT,
	}


func get_value(key: StringName) -> Variant:
	return _values.get(key, defaults().get(key))


func get_int(key: StringName) -> int:
	return int(get_value(key))


func get_bool(key: StringName) -> bool:
	return bool(get_value(key))


func set_value(key: StringName, value: Variant) -> void:
	if _values.get(key) == value:
		return
	_values[key] = value
	save_file()
	changed.emit(key)


## True when settings came from an earlier settings file (not first launch).
func had_file() -> bool:
	return _had_file


func reset_to_defaults() -> void:
	_values = defaults()


func load_file() -> void:
	if not persist:
		return
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	_had_file = true
	for key: StringName in defaults():
		if cfg.has_section_key(SECTION, key):
			_values[key] = cfg.get_value(SECTION, key)


func save_file() -> void:
	if not persist:
		return
	var cfg := ConfigFile.new()
	for key: StringName in _values:
		cfg.set_value(SECTION, key, _values[key])
	cfg.save(PATH)
