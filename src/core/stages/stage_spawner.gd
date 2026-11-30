class_name StageSpawner
extends RefCounted
## Chooses the enemies for a stage. Boss stages field one boss plus boss_adds regulars; which
## boss is random: each run (seed + ascension) shuffles the whole roster once and the boss
## stages walk that order, so no boss repeats until every one has been met. Every super_boss_every stages a super
## boss (its own shuffled roster) stands alone in its place. Other stages
## roll a count between enemy_count_min and the stage's cap, drawing only enemies whose
## min_stage has been reached.


static func spawn(stage: int, catalog: Catalog, rng: RngStreams, b: BalanceConfig, ascension: int = 0) -> Array[Combatant]:
	var regular := catalog.regular_enemies_at(stage)
	var bosses := catalog.boss_enemies()
	var supers := catalog.super_boss_enemies()
	var out: Array[Combatant] = []
	var regular_count: int
	if StageState.is_super_stage(stage, b) and not supers.is_empty():
		var lap := stage / b.super_boss_every - 1
		var super_def: EnemyDef = supers[boss_order(rng.base_seed, ascension, supers.size(), &"super")[posmod(lap, supers.size())]]
		out.append(CombatantFactory.from_enemy(out.size(), super_def, stage, b, ascension))
		regular_count = 0
	elif StageState.is_boss_stage(stage, b) and not bosses.is_empty():
		var boss_def: EnemyDef = bosses[boss_order(rng.base_seed, ascension, bosses.size())[boss_index(stage, bosses.size(), b)]]
		out.append(CombatantFactory.from_enemy(out.size(), boss_def, stage, b, ascension))
		regular_count = mini(b.boss_adds, b.enemy_count_max - out.size())
	else:
		regular_count = rng.stream(RngStreams.SPAWN).randi_range(b.enemy_count_min, EnemyScaling.count_cap(stage, b))
	for _i: int in regular_count:
		var def: EnemyDef = regular[rng.pick_index(RngStreams.SPAWN, regular.size())]
		out.append(CombatantFactory.from_enemy(out.size(), def, stage, b, ascension))
	return out


## Which place in the run's boss order guards `stage`: one per boss stage, wrapping around.
static func boss_index(stage: int, boss_count: int, b: BalanceConfig) -> int:
	return posmod(stage / b.boss_every - 1, maxi(1, boss_count))


## The run's boss order: a shuffle of [0, count) seeded by the run seed and ascension. Drawn
## from its own generator, never a saved stream, so it needs no save data and moves no other
## roll; a regroup or a reload meets the same boss at the same stage.
static func boss_order(seed_value: int, ascension: int, count: int, roster: StringName = &"boss") -> PackedInt32Array:
	var order := PackedInt32Array()
	for i: int in count:
		order.append(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d:%s:%d" % [seed_value, roster, ascension]).hash()
	for i: int in range(count - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := order[i]
		order[i] = order[j]
		order[j] = swap
	return order
