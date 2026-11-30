class_name RngStreams
extends RefCounted
## Named, independently seeded RNG streams. States can be saved and restored.
## Using separate streams keeps, say, spawn rolls from shifting hit rolls.

const SPAWN: StringName = &"spawn"
const TARGET: StringName = &"target"
const HIT: StringName = &"hit"
const LOOT: StringName = &"loot"
const ENV: StringName = &"env"
const CRIT: StringName = &"crit" ## Critical rolls; drawn only by a fighter that has critical chance.

var base_seed: int = 0
var _streams: Dictionary[StringName, RandomNumberGenerator] = {}


func _init(seed_value: int) -> void:
	base_seed = seed_value


func stream(stream_name: StringName) -> RandomNumberGenerator:
	if not _streams.has(stream_name):
		var rng := RandomNumberGenerator.new()
		rng.seed = ("%d:%s" % [base_seed, stream_name]).hash()
		_streams[stream_name] = rng
	return _streams[stream_name]


## Picks an index in [0, count) from the named stream.
func pick_index(stream_name: StringName, count: int) -> int:
	return stream(stream_name).randi_range(0, count - 1)


func get_states() -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for stream_name: StringName in _streams:
		out[stream_name] = _streams[stream_name].state
	return out


## JSON-safe copy: 64-bit states as decimal strings.
func to_dict() -> Dictionary:
	var out := {}
	for stream_name: StringName in _streams:
		out[String(stream_name)] = str(_streams[stream_name].state)
	return out


func from_dict(d: Dictionary) -> void:
	for key: Variant in d:
		stream(StringName(str(key))).state = str(d[key]).to_int()


func set_states(states: Dictionary[StringName, int]) -> void:
	for stream_name: StringName in states:
		stream(stream_name).state = states[stream_name]
