extends SceneTree
## Synthesizes the game's sound effects into assets/audio/sfx/*.wav (ARCHITECTURE.md section 11).
## Pure code; no samples or third-party sounds.
##
## Combat sounds are layered: noise, sine, saw, square, FM, inharmonic partials, and grain
## sparkle, each with exponential pitch and amp envelopes and a swept state-variable filter
## (low, high, or band pass), then saturation, a short room reverb, and loudness matching.
## They render at 44.1 kHz in a few variants each (name_1.wav, name_2.wav, ...), which
## data/audio.tres groups so Audio can rotate them. Menu jingles keep their note lists.
##
## Usage: <godot_console> --headless --path . -s res://tools/gen_sfx.gd
##   -- --only=gunshot,slash   render only these
##   -- --reel                 (after --import) write build/sfx_preview/sfx_preview.wav: every
##                             combat sound, rapid-fire repeats, then a real fight at 2x

const RATE: int = 44100
const JINGLE_RATE: int = 22050
const OUT_DIR: String = "res://assets/audio/sfx/"
const REEL_DIR: String = "res://build/sfx_preview/"
const PEAK_CAP: float = 0.708 ## -3 dBFS. tests/test_sfx.gd holds every file under its limit.
const MIX_DB: float = -2.0 ## Headroom on every level so a busy fight stays under full scale (see the reel).
const EDGE_FADE_S: float = 0.004
const LAYER_FADE_SHARE: float = 0.2 ## Each layer fades out over its last 20% (4-40 ms) so cut tails never click.
const LAYER_FADE_MAX_S: float = 0.04
const WINDOW_S: float = 0.05 ## Loudness is the loudest 50 ms window's RMS.
const TRIM_DB: float = -45.0
const LOUDNESS_HP_HZ: float = 120.0 ## Loudness ignores the deep bass, which the ear hears less.
const DC_HZ: float = 25.0
const SEED: int = 2026

enum Wave { SINE, TRI, SAW, SQUARE, NOISE, FM, METAL, SPARKLE }

## Combat sounds and how many variants of each to render.
const VARIANTS: Dictionary[String, int] = {
	"gunshot": 3, "slash": 3, "spell": 3,
	"enemy_strike": 3, "enemy_zap": 3, "enemy_hex": 3, "boss_slam": 2,
	"hit": 1, "dodge": 2, "absorb": 2, "ko_enemy": 2, "ko_party": 1,
	"skill": 1, "skill_sweep": 1, "shield": 1, "heal": 1, "summon": 1, "enrage": 1, "boss": 1,
	"boss_crash": 2, "boss_burst": 3, "boss_explode": 1,
}
## The boss victory fanfare (an original tune, not a sound effect): rendered like a sound
## through the same layers, but with its own loudness, into FANFARE_FILE.
const FANFARE: String = "boss_fanfare"

# Menu jingles, unchanged since v0.1: [start_s, length_s, start_hz, end_hz, wave, volume].
# wave: 0 sine, 1 square, 2 noise, 3 saw.
const JINGLES: Dictionary[String, Array] = {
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
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if "--reel" in args:
		# Autoloads are not ready during _initialize; the reel needs class names only.
		var reel: Object = load("res://tools/sfx_reel.gd").new()
		reel.call("render", REEL_DIR)
		quit(0)
		return
	var only := PackedStringArray()
	for arg: String in args:
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	print("%-16s %6s %8s %8s" % ["file", "length", "peak", "loud"])
	for sfx_name: String in VARIANTS:
		if not only.is_empty() and sfx_name not in only:
			continue
		var count := VARIANTS[sfx_name]
		for v: int in count:
			var rng := RandomNumberGenerator.new()
			rng.seed = SEED + hash(sfx_name) + v * 7919
			var spec: Dictionary = call("_sfx_" + sfx_name, v)
			var samples := _render(spec, rng)
			var file := sfx_name + ("_%d" % (v + 1) if count > 1 else "")
			_save(samples, RATE, OUT_DIR + file + ".wav")
			_report(file, samples, RATE)
	if only.is_empty() or FANFARE in only:
		var fanfare_rng := RandomNumberGenerator.new()
		fanfare_rng.seed = SEED + hash(FANFARE)
		var fanfare := _render(_fanfare(), fanfare_rng)
		_save(fanfare, RATE, OUT_DIR + FANFARE + ".wav")
		_report(FANFARE, fanfare, RATE)
	for jingle: String in JINGLES:
		if not only.is_empty() and jingle not in only:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = SEED + hash(jingle)
		var samples := _render_jingle(JINGLES[jingle], rng)
		_save(samples, JINGLE_RATE, OUT_DIR + jingle + ".wav")
		_report(jingle, samples, JINGLE_RATE)
	quit(0)


# --- Sound designs -----------------------------------------------------------------------
# A sound is {layers, drive, reverb, room, damp, level}: layers sum, the mix is normalized and
# saturated (drive), a room reverb is added (reverb = wet level, room = RT60 s, damp = high
# damping 0..1), and the result is scaled so its loudest 50 ms reaches `level` dBFS RMS unless
# the peak cap comes first. Layer keys are documented on _layer().

## Ranged party attack: a sharp crack, a low thump, and a short room tail.
func _sfx_gunshot(v: int) -> Dictionary:
	var p: float = [1.0, 0.92, 1.09][v]
	return {"level": -11.0, "drive": 2.6, "reverb": 0.22, "room": 0.45, "damp": 0.4, "layers": [
		{"wave": Wave.NOISE, "len": 0.02, "attack": 0.0002, "decay": 0.004, "filter": "hp", "cut": 2200.0 * p, "vol": 2.4},
		{"wave": Wave.NOISE, "len": 0.1, "attack": 0.0003, "decay": 0.016, "filter": "bp", "cut": 3600.0 * p, "cut_end": 1100.0 * p, "q": 0.7, "vol": 1.3},
		{"wave": Wave.NOISE, "len": 0.3, "attack": 0.0008, "decay": 0.045, "filter": "lp", "cut": 3200.0, "cut_end": 500.0, "vol": 1.5},
		{"wave": Wave.NOISE, "len": 0.15, "attack": 0.0005, "decay": 0.03, "filter": "bp", "cut": 900.0 * p, "cut_end": 500.0 * p, "q": 0.8, "vol": 1.4},
		{"wave": Wave.SINE, "len": 0.25, "hz": 170.0 * p, "hz_end": 46.0 * p, "drop": 0.022, "attack": 0.0006, "decay": 0.05, "vol": 0.45},
		{"wave": Wave.NOISE, "at": 0.01, "len": 0.5, "attack": 0.01, "decay": 0.11, "filter": "lp", "cut": 1400.0, "cut_end": 220.0, "vol": 0.16},
	]}


## Melee party attack: a swept-noise whoosh into an impact with a metal ring.
func _sfx_slash(v: int) -> Dictionary:
	var p: float = [1.0, 0.9, 1.12][v]
	var at: float = [0.065, 0.075, 0.06][v]
	return {"level": -12.0, "drive": 1.6, "reverb": 0.18, "room": 0.5, "damp": 0.3, "layers": [
		{"wave": Wave.NOISE, "len": at + 0.02, "swell": 0.8, "filter": "bp", "cut": 700.0 * p, "cut_end": 4200.0 * p, "q": 1.6, "vol": 0.75},
		{"wave": Wave.NOISE, "len": at + 0.015, "swell": 0.85, "filter": "hp", "cut": 4500.0, "vol": 0.25},
		{"wave": Wave.NOISE, "at": at, "len": 0.12, "attack": 0.0004, "decay": 0.016, "filter": "lp", "cut": 5000.0, "cut_end": 900.0, "vol": 0.9},
		{"wave": Wave.SINE, "at": at, "len": 0.18, "hz": 150.0 * p, "hz_end": 55.0, "drop": 0.03, "attack": 0.0005, "decay": 0.04, "vol": 0.35},
		{"wave": Wave.METAL, "at": at, "len": 0.45, "hz": 1180.0 * p, "ratios": [1.0, 2.32, 3.86, 5.21, 6.9], "amps": [1.0, 0.7, 0.5, 0.35, 0.25], "damp": 3.0, "attack": 0.0005, "decay": 0.16, "vol": 0.5},
		{"wave": Wave.NOISE, "at": at, "len": 0.2, "attack": 0.001, "decay": 0.06, "filter": "bp", "cut": 6500.0 * p, "q": 7.0, "vol": 0.5},
	]}


## Caster party attack: a rising FM sweep, a bell, and a sparkle.
func _sfx_spell(v: int) -> Dictionary:
	var root: float = [1318.5, 1174.7, 1480.0][v]
	return {"level": -13.0, "drive": 0.0, "reverb": 0.35, "room": 0.9, "damp": 0.2, "layers": [
		{"wave": Wave.FM, "len": 0.16, "hz": root * 0.25, "hz_end": root * 0.75, "fm_ratio": 2.0, "fm_index": 2.2, "fm_index_end": 0.5, "attack": 0.012, "hold": 0.05, "decay": 0.05, "vol": 0.45},
		{"wave": Wave.NOISE, "len": 0.1, "swell": 0.85, "filter": "bp", "cut": 800.0, "cut_end": 6000.0, "q": 3.0, "vol": 0.25},
		{"wave": Wave.FM, "at": 0.07, "len": 0.7, "hz": root, "fm_ratio": 3.5, "fm_index": 2.6, "fm_index_end": 0.1, "attack": 0.001, "decay": 0.2, "vol": 0.4},
		{"wave": Wave.FM, "at": 0.07, "len": 0.6, "hz": root * 1.5, "fm_ratio": 1.4, "fm_index": 1.2, "fm_index_end": 0.0, "attack": 0.001, "decay": 0.14, "vol": 0.22},
		{"wave": Wave.SPARKLE, "at": 0.05, "len": 0.45, "hz": 3500.0, "hz_end": 9000.0, "grains": 6, "attack": 0.01, "decay": 0.18, "vol": 0.35},
		{"wave": Wave.NOISE, "at": 0.07, "len": 0.15, "attack": 0.001, "decay": 0.03, "filter": "lp", "cut": 1200.0, "cut_end": 250.0, "vol": 0.35},
	]}


## Melee enemy attack: a short swipe into a crunchy, heavy impact.
func _sfx_enemy_strike(v: int) -> Dictionary:
	var p: float = [1.0, 0.88, 1.1][v]
	return {"level": -12.0, "drive": 2.0, "reverb": 0.14, "room": 0.45, "damp": 0.45, "layers": [
		{"wave": Wave.NOISE, "len": 0.06, "swell": 0.8, "filter": "bp", "cut": 300.0, "cut_end": 1600.0, "q": 1.3, "vol": 0.45},
		{"wave": Wave.NOISE, "at": 0.045, "len": 0.14, "attack": 0.0005, "decay": 0.025, "filter": "lp", "cut": 3200.0, "cut_end": 500.0, "drive": 3.0, "vol": 0.9},
		{"wave": Wave.SINE, "at": 0.045, "len": 0.25, "hz": 120.0 * p, "hz_end": 40.0, "drop": 0.035, "attack": 0.0005, "decay": 0.07, "vol": 1.0},
		{"wave": Wave.METAL, "at": 0.045, "len": 0.25, "hz": 640.0 * p, "ratios": [1.0, 1.73, 2.91, 4.07], "amps": [1.0, 0.6, 0.4, 0.25], "damp": 6.0, "attack": 0.0005, "decay": 0.07, "vol": 0.2},
	]}


## Ranged enemy attack: a falling laser zap.
func _sfx_enemy_zap(v: int) -> Dictionary:
	var p: float = [1.0, 0.9, 1.12][v]
	return {"level": -14.0, "drive": 1.6, "reverb": 0.2, "room": 0.5, "damp": 0.3, "layers": [
		{"wave": Wave.SQUARE, "len": 0.17, "hz": 2600.0 * p, "hz_end": 260.0 * p, "attack": 0.0008, "decay": 0.07, "filter": "lp", "cut": 7000.0, "cut_end": 1400.0, "q": 1.4, "vol": 0.45},
		{"wave": Wave.SAW, "len": 0.15, "hz": 2650.0 * p, "hz_end": 250.0 * p, "attack": 0.0008, "decay": 0.06, "filter": "lp", "cut": 5000.0, "cut_end": 1000.0, "vol": 0.25},
		{"wave": Wave.NOISE, "len": 0.04, "attack": 0.0003, "decay": 0.008, "filter": "hp", "cut": 3500.0, "vol": 0.5},
		{"wave": Wave.SINE, "len": 0.12, "hz": 700.0 * p, "hz_end": 110.0, "drop": 0.02, "attack": 0.0005, "decay": 0.035, "vol": 0.45},
	]}


## Caster enemy attack: a dark, dissonant FM hex.
func _sfx_enemy_hex(v: int) -> Dictionary:
	var p: float = [1.0, 0.92, 1.09][v]
	return {"level": -13.0, "drive": 1.4, "reverb": 0.3, "room": 0.8, "damp": 0.3, "layers": [
		{"wave": Wave.FM, "len": 0.4, "hz": 240.0 * p, "hz_end": 150.0 * p, "fm_ratio": 1.414, "fm_index": 4.5, "fm_index_end": 1.2, "vib_hz": 7.0, "vib": 0.025, "attack": 0.015, "decay": 0.16, "vol": 0.55},
		{"wave": Wave.FM, "len": 0.35, "hz": 252.0 * p, "hz_end": 158.0 * p, "fm_ratio": 2.21, "fm_index": 2.0, "fm_index_end": 0.5, "attack": 0.02, "decay": 0.14, "vol": 0.3},
		{"wave": Wave.NOISE, "len": 0.25, "swell": 0.5, "filter": "bp", "cut": 3000.0, "cut_end": 700.0, "q": 2.5, "vol": 0.3},
		{"wave": Wave.NOISE, "at": 0.12, "len": 0.12, "attack": 0.001, "decay": 0.03, "filter": "lp", "cut": 1500.0, "cut_end": 300.0, "vol": 0.4},
	]}


## Boss attack: a heavy slam with a sub drop and a metal crash.
func _sfx_boss_slam(v: int) -> Dictionary:
	var p: float = [1.0, 0.9][v]
	return {"level": -10.0, "drive": 2.6, "reverb": 0.3, "room": 1.1, "damp": 0.4, "layers": [
		{"wave": Wave.NOISE, "len": 0.1, "swell": 0.8, "filter": "bp", "cut": 200.0, "cut_end": 1200.0, "q": 1.2, "vol": 0.5},
		{"wave": Wave.SINE, "at": 0.08, "len": 0.7, "hz": 95.0 * p, "hz_end": 30.0, "drop": 0.07, "attack": 0.001, "decay": 0.2, "vol": 1.0},
		{"wave": Wave.NOISE, "at": 0.08, "len": 0.5, "attack": 0.0006, "decay": 0.07, "filter": "lp", "cut": 3500.0, "cut_end": 200.0, "vol": 0.95},
		{"wave": Wave.NOISE, "at": 0.08, "len": 0.06, "attack": 0.0003, "decay": 0.012, "filter": "bp", "cut": 1800.0, "q": 1.0, "vol": 0.6},
		{"wave": Wave.METAL, "at": 0.08, "len": 0.8, "hz": 330.0 * p, "ratios": [1.0, 1.59, 2.14, 2.66, 3.62, 4.9], "amps": [1.0, 0.8, 0.7, 0.5, 0.35, 0.25], "damp": 2.5, "attack": 0.0005, "decay": 0.3, "vol": 0.26},
	]}


## An attack whose attacker is unknown: a plain impact.
func _sfx_hit(_v: int) -> Dictionary:
	return {"level": -14.0, "drive": 1.8, "reverb": 0.1, "room": 0.4, "damp": 0.4, "layers": [
		{"wave": Wave.NOISE, "len": 0.12, "attack": 0.0004, "decay": 0.02, "filter": "lp", "cut": 3000.0, "cut_end": 500.0, "vol": 0.9},
		{"wave": Wave.SINE, "len": 0.18, "hz": 140.0, "hz_end": 50.0, "drop": 0.025, "attack": 0.0005, "decay": 0.05, "vol": 0.8},
	]}


## A dodge: a quick falling whiff.
func _sfx_dodge(v: int) -> Dictionary:
	var p: float = [1.0, 0.85][v]
	return {"level": -18.0, "drive": 0.0, "reverb": 0.1, "room": 0.3, "damp": 0.3, "layers": [
		{"wave": Wave.NOISE, "len": 0.17, "swell": 0.35, "filter": "bp", "cut": 3200.0 * p, "cut_end": 800.0 * p, "q": 2.2, "vol": 0.7},
		{"wave": Wave.NOISE, "len": 0.14, "swell": 0.3, "filter": "hp", "cut": 5000.0, "vol": 0.2},
	]}


## A shield soaks a hit: a bright deflect ping.
func _sfx_absorb(v: int) -> Dictionary:
	var hz: float = [1700.0, 1900.0][v]
	return {"level": -16.0, "drive": 0.0, "reverb": 0.2, "room": 0.5, "damp": 0.2, "layers": [
		{"wave": Wave.FM, "len": 0.25, "hz": hz, "fm_ratio": 1.41, "fm_index": 2.2, "fm_index_end": 0.0, "attack": 0.0005, "decay": 0.06, "vol": 0.6},
		{"wave": Wave.NOISE, "len": 0.05, "attack": 0.0003, "decay": 0.008, "filter": "hp", "cut": 5000.0, "vol": 0.5},
		{"wave": Wave.SINE, "len": 0.1, "hz": 220.0, "hz_end": 120.0, "drop": 0.02, "attack": 0.0005, "decay": 0.03, "vol": 0.4},
	]}


## An enemy falls: a crunchy burst, a low boom, and crackling debris.
func _sfx_ko_enemy(v: int) -> Dictionary:
	var p: float = [1.0, 0.85][v]
	return {"level": -12.0, "drive": 2.0, "reverb": 0.25, "room": 0.7, "damp": 0.4, "layers": [
		{"wave": Wave.SINE, "len": 0.4, "hz": 120.0 * p, "hz_end": 35.0, "drop": 0.05, "attack": 0.001, "decay": 0.12, "vol": 0.9},
		{"wave": Wave.NOISE, "len": 0.4, "attack": 0.001, "decay": 0.08, "filter": "lp", "cut": 4000.0, "cut_end": 300.0, "drive": 2.0, "vol": 0.8},
		{"wave": Wave.NOISE, "at": 0.03, "len": 0.3, "am_hz": 45.0, "am": 0.85, "attack": 0.002, "decay": 0.09, "filter": "bp", "cut": 2500.0, "q": 1.2, "vol": 0.35},
		{"wave": Wave.SAW, "len": 0.35, "hz": 900.0 * p, "hz_end": 90.0, "attack": 0.002, "decay": 0.12, "filter": "lp", "cut": 2500.0, "cut_end": 400.0, "vol": 0.25},
	]}


## A party unit falls: a power-down whine.
func _sfx_ko_party(_v: int) -> Dictionary:
	return {"level": -14.0, "drive": 1.2, "reverb": 0.3, "room": 0.8, "damp": 0.3, "layers": [
		{"wave": Wave.SAW, "len": 0.6, "hz": 700.0, "hz_end": 70.0, "attack": 0.005, "decay": 0.25, "filter": "lp", "cut": 3000.0, "cut_end": 300.0, "q": 1.5, "vol": 0.5},
		{"wave": Wave.SINE, "len": 0.3, "hz": 100.0, "hz_end": 40.0, "drop": 0.05, "attack": 0.001, "decay": 0.1, "vol": 0.6},
		{"wave": Wave.NOISE, "len": 0.3, "am_hz": 30.0, "am": 0.9, "attack": 0.002, "decay": 0.1, "filter": "bp", "cut": 1800.0, "q": 1.0, "vol": 0.2},
	]}


## Skill cue (multi-hit skills and the fallback): a quick power-up.
func _sfx_skill(_v: int) -> Dictionary:
	return {"level": -17.0, "drive": 0.0, "reverb": 0.3, "room": 0.7, "damp": 0.3, "layers": [
		{"wave": Wave.SAW, "len": 0.22, "hz": 220.0, "hz_end": 880.0, "attack": 0.03, "hold": 0.12, "decay": 0.05, "filter": "lp", "cut": 600.0, "cut_end": 5000.0, "q": 2.5, "vol": 0.4},
		{"wave": Wave.SAW, "len": 0.22, "hz": 222.0, "hz_end": 890.0, "attack": 0.03, "hold": 0.12, "decay": 0.05, "filter": "lp", "cut": 600.0, "cut_end": 5000.0, "q": 2.5, "vol": 0.3},
		{"wave": Wave.SPARKLE, "at": 0.12, "len": 0.3, "hz": 4000.0, "hz_end": 9000.0, "grains": 5, "attack": 0.01, "decay": 0.12, "vol": 0.3},
	]}


## Area skills (Cleave, Hex Burst, Void Sweep): a wide whoosh.
func _sfx_skill_sweep(_v: int) -> Dictionary:
	return {"level": -15.0, "drive": 1.2, "reverb": 0.3, "room": 0.8, "damp": 0.3, "layers": [
		{"wave": Wave.NOISE, "len": 0.4, "swell": 0.55, "filter": "bp", "cut": 250.0, "cut_end": 3000.0, "q": 1.4, "vol": 0.8},
		{"wave": Wave.SAW, "len": 0.4, "hz": 110.0, "hz_end": 330.0, "swell": 0.55, "filter": "lp", "cut": 500.0, "cut_end": 2500.0, "q": 3.0, "vol": 0.3},
		{"wave": Wave.NOISE, "len": 0.35, "swell": 0.6, "filter": "hp", "cut": 4000.0, "vol": 0.2},
	]}


## A shield goes up: a humming barrier with a crystalline ring.
func _sfx_shield(_v: int) -> Dictionary:
	return {"level": -15.0, "drive": 0.0, "reverb": 0.35, "room": 0.9, "damp": 0.2, "layers": [
		{"wave": Wave.FM, "len": 0.7, "hz": 165.0, "fm_ratio": 2.0, "fm_index": 1.6, "attack": 0.04, "hold": 0.25, "decay": 0.18, "am_hz": 14.0, "am": 0.5, "vol": 0.5},
		{"wave": Wave.SINE, "len": 0.5, "hz": 440.0, "hz_end": 1320.0, "vib_hz": 9.0, "vib": 0.01, "attack": 0.03, "decay": 0.18, "vol": 0.25},
		{"wave": Wave.METAL, "at": 0.06, "len": 0.6, "hz": 880.0, "ratios": [1.0, 2.0, 3.01, 4.02], "amps": [1.0, 0.5, 0.33, 0.25], "damp": 2.0, "attack": 0.001, "decay": 0.25, "vol": 0.2},
		{"wave": Wave.SPARKLE, "at": 0.05, "len": 0.5, "hz": 4000.0, "hz_end": 10000.0, "grains": 5, "attack": 0.01, "decay": 0.2, "vol": 0.25},
	]}


## A heal: three soft FM bell notes rising, with a sparkle.
func _sfx_heal(_v: int) -> Dictionary:
	return {"level": -16.0, "drive": 0.0, "reverb": 0.35, "room": 0.9, "damp": 0.2, "layers": [
		{"wave": Wave.FM, "len": 0.35, "hz": 783.99, "fm_ratio": 1.0, "fm_index": 0.8, "fm_index_end": 0.0, "attack": 0.002, "decay": 0.12, "vol": 0.35},
		{"wave": Wave.FM, "at": 0.09, "len": 0.35, "hz": 987.77, "fm_ratio": 1.0, "fm_index": 0.8, "fm_index_end": 0.0, "attack": 0.002, "decay": 0.12, "vol": 0.35},
		{"wave": Wave.FM, "at": 0.18, "len": 0.45, "hz": 1174.66, "hz_end": 1567.98, "fm_ratio": 1.0, "fm_index": 0.8, "fm_index_end": 0.0, "attack": 0.002, "decay": 0.2, "vol": 0.35},
		{"wave": Wave.SPARKLE, "at": 0.15, "len": 0.45, "hz": 3000.0, "hz_end": 8000.0, "grains": 5, "attack": 0.01, "decay": 0.18, "vol": 0.25},
	]}


## Rift Call: a portal tearing open.
func _sfx_summon(_v: int) -> Dictionary:
	return {"level": -13.0, "drive": 1.3, "reverb": 0.45, "room": 1.2, "damp": 0.3, "layers": [
		{"wave": Wave.NOISE, "len": 0.9, "swell": 0.4, "filter": "bp", "cut": 3500.0, "cut_end": 180.0, "q": 5.0, "vol": 0.7},
		{"wave": Wave.FM, "len": 0.9, "hz": 110.0, "hz_end": 55.0, "fm_ratio": 1.5, "fm_index": 3.0, "fm_index_end": 1.0, "vib_hz": 5.0, "vib": 0.06, "attack": 0.08, "decay": 0.35, "vol": 0.45},
		{"wave": Wave.SINE, "len": 0.8, "hz": 300.0, "hz_end": 1200.0, "swell": 0.7, "vib_hz": 6.0, "vib": 0.02, "vol": 0.2},
		{"wave": Wave.SINE, "at": 0.55, "len": 0.4, "hz": 90.0, "hz_end": 35.0, "drop": 0.05, "attack": 0.001, "decay": 0.12, "vol": 0.6},
	]}


## Enrage (Null Fury, Overclock): a distorted roar.
func _sfx_enrage(_v: int) -> Dictionary:
	return {"level": -12.0, "drive": 3.5, "reverb": 0.25, "room": 0.8, "damp": 0.4, "layers": [
		{"wave": Wave.SAW, "len": 0.75, "hz": 82.0, "hz_end": 70.0, "vib_hz": 6.0, "vib": 0.04, "attack": 0.06, "hold": 0.25, "decay": 0.2, "filter": "lp", "cut": 600.0, "cut_end": 1800.0, "q": 2.0, "vol": 0.55},
		{"wave": Wave.SAW, "len": 0.75, "hz": 84.5, "hz_end": 72.0, "vib_hz": 5.3, "vib": 0.04, "attack": 0.06, "hold": 0.25, "decay": 0.2, "filter": "lp", "cut": 600.0, "cut_end": 1800.0, "q": 2.0, "vol": 0.45},
		{"wave": Wave.NOISE, "len": 0.7, "am_hz": 22.0, "am": 0.8, "attack": 0.06, "decay": 0.25, "filter": "bp", "cut": 700.0, "q": 1.5, "vol": 0.4},
		{"wave": Wave.SINE, "len": 0.7, "hz": 55.0, "attack": 0.05, "decay": 0.3, "vol": 0.5},
	]}


## A boss stage begins: two low brass stabs and a gong.
func _sfx_boss(_v: int) -> Dictionary:
	return {"level": -11.0, "drive": 2.0, "reverb": 0.4, "room": 1.6, "damp": 0.35, "layers": [
		{"wave": Wave.SAW, "len": 0.6, "hz": 73.42, "attack": 0.005, "decay": 0.25, "filter": "lp", "cut": 1200.0, "cut_end": 300.0, "q": 1.5, "vol": 0.5},
		{"wave": Wave.SAW, "len": 0.6, "hz": 110.0, "attack": 0.005, "decay": 0.25, "filter": "lp", "cut": 1200.0, "cut_end": 300.0, "q": 1.5, "vol": 0.25},
		{"wave": Wave.SAW, "at": 0.35, "len": 1.0, "hz": 69.3, "attack": 0.005, "decay": 0.45, "filter": "lp", "cut": 1400.0, "cut_end": 250.0, "q": 1.5, "vol": 0.55},
		{"wave": Wave.METAL, "at": 0.35, "len": 1.2, "hz": 98.0, "ratios": [1.0, 1.47, 2.09, 2.56, 3.2, 4.16], "amps": [1.0, 0.7, 0.6, 0.4, 0.3, 0.2], "damp": 1.2, "attack": 0.001, "decay": 0.5, "vol": 0.35},
		{"wave": Wave.SINE, "at": 0.35, "len": 1.0, "hz": 55.0, "hz_end": 36.0, "drop": 0.15, "attack": 0.001, "decay": 0.35, "vol": 0.8},
		{"wave": Wave.NOISE, "at": 0.35, "len": 0.3, "attack": 0.0005, "decay": 0.06, "filter": "lp", "cut": 2000.0, "cut_end": 200.0, "vol": 0.5},
	]}


## Boss defeat, the two crashes: a harsh white-noise smash, a metal crunch, a low thud, and a
## falling zap.
func _sfx_boss_crash(v: int) -> Dictionary:
	var p: float = [1.0, 0.88][v]
	return {"level": -9.0, "drive": 3.0, "reverb": 0.3, "room": 0.9, "damp": 0.35, "layers": [
		{"wave": Wave.NOISE, "len": 0.35, "attack": 0.0003, "decay": 0.07, "filter": "lp", "cut": 9000.0, "cut_end": 900.0, "vol": 1.2},
		{"wave": Wave.NOISE, "len": 0.08, "attack": 0.0002, "decay": 0.015, "filter": "hp", "cut": 3000.0, "vol": 0.9},
		{"wave": Wave.METAL, "len": 0.6, "hz": 520.0 * p, "ratios": [1.0, 1.37, 2.11, 2.83, 3.71, 5.03], "amps": [1.0, 0.85, 0.7, 0.55, 0.4, 0.3], "damp": 2.2, "attack": 0.0004, "decay": 0.22, "vol": 0.5},
		{"wave": Wave.SINE, "len": 0.5, "hz": 130.0 * p, "hz_end": 38.0, "drop": 0.05, "attack": 0.0005, "decay": 0.14, "vol": 1.0},
		{"wave": Wave.SAW, "len": 0.3, "hz": 1900.0 * p, "hz_end": 160.0, "attack": 0.001, "decay": 0.1, "filter": "lp", "cut": 5000.0, "cut_end": 500.0, "vol": 0.3},
	]}


## Boss defeat, the rolling explosions: a short pop with a low thump and crackle.
func _sfx_boss_burst(v: int) -> Dictionary:
	var p: float = [1.0, 0.9, 1.12][v]
	return {"level": -15.0, "drive": 2.2, "reverb": 0.2, "room": 0.6, "damp": 0.4, "layers": [
		{"wave": Wave.NOISE, "len": 0.4, "attack": 0.0005, "decay": 0.07, "filter": "lp", "cut": 3800.0 * p, "cut_end": 280.0, "vol": 1.0},
		{"wave": Wave.SINE, "len": 0.35, "hz": 95.0 * p, "hz_end": 34.0, "drop": 0.04, "attack": 0.0005, "decay": 0.1, "vol": 0.9},
		{"wave": Wave.NOISE, "at": 0.02, "len": 0.3, "am_hz": 38.0 * p, "am": 0.85, "attack": 0.002, "decay": 0.08, "filter": "bp", "cut": 2200.0 * p, "q": 1.2, "vol": 0.35},
	]}


## Boss defeat, the final blast: a deep boom, a long rumble, crackling debris, and metal rings.
func _sfx_boss_explode(_v: int) -> Dictionary:
	return {"level": -8.0, "drive": 2.4, "reverb": 0.4, "room": 1.6, "damp": 0.45, "layers": [
		{"wave": Wave.SINE, "len": 1.4, "hz": 75.0, "hz_end": 27.0, "drop": 0.18, "attack": 0.001, "decay": 0.45, "vol": 1.0},
		{"wave": Wave.NOISE, "len": 1.2, "attack": 0.0005, "decay": 0.3, "filter": "lp", "cut": 6000.0, "cut_end": 140.0, "vol": 1.1},
		{"wave": Wave.NOISE, "len": 0.1, "attack": 0.0002, "decay": 0.02, "filter": "hp", "cut": 2500.0, "vol": 0.8},
		{"wave": Wave.NOISE, "at": 0.05, "len": 1.1, "am_hz": 26.0, "am": 0.9, "attack": 0.01, "decay": 0.35, "filter": "bp", "cut": 1600.0, "cut_end": 500.0, "q": 1.0, "vol": 0.45},
		{"wave": Wave.METAL, "at": 0.02, "len": 1.2, "hz": 210.0, "ratios": [1.0, 1.52, 2.27, 2.94, 3.86, 5.4], "amps": [1.0, 0.8, 0.6, 0.45, 0.35, 0.25], "damp": 1.4, "attack": 0.001, "decay": 0.4, "vol": 0.25},
		{"wave": Wave.SINE, "at": 0.1, "len": 1.6, "hz": 42.0, "hz_end": 30.0, "attack": 0.08, "decay": 0.6, "vol": 0.55},
	]}


## The boss victory fanfare: about four seconds in D major at 120 bpm, an original tune. A
## rising arpeggio pickup, a held high A over D, a climb to B over G, a stepping fall through
## A, a turn on A7, and a long D chord with a timpani roll, cymbal, and shimmer. Lead is FM
## brass doubled by a soft square an octave down; a filtered saw section holds the chords.
func _fanfare() -> Dictionary:
	# [start s, length s, Hz] for the lead line.
	var lead: Array[Array] = [
		[0.0, 0.12, 440.0], [0.12, 0.12, 587.33], [0.24, 0.12, 739.99], [0.36, 0.52, 880.0],
		[0.9, 0.14, 739.99], [1.04, 0.14, 880.0], [1.18, 0.6, 987.77],
		[1.8, 0.14, 880.0], [1.94, 0.14, 783.99], [2.08, 0.14, 739.99], [2.22, 0.42, 659.26],
		[2.66, 0.14, 440.0], [2.8, 0.14, 554.37], [2.94, 0.14, 659.26], [3.08, 1.3, 587.33],
	]
	# [start s, length s, [Hz...]] for the brass section; the lowest note also plays as bass.
	var chords: Array[Array] = [
		[0.36, 0.82, [146.83, 293.66, 369.99, 440.0]],
		[1.18, 0.62, [98.0, 196.0, 246.94, 293.66]],
		[1.8, 0.42, [82.41, 164.81, 196.0, 246.94]],
		[2.22, 0.44, [110.0, 220.0, 277.18, 329.63]],
		[2.66, 0.42, [110.0, 220.0, 277.18, 392.0]],
		[3.08, 1.4, [73.42, 146.83, 220.0, 293.66, 369.99, 440.0]],
	]
	var layers: Array[Dictionary] = []
	for n: Array in lead:
		var held: bool = n[1] > 0.3
		var decay: float = 0.9 if held else 0.18
		var vib: float = 0.006 if held else 0.0
		layers.append({"wave": Wave.FM, "at": n[0], "len": n[1] + 0.06, "hz": n[2], "fm_ratio": 1.0, "fm_index": 2.6, "fm_index_end": 1.1, "attack": 0.012, "decay": decay, "vib_hz": 5.5, "vib": vib, "vol": 0.55})
		layers.append({"wave": Wave.SQUARE, "at": n[0], "len": n[1] + 0.04, "hz": n[2] * 0.5, "attack": 0.006, "decay": decay, "filter": "lp", "cut": 2600.0, "cut_end": 1400.0, "vol": 0.16})
	for c: Array in chords:
		var notes: Array = c[2]
		for hz: float in notes:
			layers.append({"wave": Wave.SAW, "at": c[0], "len": c[1], "hz": hz, "attack": 0.025, "decay": c[1] * 1.4, "filter": "lp", "cut": 2200.0, "cut_end": 700.0, "q": 0.9, "vol": 0.1})
		layers.append({"wave": Wave.TRI, "at": c[0], "len": c[1], "hz": notes[0], "attack": 0.01, "decay": c[1], "vol": 0.3})
	# Timpani on each chord, a roll into the last one, then the big hit.
	var timpani: Array[Array] = [[0.36, 73.42, 0.8], [1.18, 98.0, 0.7], [2.22, 110.0, 0.7], [3.08, 73.42, 1.0]]
	for i: int in 6:
		timpani.append([2.66 + i * 0.07, 110.0, 0.25 + i * 0.07])
	for t: Array in timpani:
		layers.append({"wave": Wave.SINE, "at": t[0], "len": 0.7, "hz": t[1] * 1.5, "hz_end": t[1], "drop": 0.03, "attack": 0.001, "decay": 0.22, "vol": t[2]})
		layers.append({"wave": Wave.NOISE, "at": t[0], "len": 0.12, "attack": 0.0005, "decay": 0.025, "filter": "lp", "cut": 1500.0, "cut_end": 300.0, "vol": t[2] * 0.4})
	for at: float in [0.36, 1.18, 2.22]:
		layers.append({"wave": Wave.NOISE, "at": at, "len": 0.16, "attack": 0.0005, "decay": 0.04, "filter": "bp", "cut": 1900.0, "q": 0.9, "vol": 0.3})
	layers.append({"wave": Wave.METAL, "at": 3.08, "len": 1.6, "hz": 420.0, "ratios": [1.0, 1.48, 2.37, 3.11, 4.27, 5.86, 7.3], "amps": [0.6, 0.8, 0.9, 0.8, 0.7, 0.6, 0.5], "damp": 0.6, "attack": 0.001, "decay": 0.55, "vol": 0.14})
	layers.append({"wave": Wave.NOISE, "at": 3.08, "len": 1.6, "attack": 0.001, "decay": 0.5, "filter": "hp", "cut": 5500.0, "vol": 0.2})
	layers.append({"wave": Wave.SPARKLE, "at": 3.15, "len": 1.2, "hz": 2600.0, "hz_end": 7000.0, "grains": 6, "attack": 0.05, "decay": 0.45, "vol": 0.14})
	return {"level": -14.0, "drive": 0.7, "reverb": 0.35, "room": 1.3, "damp": 0.35, "layers": layers}


# --- Synthesis ---------------------------------------------------------------------------

func _render(spec: Dictionary, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var length: float = 0.0
	for layer: Dictionary in spec["layers"]:
		length = maxf(length, float(layer.get("at", 0.0)) + float(layer["len"]))
	var room := float(spec.get("room", 0.0))
	var x := PackedFloat32Array()
	x.resize(int((length + room) * RATE) + 1)
	for layer: Dictionary in spec["layers"]:
		_layer(x, layer, rng)
	_scale(x, 1.0 / maxf(_peak(x), 0.000001))
	var drive := float(spec.get("drive", 0.0))
	if drive > 0.0:
		var norm := 1.0 / tanh(drive)
		for i: int in x.size():
			x[i] = tanh(x[i] * drive) * norm
	var wet := float(spec.get("reverb", 0.0))
	if wet > 0.0 and room > 0.0:
		_reverb(x, wet, room, float(spec.get("damp", 0.3)))
	_dc_block(x)
	x = _trim(x)
	var gain := minf(db_to_linear(float(spec["level"]) + MIX_DB) / maxf(_loudness(x, RATE), 0.000001), PEAK_CAP / maxf(_peak(x), 0.000001))
	_scale(x, gain)
	return x


## Adds one layer into `out`. Keys [defaults]:
##   at [0] start s; len length s; wave [SINE] a Wave; vol [1].
##   hz [440] / hz_end [hz]: pitch glides exponentially over len, or with drop > 0 falls
##     from hz toward hz_end with time constant drop s (kicks and thumps).
##   attack [0.001] s linear rise; hold [0] s; decay [0] s exponential time constant (0 = flat).
##   swell [0]: 0..1, the envelope instead rises to its peak at that fraction of len, then falls.
##   filter [none] "lp", "hp", or "bp"; cut [1000] / cut_end [cut] Hz exponential sweep; q [0.707].
##   fm_ratio [2], fm_index [0] / fm_index_end [fm_index] (FM).
##   ratios / amps / damp [3] (METAL: inharmonic partials; higher ones die faster).
##   grains [4] (SPARKLE: overlapping sine grains, pitches between hz and hz_end).
##   vib_hz / vib [0] (pitch wobble, fraction of pitch); am_hz / am [0] (tremolo depth);
##   drive [0] layer saturation.
func _layer(out: PackedFloat32Array, l: Dictionary, rng: RandomNumberGenerator) -> void:
	var start := int(float(l.get("at", 0.0)) * RATE)
	var count := mini(int(float(l["len"]) * RATE), out.size() - start)
	var wave: int = l.get("wave", Wave.SINE)
	var vol := float(l.get("vol", 1.0))
	var hz0 := float(l.get("hz", 440.0))
	var hz1 := float(l.get("hz_end", hz0))
	var drop := float(l.get("drop", 0.0))
	var attack := maxf(float(l.get("attack", 0.001)), 1.0 / RATE)
	var hold := float(l.get("hold", 0.0))
	var decay := float(l.get("decay", 0.0))
	var swell := float(l.get("swell", 0.0))
	var filter: String = l.get("filter", "")
	var cut0 := float(l.get("cut", 1000.0))
	var cut1 := float(l.get("cut_end", cut0))
	var k := 1.0 / float(l.get("q", 0.707))
	var ratio := float(l.get("fm_ratio", 2.0))
	var idx0 := float(l.get("fm_index", 0.0))
	var idx1 := float(l.get("fm_index_end", idx0))
	var vib_hz := float(l.get("vib_hz", 0.0))
	var vib := float(l.get("vib", 0.0))
	var am_hz := float(l.get("am_hz", 0.0))
	var am := float(l.get("am", 0.0))
	var drive := float(l.get("drive", 0.0))
	var ratios: Array = l.get("ratios", [])
	var amps: Array = l.get("amps", [])
	var damp := float(l.get("damp", 3.0))
	var grains := int(l.get("grains", 4))
	var len_s := float(count) / RATE
	var tail_fade := clampf(len_s * LAYER_FADE_SHARE, EDGE_FADE_S, LAYER_FADE_MAX_S)
	var phase := rng.randf()
	var mod_phase: float = 0.0
	var ic1: float = 0.0
	var ic2: float = 0.0
	var partial_phase := PackedFloat32Array()
	partial_phase.resize(ratios.size())
	var amp_sum: float = 0.0
	for a: float in amps:
		amp_sum += a
	# SPARKLE grain slots: pitch, phase, age, life, delay (samples).
	var g_hz := PackedFloat32Array()
	var g_phase := PackedFloat32Array()
	var g_age := PackedInt32Array()
	var g_life := PackedInt32Array()
	var g_wait := PackedInt32Array()
	if wave == Wave.SPARKLE:
		g_hz.resize(grains)
		g_phase.resize(grains)
		g_age.resize(grains)
		g_life.resize(grains)
		g_wait.resize(grains)
		for g: int in grains:
			_new_grain(g, g_hz, g_life, g_wait, g_age, hz0, hz1, rng)
	var drive_norm := 1.0 / tanh(drive) if drive > 0.0 else 1.0
	for i: int in count:
		var ts := float(i) / RATE
		var u := float(i) / count
		var hz: float
		if drop > 0.0:
			hz = hz1 + (hz0 - hz1) * exp(-ts / drop)
		elif hz0 > 0.0 and hz1 > 0.0:
			hz = hz0 * pow(hz1 / hz0, u)
		else:
			hz = hz0
		if vib > 0.0:
			hz *= 1.0 + vib * sin(TAU * vib_hz * ts)
		var env: float
		if swell > 0.0:
			env = pow(u / swell, 2.0) if u < swell else pow((1.0 - u) / (1.0 - swell), 1.5)
		else:
			env = minf(1.0, ts / attack)
			if decay > 0.0 and ts > attack + hold:
				env *= exp(-(ts - attack - hold) / decay)
		var left := len_s - ts
		if left < tail_fade:
			env *= left / tail_fade
		if am > 0.0:
			env *= 1.0 - am * (0.5 + 0.5 * sin(TAU * am_hz * ts))
		phase += hz / RATE
		var v: float = 0.0
		match wave:
			Wave.SINE:
				v = sin(TAU * phase)
			Wave.TRI:
				v = 4.0 * absf(fposmod(phase, 1.0) - 0.5) - 1.0
			Wave.SAW:
				v = 2.0 * fposmod(phase, 1.0) - 1.0
			Wave.SQUARE:
				v = 1.0 if fposmod(phase, 1.0) < 0.5 else -1.0
			Wave.NOISE:
				v = rng.randf_range(-1.0, 1.0)
			Wave.FM:
				mod_phase += hz * ratio / RATE
				var index := idx1 + (idx0 - idx1) * pow(1.0 - u, 2.0)
				v = sin(TAU * phase + index * sin(TAU * mod_phase))
			Wave.METAL:
				for p: int in ratios.size():
					var r: float = ratios[p]
					partial_phase[p] += hz * r / RATE
					v += float(amps[p]) * sin(TAU * partial_phase[p]) * exp(-ts * damp * (r - 1.0))
				v /= amp_sum
			Wave.SPARKLE:
				for g: int in grains:
					if g_wait[g] > 0:
						g_wait[g] -= 1
						continue
					var gu := float(g_age[g]) / g_life[g]
					v += sin(TAU * g_phase[g]) * pow(sin(PI * gu), 2.0)
					g_phase[g] += g_hz[g] / RATE
					g_age[g] += 1
					if g_age[g] >= g_life[g]:
						_new_grain(g, g_hz, g_life, g_wait, g_age, hz0, hz1, rng)
				v /= sqrt(float(grains))
		if filter != "":
			var fc := minf(cut0 * pow(cut1 / cut0, u), RATE * 0.45)
			var gk := tan(PI * fc / RATE)
			var a1 := 1.0 / (1.0 + gk * (gk + k))
			var a2 := gk * a1
			var a3 := gk * a2
			var v3 := v - ic2
			var v1 := a1 * ic1 + a2 * v3
			var v2 := ic2 + a2 * ic1 + a3 * v3
			ic1 = 2.0 * v1 - ic1
			ic2 = 2.0 * v2 - ic2
			match filter:
				"lp":
					v = v2
				"bp":
					v = v1 * k
				"hp":
					v = v - k * v1 - v2
		if drive > 0.0:
			v = tanh(v * drive) * drive_norm
		out[start + i] += v * env * vol


func _new_grain(g: int, g_hz: PackedFloat32Array, g_life: PackedInt32Array, g_wait: PackedInt32Array, g_age: PackedInt32Array, lo: float, hi: float, rng: RandomNumberGenerator) -> void:
	g_hz[g] = lo * pow(hi / lo, rng.randf())
	g_life[g] = int(rng.randf_range(0.012, 0.04) * RATE)
	g_wait[g] = int(rng.randf_range(0.0, 0.03) * RATE)
	g_age[g] = 0


## A small mono room: four damped feedback combs into two allpasses (Schroeder), added wet.
func _reverb(x: PackedFloat32Array, wet: float, rt60: float, damp: float) -> void:
	var combs: Array[float] = [0.0297, 0.0371, 0.0411, 0.0437]
	var allpasses: Array[float] = [0.0051, 0.0017]
	var out := PackedFloat32Array()
	out.resize(x.size())
	for delay_s: float in combs:
		var n := int(delay_s * RATE)
		var buf := PackedFloat32Array()
		buf.resize(n)
		var feedback := pow(0.001, delay_s / rt60)
		var low: float = 0.0
		var at: int = 0
		for i: int in x.size():
			var y := buf[at]
			low = y * (1.0 - damp) + low * damp
			buf[at] = x[i] + low * feedback
			at = (at + 1) % n
			out[i] += y
	for delay_s: float in allpasses:
		var n := int(delay_s * RATE)
		var buf := PackedFloat32Array()
		buf.resize(n)
		var at: int = 0
		for i: int in x.size():
			var b := buf[at]
			var input := out[i]
			out[i] = b - input
			buf[at] = input + b * 0.5
			at = (at + 1) % n
	var scale := wet / combs.size()
	for i: int in x.size():
		x[i] += out[i] * scale


## One-pole high pass that removes DC left by asymmetric saturation.
func _dc_block(x: PackedFloat32Array) -> void:
	var r := exp(-TAU * DC_HZ / RATE)
	var prev_in: float = 0.0
	var prev_out: float = 0.0
	for i: int in x.size():
		var y := x[i] - prev_in + r * prev_out
		prev_in = x[i]
		prev_out = y
		x[i] = y


## Cuts trailing silence below TRIM_DB of the peak and fades the new end.
func _trim(x: PackedFloat32Array) -> PackedFloat32Array:
	var floor_amp := _peak(x) * db_to_linear(TRIM_DB)
	var last := x.size() - 1
	while last > 0 and absf(x[last]) < floor_amp:
		last -= 1
	var y := x.slice(0, last + 1)
	var fade := mini(int(EDGE_FADE_S * RATE), y.size())
	for i: int in fade:
		y[y.size() - 1 - i] *= float(i) / fade
	return y


func _peak(x: PackedFloat32Array) -> float:
	var p: float = 0.0
	for s: float in x:
		p = maxf(p, absf(s))
	return p


## RMS of the loudest WINDOW_S window (hop of a fifth of a window), after a high pass at
## LOUDNESS_HP_HZ so bass-heavy sounds are not judged louder than they sound.
func _loudness(samples: PackedFloat32Array, rate: int) -> float:
	var x := _high_pass(samples, LOUDNESS_HP_HZ, rate)
	var n := maxi(1, int(WINDOW_S * rate))
	var best: float = 0.0
	var start: int = 0
	while start < x.size():
		var sum: float = 0.0
		var end := mini(x.size(), start + n)
		for i: int in range(start, end):
			sum += x[i] * x[i]
		best = maxf(best, sum / n)
		start += maxi(1, n / 5)
	return sqrt(best)


## Two-pole (state-variable) high pass, returned as a copy.
func _high_pass(x: PackedFloat32Array, hz: float, rate: int) -> PackedFloat32Array:
	var y := PackedFloat32Array()
	y.resize(x.size())
	var g := tan(PI * hz / rate)
	var k := sqrt(2.0)
	var a1 := 1.0 / (1.0 + g * (g + k))
	var a2 := g * a1
	var a3 := g * a2
	var ic1: float = 0.0
	var ic2: float = 0.0
	for i: int in x.size():
		var v3 := x[i] - ic2
		var v1 := a1 * ic1 + a2 * v3
		var v2 := ic2 + a2 * ic1 + a3 * v3
		ic1 = 2.0 * v1 - ic1
		ic2 = 2.0 * v2 - ic2
		y[i] = x[i] - k * v1 - v2
	return y


func _scale(x: PackedFloat32Array, gain: float) -> void:
	for i: int in x.size():
		x[i] *= gain


## The original jingle renderer: linear pitch slides with a quick rise and a squared fall.
func _render_jingle(notes: Array, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var length: float = 0.0
	for note: Array in notes:
		length = maxf(length, float(note[0]) + float(note[1]))
	var samples := PackedFloat32Array()
	samples.resize(int(length * JINGLE_RATE) + 1)
	for note: Array in notes:
		var start := int(float(note[0]) * JINGLE_RATE)
		var count := int(float(note[1]) * JINGLE_RATE)
		var phase: float = 0.0
		for i: int in count:
			var t := float(i) / count
			var hz := lerpf(float(note[2]), float(note[3]), t)
			phase += hz / JINGLE_RATE
			var env := minf(1.0, t * 40.0) * pow(1.0 - t, 2.0)
			var v: float
			match int(note[4]):
				0: v = sin(TAU * phase)
				1: v = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
				2: v = rng.randf_range(-1.0, 1.0)
				_: v = 2.0 * fmod(phase, 1.0) - 1.0
			samples[start + i] += v * env * float(note[5])
	for i: int in samples.size():
		samples[i] = clampf(samples[i], -PEAK_CAP, PEAK_CAP)
	return samples


static func _save(samples: PackedFloat32Array, rate: int, path: String) -> void:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = bytes
	stream.save_to_wav(path)


func _report(file: String, x: PackedFloat32Array, rate: int) -> void:
	print("%-16s %5.2fs %6.1fdB %6.1fdB" % [file, float(x.size()) / rate, linear_to_db(_peak(x)), linear_to_db(_loudness(x, rate))])
