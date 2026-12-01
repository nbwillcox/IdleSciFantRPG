class_name SaveMigrations
extends RefCounted
## Save format history (ARCHITECTURE.md section 14). A save carries "version"; migrate() brings
## an older dictionary up to CURRENT one step at a time, giving every field a newer build reads
## the value an older run should have. A step only adds or adjusts fields: it never drops
## gear, levels, gold, recruits, artifacts, or environments. Pure data: SaveService writes the
## backup copy of the old file before it calls this.
##
## Version history:
## 1  The 1.0 format.
## 2  Speeds unlock by ascending (SpeedRules). Every run starts at the default speed: the stored
##    speed is set to the first option, and from here on a load holds it to what is unlocked.
## 3  One-time hints (Guide): "hints_seen" lists the hints a run has been shown. An older run
##    is taken to have seen every hint whose moment is already behind it (it has gear,
##    upgrades, hires, wipes, a boss, an ascension), so it is not taught what it knows. The
##    speed hint stays unseen: it tells such a run, once, that speeds now unlock by ascending.
## 4  Artifact effects, the journal, and protection. Every artifact an older run owns (worn or
##    in the bag; not a mythic relic) is given the legacy effect by name, which is what it has
##    always done (+15% damage). "journal" counts the artifacts found per gear base and per
##    effect; an older run's starts from the artifacts it owns. Pieces gain "protected", absent
##    (false) on everything an older run has.
## 5  Doctrines: "doctrine" names the one permanent choice a save has made. An older run has
##    made none (""), and may choose once it has ascended doctrine_unlock_ascensions times.
## 6  Local achievements: "achievements" maps each one earned to the ticks played then, and
##    "boss_wipes" counts wipes on the current boss. An older run starts with none recorded;
##    the ones its state already meets are given when it loads, without fanfare.
## 7  The enemy power curve and Rift Pressure (EnemyScaling). "rebalance_pending" marks a run
##    from before them: when it loads, its stage is checked once against the new enemies and
##    moved back to the deepest stage its squad can clear (Rebalance). Nothing else changes.
## 8  Active play (ActivePlay): "active_seconds" is the clock the endgame's systems keep time
##    on. An older run starts it at 0.
## 9  Supplies: "supplies" counts the consumables held and "supply_rolls" the boss supply
##    drops rolled. An older run holds none.
## 10 Rift Incursions: "void_cores", "void_cores_earned", "rift" (tier, schedule, offer,
##    counters, reward track), and "cosmetics" (unlocked accent schemes). An older run has
##    none of it; its first rift is scheduled from its first active frame.
## 11 The Gauntlet: "boss_kills" (kills per boss) and "gauntlet" (a run put down, runs
##    started, best wave and its time). An older run has no kills recorded per boss; the
##    Gauntlet's gate credits it the bosses its best stage must have passed.
## 12 Weekly seasons: "season" (the week, its run, scores, what was paid, badges) on the main
##    save, and "mutators" and "banned" (a season run's own rules; empty on a main run).
## 13 Transcendence: "transcend" (the count, the ascensions it has spent, Star Fragments, the
##    Constellation's stars) and "transcend_best_stage" (the deepest stage since the last one,
##    counted from here on). An older save has none.
## 14 Relic awakening and the Mythic Codex: "awakening" (relic tiers, Mythic Echoes),
##    "mythic_kills", "mythic_fastest" and "mythic_seen". An older save has none; the codex counts a mythic
##    whose relic the save already holds as met (MythicRules.kills).
## 15 Unit mastery: "mastery" (seconds of active play in the squad, per unit). An older save
##    starts every unit at mastery 0.
## 16 Expeditions: "expeditions" (those out, and how many have left) and "materials" (three
##    counts). An older save has none of either.
## 17 The Forge: a gear piece may carry "rerolls" and "tier_ups" (only when above 0). No older
##    piece has been forged, so nothing is added.
## 18 The lore log: "lore" (the entries unlocked, and those unread). An older save has none;
##    what it has already earned unlocks, unread, the first time it is played.

const CURRENT: int = 18
## The oldest format: a save with no version field is read as this.
const OLDEST: int = 1


## The version a save dictionary was written by.
static func version_of(data: Dictionary) -> int:
	return maxi(OLDEST, int(data.get("version", OLDEST)))


static func needs_migration(data: Dictionary) -> bool:
	return version_of(data) < CURRENT


## True for a save written by a newer build than this one: it must not be loaded or overwritten.
static func is_newer(data: Dictionary) -> bool:
	return version_of(data) > CURRENT


## A copy of `data` brought up to CURRENT. A current save comes back as an equal copy.
static func migrate(data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	var version := version_of(out)
	while version < CURRENT:
		match version:
			1:
				_to_2(out)
			2:
				_to_3(out)
			3:
				_to_4(out)
			4:
				_to_5(out)
			5:
				_to_6(out)
			6:
				_to_7(out)
			7:
				_to_8(out)
			8:
				_to_9(out)
			9:
				_to_10(out)
			10:
				_to_11(out)
			11:
				_to_12(out)
			12:
				_to_13(out)
			13:
				_to_14(out)
			14:
				_to_15(out)
			15:
				_to_16(out)
			16:
				pass # Version 17 adds optional keys on gear pieces only.
			17:
				if not out.has("lore"):
					out["lore"] = {}
		version += 1
		out["version"] = version
	return out


## 1 -> 2: the run starts at the default speed (the first of speed_options).
static func _to_2(data: Dictionary) -> void:
	var settings: Dictionary = data.get("settings", {}) if data.get("settings") is Dictionary else {}
	settings["speed_index"] = 0
	data["settings"] = settings


## 2 -> 3: the hints an older run no longer needs are marked as seen.
static func _to_3(data: Dictionary) -> void:
	if data.has("hints_seen"):
		return
	var records: Dictionary = data.get("records", {}) if data.get("records") is Dictionary else {}
	var roster: Array = data.get("roster", []) if data.get("roster") is Array else []
	var seen: Array = []
	var geared: bool = not (data.get("gear", []) as Array).is_empty() or int(records.get("drops", 0)) > 0
	for unit: Variant in roster:
		if unit is Dictionary:
			for piece: Variant in (unit as Dictionary).get("gear", []):
				geared = geared or piece is Dictionary
	if geared:
		seen.append(String(Guide.HINT_GEAR))
	var upgrades: Dictionary = data.get("upgrades", {}) if data.get("upgrades") is Dictionary else {}
	for id: Variant in upgrades:
		if int(upgrades[id]) > 0 and not seen.has(String(Guide.HINT_UPGRADE)):
			seen.append(String(Guide.HINT_UPGRADE))
	if roster.size() > 1 or int(data.get("hires", 0)) > 0:
		seen.append(String(Guide.HINT_RECRUIT))
	var ascended: bool = int(data.get("ascensions", 0)) > 0
	var best_stage: int = maxi(int(data.get("best_stage", 0)), int(data.get("stage", 0)))
	if ascended or int(records.get("wipes", 0)) > 0:
		seen.append(String(Guide.HINT_WIPE))
	if ascended or int(records.get("bosses", 0)) > 0 or best_stage >= 10:
		seen.append(String(Guide.HINT_BOSS))
	if ascended:
		seen.append(String(Guide.HINT_ASCEND))
		var perks: Dictionary = data.get("perks", {}) if data.get("perks") is Dictionary else {}
		for id: Variant in perks:
			if int(perks[id]) > 0 and not seen.has(String(Guide.HINT_SHARDS)):
				seen.append(String(Guide.HINT_SHARDS))
	seen.sort()
	data["hints_seen"] = seen


## 15 -> 16: nobody is out on an expedition, and no materials are held.
static func _to_16(data: Dictionary) -> void:
	if not data.has("expeditions"):
		data["expeditions"] = {}
	if not data.has("materials"):
		data["materials"] = [0, 0, 0]


## 14 -> 15: no unit has any mastery yet.
static func _to_15(data: Dictionary) -> void:
	if not data.has("mastery"):
		data["mastery"] = {}


## 13 -> 14: no relic awakened, no Echoes, no kills written down yet.
static func _to_14(data: Dictionary) -> void:
	for key: String in ["awakening", "mythic_kills", "mythic_fastest"]:
		if not data.has(key):
			data[key] = {}
	if not data.has("mythic_seen"):
		data["mythic_seen"] = []


## 12 -> 13: never transcended, no Star Fragments, no stars.
static func _to_13(data: Dictionary) -> void:
	if not data.has("transcend"):
		data["transcend"] = {}
	if not data.has("transcend_best_stage"):
		data["transcend_best_stage"] = 0


## 11 -> 12: no season played; a main run has no mutators and bans nobody.
static func _to_12(data: Dictionary) -> void:
	if not data.has("season"):
		data["season"] = {}
	for key: String in ["mutators", "banned"]:
		if not data.has(key):
			data[key] = []


## 10 -> 11: no kills recorded per boss, no Gauntlet run.
static func _to_11(data: Dictionary) -> void:
	for key: String in ["boss_kills", "gauntlet"]:
		if not data.has(key):
			data[key] = {}


## 9 -> 10: no Void Cores, no rift seen, nothing unlocked.
static func _to_10(data: Dictionary) -> void:
	for key: String in ["void_cores", "void_cores_earned"]:
		if not data.has(key):
			data[key] = 0
	if not data.has("rift"):
		data["rift"] = {}
	if not data.has("cosmetics"):
		data["cosmetics"] = []


## 8 -> 9: no supplies held, no supply drop rolled.
static func _to_9(data: Dictionary) -> void:
	if not data.has("supplies"):
		data["supplies"] = {}
	if not data.has("supply_rolls"):
		data["supply_rolls"] = 0


## 7 -> 8: the active-play clock starts at 0.
static func _to_8(data: Dictionary) -> void:
	if not data.has("active_seconds"):
		data["active_seconds"] = 0


## 6 -> 7: the run was made before the enemy power curve; its stage is checked when it loads.
static func _to_7(data: Dictionary) -> void:
	if not data.has("rebalance_pending"):
		data["rebalance_pending"] = true


## 5 -> 6: no achievement recorded yet, and no wipe counted against the current boss.
static func _to_6(data: Dictionary) -> void:
	if not data.has("achievements"):
		data["achievements"] = {}
	if not data.has("boss_wipes"):
		data["boss_wipes"] = 0


## 4 -> 5: no doctrine chosen yet.
static func _to_5(data: Dictionary) -> void:
	if not data.has("doctrine"):
		data["doctrine"] = ""


## 3 -> 4: old artifacts name their (legacy) effect, and the journal starts from what is owned.
static func _to_4(data: Dictionary) -> void:
	var pieces: Array = []
	if data.get("gear") is Array:
		pieces.append_array(data["gear"])
	if data.get("roster") is Array:
		for unit: Variant in data["roster"]:
			if unit is Dictionary and (unit as Dictionary).get("gear") is Array:
				pieces.append_array((unit as Dictionary)["gear"])
	var bases: Dictionary = {}
	var found: int = 0
	for piece: Variant in pieces:
		if not piece is Dictionary:
			continue
		var item: Dictionary = piece
		if not bool(item.get("special", false)) or bool(item.get("relic", false)):
			continue
		if str(item.get("effect", "")).is_empty():
			item["effect"] = String(Artifacts.LEGACY)
		var base := str(item.get("def", ""))
		bases[base] = int(bases.get(base, 0)) + 1
		found += 1
	if not data.has("journal"):
		data["journal"] = {"bases": bases, "effects": {String(Artifacts.LEGACY): found} if found > 0 else {}}
