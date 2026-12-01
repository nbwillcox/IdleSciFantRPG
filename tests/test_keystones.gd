extends "res://tests/test_case.gd"
## The Constellation's keystones that change how a run is played (ARCHITECTURE.md section 21,
## change 80): the Fifth Seat, Free Hand, the Fork in the Rift, and Second Thought.

const FIFTH: StringName = &"v_fifth_seat"
const FREE_HAND: StringName = &"t_free_hand"
const FORK: StringName = &"f_fork"
const SECOND_THOUGHT: StringName = &"o_second_thought"


func _by_side(battle: Battle, side: DefEnums.Side) -> Array[Combatant]:
	var out: Array[Combatant] = []
	for c: Combatant in battle.combatants:
		if c.side == side:
			out.append(c)
	return out


func test_a_fifth_fighter_has_its_own_id_and_moves_no_enemy() -> void:
	var b := balance
	var fifth_id := b.party_size + b.enemy_count_max
	for slot: int in b.party_size:
		check_eq(CombatantFactory.party_id(slot, b), slot, "slot %d keeps its id" % slot)
		check_eq(CombatantFactory.party_slot(slot, b), slot, "and reads back")
	check_eq(CombatantFactory.party_id(b.party_size, b), fifth_id, "the fifth fighter's id comes after the enemy block")
	check_eq(CombatantFactory.party_slot(fifth_id, b), b.party_size, "and reads back as slot %d" % b.party_size)
	for slot: int in b.enemy_count_max:
		check_eq(CombatantFactory.party_slot(b.party_size + slot, b), -1, "enemy id %d is no party slot" % (b.party_size + slot))
	# The squad's cap, and who may join.
	var state := make_state(first_ids(b.party_size + 2), 40, 12, 31)
	check_eq(state.party.size(), b.party_size, "four fight at first")
	check(not Recruiting.set_active(state, b.party_size, true, b, catalog), "without the star a fifth is refused")
	state.constellation = [FIFTH]
	check(Recruiting.set_active(state, b.party_size, true, b, catalog), "with the Fifth Seat a fifth joins")
	check(not Recruiting.set_active(state, b.party_size + 1, true, b, catalog), "and a sixth is refused")
	check(not Recruiting.set_active(state, b.party_size + 1, true, b), "as it always was without a catalog")
	# The battle: five fighters, ids and slots, the gauge snapshot, enemy ids where they were.
	var plain := make_state(first_ids(b.party_size + 2), 40, 12, 31)
	var plain_loop := StageLoop.new(b, catalog, plain)
	var loop := StageLoop.new(b, catalog, state)
	var party := _by_side(loop.battle, DefEnums.Side.PARTY)
	check_eq(party.size(), b.party_size + 1, "five fight")
	check(party[b.party_size].id == fifth_id and party[b.party_size].slot == b.party_size, "the fifth with its id and slot")
	check(loop.battle.atb_snapshot.size() > fifth_id, "the gauge snapshot has room for it")
	var ids: Array[int] = []
	for c: Combatant in _by_side(loop.battle, DefEnums.Side.ENEMY):
		ids.append(c.id)
	var plain_ids: Array[int] = []
	for c: Combatant in _by_side(plain_loop.battle, DefEnums.Side.ENEMY):
		plain_ids.append(c.id)
	check_eq(ids, plain_ids, "the same stage's enemies have the ids they always had")
	var spawned := {}
	for ev: Dictionary in loop.battle.events:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.SPAWN and not BattleEvent.has_flag(ev, BattleEvent.FLAG_ENEMY):
			spawned[int(ev[BattleEvent.KEY_SRC])] = int(ev[BattleEvent.KEY_DST])
	check_eq(spawned.get(fifth_id, -1), b.party_size, "the fifth's spawn names slot %d for the screen" % b.party_size)
	for _n: int in 6000:
		loop.tick()
	check(state.stage.stage > 12 and state.records.get(Records.KILLS, 0) > 0, "the squad of five fights on and wins (stage %d)" % state.stage.stage)
	var levelled := true
	for index: int in state.party:
		levelled = levelled and state.roster[index].level >= 40 and (state.roster[index].level > 40 or state.roster[index].xp > 0)
	check(levelled, "and all five earn XP")
	# Hiring with a seat free fills it.
	var hirer := make_state(first_ids(b.party_size), 10, 5, 8)
	hirer.constellation = [FIFTH]
	hirer.gold = 1_000_000_000
	var recruit := catalog.units[b.party_size].id
	check_eq(Recruiting.hire(hirer, recruit, catalog, b), Recruiting.Result.OK, "a hire with the Fifth Seat free")
	check_eq(hirer.party.size(), b.party_size + 1, "joins the squad")
	# Manual command: the fifth is commanded by its id, and can be swapped for a reserve.
	var manual := make_state(first_ids(b.party_size + 2), 40, 12, 31)
	manual.constellation = [FIFTH]
	Recruiting.set_active(manual, b.party_size, true, b, catalog)
	var manual_loop := StageLoop.new(b, catalog, manual)
	manual_loop.set_manual(true)
	var guard := 0
	var swapped := false
	while guard < 4000 and not swapped:
		guard += 1
		if manual_loop.phase == StageLoop.Phase.BATTLE and manual_loop.battle.is_waiting():
			var unit: Combatant = manual_loop.battle.ready[0]
			if unit.id == fifth_id:
				check_eq(manual_loop.command(fifth_id, Battle.Command.SWAP, b.party_size + 1), Battle.Refusal.OK, "the fifth swaps for the reserve")
				swapped = true
			else:
				manual_loop.command(unit.id, Battle.Command.AUTO)
		else:
			manual_loop.tick()
	check(swapped, "the fifth unit came up for a command")
	check_eq(manual.party[b.party_size], b.party_size + 1, "and the reserve now holds the fifth seat")


func _manual_battle(free: int) -> Battle:
	var party := make_party(first_ids(2), 30)
	for c: Combatant in party:
		c.atb_fill = balance.atb_max
		c.atb = 0
		c.dodge_pct = 0
	var enemies: Array[Combatant] = []
	for slot: int in 2:
		var foe := CombatantFactory.from_enemy(slot, catalog.find_enemy(&"rift_hound"), 20, balance)
		foe.atb_fill = 0
		foe.dodge_pct = 0
		foe.max_hp *= 50
		foe.hp = foe.max_hp
		enemies.append(foe)
	var battle := Battle.new(20, party, enemies, RngStreams.new(5), free_gauge(), catalog)
	battle.free_commands = free
	battle.set_manual(true)
	var guard := 0
	while not battle.is_waiting() and guard < 500:
		battle.step()
		guard += 1
	return battle


func test_free_hand_gives_the_first_command_of_a_battle_back() -> void:
	var battle := _manual_battle(1)
	var foe := _by_side(battle, DefEnums.Side.ENEMY)[0]
	check_eq(battle.ready[0].id, 0, "unit 0 waits for its command")
	var hp := foe.hp
	check_eq(battle.command(0, Battle.Command.ATTACK, foe.id), Battle.Refusal.OK, "it attacks")
	check(foe.hp < hp, "the blow lands")
	check(battle.ready.size() >= 1 and battle.ready[0].id == 0 and battle.is_waiting(), "and it is still ready: the command cost no turn")
	var last: Dictionary = battle.events[battle.events.size() - 1]
	check(last[BattleEvent.KEY_KIND] == BattleEvent.READY and BattleEvent.has_flag(last, BattleEvent.FLAG_FREE) and int(last[BattleEvent.KEY_SRC]) == 0,
		"a ready event says the turn was given back")
	check_eq(battle.free_commands, 0, "the one free command is used")
	check_eq(battle.ready[0].atb, balance.atb_max, "its gauge is full again")
	hp = foe.hp
	check_eq(battle.command(0, Battle.Command.ATTACK, foe.id), Battle.Refusal.OK, "it attacks again")
	check(foe.hp < hp and not battle.ready.has(battle.combatants[0]), "and this time the turn is spent")
	check_eq(battle.combatants[0].turns, 2, "two turns were taken")
	# Defending and acting on its own are not free commands: they keep the gift for a real choice.
	var guarded := _manual_battle(1)
	guarded.command(0, Battle.Command.DEFEND)
	check(guarded.free_commands == 1 and not guarded.ready.has(guarded.combatants[0]), "DEFEND spends the turn and keeps the free command")
	# Without the star nothing changes.
	var plain := _manual_battle(0)
	plain.command(0, Battle.Command.ATTACK, _by_side(plain, DefEnums.Side.ENEMY)[0].id)
	check(not plain.ready.has(plain.combatants[0]), "without Free Hand a command is a turn")
	# The stage loop hands the star's count to every battle.
	var state := make_state(first_ids(2), 30, 9, 3)
	state.constellation = [FREE_HAND]
	check_eq(StageLoop.new(balance, catalog, state).battle.free_commands, 1, "a stage battle starts with one free command")
	check_eq(StageLoop.new(balance, catalog, make_state(first_ids(2), 30, 9, 3)).battle.free_commands, 0, "and none without the star")


func _open_rift(state: GameState) -> void:
	RiftRules.update(state, catalog, balance)
	state.active_seconds = state.rift_next_at
	RiftRules.update(state, catalog, balance)


func test_the_fork_offers_two_sets_and_the_first_is_the_rift_it_would_have_been() -> void:
	var b := balance
	var plain := make_state(first_ids(2), 30, 40, 2)
	_open_rift(plain)
	check_eq(plain.rift_offer.size(), RiftRules.OFFER_SIZE, "one set without the star")
	check_eq(RiftRules.choices(plain), 1, "one choice")
	var state := make_state(first_ids(2), 30, 40, 2)
	state.constellation = [FORK]
	var rng_before := JSON.stringify(state.rng.to_dict())
	_open_rift(state)
	check_eq(state.rift_offer.size(), RiftRules.OFFER_SIZE * 2, "two sets with the Fork in the Rift")
	check_eq(RiftRules.choices(state), 2, "two choices")
	check_eq(state.rift_offer.slice(0, RiftRules.OFFER_SIZE), plain.rift_offer, "the first set is the one the rift had without the star")
	var seen := {}
	for id: StringName in state.rift_offer:
		seen[id] = true
	check_eq(seen.size(), state.rift_offer.size(), "no modifier is in both sets")
	check_eq(JSON.stringify(state.rng.to_dict()), rng_before, "no saved stream moved")
	var top := b.rift_second_modifier_tier
	var first := RiftRules.offered(state, catalog, b, top, 0)
	var second := RiftRules.offered(state, catalog, b, top, 1)
	check(first.size() == 2 and second.size() == 2 and first[0].id == state.rift_offer[0] and second[0].id == state.rift_offer[2], "each set reads as its own two modifiers")
	check_eq(RiftRules.offered(state, catalog, b, 1, 1).size(), 1, "a low tier takes the first of the chosen set")
	check_eq(RiftRules.offered(state, catalog, b, 1).size(), 1, "and with no choice named, the first set")
	check(RiftRules.begin(state, catalog, b, 1, 2) == null and RiftRules.is_open(state), "a third set does not exist: nothing is entered")
	var run := RiftRules.begin(state, catalog, b, 1, 1)
	check(run != null and run.modifiers.size() == 1 and run.modifiers[0].id == second[0].id, "choosing the second set fights under it")
	check(not RiftRules.is_open(state) and state.rift_offer.is_empty(), "and the rift is used up")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(make_state(first_ids(2), 30, 40, 2).to_dict()))
	var loaded := GameState.from_dict(saved)
	loaded.constellation = [FORK]
	_open_rift(loaded)
	check_eq(GameState.from_dict(JSON.parse_string(JSON.stringify(loaded.to_dict()))).rift_offer, loaded.rift_offer, "both sets survive a save")


func test_second_thought_changes_the_doctrine_once_per_transcendence() -> void:
	var state := make_state(first_ids(balance.party_size), balance.ascension_min_level, 40, 6)
	state.ascension.count = balance.transcend_min_ascensions
	state.transcend_best_stage = balance.transcend_min_stage
	var first := catalog.doctrines[0].id
	var other := catalog.doctrines[1].id
	check(Doctrines.choose(state, first, catalog, balance), "a doctrine is chosen")
	check(not Doctrines.can_respec(state, catalog) and not Doctrines.respec(state, other, catalog), "without the star it is permanent")
	state.constellation = [SECOND_THOUGHT]
	check(Doctrines.can_respec(state, catalog), "with Second Thought it may be changed")
	check(not Doctrines.respec(state, first, catalog), "not to the doctrine it already is")
	check(not Doctrines.respec(state, &"no_such_doctrine", catalog), "nor to one that does not exist")
	check(Doctrines.can_respec(state, catalog) and state.doctrine == first, "a refusal uses nothing")
	check(Doctrines.respec(state, other, catalog), "it changes")
	check(state.doctrine == other and state.doctrine_respec_used, "and the change is used")
	check(not Doctrines.can_respec(state, catalog) and not Doctrines.respec(state, first, catalog), "once: it cannot change back")
	TranscendRules.transcend(state, balance, catalog)
	check(state.doctrine == other, "a transcendence keeps the doctrine")
	check(Doctrines.can_respec(state, catalog), "and gives the change back")
	var blank := make_state(first_ids(2), 10, 5, 6)
	blank.constellation = [SECOND_THOUGHT]
	check(not Doctrines.can_respec(blank, catalog), "with no doctrine chosen there is nothing to change: it is chosen the usual way")
