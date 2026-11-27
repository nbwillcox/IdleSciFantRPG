extends SceneTree
## Sim cost check (ARCHITECTURE.md section 16): times stage-loop ticks for a full party
## against full enemy waves and boss fights deep into a run. Target: under 1 ms per tick.
## Usage: <godot_console> --headless --path . -s res://tools/perf_report.gd -- --ticks=20000

const TICKS_DEFAULT: int = 20000


func _initialize() -> void:
	var b: BalanceConfig = load("res://data/balance.tres")
	var catalog: Catalog = load("res://data/catalog.tres")
	var ticks := TICKS_DEFAULT
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--ticks="):
			ticks = arg.trim_prefix("--ticks=").to_int()
	var ids: Array[StringName] = []
	for def: UnitDef in catalog.units.slice(0, b.roster_max):
		ids.append(def.id)
	for stage: int in [40, 300, 1200]:
		var state := GameState.create(b, 7, ids)
		state.stage.stage = stage
		for unit: Unit in state.roster:
			unit.level = stage
		var loop := StageLoop.new(b, catalog, state)
		var start := Time.get_ticks_usec()
		for _i: int in ticks:
			loop.tick()
			loop.outbox.clear()
		var per_tick := float(Time.get_ticks_usec() - start) / ticks
		print("stage %4d: %6.1f us per tick over %d ticks (%d battles)" % [stage, per_tick, ticks, state.records.get(Records.VICTORIES, 0) + state.records.get(Records.WIPES, 0)])
	quit(0)
