class_name Catalog
extends Resource
## Index of every definition, so loading never depends on directory listing in exports.

@export var units: Array[UnitDef] = []
@export var enemies: Array[EnemyDef] = []
@export var basic_attack: SkillDef
@export var skills: Array[SkillDef] = [] ## Every unit skill (passives and actives).
@export var enemy_skills: Array[SkillDef] = [] ## Skills used only by enemies and bosses.
@export var gear: Array[GearDef] = []
@export var rarities: Array[RarityDef] = [] ## Ordered by tier, common first.
@export var environments: Array[EnvironmentDef] = []
@export var upgrades: Array[UpgradeDef] = [] ## Permanent upgrade tracks, in menu order.
@export var perks: Array[RiftPerkDef] = [] ## Rift Perks bought with shards, in menu order.
@export var mythic_roster: MythicRoster ## The two mythic bosses, their relics and powers (MythicRules).
@export var achievements: Array[AchievementDef] = [] ## Local achievements (Achievements), in the order the Records screen lists them.
@export var rift_modifiers: Array[RiftModifierDef] = [] ## What a Rift Incursion can be fought under (RiftRules).
@export var rift_track: RiftTrackDef ## The Void Core reward track.
@export var constellation: ConstellationDef ## The stars Star Fragments buy (Constellation).
@export var consumables: Array[ConsumableDef] = [] ## Supplies (Supplies), in the order the Supplies panel lists them.
@export var lore: Array[LoreDef] = [] ## The lore log's entries (LoreRules), in reading order.
@export var expeditions: Array[ExpeditionDef] = [] ## Where reserve units can be sent (ExpeditionRules), in screen order.
@export var doctrines: Array[DoctrineDef] = [] ## The permanent choice (Doctrines); one may be chosen per save.
@export var artifact_effects: Array[ArtifactEffectDef] = [] ## What an artifact can roll (Artifacts); the first is the legacy effect.
@export var ascension_lore: PackedStringArray = PackedStringArray() ## Line n-1 shows before ascension n; the last repeats.


func rarity(tier: int) -> RarityDef:
	for def: RarityDef in rarities:
		if def.tier == tier:
			return def
	return rarities[0]


func common_tier() -> int:
	return rarities[0].tier


func find_gear(id: StringName) -> GearDef:
	for def: GearDef in gear:
		if def.id == id:
			return def
	return MythicRules.find_relic(self, id)


func find_achievement(id: StringName) -> AchievementDef:
	for def: AchievementDef in achievements:
		if def.id == id:
			return def
	return null


func find_rift_modifier(id: StringName) -> RiftModifierDef:
	for def: RiftModifierDef in rift_modifiers:
		if def.id == id:
			return def
	return null


func find_lore(id: StringName) -> LoreDef:
	for def: LoreDef in lore:
		if def.id == id:
			return def
	return null


func find_expedition(id: StringName) -> ExpeditionDef:
	for def: ExpeditionDef in expeditions:
		if def.id == id:
			return def
	return null


func find_environment(id: StringName) -> EnvironmentDef:
	for def: EnvironmentDef in environments:
		if def.id == id:
			return def
	return null


func find_consumable(id: StringName) -> ConsumableDef:
	for def: ConsumableDef in consumables:
		if def.id == id:
			return def
	return null


func find_doctrine(id: StringName) -> DoctrineDef:
	for def: DoctrineDef in doctrines:
		if def.id == id:
			return def
	return null


func find_artifact_effect(id: StringName) -> ArtifactEffectDef:
	for def: ArtifactEffectDef in artifact_effects:
		if def.id == id:
			return def
	return null


func find_unit(id: StringName) -> UnitDef:
	for def: UnitDef in units:
		if def.id == id:
			return def
	return null


func find_skill(id: StringName) -> SkillDef:
	for def: SkillDef in skills + enemy_skills:
		if def.id == id:
			return def
	if mythic_roster != null:
		for mythic: MythicDef in mythic_roster.mythics:
			for skill: SkillDef in mythic.enemy.skills:
				if skill.id == id:
					return skill
			for relic: RelicDef in mythic.relics:
				if relic.power != null and relic.power.id == id:
					return relic.power
	return null


func find_perk(id: StringName) -> RiftPerkDef:
	for def: RiftPerkDef in perks:
		if def.id == id:
			return def
	return null


func find_upgrade(id: StringName) -> UpgradeDef:
	for def: UpgradeDef in upgrades:
		if def.id == id:
			return def
	return null


func find_enemy(id: StringName) -> EnemyDef:
	for def: EnemyDef in enemies:
		if def.id == id:
			return def
	var mythic := MythicRules.roster_find(self, id)
	return mythic.enemy if mythic != null else null


func regular_enemies() -> Array[EnemyDef]:
	return _enemies_where_boss(false)


## Regular enemies that can spawn at `stage` (min_stage reached), in catalog order.
func regular_enemies_at(stage: int) -> Array[EnemyDef]:
	var out: Array[EnemyDef] = []
	for def: EnemyDef in regular_enemies():
		if def.min_stage <= stage:
			out.append(def)
	return out


func boss_enemies() -> Array[EnemyDef]:
	return _enemies_where_boss(true)


## The super bosses (is_super), in catalog order; boss_enemies() leaves them out.
func super_boss_enemies() -> Array[EnemyDef]:
	var out: Array[EnemyDef] = []
	for def: EnemyDef in enemies:
		if def.is_super:
			out.append(def)
	return out


func _enemies_where_boss(boss: bool) -> Array[EnemyDef]:
	var out: Array[EnemyDef] = []
	for def: EnemyDef in enemies:
		if def.is_boss == boss and not def.is_super:
			out.append(def)
	return out


## Returns a list of problems; empty means the catalog is usable.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if units.is_empty():
		problems.append("no units")
	if regular_enemies().is_empty():
		problems.append("no regular enemies")
	elif regular_enemies_at(1).is_empty():
		problems.append("no regular enemy spawns at stage 1")
	if boss_enemies().is_empty():
		problems.append("no boss enemies")
	if gear.is_empty():
		problems.append("no gear")
	if rarities.is_empty():
		problems.append("no rarities")
	for def: RarityDef in rarities:
		if def.sell_pct <= 0:
			problems.append("rarity %s needs sell_pct > 0" % def.id)
	for i: int in range(1, rarities.size()):
		if rarities[i].tier <= rarities[i - 1].tier:
			problems.append("rarities must be ordered by tier")
	for def: UnitDef in units:
		if def.abilities == null:
			problems.append("unit %s has no abilities" % def.id)
		for skill: SkillDef in def.skills:
			if skill.channel != def.channel:
				problems.append("unit %s has skill %s from another channel" % [def.id, skill.id])
		if def.mastery_skill == null or not def.mastery_skill.is_active() or def.mastery_skill.channel != def.channel:
			problems.append("unit %s needs a mastery skill: an active on a cadence, from its own channel" % def.id)
		elif not skills.has(def.mastery_skill):
			problems.append("unit %s's mastery skill is not in the catalog's skills" % def.id)
		if def.awakened_passive == null or def.awakened_passive.kind != DefEnums.SkillKind.PASSIVE:
			problems.append("unit %s needs an awakened passive" % def.id)
	for skill: SkillDef in skills + enemy_skills:
		for effect: SkillEffect in skill.effects:
			if effect.is_active_effect() != (skill.kind == DefEnums.SkillKind.ACTIVE):
				problems.append("skill %s mixes active and passive effects" % skill.id)
			if effect.kind == SkillEffect.Kind.SUMMON and find_enemy(effect.summon) == null:
				problems.append("skill %s summons unknown enemy %s" % [skill.id, effect.summon])
		if skill.kind == DefEnums.SkillKind.ACTIVE and skill.every_turns <= 0 and skill.hp_below_pct <= 0:
			problems.append("active skill %s needs every_turns or hp_below_pct" % skill.id)
	for def: RiftPerkDef in perks:
		if def.per_level <= 0 or def.cost_base <= 0 or def.cost_growth_pct <= 0:
			problems.append("perk %s needs a positive effect and cost" % def.id)
	for def: UpgradeDef in upgrades:
		if def.pct_per_level <= 0 or def.cost_base <= 0 or def.cost_growth_pct <= 0:
			problems.append("upgrade %s needs a positive pct and cost" % def.id)
		var last_intro: int = 0
		for intro: int in def.intro_costs:
			if intro <= last_intro or intro > def.cost_base:
				problems.append("upgrade %s: intro_costs must rise and stay at or under cost_base" % def.id)
				break
			last_intro = intro
	for def: EnemyDef in enemies:
		if def.abilities == null:
			problems.append("enemy %s has no abilities" % def.id)
	if artifact_effects.is_empty() or artifact_effects[0].id != Artifacts.LEGACY:
		problems.append("artifact_effects must start with the legacy effect (%s)" % Artifacts.LEGACY)
	var effect_ids := {}
	for def: ArtifactEffectDef in artifact_effects:
		if def.id == &"" or effect_ids.has(def.id) or def.display_name.is_empty() or def.amount <= 0 or def.weight < 0:
			problems.append("artifact effect %s needs a unique id, a name, an amount > 0 and a weight >= 0" % def.id)
		effect_ids[def.id] = true
		if def.crit_pct < 0 or def.crit_pct > IntMath.PERCENT:
			problems.append("artifact effect %s: crit_pct must be 0..100" % def.id)
		if (def.kind == ArtifactEffectDef.Kind.TRIGGER) != (def.trigger != null):
			problems.append("artifact effect %s: a TRIGGER effect needs a trigger, and only it has one" % def.id)
		if def.trigger != null and not def.trigger.is_valid():
			problems.append("artifact effect %s: its trigger needs pct > 0 and count >= 1" % def.id)
	var achievement_ids := {}
	for def: AchievementDef in achievements:
		if def.id == &"" or achievement_ids.has(def.id) or def.title.is_empty() or def.description.is_empty() or def.amount < 1:
			problems.append("achievement %s needs a unique id, a title, a description, and an amount >= 1" % def.id)
		achievement_ids[def.id] = true
	var modifier_ids := {}
	for def: RiftModifierDef in rift_modifiers:
		if def == null or not def.is_valid() or modifier_ids.has(def.id):
			problems.append("rift modifier %s needs a unique id, a name, and a rule" % (def.id if def != null else &""))
		if def != null:
			modifier_ids[def.id] = true
	if rift_track != null:
		var last_cores := 0
		for step: RiftTrackStep in rift_track.steps:
			if step == null or step.cores <= last_cores or step.amount < 1 \
					or (step.kind == RiftTrackStep.Kind.SUPPLIES and find_consumable(step.id) == null):
				problems.append("the rift track needs rising thresholds, amounts >= 1, and real supplies")
				break
			last_cores = step.cores
	if constellation != null:
		problems.append_array(constellation.problems())
	var lore_ids := {}
	for def: LoreDef in lore:
		if def == null or def.id == &"" or lore_ids.has(def.id) or def.title.is_empty() or def.text.is_empty():
			problems.append("lore entry %s needs a unique id, a title and its text" % (def.id if def != null else &""))
			continue
		lore_ids[def.id] = true
		if def.trigger == LoreDef.Trigger.MYTHIC:
			if mythic_roster == null or MythicRules.roster_find(self, def.key) == null:
				problems.append("lore entry %s names unknown mythic %s" % [def.id, def.key])
		elif def.amount < 1:
			problems.append("lore entry %s needs an amount" % def.id)
	var expedition_ids := {}
	for def: ExpeditionDef in expeditions:
		if def == null or not def.is_valid() or expedition_ids.has(def.id):
			problems.append("expedition %s needs a unique id, a name, minutes, a chance, and three material amounts" % (def.id if def != null else &""))
			continue
		expedition_ids[def.id] = true
		if find_environment(def.environment) == null:
			problems.append("expedition %s is set in unknown environment %s" % [def.id, def.environment])
	var consumable_ids := {}
	for def: ConsumableDef in consumables:
		if def == null or not def.is_valid() or consumable_ids.has(def.id):
			problems.append("consumable %s needs a unique id, a name, a cap, and its percent" % (def.id if def != null else &""))
		elif find_gear(def.id) != null or find_skill(def.id) != null:
			problems.append("consumable %s shares its id with a gear base or a skill" % def.id)
		if def != null:
			consumable_ids[def.id] = true
	var doctrine_ids := {}
	for def: DoctrineDef in doctrines:
		if def.id == &"" or doctrine_ids.has(def.id) or def.display_name.is_empty() or def.effects.is_empty():
			problems.append("doctrine %s needs a unique id, a name, and at least one effect" % def.id)
		doctrine_ids[def.id] = true
		for effect: ArtifactEffectDef in def.effects:
			if effect == null or effect.amount <= 0 or (effect.kind == ArtifactEffectDef.Kind.TRIGGER) != (effect.trigger != null) \
					or (effect.trigger != null and not effect.trigger.is_valid()):
				problems.append("doctrine %s has an effect with no amount or a bad trigger" % def.id)
			elif effect.kind == ArtifactEffectDef.Kind.GOLD_PCT or effect.kind == ArtifactEffectDef.Kind.XP_PCT:
				problems.append("doctrine %s: doctrine effects are battle effects (gold and XP stay with artifacts)" % def.id)
	return problems
