extends "res://tests/test_case.gd"
## Build directions (ARCHITECTURE.md section 6, "Triggers"): critical hits, chains that jump a
## fixed number of times, and Bleed with a stack cap and a duration, all as data-defined
## triggers that stop at the depth limit. A fight without them draws nothing new and reads as
## before. Tooltips explain each effect and what it does not combine with.
##
## Tests that wait for a frame are coroutines (the runner awaits them).

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const DUMMY_HP: int = 100000000
const ARTIFACT_TIER: int = 6
const HIT_WHEN: int = TriggerDef.When.HIT
const CRIT_WHEN: int = TriggerDef.When.CRIT
const CHAIN: int = TriggerDef.Does.CHAIN
const BLEED: int = TriggerDef.Does.BLEED


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for _i: int in count:
		await _tree().process_frame


func _trigger(when: int, does: int, pct: int, count: int) -> TriggerDef:
	var trigger := TriggerDef.new()
	trigger.when = when as TriggerDef.When
	trigger.does = does as TriggerDef.Does
	trigger.pct = pct
	trigger.count = count
	return trigger


## A party fighter that attacks every tick with basic attacks only, with this critical chance
## and these triggers.
func _attacker(crit_pct: int, triggers: Array[TriggerDef], b: BalanceConfig = null) -> Combatant:
	var rules := b if b != null else balance
	var def := catalog.units[0]
	var c := CombatantFactory.from_unit(0, Unit.new(def.id, 20), def, 0, rules)
	c.active_skill = null
	c.reactions.clear()
	c.atb = 0
	c.atb_fill = rules.atb_max
	c.crit_pct = crit_pct
	c.crit_damage_pct = rules.crit_damage_pct
	c.triggers = triggers
	return c


## Enemies that never act, never dodge, take hits in full, and do not fall.
func _dummies(count: int, b: BalanceConfig = null) -> Array[Combatant]:
	var rules := b if b != null else balance
	var out: Array[Combatant] = []
	for slot: int in count:
		var c := CombatantFactory.from_enemy(slot, catalog.find_enemy(&"rift_hound"), 1, rules)
		c.max_hp = DUMMY_HP
		c.hp = DUMMY_HP
		c.power = 0
		c.channel_mod = 0
		c.dodge_pct = 0
		c.reduction = 0
		c.atb_fill = 0
		c.reactions.clear()
		out.append(c)
	return out


func _fight(attacker: Combatant, enemies: Array[Combatant], seed_number: int, b: BalanceConfig = null) -> Battle:
	var party: Array[Combatant] = [attacker]
	return Battle.new(1, party, enemies, RngStreams.new(seed_number), b if b != null else balance)


## The HIT events of `battle` from event index `from` on, with (or, for 0, without any of) `flag`.
func _hits(battle: Battle, flag: int, from: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var special := BattleEvent.FLAG_CRIT | BattleEvent.FLAG_CHAIN | BattleEvent.FLAG_BLEED
	for index: int in range(from, battle.events.size()):
		var ev := battle.events[index]
		if ev[BattleEvent.KEY_KIND] != BattleEvent.HIT:
			continue
		var flags := int(ev[BattleEvent.KEY_FLAGS])
		if (flag == 0 and flags & special == 0) or (flag != 0 and flags & flag != 0):
			out.append(ev)
	return out


func _count(battle: Battle, kind: StringName, from: int = 0) -> int:
	var total := 0
	for index: int in range(from, battle.events.size()):
		if battle.events[index][BattleEvent.KEY_KIND] == kind:
			total += 1
	return total


func _artifact(gear_id: StringName, uid: int, effect: StringName) -> GearItem:
	var rng := RandomNumberGenerator.new()
	rng.seed = uid
	var item := LootRoller.make_item(catalog.find_gear(gear_id), catalog.rarity(ARTIFACT_TIER), 30, uid, rng, balance)
	item.effect = effect
	return item


# --- Data ----------------------------------------------------------------------------------------

func test_trigger_numbers_are_balance_and_definition_data() -> void:
	check_eq(balance.crit_damage_pct, 150, "a critical hit deals 150%")
	check_eq(balance.chain_max_bounces, 3, "no chain jumps more than three times")
	check_eq(balance.bleed_max_stacks, 5, "Bleed stacks to five")
	check_eq(balance.bleed_duration_ticks, 60, "and lasts six seconds")
	check_eq(balance.bleed_interval_ticks, 10, "dealing its damage once a second")
	check_eq(balance.trigger_depth_max, 1, "a hit made by a trigger sets off nothing")
	check(balance.validate().is_empty(), "the shipped balance is valid (%s)" % ", ".join(balance.validate()))
	for bad: Array in [["crit_damage_pct", 99], ["chain_max_bounces", -1], ["bleed_max_stacks", 0], ["bleed_duration_ticks", 0],
			["bleed_interval_ticks", 0], ["trigger_depth_max", 0], ["trigger_depth_max", 4]]:
		var copy := balance_copy()
		copy.set(str(bad[0]), bad[1])
		check(not copy.validate().is_empty(), "%s = %d is refused" % [bad[0], bad[1]])
	# The shipped triggers: a chain on critical hits, Bleed on hits, Bleed on critical hits.
	var chain := catalog.find_artifact_effect(&"arc_conduit")
	check(chain != null and chain.kind == ArtifactEffectDef.Kind.TRIGGER and chain.trigger.when == CRIT_WHEN and chain.trigger.does == CHAIN, "Arc Conduit chains on critical hits")
	check(chain.trigger.count <= balance.chain_max_bounces and chain.crit_pct > 0, "within the bounce limit, with critical chance of its own")
	var serrated := catalog.find_artifact_effect(&"serrated_edge")
	check(serrated != null and serrated.trigger.when == HIT_WHEN and serrated.trigger.does == BLEED, "Serrated Edge bleeds on every hit")
	var letter := catalog.find_artifact_effect(&"bloodletter")
	check(letter != null and letter.trigger.when == CRIT_WHEN and letter.trigger.does == BLEED and letter.crit_pct > 0, "Bloodletter bleeds on critical hits")
	check(catalog.find_artifact_effect(&"keen_edge").kind == ArtifactEffectDef.Kind.CRIT_CHANCE, "Keen Edge is critical chance")
	check(catalog.find_artifact_effect(&"executioner").kind == ArtifactEffectDef.Kind.CRIT_DAMAGE, "Executioner is critical damage")
	# The catalog refuses a trigger effect without a trigger, a trigger on another kind, and bad figures.
	for case: int in 4:
		var broken := catalog.duplicate() as Catalog
		var effects: Array[ArtifactEffectDef] = []
		for def: ArtifactEffectDef in catalog.artifact_effects:
			effects.append(def.duplicate(true) as ArtifactEffectDef)
		broken.artifact_effects = effects
		var victim := effects[effects.size() - 1]
		match case:
			0:
				victim.trigger = null
			1:
				effects[0].trigger = _trigger(HIT_WHEN, CHAIN, 50, 1)
			2:
				victim.trigger.pct = 0
			3:
				victim.crit_pct = 101
		check(not broken.validate().is_empty(), "bad effect data %d is refused" % case)
	check(catalog.validate().is_empty(), "and the shipped catalog is untouched and valid")


# --- A fight without them is what it was ---------------------------------------------------------

func test_a_fight_without_critical_chance_draws_and_shows_nothing_new() -> void:
	var rng := RngStreams.new(11)
	var party: Array[Combatant] = [_attacker(0, [])]
	var battle := Battle.new(1, party, _dummies(3), rng, balance)
	for _n: int in 200:
		battle.step()
	check(not rng.get_states().has(RngStreams.CRIT), "the critical stream is never touched")
	check_eq(_hits(battle, 0).size(), _count(battle, BattleEvent.HIT), "every hit is a plain hit")
	check_eq(_count(battle, BattleEvent.BLEED), 0, "nothing bleeds")
	check_eq(battle.trigger_depth_peak, 0, "no trigger ran")
	# A trigger that waits for a critical hit never fires for a fighter with no critical chance.
	var waiting: Array[TriggerDef] = [_trigger(CRIT_WHEN, CHAIN, 50, 2), _trigger(CRIT_WHEN, BLEED, 10, 1)]
	var quiet := _fight(_attacker(0, waiting), _dummies(3), 11)
	for _n: int in 200:
		quiet.step()
	check_eq(JSON.stringify(quiet.events), JSON.stringify(battle.events), "and the fight is the same fight, event for event")


# --- Critical hits ---------------------------------------------------------------------------------

func test_a_critical_hit_deals_its_percent_and_says_so() -> void:
	var plain := _fight(_attacker(0, []), _dummies(1), 21)
	var sharp := _fight(_attacker(100, []), _dummies(1), 21)
	var deadly_one := _attacker(100, [])
	deadly_one.crit_damage_pct = balance.crit_damage_pct + 50
	var deadly := _fight(deadly_one, _dummies(1), 21)
	for _n: int in 60:
		plain.step()
		sharp.step()
		deadly.step()
	var base := _hits(plain, 0)
	var crits := _hits(sharp, BattleEvent.FLAG_CRIT)
	var big := _hits(deadly, BattleEvent.FLAG_CRIT)
	check(base.size() >= 50, "the attacker lands a hit every tick (%d)" % base.size())
	check(crits.size() == base.size() and big.size() == base.size(), "at 100% every hit is critical")
	for index: int in base.size():
		var value := int(base[index][BattleEvent.KEY_VALUE])
		check_eq(int(crits[index][BattleEvent.KEY_VALUE]), IntMath.apply_pct(value, balance.crit_damage_pct), "hit %d deals %d%%" % [index, balance.crit_damage_pct])
		check_eq(int(big[index][BattleEvent.KEY_VALUE]), IntMath.apply_pct(value, balance.crit_damage_pct + 50), "and more with critical damage")
	# The chance is the chance: 20% over three thousand hits.
	var keen := _fight(_attacker(20, []), _dummies(1), 22)
	for _n: int in 3000:
		keen.step()
	var landed := _count(keen, BattleEvent.HIT)
	var critical := _hits(keen, BattleEvent.FLAG_CRIT).size()
	check(landed == 3000 and critical > 500 and critical < 700, "20%% critical chance gives about 600 of 3000 (%d of %d)" % [critical, landed])
	# Worn pieces add their critical chance up, to 100% at most.
	var unit := Unit.new(catalog.units[0].id, 20)
	unit.gear[DefEnums.GearSlot.WEAPON] = _artifact(&"arc_blade", 1, &"keen_edge")
	unit.gear[DefEnums.GearSlot.ARMOR] = _artifact(&"plated_coat", 2, &"executioner")
	unit.gear[DefEnums.GearSlot.ACCESSORY] = _artifact(&"ember_sigil", 3, &"arc_conduit")
	var built := CombatantFactory.from_unit(0, unit, catalog.units[0], 0, balance, 0, 0, catalog)
	var keen_def := catalog.find_artifact_effect(&"keen_edge")
	var exec_def := catalog.find_artifact_effect(&"executioner")
	var arc_def := catalog.find_artifact_effect(&"arc_conduit")
	check_eq(built.crit_pct, keen_def.amount + exec_def.crit_pct + arc_def.crit_pct, "three pieces: their critical chances add up")
	check_eq(built.crit_damage_pct, balance.crit_damage_pct + exec_def.amount, "Executioner raises what a critical hit deals")
	check(built.triggers.size() == 1 and built.triggers[0] == arc_def.trigger, "Arc Conduit's chain rides along")


# --- Chains ----------------------------------------------------------------------------------------

func test_a_chain_jumps_a_fixed_number_of_times_to_different_enemies() -> void:
	var chain: Array[TriggerDef] = [_trigger(CRIT_WHEN, CHAIN, 50, 2)]
	var battle := _fight(_attacker(100, chain), _dummies(5), 31)
	var mark := battle.events.size()
	battle.step()
	var crits := _hits(battle, BattleEvent.FLAG_CRIT, mark)
	var jumps := _hits(battle, BattleEvent.FLAG_CHAIN, mark)
	check_eq(crits.size(), 1, "one critical hit")
	check_eq(jumps.size(), 2, "which jumps exactly twice")
	var first := int(crits[0][BattleEvent.KEY_DST])
	var damage := int(crits[0][BattleEvent.KEY_VALUE])
	var seen: Array[int] = [first]
	for jump: Dictionary in jumps:
		var dst := int(jump[BattleEvent.KEY_DST])
		check(not seen.has(dst), "each jump lands on an enemy this chain has not hit (%d)" % dst)
		seen.append(dst)
		check_eq(int(jump[BattleEvent.KEY_VALUE]), IntMath.apply_pct(damage, 50), "for 50% of the critical hit")
		check_eq(int(jump[BattleEvent.KEY_FLAGS]) & BattleEvent.FLAG_CRIT, 0, "a chain hit is never critical")
		check_eq(int(jump[BattleEvent.KEY_SRC]), 0, "and belongs to the attacker")
	check_eq(battle.trigger_depth_peak, 1, "one trigger deep")
	# The balance's limit holds whatever the trigger asks for; so does the number of enemies.
	var greedy: Array[TriggerDef] = [_trigger(CRIT_WHEN, CHAIN, 50, 9)]
	var capped := _fight(_attacker(100, greedy), _dummies(5), 31)
	capped.step()
	check_eq(_hits(capped, BattleEvent.FLAG_CHAIN).size(), balance.chain_max_bounces, "a chain never jumps more than chain_max_bounces")
	var loose := balance_copy()
	loose.chain_max_bounces = 10
	var crowd := _fight(_attacker(100, greedy, loose), _dummies(5, loose), 31, loose)
	crowd.step()
	check_eq(_hits(crowd, BattleEvent.FLAG_CHAIN).size(), 4, "and never to more enemies than there are others")
	var alone := _fight(_attacker(100, chain), _dummies(1), 31)
	alone.step()
	check_eq(_hits(alone, BattleEvent.FLAG_CHAIN).size(), 0, "with one enemy there is nowhere to jump")
	# No critical hit, no chain.
	var dull := _fight(_attacker(0, chain), _dummies(5), 31)
	for _n: int in 50:
		dull.step()
	check_eq(_hits(dull, BattleEvent.FLAG_CHAIN).size(), 0, "a chain on critical hits waits for one")
	# A chain's jump takes a shield first, like any damage.
	var guarded_foes := _dummies(2)
	for foe: Combatant in guarded_foes:
		foe.shield = 1000000
	var guarded := _fight(_attacker(100, chain), guarded_foes, 31)
	guarded.step()
	var soaked := 0
	for ev: Dictionary in guarded.events:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.ABSORB and int(ev[BattleEvent.KEY_FLAGS]) & BattleEvent.FLAG_CHAIN != 0:
			soaked += 1
	check_eq(soaked, 1, "a shield soaks a chain's jump (a hit a shield soaked whole still chains)")
	check_eq(_count(guarded, BattleEvent.HIT), 0, "and nothing gets through either shield")


# --- Bleed -----------------------------------------------------------------------------------------

func test_bleed_stacks_to_its_cap_ticks_and_runs_out() -> void:
	var bleed: Array[TriggerDef] = [_trigger(HIT_WHEN, BLEED, 10, 1)]
	var attacker := _attacker(0, bleed)
	var foes := _dummies(1)
	var battle := _fight(attacker, foes, 41)
	var foe := foes[0]
	var applied: Array[int] = []
	var strongest := 0
	for _n: int in balance.bleed_max_stacks + 2:
		var mark := battle.events.size()
		battle.step()
		for index: int in range(mark, battle.events.size()):
			var ev := battle.events[index]
			if ev[BattleEvent.KEY_KIND] == BattleEvent.BLEED:
				applied.append(int(ev[BattleEvent.KEY_VALUE]))
		var hit := _hits(battle, 0, mark)
		check_eq(hit.size(), 1, "one hit a tick")
		strongest = maxi(strongest, maxi(balance.min_damage, IntMath.apply_pct(int(hit[0][BattleEvent.KEY_VALUE]), 10)))
		check_eq(foe.bleed_damage, strongest, "each stack deals 10% of the strongest hit that applied one")
	var want: Array[int] = []
	for n: int in balance.bleed_max_stacks + 2:
		want.append(mini(n + 1, balance.bleed_max_stacks))
	check_eq(applied, want, "a stack per hit, up to bleed_max_stacks")
	check_eq(foe.bleed_stacks, balance.bleed_max_stacks, "capped")
	check_eq(foe.bleed_left, balance.bleed_duration_ticks, "and the time starts over with each stack")
	# The attacker stops. Bleed ticks once per interval, then runs out.
	attacker.atb_fill = 0
	attacker.atb = 0
	var mark := battle.events.size()
	var stopped_at := battle.tick
	var ended_at := -1
	for _n: int in balance.bleed_duration_ticks + 20:
		battle.step()
		if ended_at < 0 and foe.bleed_stacks == 0:
			ended_at = battle.tick
	var ticks := _hits(battle, BattleEvent.FLAG_BLEED, mark)
	check_eq(ticks.size(), balance.bleed_duration_ticks / balance.bleed_interval_ticks, "one Bleed tick per interval until it runs out")
	for tick: Dictionary in ticks:
		check_eq(int(tick[BattleEvent.KEY_VALUE]), balance.bleed_max_stacks * strongest, "each for stacks x the stack's damage")
		check_eq(int(tick[BattleEvent.KEY_SRC]), attacker.id, "credited to whoever applied it")
		check_eq(int(tick[BattleEvent.KEY_FLAGS]) & BattleEvent.FLAG_CRIT, 0, "never critical")
	check_eq(ended_at, stopped_at + balance.bleed_duration_ticks, "Bleed ends bleed_duration_ticks after its last stack")
	var last := battle.events[battle.events.size() - 1]
	var ended := false
	for index: int in range(mark, battle.events.size()):
		var ev := battle.events[index]
		ended = ended or (ev[BattleEvent.KEY_KIND] == BattleEvent.BLEED and int(ev[BattleEvent.KEY_VALUE]) == 0)
	check(ended and last != null, "and says so")
	check_eq(_hits(battle, BattleEvent.FLAG_BLEED, battle.events.size() - 1).size(), 0, "nothing ticks afterwards")
	check_eq(battle.trigger_depth_peak, 1, "applying Bleed is one trigger deep; its ticks set off nothing")
	# A shield soaks Bleed; Bleed can finish an enemy, and the kill is the applier's.
	var shielded := _dummies(1)
	var guarded := _fight(_attacker(0, bleed), shielded, 42)
	guarded.step()
	shielded[0].shield = 1000000
	(guarded.combatants[0] as Combatant).atb_fill = 0
	for _n: int in balance.bleed_interval_ticks + 1:
		guarded.step()
	var soaked := false
	for ev: Dictionary in guarded.events:
		soaked = soaked or (ev[BattleEvent.KEY_KIND] == BattleEvent.ABSORB and int(ev[BattleEvent.KEY_FLAGS]) & BattleEvent.FLAG_BLEED != 0)
	check(soaked, "a shield soaks Bleed like any damage")
	var frail := _dummies(1)
	var killer := _attacker(0, bleed)
	var last_fight := _fight(killer, frail, 43)
	last_fight.step()
	killer.atb_fill = 0
	killer.atb = 0
	frail[0].hp = 1
	for _n: int in balance.bleed_interval_ticks + 1:
		last_fight.step()
	check_eq(last_fight.outcome, Battle.Outcome.VICTORY, "Bleed finishes the enemy and wins the battle")
	var ko: Dictionary = {}
	for ev: Dictionary in last_fight.events:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.KO:
			ko = ev
	check(not ko.is_empty() and int(ko[BattleEvent.KEY_SRC]) == killer.id, "and the kill belongs to whoever applied it")
	check_eq(frail[0].bleed_stacks, 0, "a fallen fighter carries no Bleed")


# --- Triggers stop -----------------------------------------------------------------------------------

func test_triggers_stop_at_the_depth_limit() -> void:
	# A trigger that could feed itself: every hit chains, and a chain's jump is a hit.
	var greedy: Array[TriggerDef] = [_trigger(HIT_WHEN, CHAIN, 100, 2)]
	var want := {1: 3, 2: 7, 3: 15} # 1 + 2, then + 2 x 2, then + 4 x 2: one more round per level of depth.
	for depth: int in [1, 2, 3]:
		var rules := balance_copy()
		rules.trigger_depth_max = depth
		check(rules.validate().is_empty(), "a depth limit of %d is allowed" % depth)
		var battle := _fight(_attacker(0, greedy, rules), _dummies(5, rules), 51, rules)
		battle.step()
		check_eq(_count(battle, BattleEvent.HIT), want[depth], "depth limit %d: one attack makes exactly %d hits and stops" % [depth, want[depth]])
		check_eq(battle.trigger_depth_peak, depth, "and runs exactly %d deep" % depth)
		for _n: int in 100:
			battle.step()
		check_eq(_count(battle, BattleEvent.HIT), 101 * int(want[depth]), "every attack after it does the same")
		check(battle.trigger_depth_peak <= depth, "never deeper")
	# At the shipped limit a chain's jump sets off nothing: no second chain, no Bleed.
	var both: Array[TriggerDef] = [_trigger(HIT_WHEN, CHAIN, 100, 2), _trigger(HIT_WHEN, BLEED, 10, 1)]
	var shipped := _fight(_attacker(0, both), _dummies(5), 52)
	var mark := shipped.events.size()
	shipped.step()
	var first := int(_hits(shipped, 0, mark)[0][BattleEvent.KEY_DST])
	var bled: Array[int] = []
	for index: int in range(mark, shipped.events.size()):
		var ev := shipped.events[index]
		if ev[BattleEvent.KEY_KIND] == BattleEvent.BLEED:
			bled.append(int(ev[BattleEvent.KEY_DST]))
	check_eq(_hits(shipped, BattleEvent.FLAG_CHAIN, mark).size(), 2, "the attack chains twice")
	check_eq(bled, [first] as Array[int], "and only the enemy the attack itself hit bleeds")
	# One level deeper, the jumps apply Bleed too, and it still ends.
	var deeper_rules := balance_copy()
	deeper_rules.trigger_depth_max = 2
	var deeper := _fight(_attacker(0, both, deeper_rules), _dummies(5, deeper_rules), 52, deeper_rules)
	deeper.step()
	check(_count(deeper, BattleEvent.BLEED) > 1, "one deeper, a chain's jump can apply Bleed")
	check_eq(deeper.trigger_depth_peak, 2, "two deep, no further")
	# Everything at once, at the deepest allowed limit, for a long fight: it ends each tick.
	var storm_rules := balance_copy()
	storm_rules.trigger_depth_max = 3
	var storm: Array[TriggerDef] = [_trigger(CRIT_WHEN, CHAIN, 100, 3), _trigger(HIT_WHEN, CHAIN, 100, 3), _trigger(HIT_WHEN, BLEED, 10, 2)]
	var wild := _fight(_attacker(100, storm, storm_rules), _dummies(5, storm_rules), 53, storm_rules)
	for _n: int in 300:
		wild.step()
	check_eq(wild.tick, 300, "three triggers feeding one another still let every tick finish")
	check_eq(wild.trigger_depth_peak, 3, "at the limit, never past it")
	check(wild.events.size() < 300 * 400, "with a bounded number of events (%d)" % wild.events.size())
	var most := 0
	for foe: Combatant in wild.combatants:
		most = maxi(most, foe.bleed_stacks)
	check(most <= storm_rules.bleed_max_stacks, "and Bleed never passes its cap (%d)" % most)


# --- The shipped builds, through real runs ------------------------------------------------------------

## Runs a lone strong unit wearing these artifact effects for `ticks`; returns every event.
func _run(effects: Array[StringName], ticks: int, seed_number: int) -> Array[Dictionary]:
	var state := make_state(first_ids(1), 60, 30, seed_number)
	var bases: Array[StringName] = [&"arc_blade", &"plated_coat", &"ember_sigil"]
	for index: int in effects.size():
		var piece := _artifact(bases[index], 700 + index, effects[index])
		state.roster[0].gear[piece.slot] = piece
	var loop := StageLoop.new(balance, catalog, state)
	var events: Array[Dictionary] = []
	for _n: int in ticks:
		loop.tick()
		events.append_array(loop.outbox)
		loop.outbox.clear()
	return events


func test_the_shipped_effects_make_two_builds_and_stay_deterministic() -> void:
	var crit_build: Array[StringName] = [&"keen_edge", &"executioner", &"arc_conduit"]
	var events := _run(crit_build, 6000, 61)
	var crits := 0
	var jumps := 0
	var run_of_jumps := 0
	var longest := 0
	for ev: Dictionary in events:
		if ev[BattleEvent.KEY_KIND] != BattleEvent.HIT and ev[BattleEvent.KEY_KIND] != BattleEvent.ABSORB:
			continue
		var flags := int(ev[BattleEvent.KEY_FLAGS])
		if ev[BattleEvent.KEY_KIND] == BattleEvent.HIT and flags & BattleEvent.FLAG_CRIT != 0:
			crits += 1
		if flags & BattleEvent.FLAG_CHAIN != 0:
			if ev[BattleEvent.KEY_KIND] == BattleEvent.HIT:
				jumps += 1
			run_of_jumps += 1
			longest = maxi(longest, run_of_jumps)
		else:
			run_of_jumps = 0
	check(crits > 10, "the critical build lands critical hits in real battles (%d)" % crits)
	check(jumps > 0, "and its critical hits chain (%d jumps)" % jumps)
	var arc := catalog.find_artifact_effect(&"arc_conduit").trigger
	check(longest <= 2 * arc.count, "never more jumps in a row than one chain allows (%d)" % longest)
	var bleed_build: Array[StringName] = [&"serrated_edge", &"bloodletter", &"quicksilver"]
	var bleeding := _run(bleed_build, 6000, 62)
	var stacks := 0
	var bleed_ticks := 0
	for ev: Dictionary in bleeding:
		if ev[BattleEvent.KEY_KIND] == BattleEvent.BLEED:
			stacks = maxi(stacks, int(ev[BattleEvent.KEY_VALUE]))
		if ev[BattleEvent.KEY_KIND] == BattleEvent.HIT and int(ev[BattleEvent.KEY_FLAGS]) & BattleEvent.FLAG_BLEED != 0:
			bleed_ticks += 1
	check(stacks > 0 and stacks <= balance.bleed_max_stacks, "the Bleed build stacks Bleed, within its cap (%d)" % stacks)
	check(bleed_ticks > 0, "and Bleed deals its damage (%d ticks)" % bleed_ticks)
	# Same seed, same fight, triggers and all.
	check_eq(JSON.stringify(_run(crit_build, 1500, 63)), JSON.stringify(_run(crit_build, 1500, 63)), "the critical build replays exactly")
	check_eq(JSON.stringify(_run(bleed_build, 1500, 64)), JSON.stringify(_run(bleed_build, 1500, 64)), "so does the Bleed build")
	# A run without these effects never draws a critical roll.
	var state := make_state(first_ids(2), 30, 5, 65)
	state.roster[0].gear[DefEnums.GearSlot.WEAPON] = _artifact(&"arc_blade", 800, &"overcharge")
	var loop := StageLoop.new(balance, catalog, state)
	for _n: int in 3000:
		loop.tick()
		loop.outbox.clear()
	check(not state.rng.get_states().has(RngStreams.CRIT), "a run without critical chance leaves the critical stream alone")


# --- Words -----------------------------------------------------------------------------------------

func test_tooltips_explain_each_effect_and_what_it_combines_with() -> void:
	for def: ArtifactEffectDef in catalog.artifact_effects:
		var notes := Artifacts.effect_notes(def, balance)
		check(not notes.is_empty(), "%s explains how it works" % def.id)
		var piece := _artifact(&"arc_blade", 900, def.id)
		var tip := GearText.tooltip(piece, catalog, balance)
		check(tip.contains(Artifacts.effect_line(def)), "%s: the tooltip has the effect's sentence" % def.id)
		for note: String in notes:
			check(tip.contains(note), "%s: the tooltip explains: %s" % [def.id, note])
	var chain := " ".join(Artifacts.effect_notes(catalog.find_artifact_effect(&"arc_conduit"), balance))
	check(chain.contains("cannot chain again or apply Bleed") and chain.contains("never critical"), "a chain says what it cannot do (%s)" % chain)
	check(chain.contains("%d%% damage" % balance.crit_damage_pct), "and what a critical hit deals")
	check_eq(Artifacts.effect_text(catalog.find_artifact_effect(&"arc_conduit")), "+10% critical chance, critical hits chain to 2 more enemies for 50% damage", "Arc Conduit's sentence")
	var bleed := " ".join(Artifacts.effect_notes(catalog.find_artifact_effect(&"serrated_edge"), balance))
	check(bleed.contains("every 1 second for 6 seconds") and bleed.contains("At most %d stacks" % balance.bleed_max_stacks), "Bleed says its timing and cap from the balance (%s)" % bleed)
	check(bleed.contains("sets off nothing") and bleed.contains("shield soaks it"), "and what it does not do")
	check_eq(Artifacts.effect_text(catalog.find_artifact_effect(&"serrated_edge")), "hits apply 1 Bleed stack at 8% of the hit", "Serrated Edge's sentence")
	check_eq(Artifacts.effect_text(catalog.find_artifact_effect(&"keen_edge")), "+20% critical chance", "Keen Edge's sentence")
	check_eq(Artifacts.effect_text(catalog.find_artifact_effect(&"executioner")), "+10% critical chance, critical hits deal +50% damage", "Executioner's sentence")
	# The words follow the data.
	var slower := balance_copy()
	slower.bleed_duration_ticks = 90
	slower.bleed_max_stacks = 7
	var changed := " ".join(Artifacts.effect_notes(catalog.find_artifact_effect(&"serrated_edge"), slower))
	check(changed.contains("for 9 seconds") and changed.contains("At most 7 stacks"), "change the balance and the tooltip changes (%s)" % changed)
	var overcharge := " ".join(Artifacts.effect_notes(catalog.find_artifact_effect(&"overcharge"), balance))
	check(overcharge.contains("Critical, chain, and Bleed damage"), "plain damage says how it meets the builds")


func test_the_battle_screen_shows_criticals_chains_and_bleed() -> void:
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	Game.stop()
	Events.show_event.emit(BattleEvent.make(BattleEvent.BATTLE_START, 0, BattleEvent.NONE, BattleEvent.NONE, 12, 0))
	var hero := BattleEvent.make(BattleEvent.SPAWN, 0, 0, 0, 100, 0)
	hero[BattleEvent.KEY_DEF] = catalog.units[0].id
	Events.show_event.emit(hero)
	var enemy_def := catalog.find_enemy(&"rift_hound")
	for slot: int in 2:
		var foe := BattleEvent.make(BattleEvent.SPAWN, 0, balance.party_size + slot, slot, 1000, BattleEvent.FLAG_ENEMY)
		foe[BattleEvent.KEY_DEF] = enemy_def.id
		Events.show_event.emit(foe)
	var log: BattleLog = view.get_node("LogPanel/BattleLog")
	var first := balance.party_size
	log.clear_lines()
	Events.show_event.emit(BattleEvent.make(BattleEvent.HIT, 1, 0, first, 30, BattleEvent.FLAG_CRIT))
	Events.show_event.emit(BattleEvent.make(BattleEvent.HIT, 1, 0, first + 1, 15, BattleEvent.FLAG_CHAIN))
	await _frames()
	var text := log.get_parsed_text()
	check(text.contains("lands a critical hit on %s for 30." % enemy_def.display_name), "a critical hit is called one (%s)" % text)
	check(text.contains("hit chains to %s for 15." % enemy_def.display_name), "a chain's jump is called a chain")
	var slots: Dictionary = view.get("_slots_by_id")
	var slot_view: UnitSlotView = slots[first]
	check_eq(slot_view.hp, 970, "the critical hit's damage is taken")
	Events.show_event.emit(BattleEvent.make(BattleEvent.BLEED, 2, 0, first, 2, 0))
	await _frames()
	check_eq(slot_view.bleed, 2, "the enemy shows two Bleed stacks")
	check((slot_view.get_node("NameLabel") as Label).text.contains("BLEED 2"), "in words beside its name")
	check(log.get_parsed_text().contains("%s is bleeding." % enemy_def.display_name), "and the log says it is bleeding")
	var lines := log.line_count()
	Events.show_event.emit(BattleEvent.make(BattleEvent.HIT, 3, 0, first, 8, BattleEvent.FLAG_BLEED))
	await _frames()
	check_eq(slot_view.hp, 962, "Bleed damage is taken")
	check_eq(log.line_count(), lines, "without a log line for every tick")
	Events.show_event.emit(BattleEvent.make(BattleEvent.BLEED, 4, BattleEvent.NONE, first, 0, 0))
	await _frames()
	check_eq(slot_view.bleed, 0, "Bleed runs out")
	check_eq((slot_view.get_node("NameLabel") as Label).text, enemy_def.display_name, "and the name is plain again")
	check(log.get_parsed_text().contains("stops bleeding."), "and the log says so")
	# Bleed has no attack sound; a critical hit keeps the attacker's.
	var router := SfxRouter.new(load("res://data/audio.tres"), catalog, 4)
	router.route(hero)
	check_eq(router.route(BattleEvent.make(BattleEvent.HIT, 3, 0, first, 8, BattleEvent.FLAG_BLEED)), &"", "Bleed is silent")
	check(router.route(BattleEvent.make(BattleEvent.HIT, 3, 0, first, 8, BattleEvent.FLAG_CRIT)) != &"", "a critical hit sounds like the attack it is")
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	UiNav.reset()
	Layout.reset()
