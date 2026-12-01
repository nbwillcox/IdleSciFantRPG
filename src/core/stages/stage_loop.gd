class_name StageLoop
extends RefCounted
## The idle loop as pure sim: battle -> resolve (gold per kill, XP, loot, stage +1 or
## knock-back) -> intermission -> next battle. Advance with tick(); services drain `outbox`.
## A blitz rush (start_blitz) changes no result: the loop marks its start and end and tallies
## it, and the tick driver runs it faster.

enum Phase { BATTLE, INTERMISSION }

var balance: BalanceConfig
var catalog: Catalog
var state: GameState
var battle: Battle
var phase: Phase = Phase.BATTLE
var total_ticks: int = 0
## Every event since the last drain, battle and loop events in order.
var outbox: Array[Dictionary] = []
## The rush to the next boss running now (Blitz), or null. Never saved.
var blitz: Blitz = null
## Manual command (set_manual): never saved, so a run always loads in AUTO.
var manual: bool = false
var manual_active: bool = false

## The run's own modifiers (a weekly season's; GameState.mutators), as battle rules and as the
## defs their reward percents are read from. Null and empty on every ordinary run.
var _mutator_mods: BattleMods
var _mutator_defs: Array[RiftModifierDef] = []
var _mutator_one_unit: bool = false
var _intermission_left: int = 0
var _mythic: MythicDef = null ## The mythic boss leading this battle's enemies, if one broke in.
var _battle_cursor: int = 0


func _init(b: BalanceConfig, defs: Catalog, game_state: GameState) -> void:
	balance = b
	catalog = defs
	state = game_state
	state.stage.fit_regroup(balance)
	for id: StringName in state.mutators:
		var rule := catalog.find_rift_modifier(id)
		if rule != null:
			_mutator_defs.append(rule)
			_mutator_one_unit = _mutator_one_unit or rule.one_unit
	if not _mutator_defs.is_empty():
		_mutator_mods = RiftRun.build_mods(balance, 1, _mutator_defs)
	_unlock_environments()
	_start_battle()


func tick() -> void:
	if phase == Phase.BATTLE and battle.is_waiting():
		return # Manual command: the fight stands still, and no time is counted, until the player chooses.
	total_ticks += 1
	state.count(Records.TICKS)
	if phase == Phase.BATTLE:
		battle.step()
		_drain_battle()
		if battle.is_over():
			_resolve()
	else:
		_intermission_left -= 1
		if _intermission_left <= 0:
			_start_battle()


## Manual command for every battle from here on (and the one under way). `active_style`: the
## Active combat style, where enemies keep acting while a unit waits.
func set_manual(on: bool, active_style: bool = false) -> void:
	manual = on
	manual_active = active_style
	if phase != Phase.BATTLE:
		return
	battle.set_manual(on, active_style)
	_after_command()


## The player's command for a ready unit (Battle.command). Its events go out with the rest.
## ITEM names a consumable the save holds (`item_id`); one is taken when it is used.
func command(unit_id: int, kind: Battle.Command, target_id: int = BattleEvent.NONE, skill_index: int = 0, item_id: StringName = &"") -> Battle.Refusal:
	if phase != Phase.BATTLE:
		return Battle.Refusal.NOT_READY
	if kind == Battle.Command.SWAP:
		return _swap(unit_id, target_id)
	var item: ConsumableDef = null
	if kind == Battle.Command.ITEM:
		item = catalog.find_consumable(item_id)
		if item == null or Supplies.count(state, item_id) <= 0:
			return Battle.Refusal.NO_ITEM
	var result := battle.command(unit_id, kind, target_id, skill_index, item)
	if result == Battle.Refusal.OK:
		if item != null:
			Supplies.spend(state, item_id)
		_after_command()
	return result


## SWAP: the ready unit `unit_id` (a battle id) leaves and reserve `roster_index` takes its
## place, spending the turn. The squad changes for good (state.party), as from the Upgrades
## screen.
func _swap(unit_id: int, roster_index: int) -> Battle.Refusal:
	var slot := CombatantFactory.party_slot(unit_id, balance)
	if slot < 0 or slot >= state.party.size() or roster_index < 0 or roster_index >= state.roster.size() \
			or state.party.has(roster_index) or ExpeditionRules.is_out(state, state.roster[roster_index].def_id):
		return Battle.Refusal.BAD_TARGET
	var unit := state.roster[roster_index]
	var fresh := CombatantFactory.from_unit(slot, unit, catalog.find_unit(unit.def_id), state.ascension.count, balance,
		Upgrades.bonus_pct(state, catalog, DefEnums.UpgradeEffect.HP), Upgrades.bonus_pct(state, catalog, DefEnums.UpgradeEffect.DAMAGE),
		catalog, Doctrines.chosen(state, catalog), Constellation.owned(state, catalog))
	MasteryRules.apply(fresh, catalog.find_unit(unit.def_id), MasteryRules.level(state, unit.def_id, balance), balance)
	MythicRules.apply_relics(fresh, unit, catalog, state.relic_tiers)
	var result := battle.swap(unit_id, fresh)
	if result == Battle.Refusal.OK:
		state.party[slot] = roster_index
		_after_command()
	return result


func _after_command() -> void:
	_drain_battle()
	if battle.is_over() and phase == Phase.BATTLE:
		_resolve()


## Says the stage again (after a mode hands the screen back): a stage event as a battle's end
## would send.
func announce_stage() -> void:
	var flags := BattleEvent.FLAG_BOSS if StageState.is_boss_stage(state.stage.stage, balance) else 0
	_emit(BattleEvent.STAGE, BattleEvent.NONE, BattleEvent.NONE, state.stage.stage, flags)


## Ticks the intermission still has to run (0 during a battle).
func intermission_left() -> int:
	return _intermission_left if phase == Phase.INTERMISSION else 0


## Drops the current battle and starts a fresh one at the current stage.
## Used after party changes and ascension.
func restart_battle() -> void:
	_start_battle()


## Starts a rush to the next boss (Blitz): emits blitz with the boss stage it stops in front
## of. Returns why not, changing nothing, when a rush cannot start.
func start_blitz() -> Blitz.Result:
	var result := Blitz.check(state, balance, blitz)
	if result != Blitz.Result.OK:
		return result
	blitz = Blitz.new(state.stage.stage, Blitz.boss_ahead(state.stage.stage, balance))
	_emit(BattleEvent.BLITZ, BattleEvent.NONE, BattleEvent.NONE, blitz.target, 0)
	return result


## Ends the rush, if one is on: blitz_end says why, on which battle's stage, and carries the
## rush's tally.
func stop_blitz(reason: Blitz.End = Blitz.End.STOPPED) -> void:
	if blitz == null:
		return
	var done := blitz
	blitz = null
	var flags := BattleEvent.FLAG_BOSS if reason == Blitz.End.BOSS else 0
	var ev := BattleEvent.make(BattleEvent.BLITZ_END, total_ticks, reason, battle.stage, done.tally.stages_cleared, flags)
	ev[BattleEvent.KEY_SUMMARY] = done.tally.to_dict()
	_out(ev)


## The active squad as battle fighters: levels, gear, the ascension bonus, upgrades, the
## doctrine, and each unit's mastery. Relic powers are added after the enemies are sized (MythicRules.apply_relics).
static func party_fighters(run: GameState, defs: Catalog, b: BalanceConfig) -> Array[Combatant]:
	var fighters: Array[Combatant] = []
	var hp_pct := Upgrades.bonus_pct(run, defs, DefEnums.UpgradeEffect.HP)
	var damage_pct := Upgrades.bonus_pct(run, defs, DefEnums.UpgradeEffect.DAMAGE)
	var doctrine := Doctrines.chosen(run, defs)
	var stars := Constellation.owned(run, defs)
	for slot: int in run.party.size():
		var unit := run.roster[run.party[slot]]
		var def := defs.find_unit(unit.def_id)
		var fighter := CombatantFactory.from_unit(slot, unit, def, run.ascension.count, b, hp_pct, damage_pct, defs, doctrine, stars)
		MasteryRules.apply(fighter, def, MasteryRules.level(run, unit.def_id, b), b)
		fighters.append(fighter)
	return fighters


func _start_battle() -> void:
	var fighters := party_fighters(state, catalog, balance)
	if _mutator_one_unit:
		fighters = fighters.slice(0, 1)
	_mythic = MythicRules.roll(state, catalog, balance)
	var enemies: Array[Combatant] = []
	if _mythic != null:
		MythicRules.note_met(state, _mythic)
		var relics := MythicRules.owned_relics(state).size()
		enemies.append(MythicRules.spawn(_mythic, fighters, state.stage.stage, balance, relics, catalog.mythic_roster, MythicRules.tiers_owned(state)))
	else:
		enemies = StageSpawner.spawn(state.stage.stage, catalog, state.rng, balance, TranscendRules.pressure_ascensions(state, balance))
	for slot: int in fighters.size():
		MythicRules.apply_relics(fighters[slot], state.roster[state.party[slot]], catalog, state.relic_tiers)
	if _mutator_mods != null and _mythic == null:
		for e: Combatant in enemies:
			e.max_hp = clampi(IntMath.apply_pct(e.max_hp, _mutator_mods.enemy_hp_pct), EnemyScaling.MIN_SPAWN_HP, balance.enemy_stat_max)
			e.hp = e.max_hp
			e.power = mini(IntMath.apply_pct(e.power, _mutator_mods.enemy_atk_pct), balance.enemy_stat_max)
	battle = Battle.new(state.stage.stage, fighters, enemies, state.rng, balance, catalog)
	battle.ascensions = TranscendRules.pressure_ascensions(state, balance)
	battle.mods = _mutator_mods
	battle.free_commands = Constellation.amount(state, catalog, StarNodeDef.Kind.FREE_COMMAND)
	battle.set_manual(manual, manual_active)
	_mark_regroup(battle.events[0])
	phase = Phase.BATTLE
	_battle_cursor = 0
	_drain_battle()


## A regroup battle's start carries REGROUP and "regroup" = which regroup fight it is, so the
## view can count them. A boss met during a regroup is fought once, so it carries no mark.
func _mark_regroup(start: Dictionary) -> void:
	var fight := state.stage.regroup_round(balance)
	if fight == 0 or battle.is_boss or start[BattleEvent.KEY_KIND] != BattleEvent.BATTLE_START:
		return
	start[BattleEvent.KEY_FLAGS] = int(start[BattleEvent.KEY_FLAGS]) | BattleEvent.FLAG_REGROUP
	start[BattleEvent.KEY_REGROUP] = fight


func _drain_battle() -> void:
	while _battle_cursor < battle.events.size():
		var ev := battle.events[_battle_cursor]
		_battle_cursor += 1
		_out(ev)
		var kind: StringName = ev[BattleEvent.KEY_KIND]
		if kind == BattleEvent.KO and BattleEvent.has_flag(ev, BattleEvent.FLAG_ENEMY):
			_pay_kill(ev)
		elif kind == BattleEvent.SKILL and CombatantFactory.party_slot(int(ev[BattleEvent.KEY_SRC]), balance) >= 0:
			state.count(Records.SKILLS)


## Each kill pays gold, even in a battle that ends in a wipe.
func _pay_kill(ko: Dictionary) -> void:
	var boss := BattleEvent.has_flag(ko, BattleEvent.FLAG_BOSS)
	var super_kill := BattleEvent.has_flag(ko, BattleEvent.FLAG_SUPER)
	var gold := Economy.gold_per_kill(battle.stage, state.ascension.count, boss, balance, super_kill)
	var gold_bonus := Upgrades.bonus_pct(state, catalog, DefEnums.UpgradeEffect.GOLD) + RiftPerks.bonus(state, catalog, DefEnums.PerkEffect.GOLD_PCT)
	gold_bonus += Artifacts.party_pct(state, catalog, ArtifactEffectDef.Kind.GOLD_PCT)
	if manual:
		gold_bonus += balance.manual_gold_pct
	gold_bonus += RiftRules.track_bonus(state, catalog, RiftTrackStep.Kind.GOLD_PCT) + Constellation.amount(state, catalog, StarNodeDef.Kind.GOLD_PCT)
	gold = IntMath.apply_pct(gold, IntMath.PERCENT + gold_bonus)
	for rule: RiftModifierDef in _mutator_defs:
		gold = IntMath.apply_pct(gold, rule.gold_pct)
	state.gold += gold
	state.count(Records.KILLS)
	state.count(Records.GOLD, gold)
	if boss:
		state.count(Records.BOSSES)
		var fallen := battle._by_id(int(ko[BattleEvent.KEY_DST]))
		if fallen != null and not fallen.is_mythic: # Which boss, for the Gauntlet's gate and the trophy shelf.
			state.boss_kills[fallen.def_id] = int(state.boss_kills.get(fallen.def_id, 0)) + 1
	_emit(BattleEvent.GOLD, ko[BattleEvent.KEY_SRC], ko[BattleEvent.KEY_DST], gold, (BattleEvent.FLAG_BOSS if boss else 0) | (BattleEvent.FLAG_SUPER if super_kill else 0))


func _resolve() -> void:
	if battle.outcome == Battle.Outcome.VICTORY:
		var xp := Progression.victory_xp(battle.stage, battle.is_boss, balance, battle.is_super)
		var xp_pct := AscensionRules.xp_pct(state.ascension.count, balance) + Upgrades.bonus_pct(state, catalog, DefEnums.UpgradeEffect.XP) + RiftPerks.bonus(state, catalog, DefEnums.PerkEffect.XP_PCT)
		xp_pct += Artifacts.party_pct(state, catalog, ArtifactEffectDef.Kind.XP_PCT)
		xp_pct += RiftRules.track_bonus(state, catalog, RiftTrackStep.Kind.XP_PCT) + Constellation.amount(state, catalog, StarNodeDef.Kind.XP_PCT)
		if manual:
			xp_pct += balance.manual_xp_pct
			if battle.is_boss:
				state.count(Records.MANUAL_BOSSES)
			if battle.is_super:
				state.count(Records.MANUAL_SUPERS)
		var xp_paid := IntMath.apply_pct(xp, xp_pct)
		for rule: RiftModifierDef in _mutator_defs:
			xp_paid = IntMath.apply_pct(xp_paid, rule.xp_pct)
		_award_xp(xp_paid)
		for _i: int in (balance.super_drops if battle.is_super else 1):
			_roll_loot()
		if _mythic != null:
			_mythic_reward()
		state.count(Records.VICTORIES)
		if battle.is_boss:
			if state.stage.boss_wipes == 0:
				state.count(Records.FIRST_TRY_BOSSES)
				_emit(BattleEvent.FIRST_TRY, BattleEvent.NONE, BattleEvent.NONE, battle.stage, BattleEvent.FLAG_BOSS)
			state.stage.boss_wipes = 0
		state.stage.on_victory(balance)
		state.best_stage = maxi(state.best_stage, state.stage.stage)
		MythicRules.relevel(state, catalog, balance)
		state.run_best_stage = maxi(state.run_best_stage, state.stage.stage)
		state.transcend_best_stage = maxi(state.transcend_best_stage, state.stage.stage)
		_unlock_environments()
	elif battle.outcome == Battle.Outcome.FLED:
		state.stage.on_flee(balance) # Neither a win nor a wipe: nothing is counted or owed.
	else:
		state.count(Records.WIPES)
		if battle.is_boss:
			state.stage.boss_wipes += 1
		state.stage.on_wipe(balance)
	var flags := BattleEvent.FLAG_BOSS if StageState.is_boss_stage(state.stage.stage, balance) else 0
	if flags != 0 and StageState.is_super_stage(state.stage.stage, balance) and not catalog.super_boss_enemies().is_empty():
		flags |= BattleEvent.FLAG_SUPER
	if state.stage.is_regrouping():
		flags |= BattleEvent.FLAG_REGROUP
	_emit(BattleEvent.STAGE, BattleEvent.NONE, BattleEvent.NONE, state.stage.stage, flags)
	if blitz != null:
		if battle.outcome != Battle.Outcome.VICTORY:
			stop_blitz(Blitz.End.WIPE)
		elif state.stage.stage >= blitz.target:
			stop_blitz(Blitz.End.BOSS)
	phase = Phase.INTERMISSION
	_intermission_left = balance.intermission_ticks
	_emit(BattleEvent.INTERMISSION, BattleEvent.NONE, BattleEvent.NONE, _intermission_left, 0)


## Active units get active_xp_pct of the reward; reserves get reserve_xp_pct.
func _award_xp(amount: int) -> void:
	for index: int in state.roster.size():
		var slot: int = state.party.find(index)
		var is_reserve: bool = slot == BattleEvent.NONE
		var flags: int = BattleEvent.FLAG_RESERVE if is_reserve else 0
		var share := Progression.xp_share(amount, is_reserve, balance)
		var unit := state.roster[index]
		_emit(BattleEvent.XP, index, slot, share, flags)
		if Progression.add_xp(unit, share, balance) > 0:
			_emit(BattleEvent.LEVEL_UP, index, slot, unit.level, flags)


func _roll_loot() -> void:
	var tier_bonus := balance.manual_boss_tier_bonus if (manual and battle.is_boss) else 0
	var item := LootRoller.roll_drop(state, battle.stage, battle.is_boss, catalog, balance, battle.is_super, tier_bonus)
	if item != null:
		_take_item(item, 0)


## A mythic kill: written down for the codex, its Rift Shards, and a relic the player does not
## own yet (if any is left). A repeat kill says so on its event (Game pays its Echoes, in active
## play only).
func _mythic_reward() -> void:
	var repeat := MythicRules.note_kill(state, _mythic, battle.tick)
	state.shards += _mythic.shards
	var ev := BattleEvent.make(BattleEvent.MYTHIC_SHARDS, total_ticks, BattleEvent.NONE, BattleEvent.NONE, _mythic.shards,
			BattleEvent.FLAG_MYTHIC | (BattleEvent.FLAG_REPEAT if repeat else 0))
	ev[BattleEvent.KEY_DEF] = _mythic.id
	_out(ev)
	var relic := MythicRules.drop(state, _mythic, catalog, balance)
	if relic != null:
		_take_item(relic, BattleEvent.FLAG_MYTHIC)


## A dropped piece lands: its drop event, the bag (and any discard), auto-equip, auto-sell.
func _take_item(item: GearItem, extra_flags: int) -> void:
	var flags: int = extra_flags
	if item.special:
		flags |= BattleEvent.FLAG_ARTIFACT
		if not state.artifacts_seen:
			flags |= BattleEvent.FLAG_FIRST
			state.artifacts_seen = true
	var drop := BattleEvent.make(BattleEvent.DROP, total_ticks, item.uid, BattleEvent.NONE, item.tier, flags)
	drop[BattleEvent.KEY_DEF] = item.def_id
	# The piece and what it is measured against now, before auto-equip moves anything.
	var user := EquipRules.best_user(state, item, catalog, balance)
	var worn: GearItem = state.roster[user].gear[item.slot]
	drop[BattleEvent.KEY_ITEM] = item.to_dict()
	drop[BattleEvent.KEY_VERSUS] = {BattleEvent.KEY_UNIT: user, BattleEvent.KEY_WORN: worn.to_dict() if worn != null else null}
	_out(drop)
	state.count(Records.DROPS)
	if item.special:
		state.count(Records.ARTIFACTS)
		Artifacts.note_found(state, item)
	var discarded := state.inventory.add(item, balance.inventory_max, balance)
	if discarded != null:
		var ev := BattleEvent.make(BattleEvent.DISCARD, total_ticks, discarded.uid, BattleEvent.NONE, discarded.tier, 0)
		ev[BattleEvent.KEY_DEF] = discarded.def_id
		_out(ev)
	if state.auto_equip:
		for change: PackedInt32Array in EquipRules.auto_equip(state, catalog, balance):
			_emit(BattleEvent.EQUIP, change[0], change[1], change[2], 0)
	# Auto-sell runs after auto-equip, so an upgrade is worn before the rest is sold.
	if Selling.auto_sell_unlocked(state, balance):
		if state.auto_sell_junk:
			_sold(Selling.sell_junk(state, catalog, balance), BattleEvent.FLAG_AUTO)
		if state.auto_sell_artifacts:
			_sold(Selling.sell_artifacts(state, catalog, balance), BattleEvent.FLAG_AUTO | BattleEvent.FLAG_ARTIFACT)


func _sold(result: PackedInt32Array, flags: int) -> void:
	if result[0] > 0:
		_emit(BattleEvent.SELL, result[0], BattleEvent.NONE, result[1], flags)


func _unlock_environments() -> void:
	for def: EnvironmentDef in EnvRules.unlock_new(state, catalog):
		var ev := BattleEvent.make(BattleEvent.UNLOCK, total_ticks, BattleEvent.NONE, BattleEvent.NONE, def.unlock_stage, 0)
		ev[BattleEvent.KEY_DEF] = def.id
		_out(ev)


func _emit(kind: StringName, src: int, dst: int, value: int, flags: int) -> void:
	_out(BattleEvent.make(kind, total_ticks, src, dst, value, flags))


## Every event leaves through here: into the outbox, and into the rush's tally while blitzing.
func _out(ev: Dictionary) -> void:
	outbox.append(ev)
	if blitz != null:
		blitz.tally.add(ev)
