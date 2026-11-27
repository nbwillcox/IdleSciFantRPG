class_name MusicTrackDef
extends Resource
## One generated music track and the environment family it plays in ("boss" for boss stages).
## The track is referenced by path, not embedded: the web build ships music in a separate
## pack (music.pck) that loads after the game starts, so this def must load without it.

@export var id: StringName = &""
@export var family: StringName = &""
@export_file("*.mp3", "*.ogg", "*.wav") var stream_path: String = ""


## True once the track's file can be loaded (always on desktop; on web after music.pck).
func is_available() -> bool:
	return not stream_path.is_empty() and ResourceLoader.exists(stream_path)


## The track's stream, or null while it is not available yet.
func load_stream() -> AudioStream:
	return load(stream_path) as AudioStream if is_available() else null
