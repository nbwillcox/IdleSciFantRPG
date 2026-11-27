extends Node
## Environments, time of day, weather, and the plate hold timer (ARCHITECTURE.md section 9).
## Holds an environment for a random 10-20 min of wall time, then picks the next by weight,
## skipping the last few. Rolls come from the run's ENV stream, so they are saved with it.

var current: StringName = &""
var time_of_day: DefEnums.TimeOfDay = DefEnums.TimeOfDay.DAY
var weather: DefEnums.Weather = DefEnums.Weather.CLEAR
var hold_left: float = 0.0
var recent: Array[StringName] = []


## Called by Game once a run exists. Picks a first environment if none is set.
func start() -> void:
	if current == &"" or not Game.state.unlocked_envs.has(current):
		advance()
	_apply_dev_args()
	_announce()


## Dev-only overrides for previews: --env=<id> --weather=<n> --tod=<n>.
func _apply_dev_args() -> void:
	var env := Game.dev_arg("--env=")
	if not env.is_empty():
		current = StringName(env)
	var w := Game.dev_arg("--weather=")
	if w.is_valid_int():
		weather = w.to_int() as DefEnums.Weather
	var t := Game.dev_arg("--tod=")
	if t.is_valid_int():
		time_of_day = t.to_int() as DefEnums.TimeOfDay


## Forgets the current environment (a new run or leaving to the title screen).
func reset() -> void:
	current = &""
	hold_left = 0.0
	recent.clear()


## Picks the next environment now.
func advance() -> void:
	var b := Data.balance
	var rng := Game.state.rng.stream(RngStreams.ENV)
	current = EnvRules.pick_next(Data.catalog, Game.state.unlocked_envs, recent, rng, b)
	time_of_day = EnvRules.roll_time_of_day(rng, b)
	weather = EnvRules.roll_weather(rng, b)
	hold_left = EnvRules.roll_hold_seconds(rng, b)
	recent.append(current)
	while recent.size() > b.env_skip_recent:
		recent.remove_at(0)
	_announce()


## Runs the hold timer forward (used for offline time). May switch environments.
func pass_time(seconds: float) -> void:
	hold_left -= seconds
	if hold_left <= 0.0:
		advance()


func current_def() -> EnvironmentDef:
	for def: EnvironmentDef in Data.catalog.environments:
		if def.id == current:
			return def
	return null


func to_dict() -> Dictionary:
	var ids: Array[String] = []
	for id: StringName in recent:
		ids.append(String(id))
	return {"current": String(current), "time_of_day": time_of_day, "weather": weather, "hold_left": hold_left, "recent": ids}


func from_dict(d: Dictionary) -> void:
	current = StringName(str(d.get("current", "")))
	time_of_day = int(d.get("time_of_day", DefEnums.TimeOfDay.DAY)) as DefEnums.TimeOfDay
	weather = int(d.get("weather", DefEnums.Weather.CLEAR)) as DefEnums.Weather
	hold_left = float(d.get("hold_left", 0.0))
	recent.clear()
	for id: Variant in d.get("recent", []):
		recent.append(StringName(str(id)))


func _process(delta: float) -> void:
	if not Game.running or current == &"":
		return
	pass_time(delta)


func _announce() -> void:
	Events.env_changed.emit(current, time_of_day, weather)
