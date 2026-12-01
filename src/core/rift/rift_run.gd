class_name RiftRun
extends StageLoop
## One Rift Incursion in progress (ARCHITECTURE.md section 21, change 73): a short run of waves
## and then a rift boss, fought under the rift's modifiers at the player's current stage. It is
## a StageLoop, so the driver, the battle screen, and manual command run it exactly as they
## run stages, but it never moves the stage: a victory starts the next wave. What it earns
## (Void Cores, XP, gold from kills, the clear's drops) is banked as it is earned, so leaving
## or wiping keeps it. The run itself is never saved. Only the driver ticks it, and only while
## the player is here (Game); its rolls come from generators of its own.

enum Result { RUNNING, CLEARED, WIPED, LEFT }

const DONE_TICKS: int = 1 << 30 ## Nothing follows a finished run.

var tier: int = 1
var modifiers: Array[RiftModifierDef] = []
var waves: int = 0 ## Ordinary waves before the boss.
var wave: int = 0 ## The wave being fought, from 1; waves + 1 is the boss.
var result: Result = Result.RUNNING
var done: bool = false
var cores_earned: int = 0
var supplies_found: Array[StringName] = []
var artifacts_found: int = 0

var _rift_rng: RngStreams
var _mods: BattleMods
var _one_unit: bool = false
var _stage: int = 1


func _init(b: BalanceConfig, defs: Catalog, game_state: GameState, rift_tier: int, rules: Array[RiftModifierDef], seed_value: int) -> void:
	tier = rift_tier
	modifiers = rules
	_rift_rng = RngStreams.new(seed_value)
	_stage = maxi(b.stage_floor, game_state.stage.stage)
	waves = _rift_rng.stream(RngStreams.SPAWN).randi_range(b.rift_waves_min, b.rift_waves_max)
	_mods = build_mods(b, rift_tier, rules)
	for rule: RiftModifierDef in rules:
		_one_unit = _one_unit or rule.one_unit
	super(b, defs, game_state)


## The battle rules a rift of this tier under these modifiers is fought by: the tier raises
## enemy HP and attack, and each modifier's numbers multiply or add in.
static func build_mods(b: BalanceConfig, rift_tier: int, rules: Array[RiftModifierDef]) -> BattleMods:
	var mods := BattleMods.new()
	var tier_pct := IntMath.PERCENT + b.rift_tier_power_pct * maxi(0, rift_tier - 1)
	mods.enemy_hp_pct = tier_pct
	mods.enemy_atk_pct = tier_pct
	for rule: RiftModifierDef in rules:
		mods.enemy_hp_pct = IntMath.apply_pct(mods.enemy_hp_pct, rule.enemy_hp_pct)
		mods.enemy_atk_pct = IntMath.apply_pct(mods.enemy_atk_pct, rule.enemy_atk_pct)
		mods.reflect_pct += rule.reflect_pct
		mods.no_healing = mods.no_healing or rule.no_healing
		mods.explode_pct += rule.explode_pct
		mods.no_crits = mods.no_crits or rule.no_crits
		mods.bleed_pct = IntMath.apply_pct(mods.bleed_pct, rule.bleed_pct)
		if rule.time_limit_ticks > 0:
			mods.time_limit_ticks = rule.time_limit_ticks if mods.time_limit_ticks == 0 else mini(mods.time_limit_ticks, rule.time_limit_ticks)
		if rule.enrage_below_pct > 0:
			mods.enrage_below_pct = maxi(mods.enrage_below_pct, rule.enrage_below_pct)
			mods.enrage_damage_pct += rule.enrage_damage_pct
		if rule.hit_bleed_pct > 0:
			if mods.hit_bleed == null:
				mods.hit_bleed = TriggerDef.new()
				mods.hit_bleed.when = TriggerDef.When.HIT
				mods.hit_bleed.does = TriggerDef.Does.BLEED
				mods.hit_bleed.count = 1
			mods.hit_bleed.pct += rule.hit_bleed_pct
	return mods


## Every modifier's percent of one kind, multiplied together (100 = unchanged).
func reward_pct(field: StringName) -> int:
	var pct := IntMath.PERCENT
	for rule: RiftModifierDef in modifiers:
		pct = IntMath.apply_pct(pct, int(rule.get(field)))
	return pct


func is_boss_wave() -> bool:
	return wave > waves


## The player walks out: the run ends with what it has earned.
func leave() -> void:
	if not done:
		_finish(Result.LEFT)


func start_blitz() -> Blitz.Result:
	return Blitz.Result.LOCKED # No rush inside a rift.


func _start_battle() -> void:
	if done:
		return
	wave += 1
	var boss := is_boss_wave()
	var asc := TranscendRules.pressure_ascensions(state, balance)
	var fighters := StageLoop.party_fighters(state, catalog, balance)
	if _one_unit:
		fighters = fighters.slice(0, 1)
	var wave_stage := _stage - 1 if (StageState.is_boss_stage(_stage, balance) and _stage > balance.stage_floor) else _stage
	var enemies: Array[Combatant] = []
	if boss:
		var bosses := catalog.boss_enemies()
		enemies.append(CombatantFactory.from_enemy(0, bosses[_rift_rng.pick_index(RngStreams.SPAWN, bosses.size())], wave_stage, balance, asc))
	else:
		enemies = StageSpawner.spawn(wave_stage, catalog, _rift_rng, balance, asc)
	for e: Combatant in enemies:
		e.max_hp = clampi(IntMath.apply_pct(e.max_hp, _mods.enemy_hp_pct), EnemyScaling.MIN_SPAWN_HP, balance.enemy_stat_max)
		e.hp = e.max_hp
		e.power = mini(IntMath.apply_pct(e.power, _mods.enemy_atk_pct), balance.enemy_stat_max)
	for slot: int in fighters.size():
		MythicRules.apply_relics(fighters[slot], state.roster[state.party[slot]], catalog, state.relic_tiers)
	battle = Battle.new(wave_stage, fighters, enemies, _rift_rng, balance, catalog)
	battle.ascensions = asc
	battle.free_commands = Constellation.amount(state, catalog, StarNodeDef.Kind.FREE_COMMAND)
	battle.mods = _mods
	battle.is_boss = boss
	if boss: # The rift's boss stands on an ordinary stage number: say what it is, and bar the way out.
		battle.flee_allowed = false
		battle.events[0][BattleEvent.KEY_FLAGS] = int(battle.events[0][BattleEvent.KEY_FLAGS]) | BattleEvent.FLAG_BOSS
	battle.set_manual(manual, manual_active)
	phase = Phase.BATTLE
	_battle_cursor = 0
	_drain_battle()
	# After the battle's own start, so the screen's wave count is the last word on the stage label.
	_out(BattleEvent.make(BattleEvent.RIFT_WAVE, total_ticks, tier, waves + 1, wave, BattleEvent.FLAG_BOSS if boss else 0))


## A kill's gold is the stage's, times the modifiers' gold percent.
func _pay_kill(ko: Dictionary) -> void:
	var before := state.gold
	super(ko)
	var pct := reward_pct(&"gold_pct")
	if pct != IntMath.PERCENT:
		var paid := state.gold - before
		state.gold = before + IntMath.apply_pct(paid, pct)


func _resolve() -> void:
	match battle.outcome:
		Battle.Outcome.VICTORY:
			var xp := Progression.victory_xp(battle.stage, battle.is_boss, balance, battle.is_super)
			var xp_pct := AscensionRules.xp_pct(state.ascension.count, balance) + Upgrades.bonus_pct(state, catalog, DefEnums.UpgradeEffect.XP) \
				+ RiftPerks.bonus(state, catalog, DefEnums.PerkEffect.XP_PCT) + Artifacts.party_pct(state, catalog, ArtifactEffectDef.Kind.XP_PCT)
			if manual:
				xp_pct += balance.manual_xp_pct
			xp_pct += RiftRules.track_bonus(state, catalog, RiftTrackStep.Kind.XP_PCT) + Constellation.amount(state, catalog, StarNodeDef.Kind.XP_PCT)
			xp = IntMath.apply_pct(IntMath.apply_pct(xp, xp_pct), reward_pct(&"xp_pct"))
			if xp > 0:
				_award_xp(xp)
			var boss := is_boss_wave()
			_bank((balance.rift_cores_clear if boss else balance.rift_cores_per_wave) * tier)
			if boss:
				_finish(Result.CLEARED)
			else:
				phase = Phase.INTERMISSION
				_intermission_left = balance.intermission_ticks
				_emit(BattleEvent.INTERMISSION, BattleEvent.NONE, BattleEvent.NONE, _intermission_left, 0)
		Battle.Outcome.FLED:
			_finish(Result.LEFT)
		_:
			_finish(Result.WIPED)


## Void Cores go straight to the save: the balance to spend, and the lifetime count the reward
## track reads.
func _bank(cores: int) -> void:
	var gain := IntMath.apply_pct(IntMath.apply_pct(cores, reward_pct(&"cores_pct")), IntMath.PERCENT + RiftRules.track_bonus(state, catalog, RiftTrackStep.Kind.CORES_PCT) + Constellation.amount(state, catalog, StarNodeDef.Kind.VOID_CORE_PCT))
	if gain <= 0:
		return
	state.void_cores += gain
	state.void_cores_earned += gain
	cores_earned += gain
	_emit(BattleEvent.VOID_CORES, BattleEvent.NONE, BattleEvent.NONE, gain, 0)


func _finish(how: Result) -> void:
	result = how
	done = true
	if how == Result.CLEARED:
		state.rift_clears += 1
		state.rift_tier = maxi(state.rift_tier, tier)
		if state.rift_best_ticks <= 0 or total_ticks < state.rift_best_ticks:
			state.rift_best_ticks = total_ticks
		_clear_drops()
	phase = Phase.INTERMISSION
	_intermission_left = DONE_TICKS
	_emit(BattleEvent.RIFT_END, how, tier, cores_earned, 0)


## What a cleared rift leaves besides its cores: a supply with rift_supply_pct chance, and an
## artifact with rift_artifact_pct chance (times the modifiers'), once artifacts can drop.
func _clear_drops() -> void:
	var rng := _rift_rng.stream(RngStreams.LOOT)
	if rng.randi_range(0, IntMath.PERCENT - 1) < balance.rift_supply_pct and not catalog.consumables.is_empty():
		var total := 0
		for def: ConsumableDef in catalog.consumables:
			total += def.drop_weight
		var pick := rng.randi_range(0, maxi(0, total - 1))
		for def: ConsumableDef in catalog.consumables:
			pick -= def.drop_weight
			if pick < 0:
				if Supplies.add(state, def) > 0:
					supplies_found.append(def.id)
				break
	var top := catalog.rarity(catalog.rarities.size())
	var chance := mini(IntMath.PERCENT, IntMath.apply_pct(balance.rift_artifact_pct, reward_pct(&"artifact_pct")))
	if top == null or state.lifetime_ascensions() < top.min_ascensions or rng.randi_range(0, IntMath.PERCENT - 1) >= chance:
		return
	var base: GearDef = catalog.gear[rng.randi_range(0, catalog.gear.size() - 1)]
	var item := LootRoller.make_item(base, top, _stage, state.next_item_uid, rng, balance)
	state.next_item_uid += 1
	if item.special:
		item.effect = Artifacts.roll_effect(catalog, LootRoller.effect_rng(state.seed_value, item.uid))
	artifacts_found += 1
	_take_item(item, 0)
