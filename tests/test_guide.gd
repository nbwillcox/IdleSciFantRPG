extends "res://tests/test_case.gd"
## The opening loop and guidance (ARCHITECTURE.md sections 4, 12, and 14): the opening is tuned
## through data and reaches no later stage, level, or hire; a new run earns a weapon inside its
## first minute and can make its first purchases inside its first few; the objective line
## follows the run; the Next strip names the next buy and the next ascension's unlocks, and only
## things that exist; one-time hints show once, are kept in the save, and are not shown to an
## older run that is past them; and the strip fits the desktop and phone battle screens.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const FIXTURE_RICH: String = "res://tests/fixtures/save_v1_rich.json"
const FIXTURE_EARLY: String = "res://tests/fixtures/save_v1_early.json"
const TEST_SAVE: String = "user://test_guide_save.json"
const SLACK: float = 1.0
const PHONES: Array[Vector2] = [Vector2(360, 640), Vector2(390, 844), Vector2(844, 390)]

var _saved_state: GameState
var _saved_loop: StageLoop


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for _i: int in count:
		await _tree().process_frame


func _fixture(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _fresh(seed_number: int = 3) -> GameState:
	var ids: Array[StringName] = [balance.starting_unit_id]
	return GameState.create(balance, seed_number, ids)


func _use_game(state: GameState) -> void:
	_saved_state = Game.state
	_saved_loop = Game.loop
	Game.state = state
	Game.loop = StageLoop.new(balance, catalog, state)
	Game.release_hold()
	Game.speed_index = 0
	Game.auto_blitz = false


func _restore_game() -> void:
	Game.stop_blitz()
	Game.stop()
	Game.state = _saved_state
	Game.loop = _saved_loop
	Game.speed_index = 0
	Game.fit_speed()
	Game.intro_seen = true


## The battle scene on `state`, nothing ticking; the welcome panel counts as seen unless
## `intro_seen` says otherwise.
func _open(state: GameState, intro_seen: bool = true) -> Control:
	_use_game(state)
	Game.intro_seen = intro_seen
	UiNav.reset()
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	Game.stop()
	return view


func _close(view: Control) -> void:
	_restore_game()
	view.get_parent().remove_child(view)
	view.free()
	UiNav.reset()
	Layout.reset()


# --- The opening, in data ----------------------------------------------------------------------

func test_the_opening_is_balance_data_and_validated() -> void:
	check_eq(balance.opening_stages, 5, "the opening is the first five stages")
	check_eq(balance.opening_enemy_hp_pct, 60, "enemies start at 60% of their HP")
	check_eq(balance.opening_drop_pct, 100, "and always drop a piece")
	check_eq(balance.first_drop_slot, DefEnums.GearSlot.WEAPON, "a run's first piece is a weapon")
	check_eq(balance.recruit_intro_costs, PackedInt32Array([100, 500, 1500]), "the first three hires")
	check(balance.validate().is_empty() and catalog.validate().is_empty(), "the shipped data is valid")
	var b := balance_copy()
	b.opening_stages = b.boss_every
	check(not b.validate().is_empty(), "the opening must end before the first boss")
	b = balance_copy()
	b.opening_enemy_hp_pct = 130
	check(not b.validate().is_empty(), "the opening may only lighten enemies")
	b = balance_copy()
	b.recruit_intro_costs = PackedInt32Array([100, 2500])
	check(not b.validate().is_empty(), "an intro hire may not cost more than the formula's price")
	b = balance_copy()
	b.recruit_intro_costs = PackedInt32Array([500, 400])
	check(not b.validate().is_empty(), "intro hire prices must rise")
	var defs := catalog.duplicate() as Catalog
	var pricey := catalog.upgrades[0].duplicate() as UpgradeDef
	pricey.intro_costs = PackedInt32Array([60, 5000])
	defs.upgrades = [pricey] as Array[UpgradeDef]
	check(not defs.validate().is_empty(), "an intro upgrade price may not pass the base price")
	check_eq(catalog.upgrades[0].intro_costs, PackedInt32Array([60]), "the shipped data is untouched")


func test_the_opening_lightens_only_the_first_stages() -> void:
	var hound := catalog.find_enemy(&"rift_hound")
	var off := balance_copy()
	off.opening_stages = 0
	var last := IntMath.PERCENT
	for stage: int in range(1, 41):
		var pct := Opening.enemy_hp_pct(stage, balance)
		if stage <= balance.opening_stages:
			check(pct < IntMath.PERCENT and pct >= balance.opening_enemy_hp_pct, "stage %d is lightened (%d%%)" % [stage, pct])
			check(stage == 1 or pct > last, "and the share rises stage by stage")
			check(EnemyScaling.hp(stage, hound, balance) < EnemyScaling.hp(stage, hound, off), "stage %d HP is lower than the formula's" % stage)
		else:
			check_eq(pct, IntMath.PERCENT, "stage %d is past the opening" % stage)
			check_eq(EnemyScaling.hp(stage, hound, balance), EnemyScaling.hp(stage, hound, off), "stage %d HP is the formula's" % stage)
		check_eq(EnemyScaling.attack(stage, hound, balance), EnemyScaling.attack(stage, hound, off), "attack is never touched (stage %d)" % stage)
		last = pct
	check_eq(Opening.enemy_hp_pct(1, balance), balance.opening_enemy_hp_pct, "stage 1 starts at the balance's share")
	check_eq(Opening.drop_pct(1, balance.drop_pct, balance), 100, "opening battles always drop")
	check_eq(Opening.drop_pct(balance.opening_stages + 1, balance.drop_pct, balance), balance.drop_pct, "the stage after has the usual chance")
	check_eq(Opening.drop_pct(3, balance.drop_pct, off), balance.drop_pct, "opening_stages 0 turns it all off")
	check_eq(Opening.enemy_hp_pct(1, off), IntMath.PERCENT, "including the lighter enemies")


func test_a_runs_first_piece_is_a_weapon() -> void:
	var weapons: int = 0
	for def: GearDef in catalog.gear:
		if def.slot == DefEnums.GearSlot.WEAPON:
			weapons += 1
	check(weapons >= 2 and weapons < catalog.gear.size(), "the catalog has weapons and other bases")
	for seed_number: int in 24:
		var state := _fresh(seed_number)
		check(Opening.wants_first_slot(state, 1, balance), "a new run has no weapon")
		var item := LootRoller.roll_drop(state, 1, false, catalog, balance)
		check(item != null and item.slot == DefEnums.GearSlot.WEAPON, "seed %d: the first drop is a weapon" % seed_number)
		state.inventory.items.append(item)
		check(not Opening.wants_first_slot(state, 1, balance), "once a weapon exists the rule is off")
	# With a weapon in hand, drops come from every base again.
	var slots := {}
	var geared := _fresh(1)
	geared.roster[0].gear[DefEnums.GearSlot.WEAPON] = LootRoller.make_item(catalog.find_gear(&"arc_blade"), catalog.rarity(1), 1, 900, RandomNumberGenerator.new(), balance)
	for _i: int in 200:
		var item := LootRoller.roll_drop(geared, 2, false, catalog, balance)
		slots[item.slot] = true
	check_eq(slots.size(), DefEnums.GearSlot.size(), "later drops cover every slot")
	# Past the opening the rule never applies, weapon or not.
	var late := _fresh(2)
	check(not Opening.wants_first_slot(late, balance.opening_stages + 1, balance), "no first-weapon rule past the opening")
	check_eq(Opening.drop_bases(late, 30, catalog, balance).size(), catalog.gear.size(), "stage 30 draws from every base")
	var off := balance_copy()
	off.first_drop_slot = -1
	check(not Opening.wants_first_slot(_fresh(3), 1, off), "first_drop_slot -1 turns the rule off")


func test_intro_prices_touch_only_the_first_purchases() -> void:
	for def: UpgradeDef in catalog.upgrades:
		check_eq(Upgrades.cost_at(def, 0), 60, "%s: the first level costs 60" % def.id)
		var formula: int = def.cost_base
		for n: int in range(1, 30):
			formula = IntMath.apply_pct(formula, IntMath.PERCENT + def.cost_growth_pct)
			check_eq(Upgrades.cost_at(def, n), formula, "%s level %d costs what it always did" % [def.id, n + 1])
	var plain := balance_copy()
	plain.recruit_intro_costs = PackedInt32Array()
	for n: int in range(1, 10):
		var price := Economy.recruit_cost(n, balance)
		if n <= balance.recruit_intro_costs.size():
			check(price < Economy.recruit_cost(n, plain), "hire %d is cheaper than the formula" % n)
		else:
			check_eq(price, Economy.recruit_cost(n, plain), "hire %d costs what it always did" % n)


## Plays a fresh solo run from raw ticks, buying the first upgrade and then hires as soon as
## gold allows. Returns the ticks at which each first happened.
func _first_minutes(seed_number: int, ticks: int) -> Dictionary:
	var state := _fresh(seed_number)
	var loop := StageLoop.new(balance, catalog, state)
	var first: Dictionary = {}
	for _i: int in ticks:
		loop.tick()
		for ev: Dictionary in loop.outbox:
			var kind: StringName = ev[BattleEvent.KEY_KIND]
			if kind == BattleEvent.KO and BattleEvent.has_flag(ev, BattleEvent.FLAG_ENEMY) and not first.has("kill"):
				first["kill"] = loop.total_ticks
			elif kind == BattleEvent.EQUIP and not first.has("equip"):
				first["equip"] = loop.total_ticks
				first["weapon"] = state.roster[0].gear[DefEnums.GearSlot.WEAPON] != null
		loop.outbox.clear()
		if not first.has("upgrade") and Upgrades.buy(state, catalog.upgrades[1].id, catalog) == Upgrades.Result.OK:
			first["upgrade"] = loop.total_ticks
		if first.has("upgrade") and not first.has("hire"):
			for def: UnitDef in catalog.units:
				if Recruiting.hire(state, def.id, catalog, balance) == Recruiting.Result.OK:
					first["hire"] = loop.total_ticks
					break
	return first


func test_a_new_run_pays_off_inside_its_first_minutes() -> void:
	var tps: int = balance.ticks_per_second
	var slowest: Dictionary = {"kill": 0, "equip": 0, "upgrade": 0, "hire": 0}
	for seed_number: int in [1, 2, 3, 4, 5, 6, 7, 8]:
		var first := _first_minutes(seed_number, 10 * 60 * tps)
		for key: String in slowest:
			check(first.has(key), "seed %d: %s happened inside ten minutes" % [seed_number, key])
			slowest[key] = maxi(int(slowest[key]), int(first.get(key, 0)))
		check(bool(first.get("weapon", false)), "seed %d: the first piece equipped is a weapon" % seed_number)
		check_eq(int(first.get("equip", -1)), int(first.get("kill", -2)), "seed %d: it lands with the first kill" % seed_number)
	# The targets: a real upgrade in about a minute, a first choice within a few.
	check(int(slowest["kill"]) <= 40 * tps, "the first kill comes inside 40 s at 1x (slowest %.1f s)" % (float(slowest["kill"]) / tps))
	check(int(slowest["equip"]) <= 60 * tps, "the first weapon is on inside the first minute (slowest %.1f s)" % (float(slowest["equip"]) / tps))
	check(int(slowest["upgrade"]) <= 3 * 60 * tps, "the first upgrade is bought inside three minutes (slowest %.1f s)" % (float(slowest["upgrade"]) / tps))
	check(int(slowest["hire"]) <= 7 * 60 * tps, "the second unit is hired inside seven minutes (slowest %.1f s)" % (float(slowest["hire"]) / tps))


# --- The objective -----------------------------------------------------------------------------

func _objective_id(state: GameState) -> StringName:
	return Guide.objective(state, catalog, balance)[Guide.KEY_ID]


func test_the_objective_follows_the_run() -> void:
	var state := _fresh()
	check_eq(_objective_id(state), Guide.FIRST_WIN, "a new run: win a battle")
	check_eq(str(Guide.objective(state, catalog, balance)[Guide.KEY_TEXT]), "Win your first battle", "in plain words")
	state.records[Records.VICTORIES] = 1
	check_eq(_objective_id(state), Guide.FIRST_WEAPON, "then a weapon")
	var blade := LootRoller.make_item(catalog.find_gear(&"arc_blade"), catalog.rarity(1), 1, 901, RandomNumberGenerator.new(), balance)
	state.inventory.items.append(blade)
	check(str(Guide.objective(state, catalog, balance)[Guide.KEY_TEXT]).contains("GEAR"), "a weapon waiting in the bag points at Gear")
	EquipRules.equip(state, 0, blade.uid)
	check_eq(_objective_id(state), Guide.FIRST_UPGRADE, "then the first upgrade")
	var goal := Guide.objective(state, catalog, balance)
	check_eq(int(goal[Guide.KEY_NEED]), 60, "it names the price")
	state.gold = 60
	check_eq(Upgrades.buy(state, catalog.upgrades[0].id, catalog), Upgrades.Result.OK, "bought")
	check_eq(_objective_id(state), Guide.SECOND_UNIT, "then a second unit")
	check_eq(int(Guide.objective(state, catalog, balance)[Guide.KEY_NEED]), 100, "at the first hire's price")
	state.gold = 1000000
	for def: UnitDef in catalog.units:
		if state.roster.size() < 2:
			Recruiting.hire(state, def.id, catalog, balance)
	check_eq(_objective_id(state), Guide.FIRST_BOSS, "then the first boss")
	check(str(Guide.objective(state, catalog, balance)[Guide.KEY_TEXT]).contains("stage %d" % balance.boss_every), "by its stage")
	state.records[Records.BOSSES] = 1
	check_eq(_objective_id(state), Guide.FULL_PARTY, "then a full squad")
	for def: UnitDef in catalog.units:
		if state.party.size() < balance.party_size:
			Recruiting.hire(state, def.id, catalog, balance)
	check_eq(_objective_id(state), Guide.ASCEND_LEVEL, "then the level to ascend")
	goal = Guide.objective(state, catalog, balance)
	check_eq([int(goal[Guide.KEY_HAVE]), int(goal[Guide.KEY_NEED])], [1, balance.ascension_min_level], "with the level it has and needs")
	for unit: Unit in state.roster:
		unit.level = balance.ascension_min_level
	check_eq(_objective_id(state), Guide.FIRST_ASCENSION, "then ascending")
	check_eq(str(Guide.objective(state, catalog, balance)[Guide.KEY_TEXT]), "Ascend: 2x speed, Blitz, a Doctrine", "naming what it unlocks")
	state.run_best_stage = 200
	AscensionRules.ascend(state, balance, catalog)
	check(state.shards > 0, "the ascension paid shards")
	check_eq(_objective_id(state), Guide.FIRST_PERK, "then a first perk")
	state.shards = 0
	check_eq(_objective_id(state), Guide.NEXT_ASCENSION, "skipped while the shards buy nothing: the next ascension")
	check_eq(str(Guide.objective(state, catalog, balance)[Guide.KEY_TEXT]), "Reach Ascension 2: 4x speed, Auto blitz", "with its unlocks")
	state.ascension.count = 3
	check_eq(_objective_id(state), Guide.FIRST_ARTIFACT, "from the third ascension: find an artifact")
	state.artifacts_seen = true
	check_eq(str(Guide.objective(state, catalog, balance)[Guide.KEY_TEXT]), "Reach Ascension 5: Artifact keeping", "then the last unlock")
	state.ascension.count = 5
	state.best_stage = 132
	check_eq(_objective_id(state), Guide.NEXT_BOSS, "then, for good, the next boss")
	check_eq(str(Guide.objective(state, catalog, balance)[Guide.KEY_TEXT]), "Beat the stage 140 boss", "ahead of the deepest stage reached")


func test_old_saves_land_on_the_right_objective() -> void:
	var early := GameState.from_dict(SaveMigrations.migrate(_fixture(FIXTURE_EARLY)))
	check_eq(_objective_id(early), Guide.FIRST_UPGRADE, "the early run (geared, one unit, no upgrades) is told to buy its first upgrade")
	var rich := GameState.from_dict(SaveMigrations.migrate(_fixture(FIXTURE_RICH)))
	check_eq(_objective_id(rich), Guide.NEXT_BOSS, "the late run has only the next boss ahead")
	check_eq(int(Guide.objective(rich, catalog, balance)[Guide.KEY_NEED]), 700, "stage 700's")
	check(Guide.next_unlock(rich, catalog, balance).is_empty(), "and nothing left to unlock")


# --- The Next strip ----------------------------------------------------------------------------

func test_the_next_buy_is_the_cheapest_purchase() -> void:
	var state := _fresh()
	var buy := Guide.next_buy(state, catalog, balance)
	check_eq(buy[Guide.KEY_KIND], Guide.BUY_UPGRADE, "a new run's cheapest buy is an upgrade's first level")
	check_eq(int(buy[Guide.KEY_COST]), 60, "at 60 gold")
	check(str(buy[Guide.KEY_NAME]).ends_with("Lv 1"), "named with its level (%s)" % buy[Guide.KEY_NAME])
	for def: UpgradeDef in catalog.upgrades:
		state.upgrades[def.id] = 1
	buy = Guide.next_buy(state, catalog, balance)
	check_eq(buy[Guide.KEY_KIND], Guide.BUY_HIRE, "with the first levels bought, the first hire is cheapest")
	check_eq([str(buy[Guide.KEY_NAME]), int(buy[Guide.KEY_COST])], ["Recruit a unit", 100], "100 gold")
	state.hires = 3
	buy = Guide.next_buy(state, catalog, balance)
	check_eq([buy[Guide.KEY_KIND], int(buy[Guide.KEY_COST])], [Guide.BUY_UPGRADE, 1200], "then an upgrade's second level at 1,200")
	var full := GameState.from_dict(SaveMigrations.migrate(_fixture(FIXTURE_RICH)))
	check_eq(full.roster.size(), balance.roster_max, "the late run's roster is full")
	check_eq(Guide.next_buy(full, catalog, balance)[Guide.KEY_KIND], Guide.BUY_UPGRADE, "so its next buy is always an upgrade")


func test_the_next_unlock_names_only_what_exists() -> void:
	var expected := {1: ["2x speed", "Blitz", "a Doctrine"], 2: ["4x speed", "Auto blitz"], 3: ["Auto-sell", "Artifacts"], 5: ["Artifact keeping"]}
	var state := _fresh()
	for count: int in 7:
		state.ascension.count = count
		var unlock := Guide.next_unlock(state, catalog, balance)
		var target := 0
		for n: int in [1, 2, 3, 5]:
			if n > count and target == 0:
				target = n
		if target == 0:
			check(unlock.is_empty(), "nothing left to unlock at ascension %d" % count)
			continue
		check_eq(int(unlock[Guide.KEY_ASCENSION]), target, "at ascension %d the next unlock is ascension %d" % [count, target])
		check_eq(Array(unlock[Guide.KEY_NAMES] as PackedStringArray), expected[target], "with its unlocks")
	check(Guide.unlocks_at(4, catalog, balance).is_empty(), "ascension 4 unlocks nothing and is never named")
	check_eq(Guide.last_unlock_ascension(catalog, balance), 5, "the last unlock is at ascension 5")
	# Every name is a rule the game has, read from the same data the rule reads.
	check(SpeedRules.is_unlocked(1, 1, balance) and Blitz.is_unlocked(_at(1), balance), "ascension 1: 2x and Blitz are real")
	check(SpeedRules.is_unlocked(2, 2, balance) and Blitz.is_auto_unlocked(_at(2), balance), "ascension 2: 4x and Auto blitz are real")
	check(Selling.auto_sell_unlocked(_at(3), balance) and catalog.rarity(6).min_ascensions == 3, "ascension 3: auto-sell and artifacts are real")
	check(Selling.keeps_artifacts(_at(5), balance), "ascension 5: artifact keeping is real")
	var moved := balance_copy()
	moved.blitz_unlock_ascensions = 4
	moved.blitz_auto_ascensions = 4
	check_eq(Array(Guide.unlocks_at(4, catalog, moved)), ["Blitz", "Auto blitz"], "the names follow the data, not a list")
	check_eq(Array(Guide.unlocks_at(1, catalog, moved)), ["2x speed", "a Doctrine"], "and leave where the data moved them from")


func _at(ascensions: int) -> GameState:
	var state := _fresh()
	state.ascension.count = ascensions
	return state


# --- Hints -----------------------------------------------------------------------------------

func test_hints_come_due_with_the_run_and_show_once() -> void:
	var state := _fresh()
	check_eq(Guide.due_hints(state, catalog, balance), [Guide.HINT_SPEED] as Array[StringName], "a new run is told about speed first")
	check(Guide.hint_text(Guide.HINT_SPEED, state, catalog, balance).contains("2x at Ascension 1, 4x at Ascension 2"), "with the gates from the balance")
	state.hints_seen[Guide.HINT_SPEED] = true
	check(Guide.due_hints(state, catalog, balance).is_empty(), "once seen it is not due again")
	state.records[Records.DROPS] = 1
	check_eq(Guide.due_hints(state, catalog, balance), [Guide.HINT_GEAR] as Array[StringName], "the first drop brings the gear hint")
	state.gold = 60
	check(Guide.due_hints(state, catalog, balance).has(Guide.HINT_UPGRADE), "60 gold brings the upgrade hint")
	state.upgrades[catalog.upgrades[0].id] = 1
	check(not Guide.due_hints(state, catalog, balance).has(Guide.HINT_UPGRADE), "which an upgrade bought makes pointless")
	state.gold = 100
	check_eq(Guide.due_hints(state, catalog, balance)[0], Guide.HINT_RECRUIT, "100 gold brings the recruit hint, ahead of lesser ones")
	state.records[Records.WIPES] = 1
	state.stage.stage = balance.boss_every
	var due := Guide.due_hints(state, catalog, balance)
	check(due.has(Guide.HINT_WIPE) and due.has(Guide.HINT_BOSS), "a wipe and a boss stage bring theirs")
	check(Guide.hint_text(Guide.HINT_WIPE, state, catalog, balance).contains("%d stages" % balance.wipe_knockback), "with the knock-back from the balance")
	for unit: Unit in state.roster:
		unit.level = balance.ascension_min_level
	check_eq(Guide.due_hints(state, catalog, balance)[0], Guide.HINT_ASCEND, "level 50 brings the ascension hint first")
	check(Guide.hint_text(Guide.HINT_ASCEND, state, catalog, balance).contains("2x speed, Blitz"), "naming what it unlocks")
	for id: StringName in Guide.HINTS:
		check(not Guide.hint_text(id, state, catalog, balance).is_empty(), "%s has words" % id)
		state.hints_seen[id] = true
	check(Guide.due_hints(state, catalog, balance).is_empty(), "with all seen, none is due")
	# Kept in the save.
	var again := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check_eq(again.hints_seen.size(), Guide.HINTS.size(), "seen hints survive a save")
	check(Guide.due_hints(again, catalog, balance).is_empty(), "and stay seen after loading")


func test_older_runs_are_not_taught_what_they_know() -> void:
	check(SaveMigrations.CURRENT >= 3, "hints are a save version")
	var rich_data := SaveMigrations.migrate(_fixture(FIXTURE_RICH))
	var rich := GameState.from_dict(rich_data)
	for id: StringName in [Guide.HINT_GEAR, Guide.HINT_UPGRADE, Guide.HINT_RECRUIT, Guide.HINT_WIPE, Guide.HINT_BOSS, Guide.HINT_ASCEND, Guide.HINT_SHARDS]:
		check(rich.hints_seen.has(id), "the late run is past the %s hint" % id)
	check_eq(Guide.due_hints(rich, catalog, balance), [Guide.HINT_SPEED] as Array[StringName], "it is only told, once, about the speed change")
	check(Guide.hint_text(Guide.HINT_SPEED, rich, catalog, balance).contains("unlocked up to 4x"), "in words for a run that has 4x")
	var early := GameState.from_dict(SaveMigrations.migrate(_fixture(FIXTURE_EARLY)))
	check(early.hints_seen.has(Guide.HINT_GEAR) and early.hints_seen.has(Guide.HINT_WIPE), "the early run has gear and has wiped")
	check(not early.hints_seen.has(Guide.HINT_UPGRADE) and not early.hints_seen.has(Guide.HINT_RECRUIT), "but has bought and hired nothing yet")
	check(not early.hints_seen.has(Guide.HINT_ASCEND), "and has not ascended")
	check(Guide.due_hints(early, catalog, balance).has(Guide.HINT_SPEED), "it too is told about speed")
	check(Guide.hint_text(Guide.HINT_SPEED, early, catalog, balance).contains("2x at Ascension 1"), "in words for a run with nothing unlocked")
	var v2 := SaveMigrations.migrate(_fixture(FIXTURE_EARLY))
	check_eq(JSON.stringify(SaveMigrations.migrate(v2)), JSON.stringify(v2), "migrating again changes nothing")


# --- The strip on screen -----------------------------------------------------------------------

func test_the_strip_shows_the_objective_and_the_next_strip() -> void:
	var state := _fresh()
	state.hints_seen[Guide.HINT_SPEED] = true
	var view := _open(state)
	var guide: GuideStrip = view.call(&"guide")
	check(guide != null and guide.is_visible_in_tree(), "the battle screen has the guide")
	check_eq(guide.objective_text(), "Win your first battle", "the objective, in one line")
	check_eq(guide.buy_text(), "Reinforced Plating Lv 1 60", "the next buy and its price")
	check_eq(guide.buy_fraction(), 0.0, "its meter starts empty")
	check_eq(guide.unlock_text(), "Ascension 1: 2x speed, Blitz, a Doctrine", "the next unlock, by name")
	check_eq(guide.unlock_count_text(), "Lv 1 / %d" % balance.ascension_min_level, "with the level it needs")
	check_eq(guide.hint_id(), &"", "no hint when none is due")
	state.gold = 30
	state.records[Records.VICTORIES] = 1
	state.hints_seen[Guide.HINT_GEAR] = true
	Events.state_changed.emit()
	check_eq(guide.objective_text(), "Equip your first weapon", "the objective moves on with the run")
	check_eq(guide.buy_fraction(), 0.5, "the meter fills as the gold comes in")
	state.gold = 75
	state.hints_seen[Guide.HINT_UPGRADE] = true
	Events.state_changed.emit()
	check_eq(guide.buy_text(), "Reinforced Plating Lv 1 60 READY", "an affordable buy says READY in words")
	state.ascension.count = 5
	Events.state_changed.emit()
	check_eq(guide.unlock_text(), "", "nothing left to unlock: that half goes")
	check(guide.buy_text() != "", "the next buy stays")
	_close(view)


func test_a_hint_shows_once_can_be_dismissed_and_is_saved() -> void:
	var saved_path := SaveService.save_path
	SaveService.save_path = TEST_SAVE
	SaveService.enabled = true
	var state := _fresh()
	var view := _open(state)
	var guide: GuideStrip = view.call(&"guide")
	Events.state_changed.emit()
	check_eq(guide.hint_id(), Guide.HINT_SPEED, "the speed hint shows on a new run")
	check(guide.hint_button().visible and guide.hint_button().text.contains("Battles run at 1x"), "in the strip, in words")
	check(not guide.is_next_shown(), "it takes the Next strip's place")
	check(guide.objective_text() != "", "the objective stays in view")
	check(state.hints_seen.has(Guide.HINT_SPEED), "it is marked as seen the moment it shows")
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	check((on_disk.get("hints_seen", []) as Array).has("speed"), "and saved at once")
	state.records[Records.DROPS] = 1
	Events.state_changed.emit()
	check_eq(guide.hint_id(), Guide.HINT_SPEED, "a second hint waits its turn")
	guide.hint_button().pressed.emit()
	check_eq(guide.hint_id(), &"", "a click dismisses it")
	check(guide.is_next_shown(), "and the Next strip is back")
	Events.state_changed.emit()
	check_eq(guide.hint_id(), &"", "the next hint leaves a quiet gap first")
	guide._process(balance.hint_gap_ms / 1000.0 + 0.1)
	check_eq(guide.hint_id(), Guide.HINT_GEAR, "then shows")
	guide._process(balance.hint_hold_ms / 1000.0 + 0.1)
	check_eq(guide.hint_id(), &"", "a hint left alone goes by itself")
	_close(view)
	# A reload does not bring them back.
	var again := GameState.from_dict(SaveMigrations.migrate(SaveService.load_save()))
	check(again.hints_seen.has(Guide.HINT_SPEED) and again.hints_seen.has(Guide.HINT_GEAR), "both stay seen in the save")
	view = _open(again)
	guide = view.call(&"guide")
	Events.state_changed.emit()
	check_eq(guide.hint_id(), &"", "and neither shows again")
	_close(view)
	SaveService.delete_save()
	SaveService.enabled = false
	SaveService.save_path = saved_path


func test_no_hint_before_the_welcome_panel_is_closed() -> void:
	var view := _open(_fresh(), false)
	var intro: OverlayPanel = view.get_node("Overlays/Intro")
	check(intro.visible, "a new run opens on the welcome panel")
	var guide: GuideStrip = view.call(&"guide")
	Events.state_changed.emit()
	check_eq(guide.hint_id(), &"", "hints wait for the welcome panel")
	intro.close()
	check(Game.intro_seen, "closing it marks it seen")
	check_eq(guide.hint_id(), Guide.HINT_SPEED, "and the first hint shows at once")
	_close(view)


func _overlaps(a: Rect2, b: Rect2) -> bool:
	return a.grow(-SLACK).intersects(b)


func test_the_strip_fits_the_desktop_screen() -> void:
	var state := make_state(first_ids(4), 12, 7, 3)
	state.hints_seen[Guide.HINT_SPEED] = true
	var view := _open(state)
	var bar: Control = view.get_node("TopBar")
	var home := Vector2(view.offset_right, view.offset_bottom)
	var full := view.size
	for width: float in [1920.0, 1440.0, 1280.0]:
		# Anchored to the window: size it by its offsets (the headless window is square).
		view.offset_right = home.x + width - full.x
		view.offset_bottom = home.y + 1080.0 - full.y
		await _frames(3)
		check_eq(view.size, Vector2(width, 1080.0), "the screen is %d x 1080" % int(width))
		var guide: GuideStrip = view.call(&"guide")
		var rect := guide.get_global_rect()
		var log_rect: Rect2 = (view.get_node("LogPanel") as Control).get_global_rect()
		check(rect.size.x >= 280.0, "%d wide: the strip has room to read (%d px)" % [int(width), int(rect.size.x)])
		check(rect.position.x >= 0.0 and rect.end.x <= width + SLACK and rect.end.y <= 1080.0 + SLACK, "%d wide: it is on screen (%s)" % [int(width), rect])
		check(not _overlaps(rect, log_rect), "%d wide: it stays clear of the log" % int(width))
		check(rect.position.y >= bar.get_global_rect().end.y, "%d wide: and below the top bar" % int(width))
		var slots: Array[UnitSlotView] = []
		slots.append_array(view.call("party_slots"))
		slots.append_array(view.call("enemy_slots"))
		for slot: UnitSlotView in slots:
			check(not _overlaps(rect, slot.sprite.get_global_rect()), "%d wide: it covers no unit (%s)" % [int(width), slot.get_path()])
			check(not _overlaps(rect, (slot.get_node("HpBar") as Control).get_global_rect()), "%d wide: nor a health bar (%s)" % [int(width), slot.name])
		check(guide.objective_text() != "" and guide.buy_text() != "" and guide.unlock_text() != "", "%d wide: all three lines show" % int(width))
	view.offset_right = home.x
	view.offset_bottom = home.y
	await _frames(2)
	_close(view)


func test_the_strip_fits_phones() -> void:
	for css: Vector2 in PHONES:
		var insets := Vector4(0, 47, 0, 34) if css.y > css.x else Vector4(47, 0, 47, 21)
		Layout.simulate(css, true, insets)
		var state := make_state(first_ids(4), 12, 7, 3)
		state.hints_seen[Guide.HINT_SPEED] = true
		var view := _open(state)
		await _frames(3)
		var where := "%dx%d" % [int(css.x), int(css.y)]
		var guide: GuideStrip = view.call(&"guide")
		var rect := guide.get_global_rect()
		var safe := Layout.safe_rect()
		check(safe.grow(SLACK).encloses(rect), "%s: the strip is inside the safe area (%s in %s)" % [where, rect, safe])
		check(rect.position.y >= float(view.call("bar_bottom")) - SLACK, "%s: under the status strip" % where)
		check(guide.objective_text() != "" and guide.buy_text() != "", "%s: the objective and the next buy show" % where)
		check(not guide.objective_text().contains("("), "%s: the objective is kept short" % where)
		check_eq(guide.unlock_text(), "Ascension 1", "%s: the next unlock is shortened" % where)
		var floor_px := Layout.token(&"font_min")
		for label: Label in [guide.get_node("Rows/ObjectiveRow/Objective") as Label]:
			check(label.get_theme_font_size(&"font_size") >= floor_px, "%s: its text is at least the font floor" % where)
		if Layout.upright():
			var slots: Array[UnitSlotView] = []
			slots.append_array(view.call("party_slots"))
			slots.append_array(view.call("enemy_slots"))
			for slot: UnitSlotView in slots:
				check(slot.sprite.get_global_rect().position.y >= rect.end.y - SLACK, "%s: units stand below the strip (%s)" % [where, slot.name])
		# A hint is one big tap target.
		state.hints_seen.erase(Guide.HINT_SPEED)
		Events.state_changed.emit()
		await _frames(2)
		check_eq(guide.hint_id(), Guide.HINT_SPEED, "%s: the hint shows" % where)
		var tap := guide.hint_button().get_global_rect()
		check(tap.size.y >= Layout.touch_min() - SLACK and tap.size.x >= Layout.touch_min(), "%s: it is a thumb-sized target (%s)" % [where, tap.size])
		check(safe.grow(SLACK).encloses(tap), "%s: inside the safe area" % where)
		guide.hint_button().pressed.emit()
		check_eq(guide.hint_id(), &"", "%s: a tap dismisses it" % where)
		_close(view)
