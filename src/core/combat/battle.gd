class_name Battle
extends RefCounted
## One stage battle in FF-style active time. Advance with step(); read `events`.
## Each tick, every living combatant (in id order) gains its ATB fill. A full gauge
## resets to 0 and takes a turn: the unit's active skill on every every_turns-th turn,
## otherwise a basic attack. Reactive skills (a boss calling help or enraging) fire once,
## after the turn in which the user's HP first drops below their threshold. Summoned
## enemies join the field at the end of the tick. Same seed and inputs give the same log.
##
## Critical hits and triggers (ARCHITECTURE.md section 6, "Triggers"): a fighter with critical
## chance rolls it for each hit that lands (its own RNG stream, never drawn otherwise); a
## fighter's triggers (TriggerDef) then run for that hit. Every hit a trigger makes carries a
## depth one higher than the hit that caused it, and nothing fires at trigger_depth_max, so
## triggers always stop. Bleed ticks at the start of each tick and fires nothing.

enum Outcome { RUNNING, VICTORY, WIPE, FLED }
## What a ready unit can be told to do (command).
enum Command { AUTO, ATTACK, SKILL, DEFEND, FLEE, ITEM, SWAP }
enum Refusal { OK, NOT_READY, BAD_TARGET, NO_SKILL, COOLDOWN, NO_EFFECT, NO_FLEE, NO_ITEM }

const NO_SKILL: int = -1

## HP products are exact below this (two factors under 2^31 fit int64).
const SAFE_FACTOR: int = 1 << 31

var stage: int = 0
var is_boss: bool = false
var is_super: bool = false ## A super boss leads the enemies.
var is_mythic: bool = false ## A mythic boss leads the enemies (MythicRules).
var tick: int = 0
var outcome: Outcome = Outcome.RUNNING
var combatants: Array[Combatant] = []
var events: Array[Dictionary] = []
## ATB gauges indexed by combatant id. Reused every tick; 0 for empty or fallen slots.
var atb_snapshot: PackedInt32Array = PackedInt32Array()
## The deepest any chain of triggers ran this battle (never above trigger_depth_max).
var trigger_depth_peak: int = 0
## The run's ascension count: enemies summoned mid-battle are built under the same Rift
## Pressure as the ones that started it (EnemyScaling).
var ascensions: int = 0
## Manual command (set_manual): party units wait in `ready` for command() when their gauge fills.
var manual: bool = false
var manual_active: bool = false ## The Active style: the tick goes on while a unit waits.
var ready: Array[Combatant] = []
var flee_allowed: bool = true ## A mode can forbid fleeing (a rift's boss).
## Commands that still cost no turn this battle (the Free Hand star): after an attack, a skill
## or an item the unit is ready again at once.
var free_commands: int = 0
var mods: BattleMods ## A rift's rules for this battle; null in every ordinary one.
var _cursor: int = -1 ## Where in `combatants` this tick stands; -1 between ticks.
var _chosen: Combatant ## The target the player chose for the command being carried out.
## Every fill in this battle is fill x _fill_num / _fill_den (atb_fill_ceiling): 1 / 1 unless
## the fastest fighter was over the ceiling when the battle began.
var _fill_num: int = 1
var _fill_den: int = 1

var _b: BalanceConfig
var _target_rng: RandomNumberGenerator
var _hit_rng: RandomNumberGenerator
var _rng: RngStreams
var _crit_rng: RandomNumberGenerator ## Taken at the first critical roll: a battle with no critical chance never touches the stream.
var _bleeding: int = 0 ## Fighters carrying Bleed.
var _alive: PackedInt32Array = PackedInt32Array()
var _targets: Array[Combatant] = []
var _sweep: Array[Combatant] = [] ## Reused by area skills.
var _catalog: Catalog ## Resolves summons; null disables them (tests that build bare battles).
var _reaction_queue: Array[Array] = [] ## [Combatant, SkillDef] pairs waiting to fire.
var _arrivals: Array[Combatant] = [] ## Summoned this tick; they join combatants after it.
var _used_slots: PackedByteArray = PackedByteArray() ## Enemy slots ever occupied this battle.


func _init(stage_number: int, party: Array[Combatant], enemies: Array[Combatant], rng: RngStreams, b: BalanceConfig,
		catalog: Catalog = null) -> void:
	stage = stage_number
	_catalog = catalog
	_used_slots.resize(b.enemy_count_max)
	_used_slots.fill(0)
	for e: Combatant in enemies:
		if e.slot >= 0 and e.slot < _used_slots.size():
			_used_slots[e.slot] = 1
	is_boss = StageState.is_boss_stage(stage, b)
	_b = b
	_rng = rng
	_target_rng = rng.stream(RngStreams.TARGET)
	_hit_rng = rng.stream(RngStreams.HIT)
	_alive.resize(DefEnums.Side.size())
	_alive.fill(0)
	atb_snapshot.resize(b.party_size + b.enemy_count_max + CombatantFactory.EXTRA_PARTY_SLOTS)
	atb_snapshot.fill(0)
	combatants.append_array(party)
	combatants.append_array(enemies)
	_set_fill_scale()
	for e: Combatant in enemies:
		is_super = is_super or e.is_super
		is_mythic = is_mythic or e.is_mythic
	_emit(BattleEvent.BATTLE_START, BattleEvent.NONE, BattleEvent.NONE, stage, _boss_flag())
	for c: Combatant in combatants:
		if c.is_alive():
			_alive[c.side] += 1
		var ev := _emit(BattleEvent.SPAWN, c.id, c.slot, c.max_hp, BattleEvent.combatant_flags(c))
		ev[BattleEvent.KEY_DEF] = c.def_id
	for c: Combatant in combatants: # A fighter carried in already down (the Gauntlet) is shown down, and one in already hurt at its HP.
		if not c.is_alive():
			_emit(BattleEvent.KO, BattleEvent.NONE, c.id, 0, BattleEvent.combatant_flags(c))
		elif c.hp < c.max_hp:
			_emit(BattleEvent.CARRIED, BattleEvent.NONE, c.id, c.hp, 0)
	for c: Combatant in combatants:
		if c.shield > 0: # Up from the start (an artifact): say so, as a raised shield would.
			_emit(BattleEvent.SHIELD, c.id, c.id, c.shield, 0)
	_check_end()


func is_over() -> bool:
	return outcome != Outcome.RUNNING


## One tick. In manual mode (set_manual) a party unit whose gauge fills does not act: it joins
## `ready`, holding its full gauge, until command() says what it does. In the waiting style the
## tick stops right there and resumes from the same fighter once nobody is left waiting, so
## nothing moves while the player chooses; in the active style the tick goes on around it.
## With manual off this is the tick it always was, in the same order.
func step() -> void:
	if is_over() or is_waiting():
		return
	if _cursor < 0:
		tick += 1
		if _bleeding > 0:
			_tick_bleeds()
		_cursor = 0
	while _cursor < combatants.size():
		var c := combatants[_cursor]
		_cursor += 1
		if is_over():
			break
		if not c.is_alive() or ready.has(c):
			continue
		c.atb = mini(_b.atb_max, c.atb + c.atb_fill)
		if c.atb >= _b.atb_max:
			if manual and c.side == DefEnums.Side.PARTY:
				ready.append(c)
				_emit(BattleEvent.READY, c.id, BattleEvent.NONE, 0, 0)
				if is_waiting():
					_refresh_snapshot()
					return
				continue
			c.atb = 0
			_take_turn(c)
			_resolve_reactions()
	_cursor = -1
	if not _arrivals.is_empty():
		combatants.append_array(_arrivals)
		_arrivals.clear()
	if not is_over() and tick >= (mods.time_limit_ticks if (mods != null and mods.time_limit_ticks > 0) else _b.battle_max_ticks):
		_emit(BattleEvent.TIMEOUT, BattleEvent.NONE, BattleEvent.NONE, tick, 0)
		_finish(Outcome.WIPE)
	_refresh_snapshot()


## Steps until the battle ends or max_ticks pass. Returns the outcome.
func run(max_ticks: int) -> Outcome:
	while not is_over() and tick < max_ticks:
		step()
	return outcome


## Turns manual command on or off. `active_style`: enemies keep acting while a unit waits for
## its command (the Active combat style); otherwise the battle waits (Wait and Turn-based).
## Turning it off lets every unit that was waiting act on its own at once.
func set_manual(on: bool, active_style: bool = false) -> void:
	manual = on
	manual_active = active_style
	if on or is_over():
		return
	for c: Combatant in ready.duplicate():
		if is_over():
			break
		command(c.id, Command.AUTO)
	ready.clear()


## True while the battle stands still for the player: manual, the waiting style, and a unit
## ready for its command.
func is_waiting() -> bool:
	return manual and not manual_active and not ready.is_empty() and not is_over()


## Whether the party may leave this fight: never a boss, a super boss, or a mythic.
func can_flee() -> bool:
	return flee_allowed and not is_boss and not is_super and not is_mythic


## The skills `c` could pick from a command menu: its active skill, its mastery skill, then
## its relic powers.
func skills_of(c: Combatant) -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	if c.active_skill != null:
		out.append(c.active_skill)
	if c.mastery_skill != null:
		out.append(c.mastery_skill)
	out.append_array(c.relic_powers)
	return out


## Turns until skill number `index` (skills_of) is ready for `c`'s next turn; 0 = usable now.
## A skill is ready every_turns turns after its last use, the first time on turn every_turns:
## the rhythm it fires at on its own.
func skill_cooldown(c: Combatant, index: int) -> int:
	var skills := skills_of(c)
	if index < 0 or index >= skills.size():
		return NO_SKILL
	var last := c.skill_used_turn if skills[index] == c.active_skill else _relic_used(c, index)
	return maxi(0, skills[index].every_turns - (c.turns + 1 - last))


## The player's command for a unit in `ready`. Returns why not, changing nothing, when it
## cannot be carried out. AUTO lets the unit act as it would on its own. A command is an input
## to the sim like any other: the same commands at the same moments replay the same battle.
## ITEM uses `item` (the caller owns the stock and takes one when this returns OK).
func command(unit_id: int, kind: Command, target_id: int = BattleEvent.NONE, skill_index: int = 0, item: ConsumableDef = null) -> Refusal:
	var c := _ready_unit(unit_id)
	if c == null or is_over():
		return Refusal.NOT_READY
	var target := _by_id(target_id)
	match kind:
		Command.AUTO:
			_begin_turn(c)
			_take_turn(c)
		Command.ATTACK:
			if target == null or target.side == c.side or not target.is_alive():
				return Refusal.BAD_TARGET
			_begin_turn(c)
			c.turns += 1
			_strike(c, target, IntMath.PERCENT)
		Command.SKILL:
			var skills := skills_of(c)
			if skill_index < 0 or skill_index >= skills.size():
				return Refusal.NO_SKILL
			if skill_cooldown(c, skill_index) > 0:
				return Refusal.COOLDOWN
			var skill := skills[skill_index]
			if skill.heals() and _most_hurt_ally(c) == null:
				return Refusal.NO_EFFECT
			if target != null and not target.is_alive():
				return Refusal.BAD_TARGET
			_begin_turn(c)
			c.turns += 1
			_stamp_skill(c, skill, skill_index)
			_chosen = target
			_use_skill(c, skill)
			_chosen = null
		Command.DEFEND:
			_begin_turn(c)
			c.turns += 1
			c.defending = true
			c.atb = IntMath.apply_pct(_b.atb_max, _b.defend_atb_pct)
			_emit(BattleEvent.DEFEND, c.id, c.id, 0, 0)
		Command.ITEM:
			var why := item_refusal(c, item, target)
			if why != Refusal.OK:
				return why
			_begin_turn(c)
			c.turns += 1
			_use_item(c, item, target)
		Command.FLEE:
			if not can_flee():
				return Refusal.NO_FLEE
			_emit(BattleEvent.FLEE, c.id, BattleEvent.NONE, stage, 0)
			ready.clear()
			_finish(Outcome.FLED)
			return Refusal.OK
	if free_commands > 0 and (kind == Command.ATTACK or kind == Command.SKILL or kind == Command.ITEM):
		_resolve_reactions()
		if c.is_alive() and not is_over(): # The turn is given back: the unit stays ready and chooses again.
			free_commands -= 1
			c.atb = _b.atb_max
			_emit(BattleEvent.READY, c.id, BattleEvent.NONE, 0, BattleEvent.FLAG_FREE)
			_refresh_snapshot()
			return Refusal.OK
	ready.erase(c)
	_resolve_reactions()
	_refresh_snapshot()
	return Refusal.OK


## What one blow from `attacker` at `skill_pct` % would deal to `target` if it lands and is not
## critical: the least and the most (x, y), after the target's defense, guard, and hit cap.
## A preview only: it draws nothing.
func damage_range(attacker: Combatant, target: Combatant, skill_pct: int = IntMath.PERCENT) -> Vector2i:
	var raw := IntMath.apply_pct(HitResolver.raw_attack(attacker), skill_pct)
	var out := Vector2i.ZERO
	for i: int in 2:
		var damage := maxi(_b.min_damage, IntMath.apply_pct(raw, _b.variance_min_pct if i == 0 else _b.variance_max_pct) - target.reduction)
		if target.hit_cap_pct > 0:
			damage = mini(damage, maxi(_b.min_damage, IntMath.apply_pct(target.max_hp, target.hit_cap_pct)))
		if target.defending:
			damage = maxi(_b.min_damage, IntMath.apply_pct(damage, _b.defend_damage_pct))
		out[i] = damage
	return out


## The ready unit `unit_id` leaves the field and `replacement` stands in its place (same id and
## slot), its gauge empty: the swap is the turn. A spawn event shows the newcomer.
func swap(unit_id: int, replacement: Combatant) -> Refusal:
	var leaving := _ready_unit(unit_id)
	if leaving == null or is_over():
		return Refusal.NOT_READY
	_clear_bleed(leaving)
	replacement.id = leaving.id
	replacement.slot = leaving.slot
	replacement.side = leaving.side
	_scale_fill(replacement)
	replacement.atb = 0
	combatants[combatants.find(leaving)] = replacement
	ready.erase(leaving)
	var ev := _emit(BattleEvent.SPAWN, replacement.id, replacement.slot, replacement.max_hp, BattleEvent.combatant_flags(replacement))
	ev[BattleEvent.KEY_DEF] = replacement.def_id
	if replacement.shield > 0:
		_emit(BattleEvent.SHIELD, replacement.id, replacement.id, replacement.shield, 0)
	_refresh_snapshot()
	return Refusal.OK


## Why `user` could not use `item` on `target` right now (OK when it could).
func item_refusal(user: Combatant, item: ConsumableDef, target: Combatant) -> Refusal:
	if item == null:
		return Refusal.NO_ITEM
	match item.aim():
		ConsumableDef.Aim.ALLY:
			if target == null or target.side != user.side or not target.is_alive():
				return Refusal.BAD_TARGET
			if item.kind == ConsumableDef.Kind.HEAL_PCT and mods != null and mods.no_healing:
				return Refusal.NO_EFFECT
			if (item.kind == ConsumableDef.Kind.HEAL_PCT and target.hp >= target.max_hp) \
					or (item.kind == ConsumableDef.Kind.CLEANSE and target.bleed_stacks <= 0):
				return Refusal.NO_EFFECT
		ConsumableDef.Aim.FALLEN_ALLY:
			if target == null or target.side != user.side or target.is_alive():
				return Refusal.BAD_TARGET
	return Refusal.OK


func _use_item(user: Combatant, item: ConsumableDef, target: Combatant) -> void:
	var ev := _emit(BattleEvent.ITEM, user.id, target.id if target != null else BattleEvent.NONE, 0, 0)
	ev[BattleEvent.KEY_DEF] = item.id
	match item.kind:
		ConsumableDef.Kind.HEAL_PCT:
			var amount := mini(target.max_hp - target.hp, IntMath.apply_pct(target.max_hp, item.pct))
			target.hp += amount
			_emit(BattleEvent.HEAL, user.id, target.id, amount, 0)
		ConsumableDef.Kind.REVIVE_PCT:
			target.hp = maxi(1, IntMath.apply_pct(target.max_hp, item.pct))
			target.atb = 0
			target.defending = false
			_alive[target.side] += 1
			_emit(BattleEvent.REVIVE, user.id, target.id, target.hp, 0)
		ConsumableDef.Kind.ATB_FILL_PCT:
			target.atb = maxi(target.atb, IntMath.apply_pct(_b.atb_max, item.pct))
		ConsumableDef.Kind.SHIELD_PCT:
			var gain := IntMath.apply_pct(target.max_hp, item.pct)
			target.shield += gain
			_emit(BattleEvent.SHIELD, user.id, target.id, gain, 0)
		ConsumableDef.Kind.CLEANSE:
			_clear_bleed(target)
			_emit(BattleEvent.BLEED, BattleEvent.NONE, target.id, 0, 0)
		ConsumableDef.Kind.DAMAGE_ALL_PCT:
			var blast := maxi(_b.min_damage, IntMath.apply_pct(HitResolver.raw_attack(user), item.pct))
			_fill_living_foes(user)
			for foe: Combatant in _sweep:
				if is_over():
					return
				_land(user.id, foe, blast, 0)
		ConsumableDef.Kind.CRIT_NEXT:
			target.crit_next = true


## Who acts next, by combatant id: the units already waiting, then the order the gauges will
## fill in from here if nothing changes them. For the turn-order strip.
func turn_order(count: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for c: Combatant in ready:
		out.append(c.id)
	var gauges := PackedInt32Array()
	var living: Array[Combatant] = []
	for c: Combatant in combatants:
		if c.is_alive() and not ready.has(c) and c.atb_fill > 0:
			living.append(c)
			gauges.append(c.atb)
	if living.is_empty():
		return out
	while out.size() < count:
		for i: int in living.size():
			gauges[i] += living[i].atb_fill
			if gauges[i] >= _b.atb_max:
				gauges[i] = 0
				out.append(living[i].id)
	return out.slice(0, count)


func _ready_unit(unit_id: int) -> Combatant:
	for c: Combatant in ready:
		if c.id == unit_id:
			return c
	return null


func _by_id(id: int) -> Combatant:
	for c: Combatant in combatants:
		if c.id == id:
			return c
	return null


func _begin_turn(c: Combatant) -> void:
	c.atb = 0
	c.defending = false


func _relic_used(c: Combatant, index: int) -> int:
	return c.relic_used_turns[index] if index < c.relic_used_turns.size() else 0


func _stamp_skill(c: Combatant, skill: SkillDef, index: int) -> void:
	if skill == c.active_skill:
		c.skill_used_turn = c.turns
		return
	if c.relic_used_turns.size() <= index:
		c.relic_used_turns.resize(index + 1)
	c.relic_used_turns[index] = c.turns


func _take_turn(c: Combatant) -> void:
	c.turns += 1
	c.defending = false
	for power: SkillDef in c.relic_powers:
		if c.turns % power.every_turns == 0:
			_use_skill(c, power)
			return
	var second := c.mastery_skill
	if second != null and c.turns % second.every_turns == 0 and (not second.heals() or _most_hurt_ally(c) != null):
		_stamp_skill(c, second, skills_of(c).find(second))
		_use_skill(c, second)
		return
	var skill := c.active_skill
	if skill != null and c.turns % skill.every_turns == 0 and (not skill.heals() or _most_hurt_ally(c) != null):
		c.skill_used_turn = c.turns
		_use_skill(c, skill)
	else:
		_basic_attack(c)


func _basic_attack(attacker: Combatant) -> void:
	var target := _pick_target(attacker)
	if target != null:
		_strike(attacker, target, IntMath.PERCENT)


func _use_skill(user: Combatant, skill: SkillDef) -> void:
	var ev := _emit(BattleEvent.SKILL, user.id, BattleEvent.NONE, 0, 0)
	ev[BattleEvent.KEY_DEF] = skill.id
	for effect: SkillEffect in skill.effects:
		if is_over():
			return
		match effect.kind:
			SkillEffect.Kind.SELF_DAMAGE_PCT:
				user.damage_pct += effect.pct
			SkillEffect.Kind.SUMMON:
				_summon(user, effect)
			SkillEffect.Kind.SHIELD:
				var gain := IntMath.apply_pct(user.max_hp, effect.pct)
				user.shield += gain
				_emit(BattleEvent.SHIELD, user.id, user.id, gain, 0)
			SkillEffect.Kind.DAMAGE_ALL:
				_fill_living_foes(user)
				for target: Combatant in _sweep:
					if is_over():
						return
					_strike(user, target, effect.pct)
			SkillEffect.Kind.MULTI_HIT:
				for _i: int in effect.hits:
					var target := _pick_target(user)
					if target == null or is_over():
						return
					_strike(user, target, effect.pct)
			SkillEffect.Kind.ATB_DRAIN:
				_fill_living_foes(user)
				for target: Combatant in _sweep:
					target.atb = maxi(0, target.atb - IntMath.apply_pct(_b.atb_max, effect.pct))
			SkillEffect.Kind.SHRED:
				_fill_living_foes(user)
				for target: Combatant in _sweep:
					target.reduction -= IntMath.apply_pct(target.reduction, effect.pct)
			SkillEffect.Kind.HEAL_LOWEST:
				var ally := _most_hurt_ally(user)
				if ally != null:
					var amount := mini(ally.max_hp - ally.hp, IntMath.apply_pct(HitResolver.raw_attack(user), effect.pct))
					ally.hp += amount
					_emit(BattleEvent.HEAL, user.id, ally.id, amount, 0)
			SkillEffect.Kind.HEAL_ALL:
				if mods == null or not mods.no_healing:
					var heal := IntMath.apply_pct(HitResolver.raw_attack(user), effect.pct)
					for ally: Combatant in combatants:
						if ally.side != user.side or not ally.is_alive() or ally.hp >= ally.max_hp:
							continue
						var gain := mini(ally.max_hp - ally.hp, heal)
						ally.hp += gain
						_emit(BattleEvent.HEAL, user.id, ally.id, gain, 0)
			SkillEffect.Kind.ATB_GAIN:
				for ally: Combatant in combatants:
					if ally.side == user.side and ally.is_alive() and ally != user:
						ally.atb = mini(_b.atb_max, ally.atb + IntMath.apply_pct(_b.atb_max, effect.pct))


## Fires queued reactive skills (a reaction can queue more; each fires once per battle).
func _resolve_reactions() -> void:
	while not _reaction_queue.is_empty() and not is_over():
		var entry: Array = _reaction_queue.pop_front()
		var user: Combatant = entry[0]
		if user.is_alive():
			_use_skill(user, entry[1])


## Queues any reaction whose HP threshold `c` has just crossed.
func _check_reactions(c: Combatant) -> void:
	if c.reactions.is_empty() or not c.is_alive():
		return
	for skill: SkillDef in c.reactions.duplicate():
		if c.hp * IntMath.PERCENT < c.max_hp * skill.hp_below_pct:
			c.reactions.erase(skill)
			_reaction_queue.append([c, skill])


## Calls enemies into free (never used) enemy slots. They count as alive at once and act
## from the next tick.
func _summon(user: Combatant, effect: SkillEffect) -> void:
	if _catalog == null or user.side != DefEnums.Side.ENEMY:
		return
	var def := _catalog.find_enemy(effect.summon)
	if def == null:
		return
	for _i: int in effect.hits:
		var slot := _used_slots.find(0)
		if slot < 0:
			return
		_used_slots[slot] = 1
		var c := CombatantFactory.from_enemy(slot, def, stage, _b, ascensions)
		if mods != null:
			c.max_hp = maxi(1, IntMath.apply_pct(c.max_hp, mods.enemy_hp_pct))
			c.hp = c.max_hp
			c.power = IntMath.apply_pct(c.power, mods.enemy_atk_pct)
		_scale_fill(c)
		_alive[c.side] += 1
		_arrivals.append(c)
		var ev := _emit(BattleEvent.SPAWN, c.id, c.slot, c.max_hp, BattleEvent.combatant_flags(c))
		ev[BattleEvent.KEY_DEF] = c.def_id


## Fills _sweep with the living combatants on the other side, in id order.
func _fill_living_foes(c: Combatant) -> void:
	_sweep.clear()
	for other: Combatant in combatants:
		if other.side != c.side and other.is_alive():
			_sweep.append(other)


## The living ally (self included) with the lowest HP share below full; ties go to the lower id.
func _most_hurt_ally(c: Combatant) -> Combatant:
	if mods != null and mods.no_healing:
		return null # Nobody can be healed: a healer attacks instead.
	if _chosen != null and _chosen.side == c.side and _chosen.is_alive() and _chosen.hp < _chosen.max_hp:
		return _chosen # The ally the player picked.
	var best: Combatant = null
	for other: Combatant in combatants:
		if other.side != c.side or not other.is_alive() or other.hp >= other.max_hp:
			continue
		if best == null or _more_hurt(other, best):
			best = other
	return best


## Whether `a` has a smaller share of its HP left than `b`. Cross-multiplied exactly while the
## products fit; past that (HP in the billions, deep in the curve) both sides drop the same low
## bits first, so nothing overflows.
func _more_hurt(a: Combatant, b: Combatant) -> bool:
	var a_hp := a.hp
	var a_max := a.max_hp
	var b_hp := b.hp
	var b_max := b.max_hp
	while a_max >= SAFE_FACTOR or b_max >= SAFE_FACTOR:
		a_hp >>= 1
		a_max >>= 1
		b_hp >>= 1
		b_max >>= 1
	return a_hp * b_max < b_hp * a_max


## The turn-gauge ceiling (atb_fill_ceiling): no fighter fills faster than a turn a tick, and
## when the fastest fills faster than the ceiling, every fill in the battle is scaled so the
## fastest fills at exactly the ceiling. Who is faster than whom does not change; a round just
## takes more ticks, so a deep fight lasts long enough to be seen.
func _set_fill_scale() -> void:
	if _b.atb_fill_ceiling <= 0:
		return
	var fastest := 0
	for c: Combatant in combatants:
		fastest = maxi(fastest, mini(c.atb_fill, _b.atb_max))
	if fastest <= _b.atb_fill_ceiling:
		return
	_fill_num = _b.atb_fill_ceiling
	_fill_den = fastest
	for c: Combatant in combatants:
		_scale_fill(c)


func _scale_fill(c: Combatant) -> void:
	if _fill_den == 1:
		return
	c.atb_fill = maxi(_b.atb_min_fill, mini(c.atb_fill, _b.atb_max) * _fill_num / _fill_den)


## One hit (or dodge) at skill_pct % of a basic attack; emits hit, dodge, and KO events. A hit
## that lands may be critical, and then sets off the attacker's triggers.
func _strike(attacker: Combatant, target: Combatant, skill_pct: int) -> void:
	var damage := HitResolver.resolve(attacker, target, _hit_rng, _b, skill_pct)
	if damage == HitResolver.DODGED:
		_emit(BattleEvent.DODGE, attacker.id, target.id, 0, 0)
		return
	var crit := _rolls_crit(attacker)
	if crit:
		damage = IntMath.apply_pct(damage, attacker.crit_damage_pct)
	_land(attacker.id, target, damage, BattleEvent.FLAG_CRIT if crit else 0)
	_fire_triggers(attacker, target, damage, crit, 0)
	if mods != null and mods.hit_bleed != null and attacker.is_alive() and not is_over():
		_apply_bleed(attacker, target, damage, mods.hit_bleed)


## Whether this hit is critical. Fighters without critical chance never draw.
func _rolls_crit(attacker: Combatant) -> bool:
	if mods != null and mods.no_crits:
		return false
	if attacker.crit_next: # A Focus Scope: certain, and no roll is drawn.
		attacker.crit_next = false
		return true
	if attacker.crit_pct <= 0:
		return false
	if _crit_rng == null:
		_crit_rng = _rng.stream(RngStreams.CRIT)
	return _crit_rng.randi_range(0, IntMath.PERCENT - 1) < attacker.crit_pct


## Damage reaches `target`: a shield soaks first, then HP. Emits absorb, hit, and KO events;
## `flags` (CRIT, CHAIN, BLEED) ride on the blows.
func _land(src_id: int, target: Combatant, damage: int, flags: int) -> void:
	if target.hit_cap_pct > 0:
		var cap := maxi(_b.min_damage, IntMath.apply_pct(target.max_hp, target.hit_cap_pct))
		if damage > cap:
			damage = cap
			flags |= BattleEvent.FLAG_CAPPED
	if target.defending:
		damage = maxi(_b.min_damage, IntMath.apply_pct(damage, _b.defend_damage_pct))
	if target.shield > 0:
		var absorbed := mini(target.shield, damage)
		target.shield -= absorbed
		damage -= absorbed
		_emit(BattleEvent.ABSORB, src_id, target.id, absorbed, flags)
		if damage <= 0:
			return
	target.hp = maxi(0, target.hp - damage)
	_emit(BattleEvent.HIT, src_id, target.id, damage, flags)
	var thrown := (flags & BattleEvent.FLAG_REFLECT) != 0
	if mods != null and not thrown and target.side == DefEnums.Side.ENEMY:
		_reflect(src_id, target, damage)
	if target.is_alive():
		_check_enrage(target)
		_check_reactions(target)
		return
	_clear_bleed(target)
	_alive[target.side] -= 1
	_emit(BattleEvent.KO, src_id, target.id, 0, BattleEvent.combatant_flags(target))
	_check_end()
	if mods != null and mods.explode_pct > 0 and target.side == DefEnums.Side.ENEMY and not is_over():
		_explode(target)


## A rift's Mirror Hide: an enemy sends a share of the hit it took back at whoever dealt it.
## The thrown blow cannot be dodged and is not reflected again.
func _reflect(src_id: int, struck: Combatant, damage: int) -> void:
	if mods.reflect_pct <= 0 or is_over():
		return
	var attacker := _by_id(src_id)
	if attacker == null or attacker.side == struck.side or not attacker.is_alive():
		return
	_land(struck.id, attacker, maxi(_b.min_damage, IntMath.apply_pct(damage, mods.reflect_pct)), BattleEvent.FLAG_REFLECT)


## A rift's Volatile Cores: a dying enemy hits every living party member for a share of its
## attack. Cannot be dodged.
func _explode(fallen: Combatant) -> void:
	var blast := maxi(_b.min_damage, IntMath.apply_pct(HitResolver.raw_attack(fallen), mods.explode_pct))
	for other: Combatant in combatants.duplicate():
		if is_over():
			return
		if other.side != fallen.side and other.is_alive():
			_land(fallen.id, other, maxi(_b.min_damage, blast - other.reduction), BattleEvent.FLAG_REFLECT)


## A rift's Last Fury: the boss, the first time it is under the mark, hits harder for the rest
## of the fight.
func _check_enrage(c: Combatant) -> void:
	if mods == null or mods.enrage_below_pct <= 0 or c.enraged or not c.is_boss:
		return
	if c.hp * IntMath.PERCENT < c.max_hp * mods.enrage_below_pct:
		c.enraged = true
		c.damage_pct += mods.enrage_damage_pct
		_emit(BattleEvent.ENRAGE, c.id, c.id, mods.enrage_damage_pct, 0)


## Runs the attacker's triggers for a hit of `damage` that landed on `target`. `depth` is how
## many triggers deep that hit already is: 0 for an attack or a skill's blow, 1 for a hit a
## trigger made, and so on. Nothing fires at trigger_depth_max, so a trigger can never feed
## itself (or another trigger) without end.
func _fire_triggers(attacker: Combatant, target: Combatant, damage: int, crit: bool, depth: int) -> void:
	if attacker.triggers.is_empty() or depth >= _b.trigger_depth_max or is_over():
		return
	trigger_depth_peak = maxi(trigger_depth_peak, depth + 1)
	for trigger: TriggerDef in attacker.triggers:
		if is_over() or not attacker.is_alive():
			return
		if trigger.when == TriggerDef.When.CRIT and not crit:
			continue
		match trigger.does:
			TriggerDef.Does.CHAIN:
				_chain(attacker, target, damage, trigger, depth + 1)
			TriggerDef.Does.BLEED:
				_apply_bleed(attacker, target, damage, trigger)


## A chain: the hit jumps to other living foes, one after another, never to one twice, at most
## trigger.count times and never more than chain_max_bounces. Each jump lands pct % of the hit;
## it cannot be dodged and is never critical. Its own hits are `depth` deep.
func _chain(attacker: Combatant, first: Combatant, damage: int, trigger: TriggerDef, depth: int) -> void:
	var jump := maxi(_b.min_damage, IntMath.apply_pct(damage, trigger.pct))
	# The chain's own list: a nested chain (depth limit above 1) keeps one of its own.
	var struck: Array[Combatant] = [first]
	for _i: int in mini(trigger.count, _b.chain_max_bounces):
		var next: Combatant = null
		for other: Combatant in combatants:
			if other.side != attacker.side and other.is_alive() and not struck.has(other):
				next = other
				break
		if next == null or is_over():
			return
		struck.append(next)
		_land(attacker.id, next, jump, BattleEvent.FLAG_CHAIN)
		_fire_triggers(attacker, next, jump, false, depth)


## Adds Bleed stacks to a living target: each deals pct % of the hit per bleed tick. The
## strongest stack sets the damage for all of them, and the time starts over.
func _apply_bleed(attacker: Combatant, target: Combatant, damage: int, trigger: TriggerDef) -> void:
	if not target.is_alive():
		return
	if target.bleed_stacks <= 0:
		_bleeding += 1
		target.bleed_clock = _b.bleed_interval_ticks
	target.bleed_stacks = mini(_b.bleed_max_stacks, target.bleed_stacks + trigger.count)
	target.bleed_damage = maxi(target.bleed_damage, maxi(_b.min_damage, IntMath.apply_pct(IntMath.apply_pct(damage, trigger.pct), IntMath.PERCENT + attacker.bleed_pct)))
	target.bleed_left = _b.bleed_duration_ticks
	target.bleed_src = attacker.id
	_emit(BattleEvent.BLEED, attacker.id, target.id, target.bleed_stacks, 0)


## Bleed's turn, at the start of a tick: every bleed_interval_ticks each bleeding fighter takes
## stacks x damage (a shield soaks it like any damage), and Bleed ends when its time runs out.
## Bleed damage is not a hit: it cannot be dodged, is never critical, and fires no trigger.
func _tick_bleeds() -> void:
	for c: Combatant in combatants:
		if is_over():
			return
		if c.bleed_stacks <= 0 or not c.is_alive():
			continue
		c.bleed_left -= 1
		c.bleed_clock -= 1
		if c.bleed_clock <= 0:
			c.bleed_clock = _b.bleed_interval_ticks
			var bled := c.bleed_stacks * c.bleed_damage
			if mods != null:
				bled = maxi(_b.min_damage, IntMath.apply_pct(bled, mods.bleed_pct))
			_land(c.bleed_src, c, bled, BattleEvent.FLAG_BLEED)
		if c.is_alive() and c.bleed_left <= 0:
			_clear_bleed(c)
			_emit(BattleEvent.BLEED, BattleEvent.NONE, c.id, 0, 0)
	_resolve_reactions()


func _clear_bleed(c: Combatant) -> void:
	if c.bleed_stacks <= 0:
		return
	c.bleed_stacks = 0
	c.bleed_damage = 0
	c.bleed_left = 0
	c.bleed_clock = 0
	_bleeding -= 1


func _pick_target(attacker: Combatant) -> Combatant:
	if _chosen != null and _chosen.side != attacker.side and _chosen.is_alive():
		return _chosen # The enemy the player picked; no roll is drawn.
	var want := DefEnums.Side.ENEMY if attacker.side == DefEnums.Side.PARTY else DefEnums.Side.PARTY
	_targets.clear()
	for c: Combatant in combatants:
		if c.side == want and c.is_alive():
			_targets.append(c)
	if _targets.is_empty():
		return null
	return _targets[_target_rng.randi_range(0, _targets.size() - 1)]


func _check_end() -> void:
	if is_over():
		return
	if _alive[DefEnums.Side.PARTY] == 0:
		_finish(Outcome.WIPE)
	elif _alive[DefEnums.Side.ENEMY] == 0:
		_finish(Outcome.VICTORY)


func _finish(result: Outcome) -> void:
	outcome = result
	var kind := BattleEvent.VICTORY if result == Outcome.VICTORY else BattleEvent.WIPE
	if result == Outcome.FLED:
		kind = BattleEvent.FLED
	_emit(kind, BattleEvent.NONE, BattleEvent.NONE, stage, _boss_flag())
	_refresh_snapshot()


func _refresh_snapshot() -> void:
	for c: Combatant in combatants:
		atb_snapshot[c.id] = c.atb if c.is_alive() else 0


func _boss_flag() -> int:
	if is_mythic:
		return BattleEvent.FLAG_BOSS | BattleEvent.FLAG_SUPER | BattleEvent.FLAG_MYTHIC
	if is_super:
		return BattleEvent.FLAG_BOSS | BattleEvent.FLAG_SUPER
	return BattleEvent.FLAG_BOSS if is_boss else 0


func _emit(kind: StringName, src: int, dst: int, value: int, flags: int) -> Dictionary:
	var ev := BattleEvent.make(kind, tick, src, dst, value, flags)
	events.append(ev)
	return ev
