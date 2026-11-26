extends "res://tests/test_case.gd"
## ATB timing: integer gauge 0..atb_max, base fill 40 per tick scaled by ZEAL.


func _fighter(id: int, side: DefEnums.Side, fill: int, hp: int) -> Combatant:
	var c := Combatant.new()
	c.id = id
	c.side = side
	c.slot = id if side == DefEnums.Side.PARTY else id - balance.party_size
	c.max_hp = hp
	c.hp = hp
	c.power = 1
	c.atb_fill = fill
	return c


## A duel where nobody can die soon; returns the battle after `ticks` steps.
func _duel(party_fill: int, enemy_fill: int, ticks: int) -> Battle:
	var party: Array[Combatant] = [_fighter(0, DefEnums.Side.PARTY, party_fill, 100000)]
	var enemies: Array[Combatant] = [_fighter(balance.party_size, DefEnums.Side.ENEMY, enemy_fill, 100000)]
	var battle := Battle.new(1, party, enemies, RngStreams.new(1), balance)
	for _i: int in ticks:
		battle.step()
	return battle


func _attack_ticks(battle: Battle, src: int) -> Array[int]:
	var out: Array[int] = []
	for ev: Dictionary in battle.events:
		var kind: StringName = ev[BattleEvent.KEY_KIND]
		if (kind == BattleEvent.HIT or kind == BattleEvent.DODGE) and ev[BattleEvent.KEY_SRC] == src:
			out.append(ev[BattleEvent.KEY_TICK])
	return out


func test_base_speed_attacks_every_25_ticks() -> void:
	var fill := Stats.atb_fill(Stats.zeal_pct(10, balance), balance)
	check_eq(fill, 40, "ZEAL 10 fills 40 per tick")
	var battle := _duel(fill, 1, 100)
	check_eq(_attack_ticks(battle, 0), [25, 50, 75, 100] as Array[int], "attack ticks")


func test_gauge_fills_and_resets() -> void:
	var battle := _duel(40, 1, 10)
	check_eq(battle.atb_snapshot[0], 400, "gauge after 10 ticks")
	for _i: int in 15:
		battle.step()
	check_eq(battle.atb_snapshot[0], 0, "gauge resets on attack")
	battle.step()
	check_eq(battle.atb_snapshot[0], 40, "gauge refills after reset")


func test_zeal_speeds_up_attacks() -> void:
	var fast := Stats.atb_fill(Stats.zeal_pct(12, balance), balance)
	check_eq(fast, 43, "ZEAL 12 fills 43 per tick")
	var battle := _duel(fast, 1, 72)
	check_eq(_attack_ticks(battle, 0), [24, 48, 72] as Array[int], "ceil(1000 / 43) = 24 ticks")
	var slow := Stats.atb_fill(Stats.zeal_pct(6, balance), balance)
	check_eq(slow, 33, "ZEAL 6 fills 33 per tick")
	var slow_battle := _duel(slow, 1, 62)
	check_eq(_attack_ticks(slow_battle, 0), [31, 62] as Array[int], "ceil(1000 / 33) = 31 ticks")
