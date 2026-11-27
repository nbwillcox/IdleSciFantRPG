extends RefCounted
## Preview reel for the synth sound effects (run through tools/gen_sfx.gd -- --reel, after
## --import). Three parts: every combat sound and its variants back to back; rapid-fire
## repeats of each attack with the in-game pitch and volume spread; then a real fight at 2x,
## routed exactly as Audio routes it (SfxRouter) and mixed through the same voice pool and
## repeat gap at the default effects volume, with no limiter (as on the web). Prints the cue
## times and the fight mix's peak.

const RATE: int = 44100
const GAP_S: float = 0.35
const SECTION_GAP_S: float = 1.2
const RAPID_REPEATS: int = 6
const RAPID_STEP_S: float = 0.13
const FIGHT_SPEED: int = 2
const FIGHT_SECONDS: int = 45
const FIGHT_SEED: int = 11
const FIGHT_STAGE: int = 8
const FIGHT_LEVEL: int = 16
const FIGHT_PARTY: Array[StringName] = [&"brask_ironvane", &"juno_starshot", &"lyra_prismcore", &"vex_hollowpoint"]
const SHOWCASE: Array[StringName] = [&"gunshot", &"slash", &"spell", &"enemy_strike", &"enemy_zap", &"enemy_hex",
	&"boss_slam", &"hit", &"dodge", &"absorb", &"ko_enemy", &"ko_party", &"skill", &"skill_sweep", &"shield",
	&"heal", &"summon", &"enrage", &"boss"]
const RAPID: Array[StringName] = [&"gunshot", &"slash", &"spell", &"enemy_strike", &"enemy_zap", &"enemy_hex"]
const PCM_SCALE: float = 32768.0

var _sounds: AudioCatalog
var _pcm: Dictionary[String, PackedFloat32Array] = {}
var _rng := RandomNumberGenerator.new()
var _mix := PackedFloat32Array()
var _cues := PackedStringArray()
var _log := PackedStringArray() ## Every effect the fight played: "seconds name".


func render(dir: String) -> void:
	_sounds = load("res://data/audio.tres") as AudioCatalog
	_rng.seed = FIGHT_SEED
	var cursor: float = 0.0
	_cue(cursor, "PART 1: every combat sound and variant")
	for sfx_name: StringName in SHOWCASE:
		var variants := _variants(sfx_name)
		for v: int in variants.size():
			_cue(cursor, "%s %d/%d" % [sfx_name, v + 1, variants.size()])
			var samples := _load(variants[v])
			_place(samples, int(cursor * RATE), 1.0, 1.0)
			cursor += float(samples.size()) / RATE + GAP_S
	cursor += SECTION_GAP_S
	_cue(cursor, "PART 2: rapid fire with pitch and volume spread")
	for sfx_name: StringName in RAPID:
		_cue(cursor, "%s x%d" % [sfx_name, RAPID_REPEATS])
		var longest: float = 0.0
		for i: int in RAPID_REPEATS:
			var pick := _pick(sfx_name)
			_place(pick[0], int((cursor + i * RAPID_STEP_S) * RATE), pick[1], pick[2])
			longest = float(PackedFloat32Array(pick[0]).size()) / RATE
		cursor += (RAPID_REPEATS - 1) * RAPID_STEP_S + longest + GAP_S
	cursor += SECTION_GAP_S
	_cue(cursor, "PART 3: a real fight at %dx (stage %d, then the boss)" % [FIGHT_SPEED, FIGHT_STAGE])
	var fight_start := cursor
	var fight_end := _fight(cursor)
	var peak := _peak_between(fight_start, fight_end)
	var clipped := _clipped_between(fight_start, fight_end)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var ignore := FileAccess.open(dir + ".gdignore", FileAccess.WRITE)
	ignore.close()
	_write_wav(dir + "sfx_preview.wav")
	var summary := "Fight mix: peak %.1f dBFS, %d samples over full scale (%.2f%%)" % [linear_to_db(peak), clipped, 100.0 * clipped / maxi(1, int((fight_end - fight_start) * RATE))]
	_cues.append(summary)
	var log_file := FileAccess.open(dir + "fight_log.txt", FileAccess.WRITE)
	log_file.store_string("
".join(_log) + "
")
	log_file.close()
	var text := FileAccess.open(dir + "sfx_preview.txt", FileAccess.WRITE)
	text.store_string("\n".join(_cues) + "\n")
	text.close()
	print("\n".join(_cues))
	print("wrote %s (%.1f s)" % [dir + "sfx_preview.wav", float(_mix.size()) / RATE])


## Plays a real run from FIGHT_STAGE for FIGHT_SECONDS of game time and mixes every routed
## effect. Returns the end time in seconds.
func _fight(start_s: float) -> float:
	var b: BalanceConfig = load("res://data/balance.tres")
	var catalog: Catalog = load("res://data/catalog.tres")
	var state := GameState.create(b, FIGHT_SEED, FIGHT_PARTY)
	state.stage.stage = FIGHT_STAGE
	for unit: Unit in state.roster:
		unit.level = FIGHT_LEVEL
	var loop := StageLoop.new(b, catalog, state)
	var router := SfxRouter.new(_sounds, catalog, b.rare_drop_tier)
	var tick_s := 1.0 / (b.ticks_per_second * FIGHT_SPEED)
	var gain := float(b.sfx_volume_pct) / IntMath.PERCENT
	var voices: Array[int] = []
	voices.resize(b.sfx_voices)
	voices.fill(-1)
	var placed_ends := PackedInt32Array()
	var placed_starts := PackedInt32Array()
	var placed_samples: Array[PackedFloat32Array] = []
	var placed_pitch := PackedFloat32Array()
	var placed_gain := PackedFloat32Array()
	var last_ms: Dictionary[StringName, int] = {}
	var next_voice: int = 0
	var counts: Dictionary[StringName, int] = {}
	var ticks := FIGHT_SECONDS * b.ticks_per_second * FIGHT_SPEED
	for t: int in ticks:
		loop.tick()
		var stacked: int = 0 ## At 2x a tick is never shorter than a frame, so a tick is one frame.
		var now_s := start_s + t * tick_s
		var now_ms := int(t * tick_s * 1000.0)
		for ev: Dictionary in loop.outbox:
			var names: Array[StringName] = [router.route(ev)]
			if ev[BattleEvent.KEY_KIND] == BattleEvent.DODGE:
				names.append(router.attack_sfx(int(ev[BattleEvent.KEY_SRC])))
			if ev[BattleEvent.KEY_KIND] == BattleEvent.STAGE:
				_cue(now_s, "  stage %d%s" % [ev[BattleEvent.KEY_VALUE], " (boss)" if BattleEvent.has_flag(ev, BattleEvent.FLAG_BOSS) else ""])
			for sfx_name: StringName in names:
				if sfx_name == &"" or not _sounds.sfx.has(sfx_name):
					continue
				if now_ms - last_ms.get(sfx_name, -b.sfx_min_gap_ms) < b.sfx_min_gap_ms:
					continue
				last_ms[sfx_name] = now_ms
				counts[sfx_name] = counts.get(sfx_name, 0) + 1
				_log.append("%.3f %s" % [now_s, sfx_name])
				var pick := _pick(sfx_name)
				var start := int(now_s * RATE)
				var old := voices[next_voice]
				if old >= 0 and placed_ends[old] > start:
					placed_ends[old] = start
				placed_starts.append(start)
				placed_samples.append(pick[0])
				placed_pitch.append(pick[1])
				placed_gain.append(float(pick[2]) * gain * db_to_linear(-mini(b.sfx_stack_db * stacked, b.sfx_stack_max_db)))
				stacked += 1
				placed_ends.append(start + int(PackedFloat32Array(pick[0]).size() / float(pick[1])))
				voices[next_voice] = placed_starts.size() - 1
				next_voice = (next_voice + 1) % voices.size()
		loop.outbox.clear()
	for i: int in placed_starts.size():
		_place(placed_samples[i], placed_starts[i], placed_pitch[i], placed_gain[i], placed_ends[i])
	var played := PackedStringArray()
	for sfx_name: StringName in counts:
		played.append("%s %d" % [sfx_name, counts[sfx_name]])
	_cue(start_s, "  sounds played: " + ", ".join(played))
	return start_s + ticks * tick_s


## [samples, pitch, gain] the way Audio picks them: a random variant (no immediate repeat
## is not modeled here), pitch within random_pitch, volume down to random_volume_offset_db.
func _pick(sfx_name: StringName) -> Array:
	var variants := _variants(sfx_name)
	var samples := _load(variants[_rng.randi_range(0, variants.size() - 1)])
	var stream: AudioStream = _sounds.sfx[sfx_name]
	var pitch: float = 1.0
	var gain: float = 1.0
	if stream is AudioStreamRandomizer:
		var set := stream as AudioStreamRandomizer
		pitch = pow(set.random_pitch, _rng.randf_range(-1.0, 1.0))
		gain = db_to_linear(-_rng.randf_range(0.0, set.random_volume_offset_db))
	return [samples, pitch, gain]


func _variants(sfx_name: StringName) -> PackedStringArray:
	var stream: AudioStream = _sounds.sfx[sfx_name]
	var out := PackedStringArray()
	if stream is AudioStreamRandomizer:
		var set := stream as AudioStreamRandomizer
		for i: int in set.streams_count:
			out.append(set.get_stream(i).resource_path)
	else:
		out.append(stream.resource_path)
	return out


## The source WAV's PCM as floats at RATE (read from the file, not the compressed import).
func _load(path: String) -> PackedFloat32Array:
	if _pcm.has(path):
		return _pcm[path]
	var wav := AudioStreamWAV.load_from_file(path)
	var count := wav.data.size() / 2
	var raw := PackedFloat32Array()
	raw.resize(count)
	for i: int in count:
		raw[i] = wav.data.decode_s16(i * 2) / PCM_SCALE
	var out := raw
	if wav.mix_rate != RATE:
		var step := float(wav.mix_rate) / RATE
		out = PackedFloat32Array()
		out.resize(int(count / step))
		for i: int in out.size():
			var pos := i * step
			var j := int(pos)
			out[i] = lerpf(raw[j], raw[mini(j + 1, count - 1)], pos - j)
	_pcm[path] = out
	return out


## Mixes `samples` in at `start`, resampled by `pitch`, until `end` (with a short fade there).
func _place(samples: PackedFloat32Array, start: int, pitch: float, gain: float, end: int = -1) -> void:
	var length := int(samples.size() / pitch)
	if end >= 0:
		length = mini(length, end - start)
	if _mix.size() < start + length:
		_mix.resize(start + length)
	var fade := int(0.005 * RATE)
	for i: int in length:
		var pos := i * pitch
		var j := int(pos)
		var v := lerpf(samples[j], samples[mini(j + 1, samples.size() - 1)], pos - j)
		if end >= 0 and length - i < fade:
			v *= float(length - i) / fade
		_mix[start + i] += v * gain


func _peak_between(a: float, b: float) -> float:
	var p: float = 0.0
	for i: int in range(int(a * RATE), mini(_mix.size(), int(b * RATE))):
		p = maxf(p, absf(_mix[i]))
	return p


func _clipped_between(a: float, b: float) -> int:
	var n: int = 0
	for i: int in range(int(a * RATE), mini(_mix.size(), int(b * RATE))):
		if absf(_mix[i]) > 1.0:
			n += 1
	return n


func _cue(at_s: float, text: String) -> void:
	_cues.append("%d:%04.1f  %s" % [int(at_s) / 60, fmod(at_s, 60.0), text])


func _write_wav(path: String) -> void:
	var bytes := PackedByteArray()
	bytes.resize(_mix.size() * 2)
	for i: int in _mix.size():
		bytes.encode_s16(i * 2, int(clampf(_mix[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	stream.save_to_wav(path)
