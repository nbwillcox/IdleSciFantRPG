extends SceneTree
## Synthesizes the game's simple synth sound effects into assets/audio/sfx/*.wav.
## Pure code (sine, square, noise, envelopes); no samples or third-party sounds.
## Usage: <godot_console> --headless --path . -s res://tools/gen_sfx.gd

const RATE: int = 22050
const OUT_DIR: String = "res://assets/audio/sfx/"
const MAX_AMP: float = 0.8

# Each effect is a list of notes: [start_s, length_s, start_hz, end_hz, wave, volume].
# wave: 0 sine, 1 square, 2 noise, 3 saw.
const EFFECTS: Dictionary[String, Array] = {
	"hit": [[0.0, 0.07, 220.0, 90.0, 2, 0.7], [0.0, 0.09, 180.0, 70.0, 1, 0.35]],
	"dodge": [[0.0, 0.16, 1400.0, 500.0, 2, 0.25]],
	"ko": [[0.0, 0.32, 420.0, 70.0, 3, 0.45], [0.02, 0.25, 0.0, 0.0, 2, 0.25]],
	"victory": [[0.0, 0.11, 523.25, 523.25, 1, 0.3], [0.1, 0.11, 659.25, 659.25, 1, 0.3], [0.2, 0.11, 783.99, 783.99, 1, 0.3], [0.3, 0.35, 1046.5, 1046.5, 1, 0.3]],
	"wipe": [[0.0, 0.25, 392.0, 370.0, 3, 0.35], [0.22, 0.25, 311.13, 293.66, 3, 0.35], [0.44, 0.55, 233.08, 196.0, 3, 0.4]],
	"drop": [[0.0, 0.12, 1318.5, 1318.5, 0, 0.35], [0.07, 0.25, 1975.5, 1975.5, 0, 0.3]],
	"drop_rare": [[0.0, 0.1, 1046.5, 1046.5, 0, 0.35], [0.08, 0.1, 1568.0, 1568.0, 0, 0.35], [0.16, 0.4, 2093.0, 2093.0, 0, 0.35]],
	"artifact": [[0.0, 0.9, 110.0, 220.0, 3, 0.35], [0.0, 0.9, 880.0, 1760.0, 0, 0.2], [0.3, 0.7, 1318.5, 1318.5, 0, 0.25]],
	"gold": [[0.0, 0.05, 1975.5, 1975.5, 1, 0.18], [0.05, 0.09, 2637.0, 2637.0, 1, 0.18]],
	"level_up": [[0.0, 0.09, 392.0, 392.0, 1, 0.28], [0.08, 0.09, 523.25, 523.25, 1, 0.28], [0.16, 0.09, 659.25, 659.25, 1, 0.28], [0.24, 0.3, 783.99, 1046.5, 1, 0.28]],
	"click": [[0.0, 0.03, 900.0, 700.0, 1, 0.2]],
	"recruit": [[0.0, 0.12, 659.25, 659.25, 0, 0.35], [0.1, 0.12, 783.99, 783.99, 0, 0.35], [0.2, 0.4, 1318.5, 1318.5, 0, 0.35]],
	"ascend": [[0.0, 1.6, 110.0, 880.0, 3, 0.3], [0.4, 1.2, 440.0, 1760.0, 0, 0.25], [1.0, 0.9, 0.0, 0.0, 2, 0.12]],
	"boss": [[0.0, 0.5, 98.0, 82.41, 3, 0.45], [0.0, 0.5, 196.0, 164.81, 1, 0.2]],
	"skill": [[0.0, 0.18, 330.0, 990.0, 3, 0.3], [0.05, 0.14, 0.0, 0.0, 2, 0.2]],
	"heal": [[0.0, 0.14, 783.99, 783.99, 0, 0.3], [0.1, 0.14, 987.77, 987.77, 0, 0.3], [0.2, 0.3, 1174.66, 1567.98, 0, 0.25]],
}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for effect: String in EFFECTS:
		var stream := _render(EFFECTS[effect], rng)
		var path := OUT_DIR + effect + ".wav"
		stream.save_to_wav(path)
		print("wrote ", path, " ", stream.data.size(), " bytes")
	quit(0)


func _render(notes: Array, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var length: float = 0.0
	for note: Array in notes:
		length = maxf(length, float(note[0]) + float(note[1]))
	var samples := PackedFloat32Array()
	samples.resize(int(length * RATE) + 1)
	for note: Array in notes:
		var start := int(float(note[0]) * RATE)
		var count := int(float(note[1]) * RATE)
		var phase: float = 0.0
		for i: int in count:
			var t := float(i) / count
			var hz := lerpf(float(note[2]), float(note[3]), t)
			phase += hz / RATE
			var env := minf(1.0, t * 40.0) * pow(1.0 - t, 2.0)
			var v: float
			match int(note[4]):
				0: v = sin(TAU * phase)
				1: v = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
				2: v = rng.randf_range(-1.0, 1.0)
				_: v = 2.0 * fmod(phase, 1.0) - 1.0
			samples[start + i] += v * env * float(note[5])
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -MAX_AMP, MAX_AMP) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = bytes
	return stream
