class_name GauntletRun
extends StageLoop
## One Gauntlet run in progress (ARCHITECTURE.md section 21, change 75): the boss roster back
## to back in a seeded order, every gauntlet_super_every-th wave a super boss. It is a StageLoop,
## so the driver, the battle screen, and manual command run it as they run stages, but it never
## moves the stage. The squad's HP carries from fight to fight with a small heal; a unit that
## falls stays down unless an item brings it back. Each wave's boss is sized at the player's
## current stage on the enemy power curve, plus gauntlet_step_pct a wave.
##
## The run is kept in the save (GameState.gauntlet_run, written as each wave starts), so it can
## be put down and picked up: a resumed run fights its wave again from that wave's start. Only
## the driver ticks it, and only while the player is here (Game).

enum Result { RUNNING, CLEARED, WIPED, ABANDONED }

const SEED: String = "%d:gauntlet:%d"
const DONE_TICKS: int = 1 << 30
const FULL_HP: int = -1 ## A slot whose unit starts the wave at full health.

var wave: int = 0 ## The wave being fought, from 1.
var waves: int = 0
var result: Result = Result.RUNNING
var done: bool = false
var cores_earned: int = 0
var boss: EnemyDef ## The boss of the wave being fought.

var _seed: int = 0
var _g_rng: RngStreams
var _hp: PackedInt32Array = PackedInt32Array() ## HP each party slot starts the next wave with.
var _ticks_before: int = 0 ## Ticks this run had fought before this session.
var _stage: int = 1


## `snapshot` is a run put down earlier (GameState.gauntlet_run), or empty for a new one seeded
## by `seed_value`.
func _init(b: BalanceConfig, defs: Catalog, game_state: GameState, seed_value: int, snapshot: Dictionary = {}) -> void:
	waves = b.gauntlet_waves
	_seed = int(snapshot.get("seed", seed_value))
	wave = maxi(0, int(snapshot.get("wave", 1)) - 1) # _start_battle steps onto the wave.
	cores_earned = int(snapshot.get("cores", 0))
	_ticks_before = int(snapshot.get("ticks", 0))
	for value: Variant in (snapshot.get("hp", []) as Array):
		_hp.append(int(value))
	_g_rng = RngStreams.new((SEED % [_seed, wave]).hash())
	_stage = maxi(b.stage_floor, game_state.stage.stage)
	super(b, defs, game_state)


## The boss of `wave` in the order `seed_value` gives: every super_every-th wave the next super
## boss, the other waves the roster's bosses, each list shuffled once and walked in order.
static func boss_of(defs: Catalog, b: BalanceConfig, seed_value: int, wave_number: int) -> EnemyDef:
	var supers := defs.super_boss_enemies()
	var bosses := defs.boss_enemies()
	if wave_number % b.gauntlet_super_every == 0 and not supers.is_empty():
		var lap := wave_number / b.gauntlet_super_every - 1
		return supers[StageSpawner.boss_order(seed_value, 0, supers.size(), &"gauntlet_super")[posmod(lap, supers.size())]]
	var place := wave_number - wave_number / b.gauntlet_super_every - 1
	return bosses[StageSpawner.boss_order(seed_value, 0, bosses.size(), &"gauntlet")[posmod(place, bosses.size())]]


## What enemy HP and attack are multiplied by on `wave_number`, as a percent.
static func step_pct(b: BalanceConfig, wave_number: int) -> int:
	return IntMath.PERCENT + b.gauntlet_step_pct * maxi(0, wave_number - 1)


func is_super_wave() -> bool:
	return wave % balance.gauntlet_super_every == 0


## Ticks the run has fought in all, across every session it was played in.
func run_ticks() -> int:
	return _ticks_before + total_ticks


## The run as it is kept in the save: enough to fight the current wave again from its start.
func snapshot() -> Dictionary:
	return {"seed": _seed, "wave": wave, "hp": Array(_hp), "ticks": run_ticks(), "cores": cores_earned}


## The player gives the run up: it ends where it stands.
func abandon() -> void:
	if not done:
		_finish(Result.ABANDONED)


func start_blitz() -> Blitz.Result:
	return Blitz.Result.LOCKED # No rush in the Gauntlet.


func _start_battle() -> void:
	if done:
		return
	wave += 1
	var asc := TranscendRules.pressure_ascensions(state, balance)
	var fighters := StageLoop.party_fighters(state, catalog, balance)
	for slot: int in fighters.size():
		MythicRules.apply_relics(fighters[slot], state.roster[state.party[slot]], catalog, state.relic_tiers)
		if slot < _hp.size() and _hp[slot] != FULL_HP:
			fighters[slot].hp = clampi(_hp[slot], 0, fighters[slot].max_hp)
	boss = boss_of(catalog, balance, _seed, wave)
	var grand := is_super_wave()
	var wave_stage := _stage - 1 if (StageState.is_boss_stage(_stage, balance) and _stage > balance.stage_floor) else _stage
	var foe := CombatantFactory.from_enemy(0, boss, wave_stage, balance, asc)
	var pct := step_pct(balance, wave)
	foe.max_hp = clampi(IntMath.apply_pct(foe.max_hp, pct), EnemyScaling.MIN_SPAWN_HP, balance.enemy_stat_max)
	foe.hp = foe.max_hp
	foe.power = mini(IntMath.apply_pct(foe.power, pct), balance.enemy_stat_max)
	if not grand:
		# An ordinary wave is fought and falls like any enemy (no entrance, no long fall): sixty
		# of those would be ten minutes of ceremony. It keeps a boss's stats, skills, and hit cap.
		foe.is_boss = false
	var mods := BattleMods.new() # So a boss's summons are raised with it.
	mods.enemy_hp_pct = pct
	mods.enemy_atk_pct = pct
	var enemies: Array[Combatant] = [foe]
	battle = Battle.new(wave_stage, fighters, enemies, _g_rng, balance, catalog)
	battle.ascensions = asc
	battle.free_commands = Constellation.amount(state, catalog, StarNodeDef.Kind.FREE_COMMAND)
	battle.mods = mods
	battle.is_boss = grand
	battle.flee_allowed = false
	battle.set_manual(manual, manual_active)
	state.gauntlet_run = snapshot()
	phase = Phase.BATTLE
	_battle_cursor = 0
	_drain_battle()
	var ev := BattleEvent.make(BattleEvent.GAUNTLET_WAVE, total_ticks, BattleEvent.NONE, waves, wave, (BattleEvent.FLAG_BOSS | BattleEvent.FLAG_SUPER) if grand else 0)
	ev[BattleEvent.KEY_DEF] = boss.id
	_out(ev)


func _resolve() -> void:
	if battle.outcome != Battle.Outcome.VICTORY:
		_finish(Result.WIPED)
		return
	var xp := Progression.victory_xp(battle.stage, battle.is_boss, balance, battle.is_super)
	var xp_pct := AscensionRules.xp_pct(state.ascension.count, balance) + Upgrades.bonus_pct(state, catalog, DefEnums.UpgradeEffect.XP) \
		+ RiftPerks.bonus(state, catalog, DefEnums.PerkEffect.XP_PCT) + Artifacts.party_pct(state, catalog, ArtifactEffectDef.Kind.XP_PCT) \
		+ RiftRules.track_bonus(state, catalog, RiftTrackStep.Kind.XP_PCT) + Constellation.amount(state, catalog, StarNodeDef.Kind.XP_PCT)
	if manual:
		xp_pct += balance.manual_xp_pct
	_award_xp(IntMath.apply_pct(xp, xp_pct))
	state.boss_kills[boss.id] = int(state.boss_kills.get(boss.id, 0)) + 1
	_hp.resize(battle.combatants.size())
	var slots := 0
	for c: Combatant in battle.combatants:
		if c.side != DefEnums.Side.PARTY:
			continue
		_hp[c.slot] = mini(c.max_hp, c.hp + IntMath.apply_pct(c.max_hp, balance.gauntlet_heal_pct)) if c.is_alive() else 0
		slots = maxi(slots, c.slot + 1)
	_hp.resize(slots)
	if wave > state.gauntlet_best_wave:
		state.gauntlet_best_wave = wave
		state.gauntlet_best_ticks = run_ticks()
	var milestone := balance.gauntlet_milestones.find(wave)
	if milestone >= 0:
		_bank(balance.gauntlet_milestone_cores * (milestone + 1))
	if wave >= waves:
		_finish(Result.CLEARED)
		return
	phase = Phase.INTERMISSION
	_intermission_left = balance.intermission_ticks
	_emit(BattleEvent.INTERMISSION, BattleEvent.NONE, BattleEvent.NONE, _intermission_left, 0)


func _bank(cores: int) -> void:
	var gain := IntMath.apply_pct(cores, IntMath.PERCENT + RiftRules.track_bonus(state, catalog, RiftTrackStep.Kind.CORES_PCT) + Constellation.amount(state, catalog, StarNodeDef.Kind.VOID_CORE_PCT))
	state.void_cores += gain
	state.void_cores_earned += gain
	cores_earned += gain
	_emit(BattleEvent.VOID_CORES, BattleEvent.NONE, BattleEvent.NONE, gain, 0)


## The run is over: nothing of it stays in the save but its records.
func _finish(how: Result) -> void:
	result = how
	done = true
	state.gauntlet_run = {}
	phase = Phase.INTERMISSION
	_intermission_left = DONE_TICKS
	_emit(BattleEvent.GAUNTLET_END, how, wave, cores_earned, 0)
