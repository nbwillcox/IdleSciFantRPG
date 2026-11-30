class_name AudioCatalog
extends Resource
## Music tracks by family and the synth sound effects by name (data/audio.tres).
## An effect is one AudioStreamWAV, or an AudioStreamRandomizer holding variants: Audio picks
## a variant itself and applies its random_pitch and random_volume_offset_db spread.

@export var tracks: Array[MusicTrackDef] = []
@export var sfx: Dictionary[StringName, AudioStream] = {}
## Attack sound by DefEnums.Channel (index = channel), for party units and regular enemies.
@export var party_attack_sfx: Array[StringName] = []
@export var enemy_attack_sfx: Array[StringName] = []
@export var boss_attack_sfx: StringName = &""
@export var fallback_attack_sfx: StringName = &"" ## An attacker that never spawned (should not happen).
## Skill cue by SkillEffect.Kind (index = kind); &"" means that kind's own events sound instead.
@export var skill_sfx: Array[StringName] = []
@export var skill_fallback_sfx: StringName = &""
## How much an effect matters when every voice is busy (unlisted effects are 0). A new effect
## takes a voice that has finished; failing that, the voice of an effect that matters no more
## than it does, nearest its end. An effect is never cut off for one that matters less: the
## lesser one is skipped. So a skill's cue rings out over the hits that follow it.
@export var sfx_priority: Dictionary[StringName, int] = {}
## The short victory song after a boss falls (a WAV kept in the main pack, played on the
## Music bus once the defeat sequence ends).
@export var boss_fanfare: AudioStream


func priority_of(sfx_name: StringName) -> int:
	return sfx_priority.get(sfx_name, 0)


func tracks_for(family: StringName) -> Array[MusicTrackDef]:
	var out: Array[MusicTrackDef] = []
	for track: MusicTrackDef in tracks:
		if track.family == family:
			out.append(track)
	return out
