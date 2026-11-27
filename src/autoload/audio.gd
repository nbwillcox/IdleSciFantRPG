extends Node
## Music and sound effects (ARCHITECTURE.md section 11). Music follows the environment's
## family and switches to the boss theme on boss stages, crossfading between two players.
## Effects play from a small voice pool, keyed by sim events. Reads events only.
##
## On the web build the music lives in music.pck, fetched after boot so the first load stays
## small. Until it arrives, music calls only remember the family; the track starts once the
## pack is mounted.

const CATALOG_PATH: String = "res://data/audio.tres"
const MUSIC_BUS: StringName = &"Music"
const SFX_BUS: StringName = &"SFX"
const BOSS_FAMILY: StringName = &"boss"
const MS_PER_SECOND: float = 1000.0
const SILENT_DB: float = -80.0
const MUSIC_PACK_FILE: String = "music.pck"
const MUSIC_PACK_PATH: String = "user://music.pck"

var catalog: AudioCatalog
var current_family: StringName = &""
var current_track: StringName = &""
var music_volume_pct: int = 0
var sfx_volume_pct: int = 0
## Off in headless tests: track choice still runs, but nothing is played.
var playback_enabled: bool = true

var _env_family: StringName = &""
var _music: Array[AudioStreamPlayer] = []
var _active: int = 0
var _fade_s: float = 1.0
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _last_played_ms: Dictionary[StringName, int] = {}
var _pack_request: HTTPRequest


func _ready() -> void:
	catalog = load(CATALOG_PATH) as AudioCatalog
	var b := Data.balance
	_fade_s = b.music_crossfade_ms / MS_PER_SECOND
	music_volume_pct = Settings.get_int(Settings.MUSIC_PCT)
	sfx_volume_pct = Settings.get_int(Settings.SFX_PCT)
	for _i: int in 2:
		var player := AudioStreamPlayer.new()
		player.bus = MUSIC_BUS
		player.volume_db = SILENT_DB
		add_child(player)
		_music.append(player)
	for _i: int in b.sfx_voices:
		var voice := AudioStreamPlayer.new()
		voice.bus = SFX_BUS
		add_child(voice)
		_voices.append(voice)
	_apply_volumes()
	Events.env_changed.connect(_on_env_changed)
	Events.sim_event.connect(_on_sim_event)
	Settings.changed.connect(_on_settings_changed)
	if OS.has_feature("web") and not music_available():
		_fetch_music_pack()


## True when every track's file can be loaded.
func music_available() -> bool:
	for track: MusicTrackDef in catalog.tracks:
		if not track.is_available():
			return false
	return true


func _fetch_music_pack() -> void:
	var url := str(JavaScriptBridge.eval("new URL('%s', window.location.href).href" % MUSIC_PACK_FILE))
	_pack_request = HTTPRequest.new()
	add_child(_pack_request)
	_pack_request.request_completed.connect(_on_music_pack_downloaded)
	if _pack_request.request(url) != OK:
		push_warning("Audio: could not request %s" % url)


func _on_music_pack_downloaded(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_pack_request.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or code >= 400 or body.is_empty():
		push_warning("Audio: music pack download failed (%d, HTTP %d, %d bytes)" % [result, code, body.size()])
		return
	var file := FileAccess.open(MUSIC_PACK_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Audio: cannot write %s (%s)" % [MUSIC_PACK_PATH, error_string(FileAccess.get_open_error())])
		return
	file.store_buffer(body)
	file.close()
	if not ProjectSettings.load_resource_pack(MUSIC_PACK_PATH, false):
		push_warning("Audio: music pack did not mount (%d bytes on disk)" % FileAccess.get_file_as_bytes(MUSIC_PACK_PATH).size())
		return
	if current_family != &"":
		current_track = &""
		play_family(current_family)
	print("Audio: music pack mounted (%d bytes); now playing %s" % [body.size(), current_track if current_track != &"" else "nothing yet"])


func _exit_tree() -> void:
	stop_all()


func set_volumes(music_pct: int, sfx_pct: int) -> void:
	music_volume_pct = clampi(music_pct, 0, IntMath.PERCENT)
	sfx_volume_pct = clampi(sfx_pct, 0, IntMath.PERCENT)
	_apply_volumes()


func _on_settings_changed(key: StringName) -> void:
	if key == Settings.MUSIC_PCT or key == Settings.SFX_PCT:
		set_volumes(Settings.get_int(Settings.MUSIC_PCT), Settings.get_int(Settings.SFX_PCT))


## Stops all music and effects (used on shutdown and by tests).
func stop_all() -> void:
	for player: AudioStreamPlayer in _music + _voices:
		player.stop()
		player.stream = null
	current_family = &""
	current_track = &""


## Plays a sound effect by name unless the same one played within sfx_min_gap_ms.
func play_sfx(sfx_name: StringName) -> void:
	var stream: AudioStream = catalog.sfx.get(sfx_name)
	if stream == null or _voices.is_empty() or not playback_enabled:
		return
	var now := Time.get_ticks_msec()
	if now - _last_played_ms.get(sfx_name, -Data.balance.sfx_min_gap_ms) < Data.balance.sfx_min_gap_ms:
		return
	_last_played_ms[sfx_name] = now
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = stream
	voice.play()


## Starts a track from `family` (a different one than now playing when possible).
func play_family(family: StringName) -> void:
	var tracks := catalog.tracks_for(family)
	if tracks.is_empty():
		return
	current_family = family
	var pick: MusicTrackDef = tracks[0]
	for track: MusicTrackDef in tracks:
		if track.id != current_track:
			pick = track
			break
	_crossfade_to(pick)


func _process(_delta: float) -> void:
	var player := _music[_active]
	if not player.playing or player.stream == null:
		return
	if player.stream.get_length() - player.get_playback_position() <= _fade_s:
		play_family(current_family)


func _crossfade_to(track: MusicTrackDef) -> void:
	if not track.is_available():
		current_track = &""
		return
	current_track = track.id
	if not playback_enabled:
		return
	var stream := track.load_stream()
	var old := _music[_active]
	_active = 1 - _active
	var player := _music[_active]
	player.stream = stream
	player.volume_db = SILENT_DB
	player.play()
	var tween := create_tween().set_parallel(true)
	tween.tween_property(player, "volume_db", 0.0, _fade_s)
	if old.playing:
		tween.tween_property(old, "volume_db", SILENT_DB, _fade_s)
		tween.chain().tween_callback(old.stop)


func _on_env_changed(env_id: StringName, _time_of_day: int, _weather: int) -> void:
	for def: EnvironmentDef in Data.catalog.environments:
		if def.id == env_id:
			_env_family = def.music_family
	if current_family != BOSS_FAMILY and _env_family != current_family:
		play_family(_env_family)


func _on_sim_event(ev: Dictionary) -> void:
	match ev[BattleEvent.KEY_KIND]:
		BattleEvent.BATTLE_START:
			var boss := BattleEvent.has_flag(ev, BattleEvent.FLAG_BOSS)
			if boss:
				play_sfx(&"boss")
				if current_family != BOSS_FAMILY:
					play_family(BOSS_FAMILY)
			elif current_family == BOSS_FAMILY and _env_family != &"":
				play_family(_env_family)
		BattleEvent.HIT:
			play_sfx(&"hit")
		BattleEvent.DODGE:
			play_sfx(&"dodge")
		BattleEvent.SKILL:
			play_sfx(&"skill")
		BattleEvent.HEAL, BattleEvent.SHIELD:
			play_sfx(&"heal")
		BattleEvent.KO:
			play_sfx(&"ko")
		BattleEvent.VICTORY:
			play_sfx(&"victory")
		BattleEvent.WIPE:
			play_sfx(&"wipe")
		BattleEvent.GOLD, BattleEvent.SELL:
			play_sfx(&"gold")
		BattleEvent.LEVEL_UP:
			play_sfx(&"level_up")
		BattleEvent.RECRUIT:
			play_sfx(&"recruit")
		BattleEvent.ASCEND:
			play_sfx(&"ascend")
		BattleEvent.DROP:
			if BattleEvent.has_flag(ev, BattleEvent.FLAG_ARTIFACT):
				play_sfx(&"artifact")
			elif int(ev[BattleEvent.KEY_VALUE]) >= Data.balance.rare_drop_tier:
				play_sfx(&"drop_rare")
			else:
				play_sfx(&"drop")


func _apply_volumes() -> void:
	_set_bus(MUSIC_BUS, music_volume_pct)
	_set_bus(SFX_BUS, sfx_volume_pct)


func _set_bus(bus_name: StringName, pct: int) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, pct <= 0)
	AudioServer.set_bus_volume_db(index, linear_to_db(float(pct) / IntMath.PERCENT) if pct > 0 else SILENT_DB)
