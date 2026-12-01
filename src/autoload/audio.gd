extends Node
## Music and sound effects (ARCHITECTURE.md section 11). Music follows the environment's
## family and switches to the boss theme on boss stages, crossfading between two players.
## Effects play from a small voice pool, keyed by sim events through SfxRouter (attacks sound
## by attacker channel). Effects with variants rotate them with a small pitch and volume
## spread so rapid combat does not repeat. Reads events only.
##
## Voices: an effect takes a voice that has finished; when all are busy it may take over one
## whose effect matters no more than it does (AudioCatalog.sfx_priority), the one nearest its
## end, and is skipped when every voice holds something that matters more. A skill's cue or a
## boss's blast is therefore never cut off by the hits that follow.
##
## When a boss falls the music fades out and stays quiet through the defeat sequence; the
## boss fanfare (play_fanfare) follows, then the environment's music returns. A new battle
## always ends the fanfare and brings the right music back.
##
## On the web build the music lives in music.pck, fetched after boot so the first load stays
## small. Until it arrives, music calls only remember the family; the track starts once the
## pack is mounted.

const CATALOG_PATH: String = "res://data/audio.tres"
const MUSIC_BUS: StringName = &"Music"
const SFX_BUS: StringName = &"SFX"
const BOSS_FAMILY: StringName = &"boss"
const RIFT_FAMILY: StringName = &"rift"
const GAUNTLET_FAMILY: StringName = &"gauntlet"
const CONSTELLATION_FAMILY: StringName = &"constellation"
const SUPER_FAMILY: StringName = &"superboss" ## A super boss's own theme (falls back to the boss one).
const MS_PER_SECOND: float = 1000.0
const SILENT_DB: float = -80.0
const MUSIC_PACK_FILE: String = "music.pck"
const MUSIC_PACK_PATH: String = "user://music.pck"
const BOSS_FALL_FADE_S: float = 0.4

var catalog: AudioCatalog
var router: SfxRouter
var current_family: StringName = &""
var current_track: StringName = &""
var music_volume_pct: int = 0
var sfx_volume_pct: int = 0
## Off in headless tests: track choice still runs, but nothing is played.
var playback_enabled: bool = true

var _env_family: StringName = &""
var _mode_family: StringName = &"" ## Set by set_mode_family().
var _music: Array[AudioStreamPlayer] = []
var _active: int = 0
var _fade_s: float = 1.0
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
## Per voice: when its effect ends (ticks, ms) and how much that effect matters.
var _voice_until_ms: PackedInt64Array = PackedInt64Array()
var _voice_priority: PackedInt32Array = PackedInt32Array()
var _last_played_ms: Dictionary[StringName, int] = {}
var _last_variant: Dictionary[StringName, int] = {}
var _stack_frame: int = -1
var _stack_count: int = 0 ## Effects started so far in _stack_frame.
var _rng := RandomNumberGenerator.new() ## Cosmetic only; never the sim's RNG.
var _pack_request: HTTPRequest
var _fanfare: AudioStreamPlayer
## True from a boss's fall until the next battle or the fanfare's end: no track rotation.
var _music_held: bool = false
## True during a blitz rush: effects replay less often (blitz_sfx_gap_pct), so 16x fights
## sound about as busy as normal ones.
var rushing: bool = false


func _ready() -> void:
	catalog = load(CATALOG_PATH) as AudioCatalog
	var b := Data.balance
	router = SfxRouter.new(catalog, Data.catalog, b.rare_drop_tier)
	_rng.randomize()
	_fade_s = b.music_crossfade_ms / MS_PER_SECOND
	music_volume_pct = Settings.get_int(Settings.MUSIC_PCT)
	sfx_volume_pct = Settings.get_int(Settings.SFX_PCT)
	for _i: int in 2:
		var player := AudioStreamPlayer.new()
		player.bus = MUSIC_BUS
		player.volume_db = SILENT_DB
		add_child(player)
		_music.append(player)
	_fanfare = AudioStreamPlayer.new()
	_fanfare.bus = MUSIC_BUS
	add_child(_fanfare)
	_fanfare.finished.connect(_on_fanfare_finished)
	for _i: int in b.sfx_voices:
		var voice := AudioStreamPlayer.new()
		voice.bus = SFX_BUS
		add_child(voice)
		_voices.append(voice)
	reset_voices()
	_apply_volumes()
	Events.env_changed.connect(_on_env_changed)
	Events.show_event.connect(_on_sim_event)
	Events.blitz_changed.connect(_on_blitz_changed)
	Settings.changed.connect(_on_settings_changed)
	if OS.has_feature("web") and not music_available():
		_fetch_music_pack()
	if OS.has_feature("web"):
		_register_samples()


## Web sample playback decodes a sound the first time it plays, which can hitch a frame (the
## stereo effects are large, and a boss's fall plays five new ones in four seconds). Decode
## every effect and the fanfare at boot instead.
func _register_samples() -> void:
	var streams: Array[AudioStream] = [catalog.boss_fanfare]
	for stream: AudioStream in catalog.sfx.values():
		if stream is AudioStreamRandomizer:
			var variants := stream as AudioStreamRandomizer
			for i: int in variants.streams_count:
				streams.append(variants.get_stream(i))
		else:
			streams.append(stream)
	var started := Time.get_ticks_msec()
	for stream: AudioStream in streams:
		if stream != null and not AudioServer.is_stream_registered_as_sample(stream):
			AudioServer.register_stream_as_sample(stream)
	print("Audio: %d effects decoded in %d ms" % [streams.size(), Time.get_ticks_msec() - started])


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
	var players: Array[AudioStreamPlayer] = _music + _voices
	if _fanfare != null:
		players.append(_fanfare)
	for player: AudioStreamPlayer in players:
		player.stop()
		player.stream = null
	current_family = &""
	current_track = &""
	_music_held = false
	reset_voices()


## Fades the music out for a boss's fall and keeps it quiet until the fanfare or next battle.
func boss_fell() -> void:
	_music_held = true
	if not playback_enabled:
		return
	var tween := create_tween().set_parallel(true)
	for player: AudioStreamPlayer in _music:
		if player.playing:
			tween.tween_property(player, "volume_db", SILENT_DB, BOSS_FALL_FADE_S)
	tween.chain().tween_callback(_stop_music)


func _stop_music() -> void:
	if not _music_held:
		return
	for player: AudioStreamPlayer in _music:
		player.stop()


func is_music_held() -> bool:
	return _music_held


## Length in seconds of the boss fanfare (0 without one).
func fanfare_length() -> float:
	return catalog.boss_fanfare.get_length() if catalog.boss_fanfare != null else 0.0


## Plays the boss fanfare on the Music bus; returns its length in seconds.
func play_fanfare() -> float:
	_music_held = true
	if catalog.boss_fanfare != null and playback_enabled:
		_stop_music()
		_fanfare.stream = catalog.boss_fanfare
		_fanfare.volume_db = 0.0
		_fanfare.play()
	return fanfare_length()


func is_fanfare_playing() -> bool:
	return _fanfare != null and _fanfare.playing


## The fanfare ended: the environment's music comes back.
func _on_fanfare_finished() -> void:
	_music_held = false
	current_track = &""
	if _base_family() != &"":
		play_family(_base_family())


func _end_fanfare() -> void:
	if _fanfare != null and _fanfare.playing:
		_fanfare.stop()


## Plays a sound effect by name unless the same one played within sfx_min_gap_ms.
## An AudioStreamRandomizer entry is picked here (a different variant than last time, pitch
## within random_pitch, volume up to random_volume_offset_db quieter), so the web build's
## sample playback only ever sees plain WAVs.
func play_sfx(sfx_name: StringName) -> void:
	var stream: AudioStream = catalog.sfx.get(sfx_name)
	if stream == null or _voices.is_empty() or not playback_enabled:
		return
	var now := Time.get_ticks_msec()
	var gap := min_gap_ms()
	if now - _last_played_ms.get(sfx_name, -gap) < gap:
		return
	var pitch := 1.0
	var quieter := 0.0
	if stream is AudioStreamRandomizer:
		var variants := stream as AudioStreamRandomizer
		var pick := pick_variant(sfx_name, variants.streams_count)
		stream = variants.get_stream(pick)
		pitch = pow(variants.random_pitch, _rng.randf_range(-1.0, 1.0))
		quieter = _rng.randf_range(0.0, variants.random_volume_offset_db)
	var index := take_voice(catalog.priority_of(sfx_name), int(stream.get_length() * MS_PER_SECOND / pitch), now)
	if index < 0:
		return # Every voice holds something that matters more.
	_last_played_ms[sfx_name] = now
	var voice := _voices[index]
	voice.pitch_scale = pitch
	voice.volume_db = -stack_duck_db() - quieter
	voice.stream = stream
	voice.play()


## Every voice is free again (start-up and tests).
func reset_voices() -> void:
	_voice_until_ms.resize(_voices.size())
	_voice_until_ms.fill(0)
	_voice_priority.resize(_voices.size())
	_voice_priority.fill(0)
	_next_voice = 0


## The voice an effect of this `priority` and length may use at time `now_ms`, marked as its
## own: a finished voice (taken in turn), else the voice of an effect that matters no more,
## least important first and nearest its end. -1 when every voice holds something that
## matters more: the effect is skipped rather than cut one of those off.
func take_voice(priority: int, length_ms: int, now_ms: int) -> int:
	var count := _voices.size()
	var pick: int = -1
	for offset: int in count:
		var index := (_next_voice + offset) % count
		if _voice_until_ms[index] <= now_ms:
			pick = index
			break
	if pick < 0:
		for index: int in count:
			if _voice_priority[index] > priority:
				continue
			if pick < 0 or _voice_priority[index] < _voice_priority[pick] \
					or (_voice_priority[index] == _voice_priority[pick] and _voice_until_ms[index] < _voice_until_ms[pick]):
				pick = index
	if pick < 0:
		return -1
	_next_voice = (pick + 1) % count
	_voice_until_ms[pick] = now_ms + maxi(0, length_ms)
	_voice_priority[pick] = priority
	return pick


func _on_blitz_changed(active: bool) -> void:
	rushing = active


## The shortest time before the same effect plays again: longer during a blitz rush.
func min_gap_ms() -> int:
	var b := Data.balance
	return IntMath.apply_pct(b.sfx_min_gap_ms, b.blitz_sfx_gap_pct) if rushing else b.sfx_min_gap_ms


## How much quieter the next effect plays: sfx_stack_db per effect already started this
## frame, capped at sfx_stack_max_db. Counts the effect as started.
func stack_duck_db() -> float:
	var frame := Engine.get_process_frames()
	if frame != _stack_frame:
		_stack_frame = frame
		_stack_count = 0
	var duck := mini(Data.balance.sfx_stack_db * _stack_count, Data.balance.sfx_stack_max_db)
	_stack_count += 1
	return float(duck)


## A variant index for `sfx_name` out of `count`, never the one it played last.
func pick_variant(sfx_name: StringName, count: int) -> int:
	var pick := _rng.randi_range(0, count - 1)
	if count > 1 and pick == _last_variant.get(sfx_name, -1):
		pick = (pick + 1 + _rng.randi_range(0, count - 2)) % count
	_last_variant[sfx_name] = pick
	return pick


## A mode with music of its own (a rift, the Gauntlet, the Constellation screen) plays over the
## environment's family until it is cleared with &"". Boss themes still take over as always.
func set_mode_family(family: StringName) -> void:
	if family == _mode_family:
		return
	_mode_family = family
	var want := _base_family()
	if want != &"" and want != current_family and current_family != BOSS_FAMILY and current_family != SUPER_FAMILY and not _music_held:
		play_family(want)


func mode_family() -> StringName:
	return _mode_family


## What plays between bosses: the mode's family when it has a track, else the environment's.
func _base_family() -> StringName:
	return _mode_family if _mode_family != &"" and not catalog.tracks_for(_mode_family).is_empty() else _env_family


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
	if _music_held:
		return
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
	if current_family != BOSS_FAMILY and current_family != SUPER_FAMILY and _base_family() != current_family and not _music_held:
		play_family(_base_family())


func _on_sim_event(ev: Dictionary) -> void:
	var kind: StringName = ev[BattleEvent.KEY_KIND]
	if kind == BattleEvent.BATTLE_START:
		var quiet := _music_held
		_end_fanfare()
		_music_held = false
		if quiet:
			current_track = &""
		if BattleEvent.has_flag(ev, BattleEvent.FLAG_BOSS):
			var family := BOSS_FAMILY
			if BattleEvent.has_flag(ev, BattleEvent.FLAG_SUPER) and not catalog.tracks_for(SUPER_FAMILY).is_empty():
				family = SUPER_FAMILY
			if current_family != family or quiet:
				play_family(family)
		elif (current_family == BOSS_FAMILY or current_family == SUPER_FAMILY or quiet) and _base_family() != &"":
			play_family(_base_family())
	elif kind == BattleEvent.KO and BattleEvent.has_flag(ev, BattleEvent.FLAG_BOSS):
		boss_fell()
	var sfx_name := router.route(ev)
	if sfx_name != &"":
		play_sfx(sfx_name)
	if kind == BattleEvent.DODGE:
		play_sfx(router.attack_sfx(int(ev[BattleEvent.KEY_SRC])))


func _apply_volumes() -> void:
	_set_bus(MUSIC_BUS, music_volume_pct)
	_set_bus(SFX_BUS, sfx_volume_pct)


func _set_bus(bus_name: StringName, pct: int) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, pct <= 0)
	AudioServer.set_bus_volume_db(index, linear_to_db(float(pct) / IntMath.PERCENT) if pct > 0 else SILENT_DB)
