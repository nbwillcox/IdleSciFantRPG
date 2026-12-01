extends SceneTree
## Power curve: a strong party against the enemies of a stage, per stage band and ascension
## count, measured with the real factories and the real Battle.
##   godot --headless --path . -s res://tools/power_curve.gd -- [--stages=1,50,100] [--asc=0,5,10]
##       [--relics=0,3,6] [--level_pct=100] [--upgrades=N] [--runs=5] [--set=field=value,...]
##       [--transcends=N] [--stars=all]   (the party has transcended N times; it owns every star)
##       [--mastery=0..10]                (every unit in the party is at this mastery level)
##       [--awaken=0..5]                  (every relic the party wears is at this awakening tier)
##
## The party it builds (the "strong save" model; every figure is printed beside its row):
##  - the first four catalog units at level = stage x level_pct / 100 (at least 1);
##  - best-roll gear in all three slots at item level = stage: Glowing artifacts carrying the
##    critical build (Keen Edge, Executioner, Arc Conduit) from artifact_ascensions on,
##    Legendary pieces before;
##  - the Precision doctrine from doctrine_unlock_ascensions on;
##  - permanent upgrades at --upgrades=N levels per track, or, by default, what the gold of the
##    climb buys: 3 kills a stage from 1 to the stage, once per run (ascensions + 1), split over
##    the tracks;
##  - 0, 3, or 6 mythic relics, handed out as auto-equip would.
## Rift Perks change XP, gold, and where a run starts, not a fight, so they are left out.
##
## What it reports. A "round" is one turn for the busiest party member (or enemy); ticks are sim
## ticks (10 a second at 1x). hits = blows that landed on the boss before it fell.
##  - wave: a normal wave at the stage (the next stage when this one is a boss stage).
##  - boss / super: one boss, one super boss, built at the stage.
##  - --walls [--levels=100,300,1000,3000]: instead of stage bands, parties of fixed levels:
##    the deepest stage each can clear, the fights there, and the wave 300 stages past it.
##  - wiped: the same wave and boss with the party unable to hurt them (every enemy dodges),
##    until the party is down; "never" when the battle times out first.

const ARTIFACT_TIER: int = 6
const LEGENDARY_TIER: int = 5
const ARTIFACT_ASCENSIONS: int = 3
const BUILD: Array[StringName] = [&"keen_edge", &"executioner", &"arc_conduit"]
const DOCTRINE: StringName = &"precision"
const KILLS_PER_STAGE: int = 3
const WALL_FROM: int = 20000 ## --walls searches down from here.
const PAST_STAGES: int = 300

var _b: BalanceConfig
var _catalog: Catalog
var _args: Dictionary[String, String] = {}


func _initialize() -> void:
	_b = (load("res://data/balance.tres") as BalanceConfig).duplicate(true)
	_catalog = load("res://data/catalog.tres")
	for a: String in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1) if a.contains("=") else ""
	_apply_overrides()
	var stages := _ints("stages", "1,50,100,250,500,1000,2000,3000")
	var ascensions := _ints("asc", "0,5,10,25,50")
	var relic_counts := _ints("relics", "0,3,6")
	var runs := int(_args.get("runs", "5"))
	var level_pct := int(_args.get("level_pct", "100"))
	if _args.has("walls"):
		_walls(_ints("levels", "100,300,1000,3000"), ascensions, relic_counts, runs)
		quit(0)
		return
	print("level = stage x %d%%; %d seeds per cell; rounds/ticks are averages" % [level_pct, runs])
	for asc: int in ascensions:
		print("")
		print("### %d ascensions" % asc)
		print("| stage | level | upg | relics | party raw/round | party HP | DEF | fill | enemy HP/ATK/DEF | boss HP/ATK/DEF | super HP | wave rounds (ticks) | boss rounds (ticks) hits | super rounds (ticks) hits | wiped by wave | wiped by boss |")
		print("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|")
		for stage: int in stages:
			for relics: int in relic_counts:
				print(_row(stage, asc, relics, level_pct, runs))
	quit(0)


## --walls: where a party of a fixed level stands. The wall is the deepest stage whose wave it
## clears (Rebalance.fit, the rule a save from before the curve is settled by); the fights are
## measured there, and the wave again 300 stages past it.
func _walls(levels: PackedInt32Array, ascensions: PackedInt32Array, relic_counts: PackedInt32Array, runs: int) -> void:
	print("gear item level = level; %d seeds per cell" % runs)
	print("| asc | level | relics | wall stage | wave rounds (ticks) | boss rounds (ticks) hits | super rounds (ticks) hits | wave 300 past |")
	print("|---|---|---|---|---|---|---|---|")
	var boss_def: EnemyDef = _catalog.boss_enemies()[0]
	var super_def: EnemyDef = _catalog.super_boss_enemies()[0]
	for asc: int in ascensions:
		for level: int in levels:
			for relics: int in relic_counts:
				var probe := _party(level, asc, relics, level, 1)
				probe.state.stage.stage = WALL_FROM
				var wall := Rebalance.fit(probe.state, _catalog, _b)
				var wave_stage := wall - 1 if StageState.is_boss_stage(wall, _b) and wall > _b.stage_floor else wall
				var wave := Tally.new()
				var boss_fight := Tally.new()
				var super_fight := Tally.new()
				var past := Tally.new()
				for run: int in runs:
					_fight(wave, _party(level, asc, relics, level, 1 + run), wave_stage, null, false)
					_fight(boss_fight, _party(level, asc, relics, level, 1 + run), wall, boss_def, false)
					_fight(super_fight, _party(level, asc, relics, level, 1 + run), wall, super_def, false)
					_fight(past, _party(level, asc, relics, level, 1 + run), wave_stage + PAST_STAGES + 1, null, false)
				print("| %d | %d | %d | %d | %s | %s %s | %s %s | %s |" % [asc, level, relics, wall, wave.text(false),
					boss_fight.text(false), boss_fight.hits_text(), super_fight.text(false), super_fight.hits_text(), past.text(false)])


func _row(stage: int, asc: int, relics: int, level_pct: int, runs: int) -> String:
	var level := maxi(1, stage * level_pct / IntMath.PERCENT)
	var wave_stage := stage + 1 if StageState.is_boss_stage(stage, _b) else stage
	var boss_def: EnemyDef = _catalog.boss_enemies()[0]
	var super_def: EnemyDef = _catalog.super_boss_enemies()[0]
	var regular: EnemyDef = _catalog.regular_enemies_at(wave_stage)[0]
	var probe := _party(stage, asc, relics, level, 1)
	var upgrade_level := probe.upgrades
	var raw := 0
	var hp := 0
	var reduction := 0
	var fill := 0
	for c: Combatant in probe.fighters:
		raw += HitResolver.raw_attack(c)
		hp += c.max_hp + c.shield
		reduction += c.reduction
		fill = maxi(fill, c.atb_fill)
	reduction /= maxi(1, probe.fighters.size())
	var pressure := TranscendRules.pressure_ascensions(probe.state, _b)
	var foe := CombatantFactory.from_enemy(0, regular, wave_stage, _b, pressure)
	var boss := CombatantFactory.from_enemy(0, boss_def, stage, _b, pressure)
	var super_boss := CombatantFactory.from_enemy(0, super_def, stage, _b, pressure)
	var wave := Tally.new()
	var boss_fight := Tally.new()
	var super_fight := Tally.new()
	var wiped_wave := Tally.new()
	var wiped_boss := Tally.new()
	for run: int in runs:
		var seed_number := 1 + run
		_fight(wave, _party(stage, asc, relics, level, seed_number), wave_stage, null, false)
		_fight(boss_fight, _party(stage, asc, relics, level, seed_number), stage, boss_def, false)
		_fight(super_fight, _party(stage, asc, relics, level, seed_number), stage, super_def, false)
		_fight(wiped_wave, _party(stage, asc, relics, level, seed_number), wave_stage, null, true)
		_fight(wiped_boss, _party(stage, asc, relics, level, seed_number), stage, boss_def, true)
	return "| %d | %d | %d | %d | %s | %s | %s | %d | %s / %s / %s | %s / %s / %s | %s | %s | %s %s | %s %s | %s | %s |" % [
		stage, level, upgrade_level, relics, _n(raw), _n(hp), _n(reduction), fill,
		_n(foe.max_hp), _n(HitResolver.raw_attack(foe)), _n(foe.reduction),
		_n(boss.max_hp), _n(HitResolver.raw_attack(boss)), _n(boss.reduction), _n(super_boss.max_hp),
		wave.text(false), boss_fight.text(false), boss_fight.hits_text(), super_fight.text(false), super_fight.hits_text(),
		wiped_wave.text(true), wiped_boss.text(true)]


## One battle. `lone` fields that enemy alone; null spawns the stage's own wave. `helpless`
## makes every enemy dodge everything, so only the enemies' side of the fight is measured.
func _fight(tally: Tally, party: Party, stage: int, lone: EnemyDef, helpless: bool) -> void:
	var enemies: Array[Combatant] = []
	if lone != null:
		enemies.append(CombatantFactory.from_enemy(0, lone, stage, _b, TranscendRules.pressure_ascensions(party.state, _b)))
	else:
		enemies = StageSpawner.spawn(stage, _catalog, party.state.rng, _b, TranscendRules.pressure_ascensions(party.state, _b))
	if helpless:
		for e: Combatant in enemies:
			e.dodge_pct = IntMath.PERCENT
	var battle := Battle.new(stage, party.fighters, enemies, party.state.rng, _b, _catalog)
	battle.ascensions = TranscendRules.pressure_ascensions(party.state, _b)
	battle.run(_b.battle_max_ticks)
	var side := DefEnums.Side.ENEMY if helpless else DefEnums.Side.PARTY
	var rounds := 0
	for c: Combatant in battle.combatants:
		if c.side == side:
			rounds = maxi(rounds, c.turns)
	var hits := 0
	for ev: Dictionary in battle.events:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.HIT and int(ev[BattleEvent.KEY_DST]) == enemies[0].id:
			hits += 1
	var decided := battle.outcome == (Battle.Outcome.WIPE if helpless else Battle.Outcome.VICTORY)
	var timed_out := battle.tick >= _b.battle_max_ticks
	tally.add(rounds, battle.tick, hits, decided and not (helpless and timed_out))


## The strong party at a stage: units, gear, upgrades, doctrine, relics (see the header).
func _party(stage: int, asc: int, relics: int, level: int, seed_number: int) -> Party:
	var ids: Array[StringName] = []
	for i: int in _b.party_size:
		ids.append(_catalog.units[i].id)
	var state := GameState.create(_b, seed_number, ids)
	state.ascension.count = asc
	state.transcends = int(_args.get("transcends", "0"))
	state.ascensions_banked = state.transcends * _b.transcend_min_ascensions
	if _args.get("stars", "") == "all":
		for star: StarNodeDef in _catalog.constellation.nodes:
			if star.kind != StarNodeDef.Kind.FIFTH_SLOT: # Four fight here, as in every other row.
				state.constellation.append(star.id)
	state.stage.stage = stage
	state.best_stage = stage
	if state.lifetime_ascensions() >= _b.doctrine_unlock_ascensions:
		state.doctrine = DOCTRINE
	var out := Party.new()
	out.state = state
	out.upgrades = _upgrade_levels(stage, asc)
	for def: UpgradeDef in _catalog.upgrades:
		state.upgrades[def.id] = out.upgrades
	var artifacts := state.lifetime_ascensions() >= ARTIFACT_ASCENSIONS
	var rarity := _catalog.rarity(ARTIFACT_TIER if artifacts else LEGENDARY_TIER)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_number
	for unit: Unit in state.roster:
		unit.level = level
		for slot: int in unit.gear.size():
			var item := LootRoller.make_item(_base(slot), rarity, stage, state.next_item_uid, rng, _b)
			state.next_item_uid += 1
			if artifacts:
				item.special = true
				item.effect = BUILD[slot % BUILD.size()]
			unit.gear[slot] = item
	var all_relics: Array[RelicDef] = []
	for mythic: MythicDef in _catalog.mythic_roster.mythics:
		all_relics.append_array(mythic.relics)
	for i: int in mini(relics, all_relics.size()):
		var relic := MythicRules.make_relic(all_relics[i], stage, state.next_item_uid, _catalog, _b)
		state.relic_tiers[all_relics[i].id] = int(_args.get("awaken", "0"))
		state.next_item_uid += 1
		for unit: Unit in state.roster:
			if unit.gear[relic.slot] == null or not unit.gear[relic.slot].relic:
				unit.gear[relic.slot] = relic
				break
	for def: UnitDef in _catalog.units:
		state.mastery[def.id] = MasteryRules.xp_for(int(_args.get("mastery", "0")), _b)
	var hp_pct := Upgrades.bonus_pct(state, _catalog, DefEnums.UpgradeEffect.HP)
	var damage_pct := Upgrades.bonus_pct(state, _catalog, DefEnums.UpgradeEffect.DAMAGE)
	var doctrine := Doctrines.chosen(state, _catalog)
	for slot: int in state.party.size():
		var unit := state.roster[state.party[slot]]
		var c := CombatantFactory.from_unit(slot, unit, _catalog.find_unit(unit.def_id), asc, _b, hp_pct, damage_pct, _catalog, doctrine, Constellation.owned(state, _catalog))
		MasteryRules.apply(c, _catalog.find_unit(unit.def_id), MasteryRules.level(state, unit.def_id, _b), _b)
		MythicRules.apply_relics(c, unit, _catalog, state.relic_tiers)
		out.fighters.append(c)
	return out


## The first gear base of a slot.
func _base(slot: int) -> GearDef:
	var best: GearDef = null
	for def: GearDef in _catalog.gear:
		if def.slot == slot and best == null:
			best = def
	return best


## Upgrade levels per track: --upgrades=N, or what the climb's gold buys (see the header).
func _upgrade_levels(stage: int, asc: int) -> int:
	if _args.has("upgrades"):
		return int(_args["upgrades"])
	var gold := 0
	for s: int in range(1, stage + 1):
		gold += KILLS_PER_STAGE * Economy.gold_per_kill(s, asc, false, _b)
	gold *= asc + 1
	var tracks := maxi(1, _catalog.upgrades.size())
	var def: UpgradeDef = _catalog.upgrades[0]
	var purse := gold / tracks
	var owned := 0
	while purse >= Upgrades.cost_at(def, owned):
		purse -= Upgrades.cost_at(def, owned)
		owned += 1
	return owned


func _ints(key: String, fallback: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	for part: String in String(_args.get(key, fallback)).split(",", false):
		out.append(int(part))
	return out


func _apply_overrides() -> void:
	for pair: String in String(_args.get("set", "")).split(",", false):
		var field := pair.get_slice("=", 0)
		if field in _b:
			_b.set(field, int(pair.get_slice("=", 1)))
			print("set %s = %s" % [field, pair.get_slice("=", 1)])
		else:
			print("unknown balance field: %s" % field)


static func _n(value: int) -> String:
	if value >= 10_000_000_000:
		return "%.1fB" % (value / 1_000_000_000.0)
	if value >= 10_000_000:
		return "%.1fM" % (value / 1_000_000.0)
	if value >= 10_000:
		return "%.1fK" % (value / 1_000.0)
	return str(value)


class Party extends RefCounted:
	var state: GameState
	var fighters: Array[Combatant] = []
	var upgrades: int = 0


class Tally extends RefCounted:
	var rounds: int = 0
	var ticks: int = 0
	var hits: int = 0
	var count: int = 0
	var undecided: int = 0

	func add(round_count: int, tick_count: int, hit_count: int, decided: bool) -> void:
		count += 1
		if not decided:
			undecided += 1
			return
		rounds += round_count
		ticks += tick_count
		hits += hit_count

	func text(wipe: bool) -> String:
		var done := count - undecided
		if done == 0:
			return "never" if wipe else "lost"
		var note := "" if undecided == 0 else " [%d/%d %s]" % [undecided, count, "never" if wipe else "lost"]
		return "%.1f (%d)%s" % [float(rounds) / done, ticks / done, note]

	func hits_text() -> String:
		var done := count - undecided
		return "" if done == 0 else "%.1f" % (float(hits) / done)
