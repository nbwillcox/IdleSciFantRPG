extends SceneTree
## Balance report (ARCHITECTURE.md section 17). Plays a run headless at 1x the way an idle
## player would: start with one unit, hire the next recruit as soon as gold allows,
## auto-equip, never ascend. Once the roster is full, gold goes to the cheapest permanent
## upgrade. Prints progress every half hour, then drop rates by tier, gold per hour, and
## time per stage.
## Usage: <godot_console> --headless --path . -s res://tools/balance_report.gd -- --hours=10 --seed=1 --target=250
## Try a tuning without editing data: --set=gold_base=6,enemy_count_step_stages=8 (integer fields).
## Pick the first unit with --start=<unit id> (new games let the player choose).
## Ascension policies: --ascend=<level> (as soon as a unit reaches it) or --ascend_every_min=<minutes>
## (each run lasts that long); after each ascension the idle player buys the cheapest Rift Perks.

const DEFAULTS: Dictionary[String, int] = {"hours": 10, "seed": 1, "target": 250, "ascend": 0, "ascend_every_min": 0}
const SECONDS_PER_HOUR: int = 3600
const REPORTS_PER_HOUR: int = 2
const MINUTES_PER_HOUR: int = 60
const SET_ARG: String = "--set="


func _initialize() -> void:
	var b: BalanceConfig = (load("res://data/balance.tres") as BalanceConfig).duplicate(true)
	_apply_overrides(b)
	var catalog: Catalog = load("res://data/catalog.tres")
	var opts := _options()
	var start_id := b.starting_unit_id
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--start="):
			start_id = StringName(arg.trim_prefix("--start="))
	var ids: Array[StringName] = [start_id]
	var state := GameState.create(b, opts["seed"], ids)
	var loop := StageLoop.new(b, catalog, state)
	var ticks_per_report: int = b.ticks_per_second * SECONDS_PER_HOUR / REPORTS_PER_HOUR
	var tiers: Dictionary[int, int] = {}
	var battles: int = 0
	var wipes: int = 0
	var reached_at: float = -1.0
	var ascensions_done: int = 0
	var run_started_tick: int = 0
	print("time    stage  best  lvl(start) roster  gold      wipes  upgrades")
	for report: int in opts["hours"] * REPORTS_PER_HOUR:
		for _i: int in ticks_per_report:
			loop.tick()
			for ev: Dictionary in loop.outbox:
				match ev[BattleEvent.KEY_KIND]:
					BattleEvent.DROP:
						tiers[ev[BattleEvent.KEY_VALUE]] = tiers.get(ev[BattleEvent.KEY_VALUE], 0) + 1
					BattleEvent.VICTORY:
						battles += 1
					BattleEvent.WIPE:
						battles += 1
						wipes += 1
					BattleEvent.STAGE:
						_hire_if_affordable(state, catalog, b)
			loop.outbox.clear()
			if reached_at < 0.0 and state.roster[0].level >= opts["target"]:
				reached_at = float(loop.total_ticks) / (b.ticks_per_second * SECONDS_PER_HOUR)
			var by_level: bool = opts["ascend"] > 0 and state.roster[0].level >= opts["ascend"]
			var by_time: bool = opts["ascend_every_min"] > 0 and loop.total_ticks - run_started_tick >= opts["ascend_every_min"] * 60 * b.ticks_per_second
			if (by_level or by_time) and AscensionRules.can_ascend(state, b):
				run_started_tick = loop.total_ticks
				AscensionRules.ascend(state, b, catalog)
				_buy_perks(state, catalog)
				loop.restart_battle()
				ascensions_done += 1
		var hours := float(report + 1) / REPORTS_PER_HOUR
		print("%4.1fh  %5d %5d  %6d     %4d  %8d  %5d  %s" % [hours, state.stage.stage, state.best_stage, state.roster[0].level, state.roster.size(), state.gold, wipes, _upgrade_text(state, catalog)])
	var total_hours := float(opts["hours"])
	print("")
	if reached_at >= 0.0:
		print("Level %d reached at %dh %02dm" % [opts["target"], int(reached_at), int(fmod(reached_at, 1.0) * MINUTES_PER_HOUR)])
	else:
		print("Level %d not reached in %d hours" % [opts["target"], opts["hours"]])
	if ascensions_done > 0:
		var perk_text := PackedStringArray()
		for def: RiftPerkDef in catalog.perks:
			perk_text.append("%s %d" % [def.id, RiftPerks.level(state, def.id)])
		print("Ascensions: %d, best stage %d, shards left %d, perks: %s" % [ascensions_done, state.best_stage, state.shards, ", ".join(perk_text)])
	var drops: int = 0
	for tier: int in tiers:
		drops += tiers[tier]
	print("Battles %d, wipes %d, avg %.1f s per stage" % [battles, wipes, total_hours * SECONDS_PER_HOUR / maxf(1.0, battles)])
	print("Gold per hour (avg incl. spent on hires and upgrades): %d" % int((state.gold + _spent(state, catalog, b)) / total_hours))
	for rarity: RarityDef in catalog.rarities:
		var n: int = tiers.get(rarity.tier, 0)
		print("  %-10s %6d  %5.1f%%" % [rarity.display_name, n, 100.0 * n / maxf(1.0, drops)])
	quit(0)


func _hire_if_affordable(state: GameState, catalog: Catalog, b: BalanceConfig) -> void:
	for def: UnitDef in catalog.units:
		if Recruiting.check_hire(state, def.id, catalog, b) == Recruiting.Result.OK:
			Recruiting.hire(state, def.id, catalog, b)
			EquipRules.auto_equip(state, catalog, b)
			return
	if state.roster.size() < b.roster_max:
		return
	while true:
		var cheapest: UpgradeDef = null
		for def: UpgradeDef in catalog.upgrades:
			if Upgrades.check_buy(state, def.id, catalog) == Upgrades.Result.OK:
				if cheapest == null or Upgrades.next_cost(state, def) < Upgrades.next_cost(state, cheapest):
					cheapest = def
		if cheapest == null:
			return
		Upgrades.buy(state, cheapest.id, catalog)


## After each ascension the idle player spends shards on the cheapest perk until broke.
func _buy_perks(state: GameState, catalog: Catalog) -> void:
	while true:
		var cheapest: RiftPerkDef = null
		for def: RiftPerkDef in catalog.perks:
			if RiftPerks.check_buy(state, def.id, catalog) == RiftPerks.Result.OK:
				if cheapest == null or RiftPerks.next_cost(state, def) < RiftPerks.next_cost(state, cheapest):
					cheapest = def
		if cheapest == null:
			return
		RiftPerks.buy(state, cheapest.id, catalog)


func _upgrade_text(state: GameState, catalog: Catalog) -> String:
	var parts := PackedStringArray()
	for def: UpgradeDef in catalog.upgrades:
		parts.append(str(Upgrades.level(state, def.id)))
	return "/".join(parts)


func _spent(state: GameState, catalog: Catalog, b: BalanceConfig) -> int:
	var total: int = 0
	for n: int in range(1, state.hires + 1):
		total += Economy.recruit_cost(n, b)
	for def: UpgradeDef in catalog.upgrades:
		total += Upgrades.spent(state, def)
	return total


func _apply_overrides(b: BalanceConfig) -> void:
	for arg: String in OS.get_cmdline_user_args():
		if not arg.begins_with(SET_ARG):
			continue
		for pair: String in arg.trim_prefix(SET_ARG).split(","):
			var parts := pair.split("=")
			if parts.size() == 2 and parts[0] in b:
				b.set(parts[0], parts[1].to_int())
				print("override %s = %s" % [parts[0], parts[1]])


func _options() -> Dictionary[String, int]:
	var out: Dictionary[String, int] = DEFAULTS.duplicate()
	for arg: String in OS.get_cmdline_user_args():
		for key: String in DEFAULTS:
			var prefix := "--%s=" % key
			if arg.begins_with(prefix):
				out[key] = arg.trim_prefix(prefix).to_int()
	return out
