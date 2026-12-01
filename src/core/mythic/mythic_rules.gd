class_name MythicRules
extends RefCounted
## Mythic bosses (MythicDef, a handful, ever). From roster.min_ascensions ascensions, every
## ordinary (non-boss) battle has an odds_per_mille in 1000 chance to be broken into by one of
## them. The roll comes from its own generator, seeded by the run seed and how many battles
## the save has fought, so it needs no save data, moves no other roll, and a reload or a
## party change meets the same answer.
##
## Every relic the player owns makes all of them tougher still (roster vengeance_*_pct, up to
## vengeance_relics_max relics).
## A mythic stands alone and is sized against the party it meets (empower), before their relics
## (so relics are an edge against it, not a reason for it to grow). Turns, not ticks, are the
## measure, so the fight feels the same at level 20 and level 500: its HP lasts fight_turns
## turns of every member's basic attack against its armor (armor_pct of their average raw
## attack); it takes speed_pct turns for every 100 of an average member's; a hit takes
## hit_hp_pct of an average member's HP through their armor. Nobody gets more than one turn
## a tick, so speed it cannot use is added to its damage instead. Its EnemyDef is a super
## boss, so it brings the super presence, theme, rewards (gold, XP, drops) and the long
## defeat with it.
##
## A kill drops a relic (RelicDef) of that mythic the player does not own yet and pays Rift
## Shards. Relics are permanent: ascension keeps them wherever they are, nothing sells or
## discards them, and they re-level to the deepest stage ever reached (relevel).
##
## Awakening (ARCHITECTURE.md section 21, change 81). A relic has roster.max_tier() tiers, each
## bought once with Void Cores and Mythic Echoes (awaken). A tier adds awaken_stat_pct % of the
## relic's own bonuses, and its wearer wields the mythic's power at the highest tier among the
## pieces of that mythic they wear (MythicDef.powers). An Echo comes from killing a mythic that
## was killed before, in active play only (Game calls grant_echoes for live events; time away
## never does). Kills and the fastest kill are written down for the Mythic Codex (note_kill).

enum Awaken { OK, UNKNOWN, NOT_OWNED, MAXED, NOT_ENOUGH }

## Dev arg --mythic=<id>: the next ordinary battle meets this mythic. Never saved.
static var forced: StringName = &""


## Which mythic breaks into the battle that is starting, or null.
static func roll(state: GameState, catalog: Catalog, b: BalanceConfig) -> MythicDef:
	var roster := catalog.mythic_roster
	if roster == null or roster.mythics.is_empty():
		return null
	if StageState.is_boss_stage(state.stage.stage, b):
		return null
	if forced != &"":
		var wanted := roster_find(catalog, forced)
		forced = &""
		if wanted != null:
			return wanted
	if state.lifetime_ascensions() < roster.min_ascensions:
		return null
	var rng := _battle_rng(state)
	if rng.randi_range(0, 999) >= roster.odds_per_mille:
		return null
	return roster.mythics[rng.randi_range(0, roster.mythics.size() - 1)]


## The mythic with this id (or whose enemy has it), or null.
static func roster_find(catalog: Catalog, id: StringName) -> MythicDef:
	if catalog.mythic_roster == null:
		return null
	for mythic: MythicDef in catalog.mythic_roster.mythics:
		if mythic.id == id or mythic.enemy.id == id:
			return mythic
	return null


## The relic def with this gear id, or null.
static func find_relic(catalog: Catalog, id: StringName) -> RelicDef:
	if catalog.mythic_roster == null:
		return null
	for mythic: MythicDef in catalog.mythic_roster.mythics:
		var relic := mythic.find_relic(id)
		if relic != null:
			return relic
	return null


## The battle's one enemy: the mythic, built at `stage` and sized against `party` (call before
## apply_relics).
## `relics` (the player's owned relic count) and `tiers` (their awakening tiers, summed) add the
## roster's vengeance on top, and every squad member with a second skill its mastery_skill_hp_pct.
static func spawn(mythic: MythicDef, party: Array[Combatant], stage: int, b: BalanceConfig, relics: int = 0,
		roster: MythicRoster = null, tiers: int = 0) -> Combatant:
	var c := CombatantFactory.from_enemy(0, mythic.enemy, stage, b)
	c.is_mythic = true
	# A mythic is sized against the party, not the stage: its HP floor is the stage formula as
	# it was before the curve, and Rift Pressure never reaches it.
	c.max_hp = CombatantFactory.with_hp_passives(EnemyScaling.linear_hp_of(stage, mythic.enemy, b), mythic.enemy.skills)
	c.hit_cap_pct = b.mythic_hit_cap_pct
	empower(c, mythic, party, b)
	if roster == null:
		return c
	var hp_pct: int = 0
	var damage_pct: int = 0
	if relics > 0:
		if roster.vengeance_relics_max > 0:
			relics = mini(relics, roster.vengeance_relics_max)
		hp_pct += roster.vengeance_hp_pct * relics + roster.vengeance_tier_hp_pct * tiers
		damage_pct += roster.vengeance_damage_pct * relics + roster.vengeance_tier_damage_pct * tiers
	# empower() counted what each second skill deals; its shields, heals, drains and armor
	# breaks are answered here.
	for p: Combatant in party:
		if p.mastery_skill != null:
			hp_pct += roster.mastery_skill_hp_pct
	if hp_pct != 0:
		c.max_hp = IntMath.apply_pct(c.max_hp, IntMath.PERCENT + hp_pct)
		c.hp = c.max_hp
	if damage_pct != 0:
		c.power = IntMath.apply_pct(c.power, IntMath.PERCENT + damage_pct)
	return c


## What one use of `skill` deals to a lone foe, as a percent of a basic attack: its hits and
## sweeps added up (0 for a skill that only shields, heals, drains or breaks armor).
static func skill_damage_pct(skill: SkillDef) -> int:
	var total: int = 0
	for effect: SkillEffect in skill.effects:
		if effect.kind == SkillEffect.Kind.DAMAGE_ALL:
			total += effect.pct
		elif effect.kind == SkillEffect.Kind.MULTI_HIT:
			total += effect.pct * effect.hits
	return total


## Sizes a mythic against the party it meets (see the class notes). Integer math only.
static func empower(c: Combatant, mythic: MythicDef, party: Array[Combatant], b: BalanceConfig) -> void:
	if party.is_empty():
		return
	var n := party.size()
	var raw_sum: int = 0
	var hp_sum: int = 0
	var red_sum: int = 0
	var fill_sum: int = 0
	for p: Combatant in party:
		raw_sum += HitResolver.raw_attack(p)
		hp_sum += p.max_hp
		red_sum += p.reduction
		fill_sum += mini(p.atb_fill, b.atb_max)
	c.reduction = IntMath.apply_pct(raw_sum / n, mythic.armor_pct)
	# One basic attack from every member, through its armor; a second skill (MasteryRules)
	# counts for what it deals beyond the basic attack it replaces, spread over its cadence.
	var per_round: int = 0
	for p: Combatant in party:
		var hit := maxi(b.min_damage, HitResolver.raw_attack(p) - c.reduction)
		per_round += hit
		if p.mastery_skill != null:
			per_round += hit * (skill_damage_pct(p.mastery_skill) - IntMath.PERCENT) / (IntMath.PERCENT * p.mastery_skill.every_turns)
	c.max_hp = maxi(c.max_hp, per_round * mythic.fight_turns)
	c.hp = c.max_hp
	c.shield = 0
	var wanted_fill := maxi(1, IntMath.apply_pct(fill_sum / n, mythic.speed_pct))
	c.atb_fill = mini(wanted_fill, b.atb_max)
	var overflow_pct := wanted_fill * IntMath.PERCENT / c.atb_fill
	var per_hit := IntMath.apply_pct(IntMath.apply_pct(hp_sum / n, mythic.hit_hp_pct), overflow_pct) + red_sum / n
	c.power = maxi(1, per_hit - c.channel_mod - c.gear_power)
	c.damage_pct = IntMath.PERCENT
	c.dodge_pct = mythic.dodge_pct


## The relic a kill of `mythic` drops (built at the deepest stage reached), or null when the
## player already owns all of its relics.
static func drop(state: GameState, mythic: MythicDef, catalog: Catalog, b: BalanceConfig) -> GearItem:
	var missing: Array[RelicDef] = []
	for relic: RelicDef in mythic.relics:
		if not owns(state, relic.id):
			missing.append(relic)
	if missing.is_empty():
		return null
	var rng := _battle_rng(state)
	rng.randi() # Past the encounter roll's draws.
	var relic := missing[rng.randi_range(0, missing.size() - 1)]
	var item := make_relic(relic, maxi(state.best_stage, state.stage.stage), state.next_item_uid, catalog, b)
	state.next_item_uid += 1
	return item


## A relic piece at item level `level`: a glowing piece of its base, main stat x main_bonus_pct
## and every bonus stat x affix_bonus_pct. Its bonus stats are picked by its uid, so
## re-levelling keeps the same ones.
static func make_relic(relic: RelicDef, level: int, uid: int, catalog: Catalog, b: BalanceConfig) -> GearItem:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("relic:%s:%d" % [relic.id, uid]).hash()
	var item := LootRoller.make_item(relic, catalog.rarities[catalog.rarities.size() - 1], maxi(1, level), uid, rng, b)
	item.main_value = IntMath.apply_pct(item.main_value, relic.main_bonus_pct)
	for i: int in item.affix_values.size():
		item.affix_values[i] = IntMath.apply_pct(item.affix_values[i], relic.affix_bonus_pct)
	item.special = true
	item.relic = true
	return item


## Every relic piece the player has, worn or in the bag.
static func owned_relics(state: GameState) -> Array[GearItem]:
	var out: Array[GearItem] = []
	for unit: Unit in state.roster:
		for item: GearItem in unit.gear:
			if item != null and item.relic:
				out.append(item)
	for item: GearItem in state.inventory.items:
		if item.relic:
			out.append(item)
	return out


static func owns(state: GameState, relic_id: StringName) -> bool:
	for item: GearItem in owned_relics(state):
		if item.def_id == relic_id:
			return true
	return false


## Raises every relic below the deepest stage ever reached to it. Returns how many changed.
static func relevel(state: GameState, catalog: Catalog, b: BalanceConfig) -> int:
	var changed: int = 0
	for item: GearItem in owned_relics(state):
		if item.item_level >= state.best_stage:
			continue
		var relic := find_relic(catalog, item.def_id)
		if relic == null:
			continue
		var fresh := make_relic(relic, state.best_stage, item.uid, catalog, b)
		item.item_level = fresh.item_level
		item.main_value = fresh.main_value
		item.affix_abilities = fresh.affix_abilities
		item.affix_values = fresh.affix_values
		changed += 1
	return changed


## Adds the bonuses and powers a unit's worn relics give to its battle combatant. 	iers is
## GameState.relic_tiers: an awakened relic gives more, and the power comes at the highest tier
## among the worn pieces of its mythic.
static func apply_relics(c: Combatant, unit: Unit, catalog: Catalog, tiers: Dictionary = {}) -> void:
	var roster := catalog.mythic_roster
	var power_tiers: Dictionary[StringName, int] = {} # MythicDef id -> the best tier worn.
	var hp_pct: int = 0
	var damage_pct: int = 0
	var speed_pct: int = 0
	for item: GearItem in unit.gear:
		if item == null or not item.relic:
			continue
		var relic := find_relic(catalog, item.def_id)
		if relic == null:
			continue
		var tier := clampi(int(tiers.get(item.def_id, 0)), 0, roster.max_tier())
		var scale := IntMath.PERCENT + roster.awaken_stat_pct * tier
		hp_pct += IntMath.apply_pct(relic.hp_pct, scale)
		damage_pct += IntMath.apply_pct(relic.damage_pct, scale)
		speed_pct += IntMath.apply_pct(relic.speed_pct, scale)
		c.dodge_pct += relic.dodge_pct
		if relic.power != null:
			power_tiers[relic.mythic_id] = maxi(tier, int(power_tiers.get(relic.mythic_id, 0)))
	for mythic_id: StringName in power_tiers:
		var mythic := roster_find(catalog, mythic_id)
		var power := mythic.power_at(power_tiers[mythic_id]) if mythic != null else null
		if power != null and not c.relic_powers.has(power):
			c.relic_powers.append(power)
	if hp_pct != 0:
		c.max_hp = IntMath.apply_pct(c.max_hp, IntMath.PERCENT + hp_pct)
		c.hp = c.max_hp
	c.damage_pct += damage_pct
	c.atb_fill = IntMath.apply_pct(c.atb_fill, IntMath.PERCENT + speed_pct)


static func _battle_rng(state: GameState) -> RandomNumberGenerator:
	var battles: int = state.records.get(Records.VICTORIES, 0) + state.records.get(Records.WIPES, 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d:mythic:%d" % [state.seed_value, battles]).hash()
	return rng


## A relic's awakening tier (0: as it dropped).
static func tier(state: GameState, relic_id: StringName) -> int:
	return maxi(0, int(state.relic_tiers.get(relic_id, 0)))


## Every awakening tier among the relics the player owns, summed (the mythics' vengeance reads it).
static func tiers_owned(state: GameState) -> int:
	var total: int = 0
	for item: GearItem in owned_relics(state):
		total += tier(state, item.def_id)
	return total


## What the next tier of this relic costs: [Void Cores, Mythic Echoes], or [0, 0] at the top.
static func awaken_cost(state: GameState, relic_id: StringName, catalog: Catalog) -> Array[int]:
	var roster := catalog.mythic_roster
	var now := tier(state, relic_id)
	if roster == null or now >= roster.max_tier():
		return [0, 0]
	return [roster.awaken_cores[now], roster.awaken_echoes[now]]


static func check_awaken(state: GameState, relic_id: StringName, catalog: Catalog) -> Awaken:
	if find_relic(catalog, relic_id) == null:
		return Awaken.UNKNOWN
	if not owns(state, relic_id):
		return Awaken.NOT_OWNED
	if tier(state, relic_id) >= catalog.mythic_roster.max_tier():
		return Awaken.MAXED
	var cost := awaken_cost(state, relic_id, catalog)
	if state.void_cores < cost[0] or state.echoes < cost[1]:
		return Awaken.NOT_ENOUGH
	return Awaken.OK


## Raises a relic one tier and spends its price, once. Nothing changes unless it returns OK.
static func awaken(state: GameState, relic_id: StringName, catalog: Catalog) -> Awaken:
	var result := check_awaken(state, relic_id, catalog)
	if result != Awaken.OK:
		return result
	var cost := awaken_cost(state, relic_id, catalog)
	state.void_cores -= cost[0]
	state.echoes -= cost[1]
	state.relic_tiers[relic_id] = tier(state, relic_id) + 1
	return Awaken.OK


## The power a relic's wearer wields at this relic's tier, and at the next (null at the top).
static func power_of(state: GameState, relic: RelicDef, catalog: Catalog, ahead: int = 0) -> SkillDef:
	var mythic := roster_find(catalog, relic.mythic_id)
	var at := tier(state, relic.id) + ahead
	if mythic == null or at > catalog.mythic_roster.max_tier():
		return null
	return mythic.power_at(at)


## How many of this mythic's relics the player owns.
static func relics_owned(state: GameState, mythic: MythicDef) -> int:
	var count: int = 0
	for item: GearItem in owned_relics(state):
		count += int(mythic.find_relic(item.def_id) != null)
	return count


## Kills of this mythic. A save from before kills were written down holds at least one for
## every relic of it the player owns.
static func kills(state: GameState, mythic: MythicDef) -> int:
	return maxi(int(state.mythic_kills.get(mythic.id, 0)), relics_owned(state, mythic))


## Whether this mythic has ever broken into a battle of this save (a kill counts, and so does a
## relic held from before meetings were written down).
static func met(state: GameState, mythic: MythicDef) -> bool:
	return state.mythic_seen.has(mythic.id) or kills(state, mythic) > 0


static func note_met(state: GameState, mythic: MythicDef) -> void:
	if not state.mythic_seen.has(mythic.id):
		state.mythic_seen.append(mythic.id)


## Writes a kill down for the codex: the count, and the fastest kill in battle ticks. Returns
## true when this mythic had been killed before (a repeat kill). Call before the relic drops.
static func note_kill(state: GameState, mythic: MythicDef, ticks: int) -> bool:
	var before := kills(state, mythic)
	state.mythic_kills[mythic.id] = before + 1
	var fastest := int(state.mythic_fastest.get(mythic.id, 0))
	if ticks > 0 and (fastest <= 0 or ticks < fastest):
		state.mythic_fastest[mythic.id] = ticks
	return before > 0


## Mythic Echoes for a repeat kill of `mythic` (active play only: the caller decides). Returns
## how many were banked.
static func grant_echoes(state: GameState, mythic: MythicDef, catalog: Catalog) -> int:
	var roster := catalog.mythic_roster
	var gain := roster.echoes_full_set if relics_owned(state, mythic) >= mythic.relics.size() else roster.echoes_per_kill
	state.echoes += gain
	state.echoes_earned += gain
	return gain
