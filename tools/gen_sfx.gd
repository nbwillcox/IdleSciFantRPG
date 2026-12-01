extends SceneTree
## Synthesizes every sound effect, menu cue, and the boss fanfare into assets/audio/sfx/*.wav
## (ARCHITECTURE.md section 11). Pure code; no samples or third-party sounds.
##
## Sounds render in stereo at 44.1 kHz from layers: sine, triangle, saw, square, noise, FM,
## inharmonic metal partials, grain sparkle, and sparse crackle. Each layer has exponential pitch
## and amp envelopes, a swept state-variable filter (low, high, or band pass) or a bank of vowel
## formants, unison voices detuned and spread across the stereo field, a pan that can sweep,
## noise decorrelated between the channels, and optional sample-rate and bit crushing. The mix is
## then saturated and given early reflections, a ping-pong echo, a stereo Freeverb-style hall,
## and a high shelf of air, and is matched for loudness (the loudest 50 ms, bass-weighted) with
## peaks capped at -3 dBFS. Tonal parts are tuned to D major so overlapping sounds agree.
##
## Attack sounds render in a few variants each (name_1.wav, name_2.wav, ...), which
## data/audio.tres groups so Audio can rotate them.
##
## Usage: <godot_console> --headless --path . -s res://tools/gen_sfx.gd
##   -- --only=gunshot,slash   render only these
##   -- --reel                 (after --import) write build/sfx_preview/sfx_preview.wav: every
##                             sound, rapid-fire repeats, a boss fall as it plays in the game,
##                             then a real fight at 2x

const RATE: int = 44100
const OUT_DIR: String = "res://assets/audio/sfx/"
const REEL_DIR: String = "res://build/sfx_preview/"
const PEAK_CAP: float = 0.708 ## -3 dBFS. tests/test_sfx.gd holds every file under its limit.
const MIX_DB: float = -3.0 ## Headroom on every level so a busy fight stays under full scale (see the reel).
const EDGE_FADE_S: float = 0.004
const LAYER_FADE_SHARE: float = 0.2 ## Each layer fades out over its last 20% (4-40 ms) so cut tails never click.
const LAYER_FADE_MAX_S: float = 0.04
const WINDOW_S: float = 0.05 ## Loudness is the loudest 50 ms window's RMS (both channels).
const TRIM_DB: float = -44.0
## Transient-heavy sounds may run up to CLIP_HEADROOM_DB over the peak cap into a soft clipper
## (linear below CLIP_KNEE of the cap, a tanh curve above that never passes it), so a gunshot's
## crack does not hold its body down.
const CLIP_HEADROOM_DB: float = 4.0
const CLIP_KNEE: float = 0.6
const LOUDNESS_HP_HZ: float = 120.0 ## Loudness ignores the deep bass, which the ear hears less.
const DC_HZ: float = 25.0
const SEED: int = 2026
const CRACKLE_DECAY_S: float = 0.0012
const AIR_HZ: float = 7000.0
const EARLY_LP_HZ: float = 5000.0
## Stereo Freeverb tunings at 44.1 kHz (samples): eight combs and four allpasses per side, the
## right side offset by STEREO_SPREAD.
const COMB_TUNING: Array[int] = [1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617]
const ALLPASS_TUNING: Array[int] = [556, 441, 341, 225]
const STEREO_SPREAD: int = 23
## Early reflections: [delay s, pan, gain].
const EARLY_TAPS: Array[Array] = [[0.0071, -0.6, 0.8], [0.0113, 0.7, 0.7], [0.0167, -0.3, 0.55],
	[0.0213, 0.5, 0.5], [0.0281, -0.8, 0.4], [0.0337, 0.2, 0.33], [0.0419, -0.4, 0.25]]
const ECHO_TAPS_MAX: int = 8

enum Wave { SINE, TRI, SAW, SQUARE, NOISE, FM, METAL, SPARKLE, CRACKLE }
const NO_FILTER: int = -1
const LP: int = 0
const BP: int = 1
const HP: int = 2
const FILTERS: Dictionary[String, int] = {"lp": LP, "bp": BP, "hp": HP}

## Every sound and how many variants of each to render.
const VARIANTS: Dictionary[String, int] = {
	"gunshot": 3, "slash": 3, "spell": 3,
	"enemy_strike": 3, "enemy_zap": 3, "enemy_hex": 3, "boss_slam": 2,
	"hit": 1, "dodge": 2, "absorb": 2, "ko_enemy": 2, "ko_party": 1,
	"skill": 1, "skill_sweep": 1, "shield": 1, "heal": 1, "summon": 1, "enrage": 1, "boss": 1,
	"boss_crash": 2, "boss_rumble": 1, "boss_burst": 3, "boss_charge": 1, "boss_explode": 1,
	"boss_fanfare": 1,
	"victory": 1, "wipe": 1, "drop": 1, "drop_rare": 1, "artifact": 1, "gold": 1,
	"level_up": 1, "click": 1, "recruit": 1, "ascend": 1,
	# The endgame pass (ARCHITECTURE.md section 21, change 89).
	"menu_open": 1, "menu_confirm": 1, "menu_cancel": 1, "item_heal": 1, "item_revive": 1, "item_bomb": 1,
	"rift_open": 1, "rift_close": 1, "transcend": 1, "star_buy": 1, "forge_ok": 1, "forge_fail": 1,
	"mastery": 1, "awaken": 1, "lore": 1, "expedition_back": 1,
}

## Notes (Hz) of D major used by the tonal sounds.
const D3: float = 146.83
const A3: float = 220.0
const D4: float = 293.66
const FS4: float = 369.99
const A4: float = 440.0
const D5: float = 587.33
const E5: float = 659.26
const FS5: float = 739.99
const A5: float = 880.0
const B5: float = 987.77
const D6: float = 1174.66
const E6: float = 1318.51
const FS6: float = 1479.98
const A6: float = 1760.0
const B6: float = 1975.53
const D7: float = 2349.32
const E7: float = 2637.02
const A7: float = 3520.0
## Vowel formants [Hz, Q, gain] for choir layers: an open "ah" and a darker "oh".
const AH: Array[Array] = [[700.0, 6.0, 1.0], [1220.0, 8.0, 0.55], [2600.0, 10.0, 0.3]]
const OH: Array[Array] = [[450.0, 6.0, 1.0], [800.0, 8.0, 0.5], [2830.0, 12.0, 0.15]]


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
	print("%-16s %6s %8s %8s %6s" % ["file", "length", "peak", "loud", "corr"])
	for sfx_name: String in VARIANTS:
		if not only.is_empty() and sfx_name not in only:
			continue
		var count := VARIANTS[sfx_name]
		for v: int in count:
			var rng := RandomNumberGenerator.new()
			rng.seed = SEED + hash(sfx_name) + v * 7919
			var spec: Dictionary = call("_sfx_" + sfx_name, v)
			var stereo := _render(spec, rng)
			var file := sfx_name + ("_%d" % (v + 1) if count > 1 else "")
			_save(stereo[0], stereo[1], OUT_DIR + file + ".wav")
			_report(file, stereo[0], stereo[1])
	quit(0)


# --- Sound designs -----------------------------------------------------------------------
# A sound is {layers, drive, early, echo, reverb, room, damp, predelay, air, level}: layers sum,
# the mix is normalized and saturated (drive), early reflections (early = level), a ping-pong
# echo (echo = {time, feedback, mix}), and a stereo hall (reverb = wet level, room = RT60 s, damp
# = high damping 0..1, predelay s) are added, air lifts the highs, and the result is scaled so
# its loudest 50 ms reach `level` dBFS RMS unless the peak cap comes first. Layer keys are
# documented on _layer().

## Ranged party attack: a mechanical click, a sharp crack, a punchy body and sub kick, a faint
## energy zing, and a wide room tail with slapback reflections.
func _sfx_gunshot(v: int) -> Dictionary:
	var p: float = [1.0, 0.92, 1.08][v]
	return {"level": -12.0, "drive": 2.4, "early": 0.35, "reverb": 0.16, "room": 0.7, "damp": 0.45, "predelay": 0.008, "air": 0.15, "layers": [
		{"wave": Wave.NOISE, "len": 0.005, "attack": 0.0001, "decay": 0.0012, "filter": "hp", "cut": 3000.0, "vol": 2.0},
		{"wave": Wave.NOISE, "len": 0.035, "attack": 0.0002, "decay": 0.005, "filter": "bp", "cut": 3600.0 * p, "cut_end": 1800.0 * p, "q": 0.8, "drive": 2.0, "vol": 2.2},
		{"wave": Wave.NOISE, "len": 0.2, "attack": 0.0004, "decay": 0.026, "filter": "lp", "cut": 4600.0, "cut_end": 650.0, "width": 0.3, "vol": 1.7},
		{"wave": Wave.NOISE, "len": 0.14, "attack": 0.0005, "decay": 0.03, "filter": "bp", "cut": 950.0 * p, "cut_end": 480.0 * p, "q": 0.8, "vol": 1.3},
		{"wave": Wave.SINE, "len": 0.24, "hz": 190.0 * p, "hz_end": 46.0 * p, "drop": 0.02, "attack": 0.0005, "decay": 0.045, "vol": 0.7},
		{"wave": Wave.FM, "len": 0.13, "hz": 2400.0 * p, "hz_end": 900.0 * p, "fm_ratio": 1.5, "fm_index": 2.0, "fm_index_end": 0.0, "attack": 0.0008, "decay": 0.04, "pan": 0.2, "vol": 0.12},
		{"wave": Wave.NOISE, "at": 0.012, "len": 0.6, "attack": 0.01, "decay": 0.14, "filter": "lp", "cut": 1600.0, "cut_end": 240.0, "width": 0.9, "vol": 0.24},
	]}


## Melee party attack: an energy-blade swish sweeping across the stereo field into an impact, a
## ringing metal shing, and a bright sizzle.
func _sfx_slash(v: int) -> Dictionary:
	var p: float = [1.0, 0.9, 1.12][v]
	var at: float = [0.065, 0.075, 0.06][v]
	return {"level": -12.0, "drive": 1.4, "early": 0.15, "reverb": 0.2, "room": 0.6, "damp": 0.3, "air": 0.2, "layers": [
		{"wave": Wave.NOISE, "len": at + 0.03, "swell": 0.75, "filter": "bp", "cut": 600.0 * p, "cut_end": 4500.0 * p, "q": 1.4, "pan": -0.6, "pan_end": 0.6, "width": 0.4, "vol": 0.8},
		{"wave": Wave.NOISE, "len": at + 0.02, "swell": 0.85, "filter": "hp", "cut": 6000.0, "pan": -0.6, "pan_end": 0.6, "vol": 0.25},
		{"wave": Wave.SAW, "len": at + 0.05, "hz": 220.0 * p, "hz_end": 330.0 * p, "swell": 0.8, "voices": 2, "detune": 14.0, "spread": 0.5, "filter": "lp", "cut": 1200.0, "cut_end": 3200.0, "vol": 0.12},
		{"wave": Wave.NOISE, "at": at, "len": 0.11, "attack": 0.0004, "decay": 0.014, "filter": "lp", "cut": 6000.0, "cut_end": 900.0, "vol": 0.9},
		{"wave": Wave.SINE, "at": at, "len": 0.16, "hz": 160.0 * p, "hz_end": 55.0, "drop": 0.025, "attack": 0.0005, "decay": 0.035, "vol": 0.35},
		{"wave": Wave.METAL, "at": at, "len": 0.5, "hz": 1250.0 * p, "ratios": [1.0, 2.32, 3.86, 5.21, 6.9], "amps": [1.0, 0.7, 0.5, 0.35, 0.25], "damp": 2.5, "attack": 0.0005, "decay": 0.2, "voices": 2, "detune": 8.0, "spread": 0.6, "vol": 0.45},
		{"wave": Wave.NOISE, "at": at, "len": 0.25, "attack": 0.001, "decay": 0.07, "filter": "bp", "cut": 7000.0 * p, "q": 6.0, "width": 0.6, "vol": 0.4},
	]}


## Caster party attack: a rising FM sweep and swirl into a soft impact, then a bell chord with
## sparkle that echoes from side to side.
func _sfx_spell(v: int) -> Dictionary:
	var root: float = [D6, E6, FS6][v]
	return {"level": -13.0, "drive": 0.0, "echo": {"time": 0.11, "feedback": 0.3, "mix": 0.22}, "reverb": 0.33, "room": 0.8, "damp": 0.25, "air": 0.2, "layers": [
		{"wave": Wave.FM, "len": 0.18, "hz": root * 0.25, "hz_end": root * 0.75, "fm_ratio": 2.0, "fm_index": 2.2, "fm_index_end": 0.5, "attack": 0.012, "hold": 0.05, "decay": 0.05, "voices": 3, "detune": 15.0, "spread": 0.7, "vol": 0.4},
		{"wave": Wave.NOISE, "len": 0.12, "swell": 0.85, "filter": "bp", "cut": 800.0, "cut_end": 6000.0, "q": 3.0, "pan": -0.5, "pan_end": 0.5, "vol": 0.25},
		{"wave": Wave.NOISE, "at": 0.08, "len": 0.15, "attack": 0.001, "decay": 0.03, "filter": "lp", "cut": 1500.0, "cut_end": 200.0, "vol": 0.45},
		{"wave": Wave.SINE, "at": 0.08, "len": 0.2, "hz": 180.0, "hz_end": 60.0, "drop": 0.03, "attack": 0.001, "decay": 0.05, "vol": 0.35},
		{"wave": Wave.FM, "at": 0.08, "len": 0.8, "hz": root, "fm_ratio": 3.5, "fm_index": 2.6, "fm_index_end": 0.1, "attack": 0.001, "decay": 0.25, "voices": 2, "detune": 6.0, "spread": 0.5, "vol": 0.38},
		{"wave": Wave.FM, "at": 0.08, "len": 0.6, "hz": root * 1.5, "fm_ratio": 1.4, "fm_index": 1.2, "fm_index_end": 0.0, "attack": 0.001, "decay": 0.18, "pan": 0.3, "vol": 0.2},
		{"wave": Wave.FM, "at": 0.09, "len": 0.5, "hz": root * 2.0, "fm_ratio": 1.0, "fm_index": 0.8, "fm_index_end": 0.0, "attack": 0.001, "decay": 0.14, "pan": -0.3, "vol": 0.12},
		{"wave": Wave.SPARKLE, "at": 0.06, "len": 0.5, "hz": 3500.0, "hz_end": 9000.0, "grains": 8, "attack": 0.01, "decay": 0.2, "width": 1.0, "vol": 0.35},
	]}


## Melee enemy attack: a swipe from the right into a crunchy, heavy impact with a bony crackle.
func _sfx_enemy_strike(v: int) -> Dictionary:
	var p: float = [1.0, 0.88, 1.1][v]
	return {"level": -12.0, "drive": 2.0, "early": 0.2, "reverb": 0.14, "room": 0.5, "damp": 0.45, "layers": [
		{"wave": Wave.NOISE, "len": 0.06, "swell": 0.8, "filter": "bp", "cut": 300.0, "cut_end": 1800.0, "q": 1.3, "pan": 0.5, "pan_end": -0.3, "vol": 0.45},
		{"wave": Wave.NOISE, "at": 0.045, "len": 0.14, "attack": 0.0005, "decay": 0.025, "filter": "lp", "cut": 3200.0, "cut_end": 500.0, "drive": 3.0, "width": 0.3, "vol": 0.9},
		{"wave": Wave.CRACKLE, "at": 0.045, "len": 0.12, "density": 450.0, "attack": 0.0005, "decay": 0.04, "filter": "bp", "cut": 2500.0, "q": 1.2, "width": 0.6, "vol": 0.6},
		{"wave": Wave.SINE, "at": 0.045, "len": 0.25, "hz": 120.0 * p, "hz_end": 40.0, "drop": 0.035, "attack": 0.0005, "decay": 0.07, "vol": 1.0},
		{"wave": Wave.METAL, "at": 0.045, "len": 0.25, "hz": 640.0 * p, "ratios": [1.0, 1.73, 2.91, 4.07], "amps": [1.0, 0.6, 0.4, 0.25], "damp": 6.0, "attack": 0.0005, "decay": 0.07, "vol": 0.18},
	]}


## Ranged enemy attack: a falling laser pew with a ring-modulated edge and a short slap echo.
func _sfx_enemy_zap(v: int) -> Dictionary:
	var p: float = [1.0, 0.9, 1.12][v]
	return {"level": -14.0, "drive": 1.6, "echo": {"time": 0.06, "feedback": 0.2, "mix": 0.15}, "reverb": 0.18, "room": 0.5, "damp": 0.3, "layers": [
		{"wave": Wave.SQUARE, "len": 0.17, "hz": 2600.0 * p, "hz_end": 260.0 * p, "attack": 0.0008, "decay": 0.07, "filter": "lp", "cut": 7000.0, "cut_end": 1400.0, "q": 1.4, "voices": 2, "detune": 20.0, "spread": 0.5, "vol": 0.4},
		{"wave": Wave.SAW, "len": 0.15, "hz": 2650.0 * p, "hz_end": 250.0 * p, "attack": 0.0008, "decay": 0.06, "filter": "lp", "cut": 5000.0, "cut_end": 1000.0, "vol": 0.22},
		{"wave": Wave.SINE, "len": 0.12, "hz": 3000.0 * p, "hz_end": 400.0 * p, "am_hz": 1700.0, "am": 1.0, "attack": 0.0008, "decay": 0.04, "vol": 0.18},
		{"wave": Wave.NOISE, "len": 0.04, "attack": 0.0003, "decay": 0.008, "filter": "hp", "cut": 3500.0, "vol": 0.5},
		{"wave": Wave.SINE, "len": 0.12, "hz": 700.0 * p, "hz_end": 110.0, "drop": 0.02, "attack": 0.0005, "decay": 0.035, "vol": 0.4},
	]}


## Caster enemy attack: a reverse swell into a dark, dissonant FM hex with a low impact.
func _sfx_enemy_hex(v: int) -> Dictionary:
	var p: float = [1.0, 0.92, 1.09][v]
	return {"level": -13.0, "drive": 1.4, "reverb": 0.3, "room": 0.75, "damp": 0.3, "layers": [
		{"wave": Wave.NOISE, "len": 0.2, "swell": 0.92, "filter": "bp", "cut": 400.0, "cut_end": 2500.0, "q": 2.5, "width": 0.7, "vol": 0.4},
		{"wave": Wave.FM, "at": 0.12, "len": 0.4, "hz": 240.0 * p, "hz_end": 150.0 * p, "fm_ratio": 1.414, "fm_index": 4.5, "fm_index_end": 1.2, "vib_hz": 7.0, "vib": 0.025, "attack": 0.004, "decay": 0.16, "voices": 2, "detune": 25.0, "spread": 0.8, "vol": 0.55},
		{"wave": Wave.FM, "at": 0.12, "len": 0.35, "hz": 252.0 * p, "hz_end": 158.0 * p, "fm_ratio": 2.21, "fm_index": 2.0, "fm_index_end": 0.5, "attack": 0.004, "decay": 0.14, "vol": 0.3},
		{"wave": Wave.NOISE, "at": 0.12, "len": 0.12, "attack": 0.001, "decay": 0.03, "filter": "lp", "cut": 1500.0, "cut_end": 300.0, "vol": 0.45},
		{"wave": Wave.SINE, "at": 0.12, "len": 0.3, "hz": 90.0 * p, "hz_end": 45.0, "drop": 0.05, "attack": 0.001, "decay": 0.08, "vol": 0.4},
	]}


## Boss attack: a heavy whoosh into a colossal slam: sub drop, body, crack, metal crash, and
## debris raining across the field.
func _sfx_boss_slam(v: int) -> Dictionary:
	var p: float = [1.0, 0.9][v]
	return {"level": -14.0, "drive": 2.6, "early": 0.3, "reverb": 0.3, "room": 0.8, "damp": 0.45, "layers": [
		{"wave": Wave.NOISE, "len": 0.1, "swell": 0.8, "filter": "bp", "cut": 200.0, "cut_end": 1200.0, "q": 1.2, "width": 0.5, "vol": 0.5},
		{"wave": Wave.SINE, "at": 0.08, "len": 0.7, "hz": 95.0 * p, "hz_end": 28.0, "drop": 0.07, "attack": 0.001, "decay": 0.2, "vol": 0.8},
		{"wave": Wave.NOISE, "at": 0.08, "len": 0.55, "attack": 0.0006, "decay": 0.08, "filter": "lp", "cut": 4000.0, "cut_end": 180.0, "width": 0.4, "vol": 1.0},
		{"wave": Wave.NOISE, "at": 0.08, "len": 0.05, "attack": 0.0003, "decay": 0.01, "filter": "bp", "cut": 1800.0, "q": 1.0, "vol": 0.6},
		{"wave": Wave.METAL, "at": 0.08, "len": 0.7, "hz": 330.0 * p, "ratios": [1.0, 1.59, 2.14, 2.66, 3.62, 4.9], "amps": [1.0, 0.8, 0.7, 0.5, 0.35, 0.25], "damp": 2.5, "attack": 0.0005, "decay": 0.32, "voices": 2, "detune": 10.0, "spread": 0.8, "vol": 0.26},
		{"wave": Wave.CRACKLE, "at": 0.1, "len": 0.5, "density": 140.0, "attack": 0.01, "decay": 0.18, "filter": "bp", "cut": 3000.0, "cut_end": 1200.0, "q": 1.0, "width": 1.0, "vol": 0.45},
	]}


## An attack whose attacker is unknown: a plain impact with a short stereo tail.
func _sfx_hit(_v: int) -> Dictionary:
	return {"level": -14.0, "drive": 1.8, "early": 0.2, "reverb": 0.12, "room": 0.45, "damp": 0.4, "layers": [
		{"wave": Wave.NOISE, "len": 0.12, "attack": 0.0004, "decay": 0.02, "filter": "lp", "cut": 3000.0, "cut_end": 500.0, "width": 0.3, "vol": 0.9},
		{"wave": Wave.SINE, "len": 0.18, "hz": 140.0, "hz_end": 50.0, "drop": 0.025, "attack": 0.0005, "decay": 0.05, "vol": 0.8},
	]}


## A dodge: a quick falling whiff that passes from one side to the other.
func _sfx_dodge(v: int) -> Dictionary:
	var p: float = [1.0, 0.85][v]
	var side: float = [1.0, -1.0][v]
	return {"level": -18.0, "drive": 0.0, "reverb": 0.1, "room": 0.35, "damp": 0.3, "layers": [
		{"wave": Wave.NOISE, "len": 0.18, "swell": 0.35, "filter": "bp", "cut": 3200.0 * p, "cut_end": 800.0 * p, "q": 2.2, "pan": -0.4 * side, "pan_end": 0.6 * side, "width": 0.3, "vol": 0.7},
		{"wave": Wave.NOISE, "len": 0.14, "swell": 0.3, "filter": "hp", "cut": 5500.0, "pan": -0.4 * side, "pan_end": 0.6 * side, "vol": 0.2},
	]}


## A shield soaks a hit: a bright deflect ping, an energy buzz, and a soft thump.
func _sfx_absorb(v: int) -> Dictionary:
	var hz: float = [1700.0, 1900.0][v]
	return {"level": -16.0, "drive": 0.0, "echo": {"time": 0.07, "feedback": 0.25, "mix": 0.15}, "reverb": 0.2, "room": 0.6, "damp": 0.2, "air": 0.2, "layers": [
		{"wave": Wave.FM, "len": 0.28, "hz": hz, "fm_ratio": 1.41, "fm_index": 2.2, "fm_index_end": 0.0, "attack": 0.0005, "decay": 0.07, "voices": 2, "detune": 10.0, "spread": 0.6, "vol": 0.6},
		{"wave": Wave.NOISE, "len": 0.12, "attack": 0.001, "decay": 0.04, "am_hz": 90.0, "am": 0.8, "filter": "bp", "cut": 2500.0, "q": 3.0, "vol": 0.2},
		{"wave": Wave.NOISE, "len": 0.05, "attack": 0.0003, "decay": 0.008, "filter": "hp", "cut": 5000.0, "vol": 0.5},
		{"wave": Wave.SINE, "len": 0.1, "hz": 220.0, "hz_end": 120.0, "drop": 0.02, "attack": 0.0005, "decay": 0.03, "vol": 0.4},
	]}


## An enemy falls: a crunchy pop and low boom, a bit-crushed glitch falling away as it derezzes,
## and crackling debris scattering in stereo.
func _sfx_ko_enemy(v: int) -> Dictionary:
	var p: float = [1.0, 0.85][v]
	return {"level": -12.0, "drive": 2.0, "reverb": 0.25, "room": 0.8, "damp": 0.4, "air": 0.1, "layers": [
		{"wave": Wave.NOISE, "len": 0.3, "attack": 0.001, "decay": 0.06, "filter": "lp", "cut": 5000.0, "cut_end": 300.0, "drive": 2.0, "width": 0.4, "vol": 0.8},
		{"wave": Wave.SINE, "len": 0.4, "hz": 120.0 * p, "hz_end": 35.0, "drop": 0.05, "attack": 0.001, "decay": 0.12, "vol": 0.9},
		{"wave": Wave.SQUARE, "at": 0.02, "len": 0.36, "hz": 1800.0 * p, "hz_end": 120.0 * p, "attack": 0.002, "decay": 0.15, "crush": 3000.0, "bits": 5, "filter": "lp", "cut": 5000.0, "cut_end": 900.0, "vol": 0.22},
		{"wave": Wave.CRACKLE, "at": 0.03, "len": 0.4, "density": 260.0, "attack": 0.002, "decay": 0.12, "filter": "bp", "cut": 2500.0, "q": 1.2, "width": 1.0, "vol": 0.5},
		{"wave": Wave.SPARKLE, "at": 0.02, "len": 0.3, "hz": 2000.0, "hz_end": 5000.0, "grains": 6, "attack": 0.002, "decay": 0.15, "width": 0.8, "vol": 0.15},
	]}


## A party unit falls: a power-down whine over a falling minor third, a thud, and static.
func _sfx_ko_party(_v: int) -> Dictionary:
	return {"level": -14.0, "drive": 1.2, "reverb": 0.3, "room": 0.9, "damp": 0.3, "layers": [
		{"wave": Wave.SAW, "len": 0.6, "hz": 700.0, "hz_end": 70.0, "attack": 0.005, "decay": 0.25, "filter": "lp", "cut": 3000.0, "cut_end": 300.0, "q": 1.5, "voices": 2, "detune": 12.0, "spread": 0.5, "vol": 0.5},
		{"wave": Wave.FM, "len": 0.25, "hz": FS5, "fm_ratio": 1.0, "fm_index": 1.0, "fm_index_end": 0.0, "attack": 0.002, "decay": 0.08, "pan": -0.2, "vol": 0.12},
		{"wave": Wave.FM, "at": 0.12, "len": 0.4, "hz": D5, "fm_ratio": 1.0, "fm_index": 1.0, "fm_index_end": 0.0, "attack": 0.002, "decay": 0.14, "pan": 0.2, "vol": 0.12},
		{"wave": Wave.SINE, "len": 0.3, "hz": 100.0, "hz_end": 40.0, "drop": 0.05, "attack": 0.001, "decay": 0.1, "vol": 0.6},
		{"wave": Wave.NOISE, "len": 0.3, "am_hz": 30.0, "am": 0.9, "attack": 0.002, "decay": 0.1, "filter": "bp", "cut": 1800.0, "q": 1.0, "width": 0.6, "vol": 0.2},
	]}


## Skill cue (multi-hit skills and the fallback): a wide power-up that rings out at the top.
func _sfx_skill(_v: int) -> Dictionary:
	return {"level": -16.0, "drive": 0.0, "echo": {"time": 0.09, "feedback": 0.3, "mix": 0.2}, "reverb": 0.3, "room": 0.8, "damp": 0.3, "air": 0.2, "layers": [
		{"wave": Wave.SAW, "len": 0.24, "hz": A3, "hz_end": A5, "attack": 0.03, "hold": 0.12, "decay": 0.05, "filter": "lp", "cut": 600.0, "cut_end": 6000.0, "q": 2.5, "voices": 3, "detune": 18.0, "spread": 0.8, "vol": 0.42},
		{"wave": Wave.FM, "at": 0.2, "len": 0.45, "hz": A6, "fm_ratio": 3.5, "fm_index": 1.8, "fm_index_end": 0.0, "attack": 0.001, "decay": 0.14, "vol": 0.2},
		{"wave": Wave.SPARKLE, "at": 0.12, "len": 0.35, "hz": 4000.0, "hz_end": 9000.0, "grains": 6, "attack": 0.01, "decay": 0.12, "width": 1.0, "vol": 0.3},
	]}


## Area skills (Cleave, Hex Burst, Void Sweep, and the Blitz start): a wide energy wave that
## sweeps across the field and lands with a low boom.
func _sfx_skill_sweep(_v: int) -> Dictionary:
	return {"level": -15.0, "drive": 1.2, "reverb": 0.3, "room": 0.9, "damp": 0.3, "air": 0.15, "layers": [
		{"wave": Wave.NOISE, "len": 0.45, "swell": 0.55, "filter": "bp", "cut": 250.0, "cut_end": 3500.0, "q": 1.4, "pan": -0.8, "pan_end": 0.8, "width": 0.5, "vol": 0.8},
		{"wave": Wave.SAW, "len": 0.45, "hz": 110.0, "hz_end": 330.0, "swell": 0.55, "filter": "lp", "cut": 500.0, "cut_end": 2500.0, "q": 3.0, "voices": 3, "detune": 20.0, "spread": 0.9, "vol": 0.3},
		{"wave": Wave.NOISE, "len": 0.4, "swell": 0.6, "filter": "hp", "cut": 4500.0, "pan": -0.8, "pan_end": 0.8, "vol": 0.2},
		{"wave": Wave.SINE, "at": 0.24, "len": 0.35, "hz": 90.0, "hz_end": 40.0, "drop": 0.05, "attack": 0.002, "decay": 0.1, "vol": 0.4},
	]}


## A shield goes up: a humming barrier with a rising tone, a crystalline ring, and shimmer.
func _sfx_shield(_v: int) -> Dictionary:
	return {"level": -15.0, "drive": 0.0, "echo": {"time": 0.12, "feedback": 0.3, "mix": 0.18}, "reverb": 0.35, "room": 1.0, "damp": 0.2, "air": 0.2, "layers": [
		{"wave": Wave.FM, "len": 0.75, "hz": 165.0, "fm_ratio": 2.0, "fm_index": 1.6, "attack": 0.04, "hold": 0.25, "decay": 0.18, "am_hz": 14.0, "am": 0.5, "voices": 2, "detune": 8.0, "spread": 0.8, "vol": 0.5},
		{"wave": Wave.SINE, "len": 0.5, "hz": A4, "hz_end": 1320.0, "vib_hz": 9.0, "vib": 0.01, "attack": 0.03, "decay": 0.18, "vol": 0.25},
		{"wave": Wave.METAL, "at": 0.06, "len": 0.6, "hz": A5, "ratios": [1.0, 2.0, 3.01, 4.02], "amps": [1.0, 0.5, 0.33, 0.25], "damp": 2.0, "attack": 0.001, "decay": 0.25, "voices": 2, "detune": 6.0, "spread": 0.7, "vol": 0.2},
		{"wave": Wave.SPARKLE, "at": 0.05, "len": 0.55, "hz": 4000.0, "hz_end": 10000.0, "grains": 6, "attack": 0.01, "decay": 0.2, "width": 1.0, "vol": 0.25},
	]}


## A heal: three soft bell notes rising through D major over a warm pad, with sparkle and echo.
func _sfx_heal(_v: int) -> Dictionary:
	return {"level": -16.0, "drive": 0.0, "echo": {"time": 0.13, "feedback": 0.35, "mix": 0.25}, "reverb": 0.4, "room": 1.3, "damp": 0.2, "air": 0.2, "layers": [
		{"wave": Wave.FM, "len": 0.35, "hz": D6, "fm_ratio": 1.0, "fm_index": 0.8, "fm_index_end": 0.0, "attack": 0.002, "decay": 0.12, "voices": 2, "detune": 5.0, "spread": 0.5, "pan": -0.3, "vol": 0.35},
		{"wave": Wave.FM, "at": 0.09, "len": 0.35, "hz": FS6, "fm_ratio": 1.0, "fm_index": 0.8, "fm_index_end": 0.0, "attack": 0.002, "decay": 0.12, "voices": 2, "detune": 5.0, "spread": 0.5, "pan": 0.3, "vol": 0.35},
		{"wave": Wave.FM, "at": 0.18, "len": 0.5, "hz": A6, "hz_end": D7, "fm_ratio": 1.0, "fm_index": 0.8, "fm_index_end": 0.0, "attack": 0.002, "decay": 0.2, "voices": 2, "detune": 5.0, "spread": 0.5, "vol": 0.35},
		{"wave": Wave.SAW, "len": 0.7, "hz": D5, "swell": 0.3, "voices": 4, "detune": 12.0, "spread": 1.0, "filter": "lp", "cut": 1500.0, "vol": 0.06},
		{"wave": Wave.SAW, "len": 0.7, "hz": A5, "swell": 0.3, "voices": 4, "detune": 12.0, "spread": 1.0, "filter": "lp", "cut": 1500.0, "vol": 0.05},
		{"wave": Wave.SPARKLE, "at": 0.15, "len": 0.5, "hz": 3000.0, "hz_end": 8000.0, "grains": 6, "attack": 0.01, "decay": 0.18, "width": 1.0, "vol": 0.25},
	]}


## Rift Call: a portal tearing open, sucking in air, and something heavy stepping through.
func _sfx_summon(_v: int) -> Dictionary:
	return {"level": -13.0, "drive": 1.3, "reverb": 0.45, "room": 1.4, "damp": 0.3, "layers": [
		{"wave": Wave.NOISE, "len": 0.9, "swell": 0.4, "filter": "bp", "cut": 3500.0, "cut_end": 180.0, "q": 5.0, "width": 0.8, "vol": 0.7},
		{"wave": Wave.FM, "len": 0.9, "hz": 110.0, "hz_end": 55.0, "fm_ratio": 1.5, "fm_index": 3.0, "fm_index_end": 1.0, "vib_hz": 5.0, "vib": 0.06, "attack": 0.08, "decay": 0.35, "voices": 2, "detune": 20.0, "spread": 0.8, "vol": 0.45},
		{"wave": Wave.SINE, "len": 0.8, "hz": 300.0, "hz_end": 1200.0, "swell": 0.7, "vib_hz": 6.0, "vib": 0.02, "vol": 0.2},
		{"wave": Wave.CRACKLE, "len": 0.6, "density": 90.0, "swell": 0.8, "filter": "bp", "cut": 2200.0, "q": 1.5, "width": 1.0, "vol": 0.3},
		{"wave": Wave.SINE, "at": 0.55, "len": 0.4, "hz": 90.0, "hz_end": 35.0, "drop": 0.05, "attack": 0.001, "decay": 0.12, "vol": 0.6},
	]}


## Enrage (Null Fury, Overclock): a wide, distorted roar with a growl and a sub.
func _sfx_enrage(_v: int) -> Dictionary:
	return {"level": -12.0, "drive": 3.5, "reverb": 0.25, "room": 0.9, "damp": 0.4, "layers": [
		{"wave": Wave.SAW, "len": 0.75, "hz": 82.0, "hz_end": 70.0, "vib_hz": 6.0, "vib": 0.04, "attack": 0.06, "hold": 0.25, "decay": 0.2, "filter": "lp", "cut": 600.0, "cut_end": 1800.0, "q": 2.0, "voices": 3, "detune": 30.0, "spread": 0.9, "vol": 0.6},
		{"wave": Wave.NOISE, "len": 0.7, "am_hz": 22.0, "am": 0.8, "attack": 0.06, "decay": 0.25, "filter": "bp", "cut": 700.0, "q": 1.5, "width": 0.6, "vol": 0.4},
		{"wave": Wave.SINE, "len": 0.7, "hz": 55.0, "attack": 0.05, "decay": 0.3, "vol": 0.5},
	]}


## A boss stage begins: two cinematic brass braams a half step apart (D falling to C sharp), a
## gong, a sub drop, and a dark choir swelling under them.
func _sfx_boss(_v: int) -> Dictionary:
	var braam := func(at: float, root: float, length: float) -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		for note: Array in [[root, 0.5], [root * 1.5, 0.3], [root * 2.0, 0.25]]:
			out.append({"wave": Wave.SAW, "at": at, "len": length, "hz": note[0], "attack": 0.006, "decay": length * 0.45, "filter": "lp", "cut": 2600.0, "cut_end": 280.0, "q": 1.3, "voices": 4, "detune": 14.0, "spread": 0.9, "drive": 2.5, "vol": note[1]})
		return out
	var layers: Array[Dictionary] = []
	layers.append_array(braam.call(0.0, 73.42, 0.6))
	layers.append_array(braam.call(0.42, 69.3, 1.3))
	layers.append_array([
		{"wave": Wave.METAL, "at": 0.42, "len": 1.4, "hz": 98.0, "ratios": [1.0, 1.47, 2.09, 2.56, 3.2, 4.16], "amps": [1.0, 0.7, 0.6, 0.4, 0.3, 0.2], "damp": 1.2, "attack": 0.001, "decay": 0.55, "voices": 2, "detune": 6.0, "spread": 1.0, "vol": 0.35},
		{"wave": Wave.SINE, "at": 0.42, "len": 1.1, "hz": 55.0, "hz_end": 34.0, "drop": 0.15, "attack": 0.001, "decay": 0.35, "vol": 0.9},
		{"wave": Wave.NOISE, "at": 0.42, "len": 0.3, "attack": 0.0005, "decay": 0.06, "filter": "lp", "cut": 2000.0, "cut_end": 200.0, "width": 0.5, "vol": 0.5},
		{"wave": Wave.SAW, "at": 0.42, "len": 1.4, "hz": D3, "swell": 0.4, "formants": OH, "voices": 4, "detune": 12.0, "spread": 1.0, "vol": 0.22},
		{"wave": Wave.SAW, "at": 0.42, "len": 1.4, "hz": A3, "swell": 0.4, "formants": OH, "voices": 4, "detune": 12.0, "spread": 1.0, "vol": 0.16},
	])
	return {"level": -10.0, "drive": 1.5, "reverb": 0.45, "room": 2.2, "damp": 0.4, "predelay": 0.02, "layers": layers}


## Boss defeat, the two crashes: a harsh white-noise smash, a metal crunch, a low thud, a falling
## zap, and a sizzling tail.
func _sfx_boss_crash(v: int) -> Dictionary:
	var p: float = [1.0, 0.88][v]
	return {"level": -9.0, "drive": 3.0, "early": 0.3, "reverb": 0.3, "room": 1.0, "damp": 0.35, "air": 0.15, "layers": [
		{"wave": Wave.NOISE, "len": 0.35, "attack": 0.0003, "decay": 0.07, "filter": "lp", "cut": 9000.0, "cut_end": 900.0, "width": 0.5, "vol": 1.2},
		{"wave": Wave.NOISE, "len": 0.08, "attack": 0.0002, "decay": 0.015, "filter": "hp", "cut": 3000.0, "vol": 0.9},
		{"wave": Wave.METAL, "len": 0.6, "hz": 520.0 * p, "ratios": [1.0, 1.37, 2.11, 2.83, 3.71, 5.03], "amps": [1.0, 0.85, 0.7, 0.55, 0.4, 0.3], "damp": 2.2, "attack": 0.0004, "decay": 0.22, "voices": 2, "detune": 10.0, "spread": 0.8, "vol": 0.5},
		{"wave": Wave.SINE, "len": 0.5, "hz": 130.0 * p, "hz_end": 38.0, "drop": 0.05, "attack": 0.0005, "decay": 0.14, "vol": 1.0},
		{"wave": Wave.SAW, "len": 0.3, "hz": 1900.0 * p, "hz_end": 160.0, "attack": 0.001, "decay": 0.1, "filter": "lp", "cut": 5000.0, "cut_end": 500.0, "vol": 0.3},
		{"wave": Wave.CRACKLE, "at": 0.02, "len": 0.5, "density": 200.0, "attack": 0.002, "decay": 0.15, "filter": "bp", "cut": 3500.0, "q": 1.0, "width": 1.0, "vol": 0.4},
	]}


## Boss defeat, under the burn: a low rumble that swells for 2.4 s with growing crackle, the bed
## for the rolling explosions.
func _sfx_boss_rumble(_v: int) -> Dictionary:
	return {"level": -15.0, "drive": 1.6, "reverb": 0.3, "room": 1.2, "damp": 0.5, "layers": [
		{"wave": Wave.NOISE, "len": 2.4, "swell": 0.85, "filter": "lp", "cut": 160.0, "cut_end": 520.0, "width": 0.8, "vol": 1.6},
		{"wave": Wave.SINE, "len": 2.4, "hz": 36.0, "hz_end": 50.0, "swell": 0.85, "vol": 0.55},
		{"wave": Wave.FM, "len": 2.4, "hz": 55.0, "hz_end": 62.0, "fm_ratio": 1.5, "fm_index": 2.0, "am_hz": 9.0, "am": 0.5, "swell": 0.85, "voices": 2, "detune": 20.0, "spread": 0.8, "vol": 0.3},
		{"wave": Wave.CRACKLE, "len": 2.4, "density": 70.0, "swell": 0.9, "filter": "bp", "cut": 2000.0, "q": 1.0, "width": 1.0, "vol": 0.45},
	]}


## Boss defeat, the rolling explosions: a short pop with a low thump and crackle, set left,
## center, or right.
func _sfx_boss_burst(v: int) -> Dictionary:
	var p: float = [1.0, 0.9, 1.12][v]
	var pan: float = [-0.4, 0.0, 0.4][v]
	return {"level": -15.0, "drive": 2.2, "reverb": 0.2, "room": 0.7, "damp": 0.4, "layers": [
		{"wave": Wave.NOISE, "len": 0.4, "attack": 0.0005, "decay": 0.07, "filter": "lp", "cut": 3800.0 * p, "cut_end": 280.0, "pan": pan, "width": 0.4, "vol": 1.0},
		{"wave": Wave.SINE, "len": 0.35, "hz": 95.0 * p, "hz_end": 34.0, "drop": 0.04, "attack": 0.0005, "decay": 0.1, "vol": 0.9},
		{"wave": Wave.CRACKLE, "at": 0.02, "len": 0.3, "density": 220.0, "attack": 0.002, "decay": 0.08, "filter": "bp", "cut": 2200.0 * p, "q": 1.2, "pan": pan, "width": 0.8, "vol": 0.45},
	]}


## Boss defeat, the charge: a 0.55 s reverse swell (noise, a rising tone, a saw chord, and a
## reversed cymbal) that peaks exactly as the final blast hits.
func _sfx_boss_charge(_v: int) -> Dictionary:
	var length := 0.55
	return {"level": -12.0, "drive": 1.4, "layers": [
		{"wave": Wave.NOISE, "len": length, "swell": 0.97, "filter": "bp", "cut": 500.0, "cut_end": 6000.0, "q": 1.2, "width": 0.6, "vol": 0.8},
		{"wave": Wave.SINE, "len": length, "hz": 200.0, "hz_end": 1200.0, "swell": 0.97, "vol": 0.3},
		{"wave": Wave.SAW, "len": length, "hz": 110.0, "hz_end": A4, "swell": 0.97, "filter": "lp", "cut": 400.0, "cut_end": 4000.0, "voices": 3, "detune": 18.0, "spread": 0.9, "vol": 0.25},
		{"wave": Wave.NOISE, "len": length, "swell": 0.97, "filter": "hp", "cut": 5000.0, "width": 1.0, "vol": 0.4},
	]}


## Boss defeat, the final blast: a crack, a deep sub drop, a long rumble, debris crackling across
## the field, metal rings, and a long dark hall tail.
func _sfx_boss_explode(_v: int) -> Dictionary:
	return {"level": -7.0, "drive": 2.4, "early": 0.4, "reverb": 0.45, "room": 2.4, "damp": 0.5, "predelay": 0.015, "layers": [
		{"wave": Wave.SINE, "len": 2.2, "hz": 75.0, "hz_end": 24.0, "drop": 0.25, "attack": 0.001, "decay": 0.7, "vol": 1.0},
		{"wave": Wave.NOISE, "len": 1.8, "attack": 0.0005, "decay": 0.4, "filter": "lp", "cut": 7000.0, "cut_end": 120.0, "drive": 2.0, "width": 0.6, "vol": 1.2},
		{"wave": Wave.NOISE, "len": 0.1, "attack": 0.0002, "decay": 0.02, "filter": "hp", "cut": 2500.0, "vol": 0.9},
		{"wave": Wave.NOISE, "at": 0.05, "len": 2.2, "am_hz": 22.0, "am": 0.8, "attack": 0.01, "decay": 0.6, "filter": "bp", "cut": 1400.0, "cut_end": 350.0, "q": 1.0, "width": 1.0, "vol": 0.45},
		{"wave": Wave.CRACKLE, "at": 0.08, "len": 2.0, "density": 110.0, "attack": 0.005, "decay": 0.7, "filter": "bp", "cut": 3000.0, "cut_end": 1500.0, "q": 1.0, "width": 1.0, "vol": 0.5},
		{"wave": Wave.METAL, "at": 0.02, "len": 1.4, "hz": 210.0, "ratios": [1.0, 1.52, 2.27, 2.94, 3.86, 5.4], "amps": [1.0, 0.8, 0.6, 0.45, 0.35, 0.25], "damp": 1.4, "attack": 0.001, "decay": 0.5, "voices": 2, "detune": 8.0, "spread": 1.0, "vol": 0.25},
		{"wave": Wave.SINE, "at": 0.1, "len": 2.4, "hz": 42.0, "hz_end": 30.0, "attack": 0.08, "decay": 0.9, "vol": 0.5},
	]}


## The boss victory fanfare: about five seconds in D major at 120 bpm, an original tune. A rising
## arpeggio pickup, a held high A over D, a climb to B over G, a stepping fall through A, a turn
## on A7, and a long D chord with a timpani roll, a swelling cymbal into a crash, a choir, and
## bells. The lead is FM brass in unison with an opening saw brass and a soft square an octave
## down; a detuned saw section holds the chords, spread wide; a hall carries it.
func _sfx_boss_fanfare(_v: int) -> Dictionary:
	# [start s, length s, Hz] for the lead line.
	var lead: Array[Array] = [
		[0.0, 0.12, A4], [0.12, 0.12, D5], [0.24, 0.12, FS5], [0.36, 0.52, A5],
		[0.9, 0.14, FS5], [1.04, 0.14, A5], [1.18, 0.6, B5],
		[1.8, 0.14, A5], [1.94, 0.14, 783.99], [2.08, 0.14, FS5], [2.22, 0.42, E5],
		[2.66, 0.14, A4], [2.8, 0.14, 554.37], [2.94, 0.14, E5], [3.08, 1.3, D5],
	]
	# [start s, length s, [Hz...]] for the brass section; the lowest note also plays as bass.
	var chords: Array[Array] = [
		[0.36, 0.82, [D3, D4, FS4, A4]],
		[1.18, 0.62, [98.0, 196.0, 246.94, D4]],
		[1.8, 0.42, [82.41, 164.81, 196.0, 246.94]],
		[2.22, 0.44, [110.0, A3, 277.18, 329.63]],
		[2.66, 0.42, [110.0, A3, 277.18, 392.0]],
		[3.08, 1.4, [73.42, D3, A3, D4, FS4, A4]],
	]
	var layers: Array[Dictionary] = []
	for n: Array in lead:
		var held: bool = n[1] > 0.3
		var decay: float = 0.9 if held else 0.18
		var vib: float = 0.006 if held else 0.0
		layers.append({"wave": Wave.FM, "at": n[0], "len": n[1] + 0.06, "hz": n[2], "fm_ratio": 1.0, "fm_index": 2.6, "fm_index_end": 1.1, "attack": 0.012, "decay": decay, "vib_hz": 5.5, "vib": vib, "voices": 3, "detune": 9.0, "spread": 0.4, "vol": 0.5})
		layers.append({"wave": Wave.SAW, "at": n[0], "len": n[1] + 0.05, "hz": n[2], "attack": 0.015, "decay": decay, "filter": "lp", "cut": 900.0, "cut_end": 3200.0, "q": 1.1, "voices": 2, "detune": 8.0, "spread": 0.5, "vol": 0.1})
		layers.append({"wave": Wave.SQUARE, "at": n[0], "len": n[1] + 0.04, "hz": n[2] * 0.5, "attack": 0.006, "decay": decay, "filter": "lp", "cut": 2600.0, "cut_end": 1400.0, "vol": 0.1})
	for c: Array in chords:
		var notes: Array = c[2]
		for hz: float in notes:
			layers.append({"wave": Wave.SAW, "at": c[0], "len": c[1], "hz": hz, "attack": 0.025, "decay": c[1] * 1.4, "filter": "lp", "cut": 2400.0, "cut_end": 800.0, "q": 0.9, "voices": 3, "detune": 14.0, "spread": 0.9, "vol": 0.075})
		layers.append({"wave": Wave.TRI, "at": c[0], "len": c[1], "hz": notes[0], "attack": 0.01, "decay": c[1], "vol": 0.3})
	# A choir joins on the turn and the last chord.
	for hz: float in [A3, 277.18, E5 * 0.5]:
		layers.append({"wave": Wave.SAW, "at": 2.66, "len": 0.44, "hz": hz, "swell": 0.5, "formants": AH, "voices": 4, "detune": 12.0, "spread": 1.0, "vol": 0.09})
	for hz: float in [D4, FS4, A4, D5]:
		layers.append({"wave": Wave.SAW, "at": 3.08, "len": 1.5, "hz": hz, "attack": 0.12, "decay": 1.0, "formants": AH, "voices": 4, "detune": 12.0, "spread": 1.0, "vol": 0.09})
	# Timpani on each chord, a roll into the last one, then the big hit.
	var timpani: Array[Array] = [[0.36, 73.42, 0.8], [1.18, 98.0, 0.7], [2.22, 110.0, 0.7], [3.08, 73.42, 1.0]]
	for i: int in 6:
		timpani.append([2.66 + i * 0.07, 110.0, 0.25 + i * 0.07])
	for t: Array in timpani:
		layers.append({"wave": Wave.SINE, "at": t[0], "len": 0.7, "hz": t[1] * 1.5, "hz_end": t[1], "drop": 0.03, "attack": 0.001, "decay": 0.22, "vol": t[2]})
		layers.append({"wave": Wave.NOISE, "at": t[0], "len": 0.12, "attack": 0.0005, "decay": 0.025, "filter": "lp", "cut": 1500.0, "cut_end": 300.0, "vol": t[2] * 0.4})
	for at: float in [0.36, 1.18, 2.22]:
		layers.append({"wave": Wave.NOISE, "at": at, "len": 0.16, "attack": 0.0005, "decay": 0.04, "filter": "bp", "cut": 1900.0, "q": 0.9, "width": 0.6, "vol": 0.3})
	# A cymbal swells into the last chord and crashes on it; bells and shimmer ring out.
	layers.append({"wave": Wave.NOISE, "at": 2.66, "len": 0.42, "swell": 0.96, "filter": "hp", "cut": 5000.0, "width": 1.0, "vol": 0.2})
	layers.append({"wave": Wave.NOISE, "at": 3.08, "len": 1.6, "attack": 0.001, "decay": 0.55, "filter": "hp", "cut": 4500.0, "width": 1.0, "vol": 0.24})
	layers.append({"wave": Wave.METAL, "at": 3.08, "len": 1.6, "hz": 420.0, "ratios": [1.0, 1.48, 2.37, 3.11, 4.27, 5.86, 7.3], "amps": [0.6, 0.8, 0.9, 0.8, 0.7, 0.6, 0.5], "damp": 0.6, "attack": 0.001, "decay": 0.55, "voices": 2, "detune": 8.0, "spread": 1.0, "vol": 0.13})
	for bell: Array in [[D6, -0.4], [A6, 0.4], [D7, 0.0]]:
		layers.append({"wave": Wave.FM, "at": 3.1, "len": 1.4, "hz": bell[0], "fm_ratio": 3.5, "fm_index": 2.0, "fm_index_end": 0.1, "attack": 0.001, "decay": 0.45, "pan": bell[1], "vol": 0.06})
	layers.append({"wave": Wave.SPARKLE, "at": 3.15, "len": 1.2, "hz": 2600.0, "hz_end": 7000.0, "grains": 8, "attack": 0.05, "decay": 0.45, "width": 1.0, "vol": 0.14})
	return {"level": -14.0, "drive": 0.6, "reverb": 0.36, "room": 1.6, "damp": 0.35, "predelay": 0.02, "air": 0.1, "layers": layers}


# --- Menu and progress cues ------------------------------------------------------------------

## A regular win (often): a quick, light bell arpeggio up D major onto a shimmering top note.
func _sfx_victory(_v: int) -> Dictionary:
	var layers: Array[Dictionary] = []
	var notes: Array[Array] = [[0.0, D6, -0.4], [0.07, FS6, 0.4], [0.14, A6, -0.2], [0.21, D7, 0.2]]
	for n: Array in notes:
		var last: bool = n[1] == D7
		layers.append({"wave": Wave.FM, "at": n[0], "len": 0.55 if last else 0.3, "hz": n[1], "fm_ratio": 2.0, "fm_index": 1.4, "fm_index_end": 0.0, "attack": 0.001, "decay": 0.25 if last else 0.09, "pan": n[2], "vol": 0.35})
	for hz: float in [D5, FS5, A5]:
		layers.append({"wave": Wave.SAW, "at": 0.12, "len": 0.5, "hz": hz, "attack": 0.02, "decay": 0.25, "filter": "lp", "cut": 2200.0, "cut_end": 900.0, "voices": 3, "detune": 10.0, "spread": 0.8, "vol": 0.06})
	layers.append({"wave": Wave.SPARKLE, "at": 0.2, "len": 0.45, "hz": 4000.0, "hz_end": 9000.0, "grains": 6, "attack": 0.01, "decay": 0.16, "width": 1.0, "vol": 0.22})
	return {"level": -13.0, "drive": 0.0, "echo": {"time": 0.1, "feedback": 0.3, "mix": 0.18}, "reverb": 0.3, "room": 0.9, "damp": 0.25, "air": 0.2, "layers": layers}


## A wipe: a slow fall through B minor over a dark drone, then a low thud.
func _sfx_wipe(_v: int) -> Dictionary:
	var layers: Array[Dictionary] = []
	var notes: Array[Array] = [[0.0, 392.0, 369.99], [0.22, 311.13, 293.66], [0.44, 233.08, 196.0]]
	for n: Array in notes:
		var last: bool = n[0] > 0.4
		layers.append({"wave": Wave.SAW, "at": n[0], "len": 0.6 if last else 0.3, "hz": n[1], "hz_end": n[2], "attack": 0.01, "decay": 0.35 if last else 0.15, "filter": "lp", "cut": 1800.0, "cut_end": 500.0, "voices": 3, "detune": 14.0, "spread": 0.7, "vol": 0.3})
	layers.append({"wave": Wave.SAW, "len": 1.1, "hz": 61.74, "swell": 0.3, "filter": "lp", "cut": 400.0, "voices": 2, "detune": 10.0, "spread": 0.8, "vol": 0.3})
	layers.append({"wave": Wave.SINE, "at": 0.44, "len": 0.5, "hz": 90.0, "hz_end": 38.0, "drop": 0.06, "attack": 0.001, "decay": 0.15, "vol": 0.5})
	return {"level": -13.0, "drive": 1.0, "reverb": 0.35, "room": 1.2, "damp": 0.4, "layers": layers}


## A plain drop: a crystal ping with an octave sparkle.
func _sfx_drop(_v: int) -> Dictionary:
	return {"level": -14.0, "drive": 0.0, "echo": {"time": 0.09, "feedback": 0.3, "mix": 0.18}, "reverb": 0.25, "room": 0.8, "damp": 0.2, "air": 0.2, "layers": [
		{"wave": Wave.FM, "len": 0.4, "hz": E7, "fm_ratio": 3.5, "fm_index": 1.5, "fm_index_end": 0.0, "attack": 0.001, "decay": 0.12, "vol": 0.4},
		{"wave": Wave.SINE, "at": 0.05, "len": 0.3, "hz": E7 * 2.0, "attack": 0.001, "decay": 0.08, "pan": 0.3, "vol": 0.12},
		{"wave": Wave.SPARKLE, "at": 0.02, "len": 0.3, "hz": 5000.0, "hz_end": 10000.0, "grains": 4, "attack": 0.005, "decay": 0.1, "width": 1.0, "vol": 0.15},
	]}


## A rare drop: two bright pings rising, with shimmer.
func _sfx_drop_rare(_v: int) -> Dictionary:
	return {"level": -12.5, "drive": 0.0, "echo": {"time": 0.1, "feedback": 0.32, "mix": 0.2}, "reverb": 0.3, "room": 1.0, "damp": 0.2, "air": 0.2, "layers": [
		{"wave": Wave.FM, "len": 0.3, "hz": B6, "fm_ratio": 3.5, "fm_index": 1.5, "fm_index_end": 0.0, "attack": 0.001, "decay": 0.1, "pan": -0.3, "vol": 0.38},
		{"wave": Wave.FM, "at": 0.09, "len": 0.5, "hz": E7, "fm_ratio": 3.5, "fm_index": 1.8, "fm_index_end": 0.0, "attack": 0.001, "decay": 0.18, "pan": 0.3, "vol": 0.4},
		{"wave": Wave.FM, "at": 0.09, "len": 0.45, "hz": B6 * 2.0, "fm_ratio": 1.0, "fm_index": 0.6, "fm_index_end": 0.0, "attack": 0.001, "decay": 0.12, "vol": 0.1},
		{"wave": Wave.SPARKLE, "at": 0.05, "len": 0.5, "hz": 4000.0, "hz_end": 10000.0, "grains": 7, "attack": 0.01, "decay": 0.18, "width": 1.0, "vol": 0.25},
	]}


## An artifact drops (rare, red): a choir swells out of a rising rush, then a chord of bells rings
## over a sub bloom and shimmer.
func _sfx_artifact(_v: int) -> Dictionary:
	var layers: Array[Dictionary] = [
		{"wave": Wave.NOISE, "len": 0.45, "swell": 0.95, "filter": "bp", "cut": 300.0, "cut_end": 5000.0, "q": 1.2, "width": 0.8, "vol": 0.35},
		{"wave": Wave.SINE, "at": 0.4, "len": 0.9, "hz": 70.0, "hz_end": 40.0, "drop": 0.2, "attack": 0.005, "decay": 0.3, "vol": 0.5},
		{"wave": Wave.SPARKLE, "at": 0.4, "len": 1.0, "hz": 3000.0, "hz_end": 9000.0, "grains": 8, "attack": 0.02, "decay": 0.35, "width": 1.0, "vol": 0.25},
	]
	for hz: float in [D4, A4, D5, FS5]:
		layers.append({"wave": Wave.SAW, "len": 1.3, "hz": hz, "attack": 0.35, "decay": 0.6, "hold": 0.1, "formants": AH, "voices": 4, "detune": 12.0, "spread": 1.0, "vol": 0.1})
	for bell: Array in [[D6, -0.5], [A6, 0.5], [D7, 0.0], [FS6, 0.2]]:
		layers.append({"wave": Wave.FM, "at": 0.4, "len": 1.0, "hz": bell[0], "fm_ratio": 3.5, "fm_index": 2.0, "fm_index_end": 0.1, "attack": 0.001, "decay": 0.35, "pan": bell[1], "vol": 0.16})
	return {"level": -12.0, "drive": 0.0, "echo": {"time": 0.15, "feedback": 0.3, "mix": 0.15}, "reverb": 0.45, "room": 1.6, "damp": 0.25, "predelay": 0.02, "air": 0.15, "layers": layers}


## Gold (every kill, so quiet and short): two quick coin clinks.
func _sfx_gold(_v: int) -> Dictionary:
	return {"level": -18.0, "drive": 0.0, "reverb": 0.12, "room": 0.4, "damp": 0.2, "air": 0.2, "layers": [
		{"wave": Wave.FM, "len": 0.12, "hz": E7, "fm_ratio": 2.76, "fm_index": 1.2, "fm_index_end": 0.0, "attack": 0.0005, "decay": 0.04, "pan": -0.2, "vol": 0.4},
		{"wave": Wave.FM, "at": 0.055, "len": 0.2, "hz": A7, "fm_ratio": 2.76, "fm_index": 1.2, "fm_index_end": 0.0, "attack": 0.0005, "decay": 0.06, "pan": 0.2, "vol": 0.4},
		{"wave": Wave.NOISE, "len": 0.01, "attack": 0.0002, "decay": 0.003, "filter": "hp", "cut": 6000.0, "vol": 0.3},
	]}


## A level-up: a quick plucked arpeggio up D major into a bright chord of bells and a whoosh up.
func _sfx_level_up(_v: int) -> Dictionary:
	var layers: Array[Dictionary] = [
		{"wave": Wave.NOISE, "len": 0.3, "swell": 0.8, "filter": "bp", "cut": 800.0, "cut_end": 7000.0, "q": 1.5, "pan": -0.4, "pan_end": 0.4, "vol": 0.2},
		{"wave": Wave.SPARKLE, "at": 0.2, "len": 0.6, "hz": 3500.0, "hz_end": 9000.0, "grains": 7, "attack": 0.01, "decay": 0.22, "width": 1.0, "vol": 0.25},
	]
	var notes: Array[Array] = [[0.0, D5], [0.06, FS5], [0.12, A5], [0.18, D6]]
	for n: Array in notes:
		layers.append({"wave": Wave.FM, "at": n[0], "len": 0.25, "hz": n[1], "fm_ratio": 1.0, "fm_index": 1.6, "fm_index_end": 0.2, "attack": 0.001, "decay": 0.08, "voices": 2, "detune": 6.0, "spread": 0.6, "vol": 0.3})
	for bell: Array in [[D6, -0.3], [A6, 0.3], [D7, 0.0]]:
		layers.append({"wave": Wave.FM, "at": 0.24, "len": 0.6, "hz": bell[0], "fm_ratio": 3.5, "fm_index": 1.6, "fm_index_end": 0.0, "attack": 0.001, "decay": 0.2, "pan": bell[1], "vol": 0.22})
	return {"level": -12.0, "drive": 0.0, "echo": {"time": 0.1, "feedback": 0.3, "mix": 0.18}, "reverb": 0.3, "room": 0.9, "damp": 0.25, "air": 0.2, "layers": layers}


## A menu click: a crisp, soft tick.
func _sfx_click(_v: int) -> Dictionary:
	return {"level": -22.0, "drive": 0.0, "layers": [
		{"wave": Wave.NOISE, "len": 0.014, "attack": 0.0002, "decay": 0.003, "filter": "bp", "cut": 3500.0, "q": 2.0, "vol": 0.6},
		{"wave": Wave.SINE, "len": 0.035, "hz": 1400.0, "hz_end": 900.0, "attack": 0.0005, "decay": 0.008, "vol": 0.4},
	]}


## A recruit joins: a warm brass chord swells under a bell and sparkle.
func _sfx_recruit(_v: int) -> Dictionary:
	var layers: Array[Dictionary] = [
		{"wave": Wave.FM, "at": 0.12, "len": 0.7, "hz": D6, "fm_ratio": 3.5, "fm_index": 1.8, "fm_index_end": 0.0, "attack": 0.001, "decay": 0.25, "vol": 0.3},
		{"wave": Wave.FM, "at": 0.2, "len": 0.6, "hz": A6, "fm_ratio": 3.5, "fm_index": 1.4, "fm_index_end": 0.0, "attack": 0.001, "decay": 0.2, "pan": 0.3, "vol": 0.18},
		{"wave": Wave.SPARKLE, "at": 0.15, "len": 0.6, "hz": 3000.0, "hz_end": 8000.0, "grains": 6, "attack": 0.01, "decay": 0.2, "width": 1.0, "vol": 0.22},
	]
	for hz: float in [D4, FS4, A4]:
		layers.append({"wave": Wave.SAW, "len": 0.8, "hz": hz, "attack": 0.06, "decay": 0.35, "filter": "lp", "cut": 900.0, "cut_end": 2600.0, "voices": 3, "detune": 12.0, "spread": 0.9, "vol": 0.12})
	return {"level": -12.0, "drive": 0.0, "echo": {"time": 0.12, "feedback": 0.3, "mix": 0.16}, "reverb": 0.35, "room": 1.2, "damp": 0.25, "air": 0.15, "layers": layers}


## Ascension: a two-second rising swell (a rush, a climbing detuned chord, a choir) that blooms
## into bells, a sub boom, and shimmer.
func _sfx_ascend(_v: int) -> Dictionary:
	var layers: Array[Dictionary] = [
		{"wave": Wave.NOISE, "len": 1.9, "swell": 0.95, "filter": "bp", "cut": 200.0, "cut_end": 6000.0, "q": 1.0, "width": 0.9, "vol": 0.45},
		{"wave": Wave.SINE, "at": 1.85, "len": 1.0, "hz": 80.0, "hz_end": 36.0, "drop": 0.18, "attack": 0.004, "decay": 0.3, "vol": 0.6},
		{"wave": Wave.SPARKLE, "at": 1.85, "len": 1.1, "hz": 3000.0, "hz_end": 9500.0, "grains": 8, "attack": 0.02, "decay": 0.35, "width": 1.0, "vol": 0.25},
	]
	for hz: float in [D3, A3, D4]:
		layers.append({"wave": Wave.SAW, "len": 1.9, "hz": hz, "hz_end": hz * 2.0, "swell": 0.95, "filter": "lp", "cut": 400.0, "cut_end": 4000.0, "voices": 4, "detune": 16.0, "spread": 1.0, "vol": 0.12})
	for hz: float in [D4, A4, FS5]:
		layers.append({"wave": Wave.SAW, "at": 0.6, "len": 2.0, "hz": hz, "attack": 0.8, "decay": 0.6, "formants": AH, "voices": 4, "detune": 12.0, "spread": 1.0, "vol": 0.09})
	for bell: Array in [[D6, -0.5], [A6, 0.5], [D7, 0.0], [FS6, -0.2]]:
		layers.append({"wave": Wave.FM, "at": 1.86, "len": 1.2, "hz": bell[0], "fm_ratio": 3.5, "fm_index": 2.0, "fm_index_end": 0.1, "attack": 0.001, "decay": 0.4, "pan": bell[1], "vol": 0.16})
	return {"level": -12.0, "drive": 0.4, "echo": {"time": 0.16, "feedback": 0.3, "mix": 0.12}, "reverb": 0.42, "room": 1.6, "damp": 0.3, "predelay": 0.02, "air": 0.15, "layers": layers}


# --- The endgame pass --------------------------------------------------------------------

## The command window opens: a short rising blip with a breath of air.
func _sfx_menu_open(_v: int) -> Dictionary:
	return {"level": -20.0, "drive": 0.0, "reverb": 0.1, "room": 0.4, "damp": 0.3, "layers": [
		{"wave": Wave.SINE, "len": 0.09, "hz": D5, "hz_end": A5, "attack": 0.002, "decay": 0.03, "vol": 0.5},
		{"wave": Wave.NOISE, "len": 0.06, "swell": 0.6, "filter": "bp", "cut": 2500.0, "cut_end": 6000.0, "q": 1.5, "vol": 0.2},
	]}


## A command confirmed: two quick notes up a fifth.
func _sfx_menu_confirm(_v: int) -> Dictionary:
	return {"level": -19.0, "drive": 0.0, "reverb": 0.12, "room": 0.4, "damp": 0.3, "layers": [
		{"wave": Wave.FM, "len": 0.08, "hz": D6, "fm_ratio": 1.0, "fm_index": 1.0, "fm_index_end": 0.0, "attack": 0.001, "decay": 0.03, "vol": 0.45},
		{"wave": Wave.FM, "at": 0.05, "len": 0.14, "hz": A6, "fm_ratio": 1.0, "fm_index": 1.0, "fm_index_end": 0.0, "attack": 0.001, "decay": 0.05, "vol": 0.45},
	]}


## A step back in the command window: a soft falling blip.
func _sfx_menu_cancel(_v: int) -> Dictionary:
	return {"level": -21.0, "drive": 0.0, "layers": [
		{"wave": Wave.SINE, "len": 0.1, "hz": A5, "hz_end": D5, "attack": 0.002, "decay": 0.035, "vol": 0.5},
		{"wave": Wave.NOISE, "len": 0.03, "attack": 0.0005, "decay": 0.01, "filter": "lp", "cut": 1800.0, "vol": 0.2},
	]}


## A medkit: a hiss of spray, then two warm bells.
func _sfx_item_heal(_v: int) -> Dictionary:
	return {"level": -15.0, "drive": 0.0, "echo": {"time": 0.11, "feedback": 0.3, "mix": 0.2}, "reverb": 0.3, "room": 1.0, "damp": 0.25, "air": 0.2, "layers": [
		{"wave": Wave.NOISE, "len": 0.22, "attack": 0.01, "decay": 0.08, "filter": "hp", "cut": 5000.0, "width": 0.8, "vol": 0.25},
		{"wave": Wave.FM, "at": 0.12, "len": 0.4, "hz": FS6, "fm_ratio": 1.0, "fm_index": 0.8, "fm_index_end": 0.0, "attack": 0.002, "decay": 0.14, "pan": -0.25, "vol": 0.35},
		{"wave": Wave.FM, "at": 0.22, "len": 0.5, "hz": A6, "fm_ratio": 1.0, "fm_index": 0.8, "fm_index_end": 0.0, "attack": 0.002, "decay": 0.2, "pan": 0.25, "vol": 0.35},
		{"wave": Wave.SAW, "len": 0.6, "hz": D5, "swell": 0.3, "voices": 4, "detune": 12.0, "spread": 1.0, "filter": "lp", "cut": 1400.0, "vol": 0.06},
	]}


## A revive: a low charge rising into a bright chord, like a heart starting.
func _sfx_item_revive(_v: int) -> Dictionary:
	var layers: Array[Dictionary] = [
		{"wave": Wave.SAW, "len": 0.45, "hz": D3, "hz_end": D4, "swell": 0.9, "filter": "lp", "cut": 300.0, "cut_end": 3000.0, "voices": 3, "detune": 14.0, "spread": 0.8, "vol": 0.25},
		{"wave": Wave.SINE, "at": 0.42, "len": 0.5, "hz": 90.0, "hz_end": 45.0, "attack": 0.003, "decay": 0.15, "vol": 0.45},
		{"wave": Wave.SPARKLE, "at": 0.42, "len": 0.7, "hz": 3000.0, "hz_end": 9000.0, "grains": 7, "attack": 0.01, "decay": 0.25, "width": 1.0, "vol": 0.25},
	]
	for bell: Array in [[D6, -0.4], [FS6, 0.0], [A6, 0.4]]:
		layers.append({"wave": Wave.FM, "at": 0.43, "len": 0.8, "hz": bell[0], "fm_ratio": 3.5, "fm_index": 1.6, "fm_index_end": 0.0, "attack": 0.001, "decay": 0.28, "pan": bell[1], "vol": 0.2})
	return {"level": -13.0, "drive": 0.0, "echo": {"time": 0.13, "feedback": 0.3, "mix": 0.16}, "reverb": 0.38, "room": 1.3, "damp": 0.25, "air": 0.15, "layers": layers}


## A bomb: a short fuse fizz, a crack, and a heavy body with debris.
func _sfx_item_bomb(_v: int) -> Dictionary:
	return {"level": -11.0, "drive": 0.5, "early": 0.3, "reverb": 0.35, "room": 1.2, "damp": 0.4, "layers": [
		{"wave": Wave.NOISE, "len": 0.14, "swell": 0.7, "filter": "hp", "cut": 4000.0, "vol": 0.2},
		{"wave": Wave.NOISE, "at": 0.14, "len": 0.03, "attack": 0.0003, "decay": 0.008, "filter": "hp", "cut": 2500.0, "vol": 0.9},
		{"wave": Wave.SINE, "at": 0.14, "len": 0.6, "hz": 130.0, "hz_end": 38.0, "drop": 0.12, "attack": 0.001, "decay": 0.2, "vol": 0.8},
		{"wave": Wave.NOISE, "at": 0.14, "len": 0.7, "attack": 0.002, "decay": 0.22, "filter": "lp", "cut": 2200.0, "cut_end": 300.0, "width": 0.9, "vol": 0.6},
		{"wave": Wave.CRACKLE, "at": 0.25, "len": 0.6, "density": 90.0, "attack": 0.01, "decay": 0.25, "width": 1.0, "vol": 0.3},
	]}


## A rift tears open: air sucked in, a low drop, and a detuned choir that does not resolve.
func _sfx_rift_open(_v: int) -> Dictionary:
	var layers: Array[Dictionary] = [
		{"wave": Wave.NOISE, "len": 0.7, "swell": 0.95, "filter": "bp", "cut": 250.0, "cut_end": 4500.0, "q": 1.3, "width": 0.9, "pan": -0.5, "pan_end": 0.5, "vol": 0.4},
		{"wave": Wave.SINE, "at": 0.66, "len": 1.1, "hz": 85.0, "hz_end": 34.0, "drop": 0.25, "attack": 0.004, "decay": 0.35, "vol": 0.6},
		{"wave": Wave.METAL, "at": 0.66, "len": 1.0, "hz": D4, "ratios": [1.0, 1.41, 2.09, 2.87], "amps": [1.0, 0.6, 0.4, 0.3], "damp": 1.5, "attack": 0.002, "decay": 0.4, "voices": 2, "detune": 10.0, "spread": 0.9, "vol": 0.2},
	]
	for hz: float in [D4, 311.13, A4]: # D, E flat, A: the rift sits a half step off the game's key.
		layers.append({"wave": Wave.SAW, "at": 0.3, "len": 1.5, "hz": hz, "attack": 0.4, "decay": 0.6, "formants": OH, "voices": 4, "detune": 18.0, "spread": 1.0, "vol": 0.1})
	return {"level": -12.0, "drive": 0.2, "echo": {"time": 0.17, "feedback": 0.35, "mix": 0.15}, "reverb": 0.5, "room": 1.9, "damp": 0.3, "predelay": 0.02, "layers": layers}


## A rift closes: the choir falls, the air rushes out, and a door of stone shuts.
func _sfx_rift_close(_v: int) -> Dictionary:
	var layers: Array[Dictionary] = [
		{"wave": Wave.NOISE, "len": 0.6, "attack": 0.01, "decay": 0.25, "filter": "bp", "cut": 4000.0, "cut_end": 250.0, "q": 1.3, "width": 0.9, "vol": 0.4},
		{"wave": Wave.SINE, "at": 0.5, "len": 0.7, "hz": 70.0, "hz_end": 36.0, "attack": 0.002, "decay": 0.22, "vol": 0.6},
		{"wave": Wave.NOISE, "at": 0.5, "len": 0.08, "attack": 0.0005, "decay": 0.02, "filter": "lp", "cut": 900.0, "vol": 0.5},
	]
	for hz: float in [A4, 311.13, D4]:
		layers.append({"wave": Wave.SAW, "len": 0.8, "hz": hz, "hz_end": hz * 0.5, "attack": 0.02, "decay": 0.3, "formants": OH, "voices": 4, "detune": 18.0, "spread": 1.0, "vol": 0.1})
	return {"level": -13.0, "drive": 0.2, "reverb": 0.45, "room": 1.6, "damp": 0.35, "layers": layers}


## Transcendence: the ascension's swell, slower and higher, opening into a wide still chord.
func _sfx_transcend(_v: int) -> Dictionary:
	var layers: Array[Dictionary] = [
		{"wave": Wave.NOISE, "len": 1.7, "swell": 0.95, "filter": "bp", "cut": 300.0, "cut_end": 8000.0, "q": 0.9, "width": 1.0, "vol": 0.35},
		{"wave": Wave.SINE, "at": 1.65, "len": 1.0, "hz": 73.4, "hz_end": 36.7, "drop": 0.25, "attack": 0.005, "decay": 0.45, "vol": 0.55},
		{"wave": Wave.SPARKLE, "at": 1.6, "len": 1.2, "hz": 3500.0, "hz_end": 11000.0, "grains": 10, "attack": 0.03, "decay": 0.6, "width": 1.0, "vol": 0.3},
	]
	for hz: float in [D3, A3, D4, FS4]:
		layers.append({"wave": Wave.SAW, "len": 1.7, "hz": hz, "hz_end": hz * 2.0, "swell": 0.95, "filter": "lp", "cut": 350.0, "cut_end": 5000.0, "voices": 4, "detune": 18.0, "spread": 1.0, "vol": 0.1})
	for hz: float in [D5, A5, FS5, E5]:
		layers.append({"wave": Wave.SAW, "at": 1.6, "len": 1.4, "hz": hz, "attack": 0.05, "decay": 0.6, "formants": AH, "voices": 4, "detune": 10.0, "spread": 1.0, "vol": 0.08})
	for bell: Array in [[D6, -0.6], [A6, 0.6], [D7, 0.0], [E6, 0.3], [FS6, -0.3]]:
		layers.append({"wave": Wave.FM, "at": 1.65, "len": 1.2, "hz": bell[0], "fm_ratio": 3.5, "fm_index": 2.0, "fm_index_end": 0.1, "attack": 0.001, "decay": 0.6, "pan": bell[1], "vol": 0.14})
	return {"level": -12.0, "drive": 0.3, "echo": {"time": 0.19, "feedback": 0.35, "mix": 0.14}, "reverb": 0.5, "room": 1.3, "damp": 0.25, "predelay": 0.03, "air": 0.2, "layers": layers}


## A star bought: one clear high bell with a long shimmer, like a light switched on far away.
func _sfx_star_buy(_v: int) -> Dictionary:
	return {"level": -14.0, "drive": 0.0, "echo": {"time": 0.16, "feedback": 0.4, "mix": 0.22}, "reverb": 0.45, "room": 1.8, "damp": 0.2, "air": 0.25, "layers": [
		{"wave": Wave.FM, "len": 1.0, "hz": A6, "fm_ratio": 3.5, "fm_index": 1.8, "fm_index_end": 0.0, "attack": 0.001, "decay": 0.35, "vol": 0.4},
		{"wave": Wave.FM, "at": 0.08, "len": 0.9, "hz": D7, "fm_ratio": 3.5, "fm_index": 1.2, "fm_index_end": 0.0, "attack": 0.001, "decay": 0.3, "pan": 0.4, "vol": 0.25},
		{"wave": Wave.SPARKLE, "at": 0.05, "len": 0.9, "hz": 4000.0, "hz_end": 11000.0, "grains": 8, "attack": 0.01, "decay": 0.3, "width": 1.0, "vol": 0.25},
		{"wave": Wave.SINE, "len": 0.5, "hz": D4, "attack": 0.02, "decay": 0.2, "vol": 0.15},
	]}


## The forge works: a hammer on an anvil, twice, and the ring of the piece.
func _sfx_forge_ok(_v: int) -> Dictionary:
	var layers: Array[Dictionary] = []
	for hit: Array in [[0.0, 0.8], [0.16, 1.0]]:
		layers.append({"wave": Wave.NOISE, "at": hit[0], "len": 0.03, "attack": 0.0003, "decay": 0.008, "filter": "bp", "cut": 3000.0, "q": 1.2, "vol": 0.7 * hit[1]})
		layers.append({"wave": Wave.METAL, "at": hit[0], "len": 0.7, "hz": A5, "ratios": [1.0, 2.76, 5.4, 8.93], "amps": [1.0, 0.6, 0.35, 0.2], "damp": 2.2, "attack": 0.0005, "decay": 0.25, "voices": 2, "detune": 5.0, "spread": 0.6, "vol": 0.35 * hit[1]})
		layers.append({"wave": Wave.SINE, "at": hit[0], "len": 0.12, "hz": 160.0, "hz_end": 70.0, "attack": 0.001, "decay": 0.04, "vol": 0.4 * hit[1]})
	layers.append({"wave": Wave.SPARKLE, "at": 0.18, "len": 0.6, "hz": 3500.0, "hz_end": 9000.0, "grains": 6, "attack": 0.01, "decay": 0.2, "width": 1.0, "vol": 0.2})
	return {"level": -13.0, "drive": 0.2, "early": 0.25, "reverb": 0.3, "room": 1.0, "damp": 0.3, "air": 0.15, "layers": layers}


## The forge refuses: one dull knock and a short low buzz.
func _sfx_forge_fail(_v: int) -> Dictionary:
	return {"level": -18.0, "drive": 0.1, "reverb": 0.12, "room": 0.5, "damp": 0.5, "layers": [
		{"wave": Wave.NOISE, "len": 0.04, "attack": 0.0005, "decay": 0.012, "filter": "lp", "cut": 900.0, "vol": 0.6},
		{"wave": Wave.SQUARE, "len": 0.16, "hz": 110.0, "hz_end": 98.0, "attack": 0.003, "decay": 0.06, "filter": "lp", "cut": 700.0, "vol": 0.3},
	]}


## A mastery level: three plucked notes up and a soft bell, smaller than a level-up.
func _sfx_mastery(_v: int) -> Dictionary:
	var layers: Array[Dictionary] = [{"wave": Wave.SPARKLE, "at": 0.15, "len": 0.5, "hz": 3500.0, "hz_end": 8500.0, "grains": 5, "attack": 0.01, "decay": 0.18, "width": 1.0, "vol": 0.2}]
	for n: Array in [[0.0, A5], [0.07, D6], [0.14, FS6]]:
		layers.append({"wave": Wave.FM, "at": n[0], "len": 0.3, "hz": n[1], "fm_ratio": 2.0, "fm_index": 1.2, "fm_index_end": 0.1, "attack": 0.001, "decay": 0.1, "voices": 2, "detune": 6.0, "spread": 0.6, "vol": 0.3})
	layers.append({"wave": Wave.FM, "at": 0.2, "len": 0.6, "hz": A6, "fm_ratio": 3.5, "fm_index": 1.4, "fm_index_end": 0.0, "attack": 0.001, "decay": 0.2, "vol": 0.22})
	return {"level": -14.0, "drive": 0.0, "echo": {"time": 0.1, "feedback": 0.3, "mix": 0.18}, "reverb": 0.3, "room": 0.9, "damp": 0.25, "air": 0.2, "layers": layers}


## A unit awakens: a held breath, then a golden chord with a choir and a long shimmer.
func _sfx_awaken(_v: int) -> Dictionary:
	var layers: Array[Dictionary] = [
		{"wave": Wave.NOISE, "len": 0.8, "swell": 0.95, "filter": "bp", "cut": 500.0, "cut_end": 7000.0, "q": 1.0, "width": 1.0, "vol": 0.3},
		{"wave": Wave.SINE, "at": 0.78, "len": 0.9, "hz": 98.0, "hz_end": 49.0, "attack": 0.004, "decay": 0.3, "vol": 0.45},
		{"wave": Wave.SPARKLE, "at": 0.78, "len": 1.4, "hz": 3500.0, "hz_end": 10000.0, "grains": 9, "attack": 0.02, "decay": 0.45, "width": 1.0, "vol": 0.3},
	]
	for hz: float in [D4, FS4, A4, D5]:
		layers.append({"wave": Wave.SAW, "at": 0.75, "len": 1.5, "hz": hz, "attack": 0.03, "decay": 0.6, "formants": AH, "voices": 4, "detune": 10.0, "spread": 1.0, "vol": 0.09})
	for bell: Array in [[D6, -0.5], [FS6, 0.5], [A6, 0.0], [D7, 0.25]]:
		layers.append({"wave": Wave.FM, "at": 0.78, "len": 1.3, "hz": bell[0], "fm_ratio": 3.5, "fm_index": 2.0, "fm_index_end": 0.1, "attack": 0.001, "decay": 0.45, "pan": bell[1], "vol": 0.16})
	return {"level": -12.0, "drive": 0.2, "echo": {"time": 0.15, "feedback": 0.32, "mix": 0.15}, "reverb": 0.45, "room": 1.7, "damp": 0.25, "predelay": 0.02, "air": 0.2, "layers": layers}


## A lore entry: a page turned and one low, warm bell.
func _sfx_lore(_v: int) -> Dictionary:
	return {"level": -18.0, "drive": 0.0, "echo": {"time": 0.14, "feedback": 0.3, "mix": 0.18}, "reverb": 0.35, "room": 1.2, "damp": 0.35, "layers": [
		{"wave": Wave.NOISE, "len": 0.16, "swell": 0.5, "filter": "bp", "cut": 1800.0, "cut_end": 4500.0, "q": 1.4, "pan": -0.3, "pan_end": 0.3, "vol": 0.25},
		{"wave": Wave.FM, "at": 0.12, "len": 0.8, "hz": D5, "fm_ratio": 3.5, "fm_index": 1.2, "fm_index_end": 0.0, "attack": 0.002, "decay": 0.3, "vol": 0.4},
		{"wave": Wave.FM, "at": 0.2, "len": 0.6, "hz": A5, "fm_ratio": 3.5, "fm_index": 0.8, "fm_index_end": 0.0, "attack": 0.002, "decay": 0.22, "pan": 0.3, "vol": 0.2},
	]}


## An expedition is back: boots on a deck, and a short two-note horn.
func _sfx_expedition_back(_v: int) -> Dictionary:
	var layers: Array[Dictionary] = []
	for step: Array in [[0.0, -0.3], [0.13, 0.3]]:
		layers.append({"wave": Wave.NOISE, "at": step[0], "len": 0.05, "attack": 0.0005, "decay": 0.015, "filter": "lp", "cut": 700.0, "pan": step[1], "vol": 0.4})
	for note: Array in [[0.24, D5], [0.38, A5]]:
		layers.append({"wave": Wave.SAW, "at": note[0], "len": 0.3, "hz": note[1], "attack": 0.02, "decay": 0.1, "filter": "lp", "cut": 1200.0, "cut_end": 2600.0, "voices": 3, "detune": 10.0, "spread": 0.7, "vol": 0.22})
	return {"level": -16.0, "drive": 0.0, "echo": {"time": 0.12, "feedback": 0.25, "mix": 0.14}, "reverb": 0.3, "room": 1.0, "damp": 0.3, "layers": layers}


# --- Synthesis ---------------------------------------------------------------------------

## Renders `spec` into [left, right].
func _render(spec: Dictionary, rng: RandomNumberGenerator) -> Array[PackedFloat32Array]:
	var length: float = 0.0
	for layer: Dictionary in spec["layers"]:
		length = maxf(length, float(layer.get("at", 0.0)) + float(layer["len"]))
	var wet := float(spec.get("reverb", 0.0))
	var room := float(spec.get("room", 0.0)) if wet > 0.0 else 0.0
	var echo: Dictionary = spec.get("echo", {})
	var echo_tail := float(echo.get("time", 0.0)) * ECHO_TAPS_MAX * 0.5
	var size := int((length + room + echo_tail + float(spec.get("predelay", 0.0))) * RATE) + 1
	var left := PackedFloat32Array()
	var right := PackedFloat32Array()
	left.resize(size)
	right.resize(size)
	for layer: Dictionary in spec["layers"]:
		_layer(left, right, layer, rng)
	var norm := 1.0 / maxf(maxf(_peak(left), _peak(right)), 0.000001)
	_scale(left, norm)
	_scale(right, norm)
	var drive := float(spec.get("drive", 0.0))
	if drive > 0.0:
		var drive_norm := 1.0 / tanh(drive)
		for i: int in size:
			left[i] = tanh(left[i] * drive) * drive_norm
			right[i] = tanh(right[i] * drive) * drive_norm
	var dry_left := left.duplicate()
	var dry_right := right.duplicate()
	var early := float(spec.get("early", 0.0))
	if early > 0.0:
		_early(dry_left, dry_right, left, right, early)
	if not echo.is_empty():
		_echo(dry_left, dry_right, left, right, echo)
	if wet > 0.0 and room > 0.0:
		_reverb(dry_left, dry_right, left, right, wet, room, float(spec.get("damp", 0.3)), float(spec.get("predelay", 0.0)))
	var air := float(spec.get("air", 0.0))
	if air > 0.0:
		_add_air(left, air)
		_add_air(right, air)
	_dc_block(left)
	_dc_block(right)
	var end := _trim_end(left, right)
	left = left.slice(0, end)
	right = right.slice(0, end)
	_fade_end(left)
	_fade_end(right)
	var loud := _loudness(left, right)
	var peak := maxf(_peak(left), _peak(right))
	var gain := minf(db_to_linear(float(spec["level"]) + MIX_DB) / maxf(loud, 0.000001),
		PEAK_CAP / maxf(peak, 0.000001) * db_to_linear(CLIP_HEADROOM_DB))
	_scale(left, gain)
	_scale(right, gain)
	_soft_clip(left)
	_soft_clip(right)
	return [left, right]


## Rounds peaks above CLIP_KNEE of PEAK_CAP off smoothly, never past PEAK_CAP.
func _soft_clip(x: PackedFloat32Array) -> void:
	var knee := PEAK_CAP * CLIP_KNEE
	var room := PEAK_CAP - knee
	for i: int in x.size():
		var a := absf(x[i])
		if a > knee:
			x[i] = signf(x[i]) * (knee + room * tanh((a - knee) / room))


## Adds one layer into `out_l` and `out_r`. Keys [defaults]:
##   at [0] start s; len length s; wave [SINE] a Wave; vol [1].
##   hz [440] / hz_end [hz]: pitch glides exponentially over len, or with drop > 0 falls
##     from hz toward hz_end with time constant drop s (kicks and thumps).
##   attack [0.001] s linear rise; hold [0] s; decay [0] s exponential time constant (0 = flat).
##   swell [0]: 0..1, the envelope instead rises to its peak at that fraction of len, then falls.
##   filter [none] "lp", "hp", or "bp"; cut [1000] / cut_end [cut] Hz exponential sweep; q [0.707].
##   formants [none]: [[Hz, Q, gain]...] band passes summed (a vowel), instead of `filter`.
##   fm_ratio [2], fm_index [0] / fm_index_end [fm_index] (FM).
##   ratios / amps / damp [3] (METAL: inharmonic partials; higher ones die faster).
##   grains [4] (SPARKLE: overlapping sine grains, pitches between hz and hz_end).
##   density [200] (CRACKLE: sparse ticks per second, each a short decaying impulse).
##   vib_hz / vib [0] (pitch wobble, fraction of pitch); am_hz / am [0] (tremolo or ring mod).
##   voices [1] / detune [0] cents across all voices / spread [0] their stereo width (tonal waves).
##   pan [0] -1 left..1 right / pan_end [pan] (a sweep); width [0] noise decorrelation between
##     the channels, or how wide SPARKLE grains and CRACKLE ticks scatter.
##   crush [0] Hz sample-and-hold rate / bits [0] (digital grit); drive [0] layer saturation.
func _layer(out_l: PackedFloat32Array, out_r: PackedFloat32Array, l: Dictionary, rng: RandomNumberGenerator) -> void:
	var start := int(float(l.get("at", 0.0)) * RATE)
	var count := mini(int(float(l["len"]) * RATE), out_l.size() - start)
	if count <= 0:
		return
	var wave: int = l.get("wave", Wave.SINE)
	var vol := float(l.get("vol", 1.0))
	var hz0 := float(l.get("hz", 440.0))
	var hz1 := float(l.get("hz_end", hz0))
	var drop := float(l.get("drop", 0.0))
	var attack := maxf(float(l.get("attack", 0.001)), 1.0 / RATE)
	var hold := float(l.get("hold", 0.0))
	var decay := float(l.get("decay", 0.0))
	var swell := float(l.get("swell", 0.0))
	var filter: int = FILTERS.get(String(l.get("filter", "")), NO_FILTER)
	var cut0 := float(l.get("cut", 1000.0))
	var cut1 := float(l.get("cut_end", cut0))
	var k := 1.0 / float(l.get("q", 0.707))
	var formants: Array = l.get("formants", [])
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
	var density := float(l.get("density", 200.0))
	var voices := maxi(1, int(l.get("voices", 1)))
	var detune := float(l.get("detune", 0.0))
	var spread := float(l.get("spread", 0.0))
	var pan0 := float(l.get("pan", 0.0))
	var pan1 := float(l.get("pan_end", pan0))
	var width := clampf(float(l.get("width", 0.0)), 0.0, 1.0)
	var crush := float(l.get("crush", 0.0))
	var bits := int(l.get("bits", 0))
	var len_s := float(count) / RATE
	var tail_fade := clampf(len_s * LAYER_FADE_SHARE, EDGE_FADE_S, LAYER_FADE_MAX_S)
	# Unison voices: pitch ratio, stereo gains, and phases.
	var v_ratio := PackedFloat32Array()
	var v_gl := PackedFloat32Array()
	var v_gr := PackedFloat32Array()
	var v_phase := PackedFloat32Array()
	var v_mod := PackedFloat32Array()
	for v: int in voices:
		var share := 0.0 if voices == 1 else float(v) / (voices - 1) - 0.5
		v_ratio.append(pow(2.0, detune * share / 1200.0))
		var gains := _pan_gains(clampf(spread * share * 2.0, -1.0, 1.0))
		v_gl.append(gains.x / sqrt(float(voices)))
		v_gr.append(gains.y / sqrt(float(voices)))
		v_phase.append(rng.randf())
		v_mod.append(0.0)
	var partial_phase := PackedFloat32Array()
	partial_phase.resize(voices * ratios.size())
	for p: int in partial_phase.size():
		partial_phase[p] = rng.randf()
	var amp_sum: float = 0.0
	for a: float in amps:
		amp_sum += a
	# SPARKLE grain slots: pitch, phase, age, life, delay (samples), and stereo gains.
	var g_hz := PackedFloat32Array()
	var g_phase := PackedFloat32Array()
	var g_age := PackedInt32Array()
	var g_life := PackedInt32Array()
	var g_wait := PackedInt32Array()
	var g_gl := PackedFloat32Array()
	var g_gr := PackedFloat32Array()
	if wave == Wave.SPARKLE:
		g_hz.resize(grains)
		g_phase.resize(grains)
		g_age.resize(grains)
		g_life.resize(grains)
		g_wait.resize(grains)
		g_gl.resize(grains)
		g_gr.resize(grains)
		for g: int in grains:
			_new_grain(g, g_hz, g_life, g_wait, g_age, g_gl, g_gr, hz0, hz1, width, rng)
	# Filter states per channel (and per formant).
	var ic := PackedFloat32Array([0.0, 0.0, 0.0, 0.0]) ## l1, l2, r1, r2
	var f_ic := PackedFloat32Array()
	f_ic.resize(formants.size() * 4)
	var f_gain: float = 0.0
	for f: Array in formants:
		f_gain += float(f[2])
	var crackle_l: float = 0.0
	var crackle_r: float = 0.0
	var crackle_keep := exp(-1.0 / (CRACKLE_DECAY_S * RATE))
	var noise_norm := 1.0 / sqrt((1.0 - width) * (1.0 - width) + width * width)
	var hold_every := maxi(1, int(RATE / crush)) if crush > 0.0 else 1
	var held_l: float = 0.0
	var held_r: float = 0.0
	var levels := pow(2.0, bits - 1) if bits > 0 else 0.0
	var drive_norm := 1.0 / tanh(drive) if drive > 0.0 else 1.0
	var pan_gains := _pan_gains(pan0)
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
			env = pow(u / swell, 2.0) if u < swell else pow((1.0 - u) / maxf(1.0 - swell, 0.0001), 1.5)
		else:
			env = minf(1.0, ts / attack)
			if decay > 0.0 and ts > attack + hold:
				env *= exp(-(ts - attack - hold) / decay)
		var left := len_s - ts
		if left < tail_fade:
			env *= left / tail_fade
		if am > 0.0:
			env *= 1.0 - am * (0.5 + 0.5 * sin(TAU * am_hz * ts))
		var vl: float = 0.0
		var vr: float = 0.0
		match wave:
			Wave.NOISE:
				var mid := rng.randf_range(-1.0, 1.0)
				if width > 0.0:
					vl = (mid * (1.0 - width) + rng.randf_range(-1.0, 1.0) * width) * noise_norm
					vr = (mid * (1.0 - width) + rng.randf_range(-1.0, 1.0) * width) * noise_norm
				else:
					vl = mid
					vr = mid
			Wave.SPARKLE:
				for g: int in grains:
					if g_wait[g] > 0:
						g_wait[g] -= 1
						continue
					var gu := float(g_age[g]) / g_life[g]
					var gv := sin(TAU * g_phase[g]) * pow(sin(PI * gu), 2.0)
					vl += gv * g_gl[g]
					vr += gv * g_gr[g]
					g_phase[g] += g_hz[g] / RATE
					g_age[g] += 1
					if g_age[g] >= g_life[g]:
						_new_grain(g, g_hz, g_life, g_wait, g_age, g_gl, g_gr, hz0, hz1, width, rng)
				vl /= sqrt(float(grains))
				vr /= sqrt(float(grains))
			Wave.CRACKLE:
				crackle_l *= crackle_keep
				crackle_r *= crackle_keep
				if rng.randf() < density / RATE:
					var tick := rng.randf_range(0.3, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
					var tick_gains := _pan_gains(rng.randf_range(-width, width))
					crackle_l += tick * tick_gains.x
					crackle_r += tick * tick_gains.y
				vl = crackle_l
				vr = crackle_r
			_:
				for v: int in voices:
					var vhz := hz * v_ratio[v]
					v_phase[v] += vhz / RATE
					var s: float = 0.0
					match wave:
						Wave.SINE:
							s = sin(TAU * v_phase[v])
						Wave.TRI:
							s = 4.0 * absf(fposmod(v_phase[v], 1.0) - 0.5) - 1.0
						Wave.SAW:
							s = 2.0 * fposmod(v_phase[v], 1.0) - 1.0
						Wave.SQUARE:
							s = 1.0 if fposmod(v_phase[v], 1.0) < 0.5 else -1.0
						Wave.FM:
							v_mod[v] += vhz * ratio / RATE
							var index := idx1 + (idx0 - idx1) * pow(1.0 - u, 2.0)
							s = sin(TAU * v_phase[v] + index * sin(TAU * v_mod[v]))
						Wave.METAL:
							for p: int in ratios.size():
								var r: float = ratios[p]
								var slot := v * ratios.size() + p
								partial_phase[slot] += vhz * r / RATE
								s += float(amps[p]) * sin(TAU * partial_phase[slot]) * exp(-ts * damp * (r - 1.0))
							s /= amp_sum
					vl += s * v_gl[v]
					vr += s * v_gr[v]
		if not formants.is_empty():
			var fl: float = 0.0
			var fr: float = 0.0
			for f: int in formants.size():
				var formant: Array = formants[f]
				var g := tan(PI * minf(float(formant[0]), RATE * 0.45) / RATE)
				var fk := 1.0 / float(formant[1])
				fl += _svf_band(vl, g, fk, f_ic, f * 4) * float(formant[2])
				fr += _svf_band(vr, g, fk, f_ic, f * 4 + 2) * float(formant[2])
			vl = fl / f_gain * 2.0
			vr = fr / f_gain * 2.0
		elif filter != NO_FILTER:
			var fc := minf(cut0 * pow(cut1 / cut0, u), RATE * 0.45)
			var gk := tan(PI * fc / RATE)
			vl = _svf(vl, gk, k, filter, ic, 0)
			vr = _svf(vr, gk, k, filter, ic, 2)
		if crush > 0.0:
			if i % hold_every == 0:
				held_l = vl
				held_r = vr
			vl = held_l
			vr = held_r
		if levels > 0.0:
			vl = round(vl * levels) / levels
			vr = round(vr * levels) / levels
		if drive > 0.0:
			vl = tanh(vl * drive) * drive_norm
			vr = tanh(vr * drive) * drive_norm
		if pan1 != pan0:
			pan_gains = _pan_gains(lerpf(pan0, pan1, u))
		out_l[start + i] += vl * env * vol * pan_gains.x
		out_r[start + i] += vr * env * vol * pan_gains.y


## Equal-power gains for `pan` (-1 left .. 1 right), 1 each at the center.
static func _pan_gains(pan: float) -> Vector2:
	var angle := (clampf(pan, -1.0, 1.0) + 1.0) * PI * 0.25
	return Vector2(cos(angle), sin(angle)) * sqrt(2.0)


## One step of a state-variable filter (LP, BP, or HP) whose two states live in `ic` at `at` and
## `at + 1`.
static func _svf(x: float, g: float, k: float, mode: int, ic: PackedFloat32Array, at: int) -> float:
	var a1 := 1.0 / (1.0 + g * (g + k))
	var a2 := g * a1
	var a3 := g * a2
	var v3 := x - ic[at + 1]
	var v1 := a1 * ic[at] + a2 * v3
	var v2 := ic[at + 1] + a2 * ic[at] + a3 * v3
	ic[at] = 2.0 * v1 - ic[at]
	ic[at + 1] = 2.0 * v2 - ic[at + 1]
	match mode:
		LP:
			return v2
		BP:
			return v1 * k
		_:
			return x - k * v1 - v2


## A band pass step (formants), unity gain at the center.
static func _svf_band(x: float, g: float, k: float, ic: PackedFloat32Array, at: int) -> float:
	return _svf(x, g, k, BP, ic, at)


func _new_grain(g: int, g_hz: PackedFloat32Array, g_life: PackedInt32Array, g_wait: PackedInt32Array, g_age: PackedInt32Array,
		g_gl: PackedFloat32Array, g_gr: PackedFloat32Array, lo: float, hi: float, width: float, rng: RandomNumberGenerator) -> void:
	g_hz[g] = lo * pow(hi / lo, rng.randf())
	g_life[g] = int(rng.randf_range(0.012, 0.04) * RATE)
	g_wait[g] = int(rng.randf_range(0.0, 0.03) * RATE)
	g_age[g] = 0
	var gains := _pan_gains(rng.randf_range(-width, width))
	g_gl[g] = gains.x
	g_gr[g] = gains.y


## Early reflections of the dry mix: a few short taps, darkened and spread across the field.
func _early(src_l: PackedFloat32Array, src_r: PackedFloat32Array, out_l: PackedFloat32Array, out_r: PackedFloat32Array, level: float) -> void:
	var mono := _mono_lowpassed(src_l, src_r, EARLY_LP_HZ)
	for tap: Array in EARLY_TAPS:
		var delay := int(float(tap[0]) * RATE)
		var gains := _pan_gains(float(tap[1])) * (float(tap[2]) * level)
		for i: int in range(delay, out_l.size()):
			out_l[i] += mono[i - delay] * gains.x
			out_r[i] += mono[i - delay] * gains.y


## A ping-pong echo of the dry mix: repeats alternate right and left, each quieter and darker.
func _echo(src_l: PackedFloat32Array, src_r: PackedFloat32Array, out_l: PackedFloat32Array, out_r: PackedFloat32Array, spec: Dictionary) -> void:
	var time := float(spec.get("time", 0.1))
	var feedback := float(spec.get("feedback", 0.3))
	var mix := float(spec.get("mix", 0.2))
	var tap := _mono_lowpassed(src_l, src_r, 6000.0)
	var gain := mix
	for repeat: int in ECHO_TAPS_MAX:
		if gain < 0.01:
			break
		if repeat > 0:
			tap = _lowpassed(tap, 4500.0)
		var delay := int(time * (repeat + 1) * RATE)
		var out := out_r if repeat % 2 == 0 else out_l
		for i: int in range(delay, out.size()):
			out[i] += tap[i - delay] * gain
		gain *= feedback


## A stereo hall (Freeverb): eight damped feedback combs into four allpasses per side, the right
## side's delays offset, fed by the dry mix after `predelay` and added at `wet`. Each comb's
## feedback gives the room an RT60 of `rt60` seconds.
func _reverb(src_l: PackedFloat32Array, src_r: PackedFloat32Array, out_l: PackedFloat32Array, out_r: PackedFloat32Array,
		wet: float, rt60: float, damp: float, predelay: float) -> void:
	var n := out_l.size()
	var feed := PackedFloat32Array()
	feed.resize(n)
	var pre := int(predelay * RATE)
	for i: int in range(pre, n):
		feed[i] = (src_l[i - pre] + src_r[i - pre]) * 0.5
	for side: int in 2:
		var offset := STEREO_SPREAD if side == 1 else 0
		var acc := PackedFloat32Array()
		acc.resize(n)
		for tuning: int in COMB_TUNING:
			var d := tuning + offset
			var buf := PackedFloat32Array()
			buf.resize(d)
			var feedback := pow(0.001, float(d) / RATE / rt60)
			var low: float = 0.0
			var at: int = 0
			for i: int in n:
				var y := buf[at]
				low = y * (1.0 - damp) + low * damp
				buf[at] = feed[i] + low * feedback
				at += 1
				if at >= d:
					at = 0
				acc[i] += y
		for tuning: int in ALLPASS_TUNING:
			var d := tuning + offset
			var buf := PackedFloat32Array()
			buf.resize(d)
			var at: int = 0
			for i: int in n:
				var b := buf[at]
				var x := acc[i]
				acc[i] = b - x
				buf[at] = x + b * 0.5
				at += 1
				if at >= d:
					at = 0
		var out := out_l if side == 0 else out_r
		var scale := wet / COMB_TUNING.size()
		for i: int in n:
			out[i] += acc[i] * scale


## Lifts the highs: adds `amount` of the signal above AIR_HZ.
func _add_air(x: PackedFloat32Array, amount: float) -> void:
	var high := _high_pass(x, AIR_HZ, RATE)
	for i: int in x.size():
		x[i] += high[i] * amount


func _mono_lowpassed(a: PackedFloat32Array, b: PackedFloat32Array, hz: float) -> PackedFloat32Array:
	var mono := PackedFloat32Array()
	mono.resize(a.size())
	for i: int in a.size():
		mono[i] = (a[i] + b[i]) * 0.5
	return _lowpassed(mono, hz)


## One-pole low pass, returned as a copy.
func _lowpassed(x: PackedFloat32Array, hz: float) -> PackedFloat32Array:
	var y := PackedFloat32Array()
	y.resize(x.size())
	var a := 1.0 - exp(-TAU * hz / RATE)
	var state: float = 0.0
	for i: int in x.size():
		state += (x[i] - state) * a
		y[i] = state
	return y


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


## Where trailing silence (below TRIM_DB of the peak on both channels) begins.
func _trim_end(a: PackedFloat32Array, b: PackedFloat32Array) -> int:
	var floor_amp := maxf(_peak(a), _peak(b)) * db_to_linear(TRIM_DB)
	var last := a.size() - 1
	while last > 0 and absf(a[last]) < floor_amp and absf(b[last]) < floor_amp:
		last -= 1
	return last + 1


func _fade_end(x: PackedFloat32Array) -> void:
	var fade := mini(int(EDGE_FADE_S * RATE), x.size())
	for i: int in fade:
		x[x.size() - 1 - i] *= float(i) / fade


func _peak(x: PackedFloat32Array) -> float:
	var p: float = 0.0
	for s: float in x:
		p = maxf(p, absf(s))
	return p


## RMS of the loudest WINDOW_S window over both channels (hop of a fifth of a window), after a
## high pass at LOUDNESS_HP_HZ so bass-heavy sounds are not judged louder than they sound.
func _loudness(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var xa := _high_pass(a, LOUDNESS_HP_HZ, RATE)
	var xb := _high_pass(b, LOUDNESS_HP_HZ, RATE)
	var n := maxi(1, int(WINDOW_S * RATE))
	var best: float = 0.0
	var start: int = 0
	while start < xa.size():
		var sum: float = 0.0
		var end := mini(xa.size(), start + n)
		for i: int in range(start, end):
			sum += (xa[i] * xa[i] + xb[i] * xb[i]) * 0.5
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


## Writes interleaved 16-bit stereo PCM.
static func _save(left: PackedFloat32Array, right: PackedFloat32Array, path: String) -> void:
	var bytes := PackedByteArray()
	bytes.resize(left.size() * 4)
	for i: int in left.size():
		bytes.encode_s16(i * 4, int(clampf(left[i], -1.0, 1.0) * 32767.0))
		bytes.encode_s16(i * 4 + 2, int(clampf(right[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = true
	stream.data = bytes
	stream.save_to_wav(path)


## Prints length, peak, loudness, and how alike the channels are (1 = mono).
func _report(file: String, left: PackedFloat32Array, right: PackedFloat32Array) -> void:
	var lr: float = 0.0
	var ll: float = 0.0
	var rr: float = 0.0
	for i: int in left.size():
		lr += left[i] * right[i]
		ll += left[i] * left[i]
		rr += right[i] * right[i]
	var corr := lr / maxf(sqrt(ll * rr), 0.000001)
	print("%-16s %5.2fs %6.1fdB %6.1fdB %6.2f" % [file, float(left.size()) / RATE, linear_to_db(maxf(_peak(left), _peak(right))),
		linear_to_db(_loudness(left, right)), corr])
