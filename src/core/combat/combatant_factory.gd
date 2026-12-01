class_name CombatantFactory
extends RefCounted
## Builds battle Combatants from roster Units and from EnemyDefs at a stage.


## Fighters a squad may have past party_size (the Constellation's Fifth Seat).
const EXTRA_PARTY_SLOTS: int = 1


## The battle id of the fighter in party slot `slot`: the slot itself, except past party_size,
## where it comes after the enemy block, so no enemy id ever moves.
static func party_id(slot: int, b: BalanceConfig) -> int:
	return slot if slot < b.party_size else b.enemy_count_max + slot


## The party slot behind a battle id, or -1 for an enemy's.
static func party_slot(id: int, b: BalanceConfig) -> int:
	if id >= 0 and id < b.party_size:
		return id
	return id - b.enemy_count_max if id >= b.party_size + b.enemy_count_max else -1


## Level scores plus gear bonuses, then the ascension bonus on every stat, then permanent
## upgrade bonuses on max HP and damage.
static func from_unit(slot: int, unit: Unit, def: UnitDef, ascensions: int, b: BalanceConfig,
		hp_bonus_pct: int = 0, damage_bonus_pct: int = 0, catalog: Catalog = null, doctrine: DoctrineDef = null,
		stars: Array[StarNodeDef] = []) -> Combatant:
	var gear := GearMath.totals(unit, b, catalog)
	Doctrines.add_to(gear, doctrine) # The save's permanent choice reaches every active unit.
	Constellation.add_to(gear, stars) # And so do its stars.
	var bonus_pct := AscensionRules.stat_pct(ascensions, b)
	var scores := Progression.abilities_at_level(def.abilities, unit.level, b)
	for ability: AbilityBlock.Ability in AbilityBlock.ALL:
		var score: int = scores.get_score(ability) + gear.abilities.get_score(ability)
		scores.set_score(ability, IntMath.apply_pct(score, bonus_pct))
	var c := Combatant.new()
	c.id = party_id(slot, b)
	c.side = DefEnums.Side.PARTY
	c.slot = slot
	c.def_id = def.id
	c.level = unit.level
	c.max_hp = Stats.max_hp(scores.strength, b) + IntMath.apply_pct(gear.hp, bonus_pct)
	c.max_hp = IntMath.apply_pct(c.max_hp, IntMath.PERCENT + hp_bonus_pct + gear.hp_pct + _passive_pct(def.skills, SkillEffect.Kind.MAX_HP_PCT))
	c.power = IntMath.apply_pct(def.base_power, bonus_pct)
	c.gear_power = IntMath.apply_pct(gear.power, bonus_pct)
	c.damage_pct += gear.damage_pct + damage_bonus_pct
	_apply_scores(c, scores, def.channel, b)
	_apply_skills(c, def.skills, b, false)
	_apply_artifacts(c, gear, b)
	_apply_late_passives(c, def.skills, b)
	return c


## What artifact effects add once the scores and skills are in: turn speed, dodge, a shield
## that is up when the battle starts, a head start on the turn gauge, critical chance and
## damage, and triggers.
static func _apply_artifacts(c: Combatant, gear: GearMath.Totals, b: BalanceConfig) -> void:
	c.crit_pct = clampi(gear.crit_pct, 0, IntMath.PERCENT)
	c.crit_damage_pct = b.crit_damage_pct + gear.crit_damage_pct
	c.triggers = gear.triggers
	c.bleed_pct = gear.bleed_pct
	if gear.speed_pct != 0:
		c.atb_fill = maxi(b.atb_min_fill, IntMath.apply_pct(c.atb_fill, IntMath.PERCENT + gear.speed_pct))
	c.dodge_pct += gear.dodge
	if gear.start_shield_pct > 0:
		c.shield += IntMath.apply_pct(c.max_hp, gear.start_shield_pct)
	if gear.start_atb_pct > 0:
		c.atb = mini(b.atb_max, c.atb + IntMath.apply_pct(b.atb_max, gear.start_atb_pct))


## Passives that do not depend on gear (damage, ATB head start), the cadence active, and
## reactive skills. Enemies also take their MAX_HP_PCT passives here.
static func _apply_skills(c: Combatant, skills: Array[SkillDef], b: BalanceConfig, include_hp: bool) -> void:
	if include_hp:
		c.max_hp = IntMath.apply_pct(c.max_hp, IntMath.PERCENT + _passive_pct(skills, SkillEffect.Kind.MAX_HP_PCT))
	c.damage_pct += _passive_pct(skills, SkillEffect.Kind.DAMAGE_PCT)
	c.hp = c.max_hp
	c.atb = IntMath.apply_pct(b.atb_max, mini(IntMath.PERCENT, _passive_pct(skills, SkillEffect.Kind.ATB_START_PCT)))
	for skill: SkillDef in skills:
		if skill.is_active() and c.active_skill == null:
			c.active_skill = skill
		elif skill.is_reactive():
			c.reactions.append(skill)


## Passives that build on the finished fighter: critical chance, turn speed, and a shield that
## is up when the battle starts (a share of the final max HP).
static func _apply_late_passives(c: Combatant, skills: Array[SkillDef], b: BalanceConfig) -> void:
	var crit := _passive_pct(skills, SkillEffect.Kind.CRIT_PCT)
	if crit != 0:
		c.crit_pct = clampi(c.crit_pct + crit, 0, IntMath.PERCENT)
		c.crit_damage_pct = maxi(c.crit_damage_pct, b.crit_damage_pct)
	var speed := _passive_pct(skills, SkillEffect.Kind.SPEED_PCT)
	if speed != 0:
		c.atb_fill = maxi(b.atb_min_fill, IntMath.apply_pct(c.atb_fill, IntMath.PERCENT + speed))
	var shield := _passive_pct(skills, SkillEffect.Kind.START_SHIELD_PCT)
	if shield > 0:
		c.shield += IntMath.apply_pct(c.max_hp, shield)


## Adds one more passive to a fighter that is already built (an awakened unit's): every
## passive kind, each as it would have counted had the unit been built with it, except that
## its max HP share multiplies what is there.
static func add_passive(c: Combatant, skill: SkillDef, b: BalanceConfig) -> void:
	if skill == null or skill.kind != DefEnums.SkillKind.PASSIVE:
		return
	var one: Array[SkillDef] = [skill]
	var hp := _passive_pct(one, SkillEffect.Kind.MAX_HP_PCT)
	if hp != 0:
		c.max_hp = IntMath.apply_pct(c.max_hp, IntMath.PERCENT + hp)
		c.hp = c.max_hp
	c.damage_pct += _passive_pct(one, SkillEffect.Kind.DAMAGE_PCT)
	var head_start := _passive_pct(one, SkillEffect.Kind.ATB_START_PCT)
	if head_start > 0:
		c.atb = mini(b.atb_max, c.atb + IntMath.apply_pct(b.atb_max, head_start))
	_apply_late_passives(c, one, b)


## `max_hp` raised by a skill list's max HP passives, as an enemy's is when it is built.
static func with_hp_passives(max_hp: int, skills: Array[SkillDef]) -> int:
	return IntMath.apply_pct(max_hp, IntMath.PERCENT + _passive_pct(skills, SkillEffect.Kind.MAX_HP_PCT))


## Sum of a passive effect's percent over a skill list's passives.
static func _passive_pct(skills: Array[SkillDef], kind: SkillEffect.Kind) -> int:
	var total: int = 0
	for skill: SkillDef in skills:
		if skill.kind != DefEnums.SkillKind.PASSIVE:
			continue
		for effect: SkillEffect in skill.effects:
			if effect.kind == kind:
				total += effect.pct
	return total


## `ascensions` is the run's count: Rift Pressure (EnemyScaling) raises HP and attack with it.
static func from_enemy(slot: int, def: EnemyDef, stage: int, b: BalanceConfig, ascensions: int = 0) -> Combatant:
	var c := Combatant.new()
	c.id = b.party_size + slot
	c.side = DefEnums.Side.ENEMY
	c.slot = slot
	c.def_id = def.id
	c.is_boss = def.is_boss
	c.is_super = def.is_super
	c.level = stage
	c.max_hp = EnemyScaling.hp(stage, def, b, ascensions)
	c.power = EnemyScaling.attack(stage, def, b, ascensions)
	if def.is_super:
		c.hit_cap_pct = b.super_hit_cap_pct
	elif def.is_boss:
		c.hit_cap_pct = b.boss_hit_cap_pct
	_apply_scores(c, Progression.grown(def.abilities, b.enemy_growth_per_stage, stage, b), def.channel, b)
	c.reduction += EnemyScaling.defense(stage, def, b)
	_apply_skills(c, def.skills, b, true)
	_apply_late_passives(c, def.skills, b)
	return c


static func _apply_scores(c: Combatant, scores: AbilityBlock, channel: DefEnums.Channel, b: BalanceConfig) -> void:
	c.channel_mod = Stats.modifier(scores.get_score(Stats.channel_ability(channel)), b)
	c.reduction = Stats.reduction(scores.resilience, b)
	c.dodge_pct = Stats.dodge_pct(scores.agility, b)
	c.atb_fill = Stats.atb_fill(Stats.zeal_pct(scores.zeal, b), b)
