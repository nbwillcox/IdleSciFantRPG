class_name AudioCatalog
extends Resource
## Music tracks by family and the synth sound effects by name (data/audio.tres).

@export var tracks: Array[MusicTrackDef] = []
@export var sfx: Dictionary[StringName, AudioStream] = {}


func tracks_for(family: StringName) -> Array[MusicTrackDef]:
	var out: Array[MusicTrackDef] = []
	for track: MusicTrackDef in tracks:
		if track.family == family:
			out.append(track)
	return out
