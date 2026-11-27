class_name StageSpawner
extends RefCounted
## Chooses the enemies for a stage. Boss stages field one boss plus boss_adds regulars; the
## bosses take turns in catalog order (stage 10 the first, 20 the second, ...). Other stages
## roll a count between enemy_count_min and the stage's cap, drawing only enemies whose
## min_stage has been reached.


static func spawn(stage: int, catalog: Catalog, rng: RngStreams, b: BalanceConfig) -> Array[Combatant]:
	var regular := catalog.regular_enemies_at(stage)
	var bosses := catalog.boss_enemies()
	var out: Array[Combatant] = []
	var regular_count: int
	if StageState.is_boss_stage(stage, b) and not bosses.is_empty():
		var boss_def: EnemyDef = bosses[boss_index(stage, bosses.size(), b)]
		out.append(CombatantFactory.from_enemy(out.size(), boss_def, stage, b))
		regular_count = mini(b.boss_adds, b.enemy_count_max - out.size())
	else:
		regular_count = rng.stream(RngStreams.SPAWN).randi_range(b.enemy_count_min, EnemyScaling.count_cap(stage, b))
	for _i: int in regular_count:
		var def: EnemyDef = regular[rng.pick_index(RngStreams.SPAWN, regular.size())]
		out.append(CombatantFactory.from_enemy(out.size(), def, stage, b))
	return out


## Which boss (catalog order) guards `stage`: they alternate, one per boss stage.
static func boss_index(stage: int, boss_count: int, b: BalanceConfig) -> int:
	return posmod(stage / b.boss_every - 1, maxi(1, boss_count))
