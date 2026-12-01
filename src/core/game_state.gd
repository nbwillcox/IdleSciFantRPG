class_name GameState
extends RefCounted
## Everything one save owns. Plain data; the rules live in the core modules that edit it.

var seed_value: int = 0
var rng: RngStreams
var stage: StageState
var best_stage: int = 0
var gold: int = 0
var ascension: AscensionState = AscensionState.new()
var roster: Array[Unit] = []
var party: PackedInt32Array = PackedInt32Array() ## Roster indices, one per active slot.
var hires: int = 0 ## Recruits bought. The starting unit is not a hire.
var inventory: Inventory = Inventory.new()
var next_item_uid: int = 1
var unlocked_envs: Array[StringName] = []
var artifacts_seen: bool = false
var auto_equip: bool = true
var auto_sell_junk: bool = false ## Sell junk as it drops (from auto_sell_ascensions).
var auto_sell_artifacts: bool = false ## Sell bag artifacts as they drop (from auto_sell_ascensions).
var upgrades: Dictionary[StringName, int] = {} ## Permanent upgrade levels by UpgradeDef id.
var shards: int = 0 ## Rift Shards, earned by ascending, spent on Rift Perks.
var perks: Dictionary[StringName, int] = {} ## Rift Perk levels by RiftPerkDef id.
var run_start_stage: int = 0 ## Stage this run (since the last ascension) began at.
var run_best_stage: int = 0 ## Deepest stage this run has reached.
## Lifetime records (never reset): see Records.KEYS. Counted by StageLoop.
var records: Dictionary[StringName, int] = {}
## One-time hints this run has been shown (Guide.HINTS), so none shows twice.
var hints_seen: Dictionary[StringName, bool] = {}
## The artifact journal (Artifacts.note_found): how many artifacts of each gear base and of
## each effect this save has ever found. About discovery, not ownership: nothing is taken out
## when a piece is sold, replaced, or lost to an ascension.
var journal_bases: Dictionary[StringName, int] = {}
## The doctrine this save chose (Doctrines): permanent, kept through every ascension. Empty
## until the player chooses one.
var doctrine: StringName = &""
## Set on a save from before the enemy power curve (version 7): its stage is checked against
## the curve once, when it loads (Rebalance), and the mark is cleared.
var rebalance_pending: bool = false
## Whole seconds of active play (ActivePlay): the clock the endgame's systems keep time on.
## It never moves while the player is away.
var active_seconds: int = 0
## Consumables held (Supplies): ConsumableDef id -> count. Kept through every ascension.
var supplies: Dictionary[StringName, int] = {}
var supply_rolls: int = 0 ## Boss supply drops rolled so far: seeds the next one.
## Rift Incursions (RiftRules). Void Cores: the balance to spend, and every one ever earned
## (the reward track reads that). Times are on the active-play clock.
var void_cores: int = 0
var void_cores_earned: int = 0
var rift_tier: int = 0 ## The highest tier cleared.
var rift_next_at: int = 0 ## When the next rift opens (0: not scheduled yet).
var rift_open_until: int = 0 ## When the open rift closes (0: none is open).
var rift_offer: Array[StringName] = [] ## The open rift's modifiers.
var rift_count: int = 0 ## Rifts opened so far: seeds the next roll.
var rift_clears: int = 0
var rift_best_ticks: int = 0 ## The fastest clear, in ticks (0: none yet).
var rift_track_claimed: int = 0 ## Reward track steps claimed, in order.
var cosmetics: Array[StringName] = [] ## Accent schemes this save has unlocked.
## Kills per boss (EnemyDef id), in the stage run and the Gauntlet: the Gauntlet's gate and the
## trophy shelf read it. Part of the main run: it counts while away as the fights happen.
var boss_kills: Dictionary[StringName, int] = {}
## A season run's own rules, set only on a season's state (SeasonRules): the week's modifiers,
## which every stage battle is fought under, and the units it keeps out of the recruit pool.
var mutators: Array[StringName] = []
var banned: Array[StringName] = []
## Weekly seasons, kept on the main save. season_run is this week's run as it was last put
## down (a whole GameState dictionary; empty: not started).
var season_week: int = 0
var season_run: Dictionary = {}
var season_done: bool = false ## This week's run has used its time.
var season_best: Dictionary[int, int] = {} ## Week -> deepest stage.
var season_claimed: Dictionary[int, int] = {} ## Week -> thresholds paid.
var season_badges: int = 0
## The Gauntlet (GauntletRules). gauntlet_run is a run put down to be picked up (empty: none).
var gauntlet_run: Dictionary = {}
var gauntlet_runs: int = 0 ## Runs started so far: seeds the next one's order.
var gauntlet_best_wave: int = 0
var gauntlet_best_ticks: int = 0 ## How long the best run had fought when it set the mark.
## Transcendence (TranscendRules) and the Constellation. ascensions_banked: the ascensions
## every transcendence so far has spent (unlocks read the count plus this). Star Fragments:
## the balance, and every one ever earned. transcend_best_stage: the deepest stage since the
## last transcendence. constellation: the stars bought, in order.
var transcends: int = 0
var ascensions_banked: int = 0
var star_fragments: int = 0
var star_fragments_earned: int = 0
var transcend_best_stage: int = 0
var constellation: Array[StringName] = []
var doctrine_respec_used: bool = false ## The Second Thought star's one change, this transcendence.
## Relic awakening (MythicRules): RelicDef id -> tier (0: not awakened), and Mythic Echoes, the
## balance and every one ever earned. Both move only by the player's hand or in active play.
var relic_tiers: Dictionary[StringName, int] = {}
var echoes: int = 0
var echoes_earned: int = 0
## The Mythic Codex: kills per mythic (MythicDef id) and the fastest kill of each, in battle
## ticks. Part of the stage run: they count while away as the fights happen.
var mythic_kills: Dictionary[StringName, int] = {}
var mythic_fastest: Dictionary[StringName, int] = {}
var mythic_seen: Array[StringName] = [] ## Mythics that have broken into a battle, beaten or not.
## Local achievements earned (Achievements): id -> ticks played when it was earned. Never
## taken back; kept through every ascension.
## Unit mastery (MasteryRules): seconds of active play in the squad, by unit id. The unit's, not
## the run's: an ascension and a transcendence leave it alone.
var mastery: Dictionary[StringName, int] = {}
## Crafting materials by grade (Materials), and the expeditions that are out or back and
## unclaimed (ExpeditionRules: one Dictionary each) with how many have ever left.
var materials: PackedInt32Array = PackedInt32Array([0, 0, 0])
## The lore log (LoreRules): the entries unlocked, in the order they came, and those unread.
var lore: Array[StringName] = []
var lore_unread: Array[StringName] = []
var expeditions: Array[Dictionary] = []
var expedition_count: int = 0
var achievements: Dictionary[StringName, int] = {}
var journal_effects: Dictionary[StringName, int] = {}


## A fresh run. `units` is the starting roster; the first party_size of them are active.
static func create(b: BalanceConfig, seed_number: int, units: Array[StringName]) -> GameState:
	var state := GameState.new()
	state.seed_value = seed_number
	state.rng = RngStreams.new(seed_number)
	state.stage = StageState.new(b.start_stage)
	state.best_stage = b.start_stage
	state.run_start_stage = b.start_stage
	state.run_best_stage = b.start_stage
	for def_id: StringName in units:
		state.roster.append(Unit.new(def_id, b.start_level))
		if state.party.size() < b.party_size:
			state.party.append(state.roster.size() - 1)
	return state


## Plain Dictionary for saves (ARCHITECTURE.md section 14). Numbers survive JSON.
func to_dict() -> Dictionary:
	var units: Array = []
	for unit: Unit in roster:
		units.append(unit.to_dict())
	var bag: Array = []
	for item: GearItem in inventory.items:
		bag.append(item.to_dict())
	var envs: Array = []
	for id: StringName in unlocked_envs:
		envs.append(String(id))
	var bought: Dictionary = {}
	for id: StringName in upgrades:
		bought[String(id)] = upgrades[id]
	var perk_levels: Dictionary = {}
	for id: StringName in perks:
		perk_levels[String(id)] = perks[id]
	return {
		"seed": seed_value, "stage": stage.stage, "regroup_left": stage.regroup_left,
		"best_stage": best_stage, "gold": gold,
		"ascensions": ascension.count, "level": highest_level(), "roster": units,
		"party": Array(party), "hires": hires, "gear": bag, "next_item_uid": next_item_uid,
		"unlocked_envs": envs, "artifacts_seen": artifacts_seen, "auto_equip": auto_equip,
		"auto_sell_junk": auto_sell_junk, "auto_sell_artifacts": auto_sell_artifacts,
		"upgrades": bought, "shards": shards, "perks": perk_levels,
		"run_start_stage": run_start_stage, "run_best_stage": run_best_stage, "records": _records_dict(),
		"rng_states": rng.to_dict(), "hints_seen": _names(hints_seen),
		"journal": {"bases": _counts(journal_bases), "effects": _counts(journal_effects)},
		"doctrine": String(doctrine), "achievements": _counts(achievements), "boss_wipes": stage.boss_wipes,
		"rebalance_pending": rebalance_pending, "active_seconds": active_seconds, "supplies": _counts(supplies), "supply_rolls": supply_rolls,
		"boss_kills": _counts(boss_kills), "mutators": _names_list(mutators), "banned": _names_list(banned),
		"season": {"week": season_week, "run": season_run.duplicate(true), "done": season_done, "best": _week_counts(season_best),
			"claimed": _week_counts(season_claimed), "badges": season_badges},
		"gauntlet": {"run": gauntlet_run.duplicate(true), "runs": gauntlet_runs, "best_wave": gauntlet_best_wave, "best_ticks": gauntlet_best_ticks},
		"void_cores": void_cores, "void_cores_earned": void_cores_earned, "cosmetics": _names_list(cosmetics),
		"transcend": {"count": transcends, "banked": ascensions_banked, "fragments": star_fragments, "earned": star_fragments_earned,
			"stars": _names_list(constellation), "respec_used": doctrine_respec_used},
		"transcend_best_stage": transcend_best_stage, # Beside it, not in it: stage fighting moves this one, also while away.
		"awakening": {"tiers": _counts(relic_tiers), "echoes": echoes, "earned": echoes_earned},
		"mythic_kills": _counts(mythic_kills), "mythic_fastest": _counts(mythic_fastest), # The stage run's: they move while away.
		"mythic_seen": _names_list(mythic_seen),
		"mastery": {"xp": _counts(mastery)},
		"lore": {"known": _names_list(lore), "unread": _names_list(lore_unread)},
		"materials": Array(materials), "expeditions": {"out": expeditions.duplicate(true), "count": expedition_count},
		"rift": {"tier": rift_tier, "next_at": rift_next_at, "open_until": rift_open_until, "offer": _names_list(rift_offer),
			"count": rift_count, "clears": rift_clears, "best_ticks": rift_best_ticks, "track_claimed": rift_track_claimed},
	}


## Week-keyed counts as JSON keeps them (text keys), and back.
static func _week_counts(counts: Dictionary[int, int]) -> Dictionary:
	var out := {}
	for week: int in counts:
		out[str(week)] = counts[week]
	return out


static func _from_week_counts(value: Variant) -> Dictionary[int, int]:
	var out: Dictionary[int, int] = {}
	if value is Dictionary:
		for week: Variant in value:
			out[int(str(week))] = int(value[week])
	return out


static func _names_list(names: Array[StringName]) -> Array:
	var out: Array = []
	for id: StringName in names:
		out.append(String(id))
	return out


static func _to_names(value: Variant) -> Array[StringName]:
	var out: Array[StringName] = []
	if value is Array:
		for id: Variant in value:
			out.append(StringName(str(id)))
	return out


static func from_dict(d: Dictionary) -> GameState:
	var state := GameState.new()
	state.seed_value = int(d["seed"])
	state.rng = RngStreams.new(state.seed_value)
	state.rng.from_dict(d.get("rng_states", {}))
	state.stage = StageState.new(int(d["stage"]))
	state.stage.regroup_left = int(d.get("regroup_left", 0))
	state.best_stage = int(d.get("best_stage", state.stage.stage))
	state.gold = int(d["gold"])
	state.ascension.count = int(d.get("ascensions", 0))
	for u: Variant in d["roster"]:
		state.roster.append(Unit.from_dict(u))
	for index: Variant in d["party"]:
		state.party.append(int(index))
	state.hires = int(d.get("hires", 0))
	for item: Variant in d.get("gear", []):
		state.inventory.items.append(GearItem.from_dict(item))
	state.next_item_uid = int(d.get("next_item_uid", 1))
	for id: Variant in d.get("unlocked_envs", []):
		state.unlocked_envs.append(StringName(str(id)))
	state.artifacts_seen = bool(d.get("artifacts_seen", false))
	state.auto_equip = bool(d.get("auto_equip", true))
	state.auto_sell_junk = bool(d.get("auto_sell_junk", false))
	state.auto_sell_artifacts = bool(d.get("auto_sell_artifacts", false))
	var bought: Dictionary = d.get("upgrades", {})
	for id: Variant in bought:
		state.upgrades[StringName(str(id))] = int(bought[id])
	state.shards = int(d.get("shards", 0))
	var perk_levels: Dictionary = d.get("perks", {})
	for id: Variant in perk_levels:
		state.perks[StringName(str(id))] = int(perk_levels[id])
	var saved_records: Dictionary = d.get("records", {})
	for key: Variant in saved_records:
		state.records[StringName(str(key))] = int(saved_records[key])
	state.run_start_stage = int(d.get("run_start_stage", 1))
	state.run_best_stage = int(d.get("run_best_stage", state.stage.stage))
	for id: Variant in d.get("hints_seen", []):
		state.hints_seen[StringName(str(id))] = true
	var journal: Dictionary = d.get("journal", {}) if d.get("journal") is Dictionary else {}
	var bases: Dictionary = journal.get("bases", {}) if journal.get("bases") is Dictionary else {}
	for id: Variant in bases:
		state.journal_bases[StringName(str(id))] = int(bases[id])
	var effects: Dictionary = journal.get("effects", {}) if journal.get("effects") is Dictionary else {}
	for id: Variant in effects:
		state.journal_effects[StringName(str(id))] = int(effects[id])
	state.doctrine = StringName(str(d.get("doctrine", "")))
	var earned: Dictionary = d.get("achievements", {}) if d.get("achievements") is Dictionary else {}
	for id: Variant in earned:
		state.achievements[StringName(str(id))] = int(earned[id])
	state.stage.boss_wipes = int(d.get("boss_wipes", 0))
	state.rebalance_pending = bool(d.get("rebalance_pending", false))
	state.active_seconds = int(d.get("active_seconds", 0))
	var held: Dictionary = d.get("supplies", {}) if d.get("supplies") is Dictionary else {}
	for id: Variant in held:
		state.supplies[StringName(str(id))] = maxi(0, int(held[id]))
	state.supply_rolls = int(d.get("supply_rolls", 0))
	state.mutators = _to_names(d.get("mutators"))
	state.banned = _to_names(d.get("banned"))
	var season: Dictionary = d.get("season", {}) if d.get("season") is Dictionary else {}
	state.season_week = int(season.get("week", 0))
	state.season_run = (season.get("run", {}) as Dictionary).duplicate(true) if season.get("run") is Dictionary else {}
	state.season_done = bool(season.get("done", false))
	state.season_best = _from_week_counts(season.get("best"))
	state.season_claimed = _from_week_counts(season.get("claimed"))
	state.season_badges = int(season.get("badges", 0))
	var kills: Dictionary = d.get("boss_kills", {}) if d.get("boss_kills") is Dictionary else {}
	for id: Variant in kills:
		state.boss_kills[StringName(str(id))] = maxi(0, int(kills[id]))
	var gauntlet: Dictionary = d.get("gauntlet", {}) if d.get("gauntlet") is Dictionary else {}
	state.gauntlet_run = (gauntlet.get("run", {}) as Dictionary).duplicate(true) if gauntlet.get("run") is Dictionary else {}
	state.gauntlet_runs = int(gauntlet.get("runs", 0))
	state.gauntlet_best_wave = int(gauntlet.get("best_wave", 0))
	state.gauntlet_best_ticks = int(gauntlet.get("best_ticks", 0))
	state.void_cores = maxi(0, int(d.get("void_cores", 0)))
	state.void_cores_earned = maxi(state.void_cores, int(d.get("void_cores_earned", 0)))
	state.cosmetics = _to_names(d.get("cosmetics"))
	var rift: Dictionary = d.get("rift", {}) if d.get("rift") is Dictionary else {}
	state.rift_tier = int(rift.get("tier", 0))
	state.rift_next_at = int(rift.get("next_at", 0))
	state.rift_open_until = int(rift.get("open_until", 0))
	state.rift_offer = _to_names(rift.get("offer"))
	state.rift_count = int(rift.get("count", 0))
	state.rift_clears = int(rift.get("clears", 0))
	state.rift_best_ticks = int(rift.get("best_ticks", 0))
	state.rift_track_claimed = int(rift.get("track_claimed", 0))
	var transcend: Dictionary = d.get("transcend", {}) if d.get("transcend") is Dictionary else {}
	state.transcends = maxi(0, int(transcend.get("count", 0)))
	state.ascensions_banked = maxi(0, int(transcend.get("banked", 0)))
	state.star_fragments = maxi(0, int(transcend.get("fragments", 0)))
	state.star_fragments_earned = maxi(state.star_fragments, int(transcend.get("earned", 0)))
	state.transcend_best_stage = maxi(0, int(d.get("transcend_best_stage", 0)))
	state.constellation = _to_names(transcend.get("stars"))
	state.doctrine_respec_used = bool(transcend.get("respec_used", false))
	var awakening: Dictionary = d.get("awakening", {}) if d.get("awakening") is Dictionary else {}
	_read_counts(state.relic_tiers, awakening.get("tiers"))
	state.echoes = maxi(0, int(awakening.get("echoes", 0)))
	state.echoes_earned = maxi(state.echoes, int(awakening.get("earned", 0)))
	_read_counts(state.mythic_kills, d.get("mythic_kills"))
	_read_counts(state.mythic_fastest, d.get("mythic_fastest"))
	state.mythic_seen = _to_names(d.get("mythic_seen"))
	var mastery_saved: Dictionary = d.get("mastery", {}) if d.get("mastery") is Dictionary else {}
	_read_counts(state.mastery, mastery_saved.get("xp"))
	var log: Dictionary = d.get("lore", {}) if d.get("lore") is Dictionary else {}
	state.lore = _to_names(log.get("known"))
	for id: StringName in _to_names(log.get("unread")):
		if state.lore.has(id):
			state.lore_unread.append(id)
	var stock: Array = d.get("materials", []) if d.get("materials") is Array else []
	for grade: int in mini(stock.size(), Materials.GRADES):
		state.materials[grade] = maxi(0, int(stock[grade]))
	var trips: Dictionary = d.get("expeditions", {}) if d.get("expeditions") is Dictionary else {}
	state.expedition_count = maxi(0, int(trips.get("count", 0)))
	var away: Array = trips.get("out", []) if trips.get("out") is Array else []
	for entry: Variant in away:
		if entry is Dictionary and (entry as Dictionary).has(ExpeditionRules.KEY_DEST) and (entry as Dictionary).has(ExpeditionRules.KEY_UNIT):
			var trip: Dictionary = {}
			for key: String in [ExpeditionRules.KEY_DEST, ExpeditionRules.KEY_UNIT]:
				trip[key] = str(entry[key])
			for key: String in [ExpeditionRules.KEY_LEFT, ExpeditionRules.KEY_TOTAL, ExpeditionRules.KEY_N, ExpeditionRules.KEY_CHANCE, ExpeditionRules.KEY_REWARD, ExpeditionRules.KEY_STAGE]:
				trip[key] = maxi(0, int((entry as Dictionary).get(key, 0)))
			state.expeditions.append(trip)
	return state


## The keys of a flag dictionary as plain strings, in order, for the save.
static func _names(flags: Dictionary) -> Array:
	var out: Array = []
	for id: Variant in flags:
		out.append(String(id))
	out.sort()
	return out


## A count dictionary with plain string keys, for the save.
## Reads a saved id -> count dictionary into into, dropping anything that is not a positive count.
static func _read_counts(into: Dictionary[StringName, int], saved: Variant) -> void:
	if not saved is Dictionary:
		return
	for id: Variant in saved:
		var count := int(saved[id])
		if count > 0:
			into[StringName(str(id))] = count


static func _counts(counts: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for id: Variant in counts:
		out[String(id)] = int(counts[id])
	return out


func _records_dict() -> Dictionary:
	var out: Dictionary = {}
	for key: StringName in records:
		out[String(key)] = records[key]
	return out


## Adds `amount` to a lifetime record.
func count(key: StringName, amount: int = 1) -> void:
	records[key] = records.get(key, 0) + amount


func has_unit(def_id: StringName) -> bool:
	for unit: Unit in roster:
		if unit.def_id == def_id:
			return true
	return false


## Ascensions ever made: this transcendence's count plus those earlier ones spent. Unlocks read
## this, so a transcendence never re-locks a speed, the blitz, or a doctrine.
func lifetime_ascensions() -> int:
	return ascension.count + ascensions_banked


func highest_level() -> int:
	var best: int = 0
	for unit: Unit in roster:
		best = maxi(best, unit.level)
	return best
