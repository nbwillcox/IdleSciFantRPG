extends SceneTree
## Mythic boss win rates: a geared party of four meets each mythic many times.
## godot --headless --path . -s res://tools/mythic/mythic_sim.gd -- [--level=300] [--asc=10] [--runs=200] [--relics=0|3|6|10] [--awaken=0..5] [--mastery=0..10] [--thp=N --tdmg=N] [--mshp=N] [--vmax=N] [--party=a,b,c,d]

const STAGE_PER_LEVEL_PCT: int = 100


func _initialize() -> void:
	var b: BalanceConfig = load("res://data/balance.tres")
	var catalog: Catalog = load("res://data/catalog.tres")
	var args := {}
	for a: String in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	var level := int(args.get("level", "300"))
	var asc := int(args.get("asc", "10"))
	var runs := int(args.get("runs", "200"))
	var relic_count := int(args.get("relics", "0"))
	var awaken := int(args.get("awaken", "0"))
	var ids: Array[StringName] = []
	if args.has("party"):
		for id: String in String(args["party"]).split(","):
			ids.append(StringName(id))
	else:
		for i: int in 4:
			ids.append(catalog.units[i].id)
	var stage := level * STAGE_PER_LEVEL_PCT / 100
	for mythic: MythicDef in catalog.mythic_roster.mythics:
		if args.has("ticks"):
			mythic.fight_turns = int(args["ticks"])
		if args.has("hit"):
			mythic.hit_hp_pct = int(args["hit"])
		var wins := 0
		var ticks := 0
		var hp_left := 0
		for run: int in runs:
			var state := GameState.create(b, 1000 + run, ids)
			state.ascension.count = asc
			state.stage.stage = stage
			state.best_stage = stage
			var rng := RandomNumberGenerator.new()
			rng.seed = run
			var legendary := catalog.rarity(5)
			for unit: Unit in state.roster:
				unit.level = level
				for slot: int in 3:
					var pool: Array[GearDef] = []
					for def: GearDef in catalog.gear:
						if def.slot == slot:
							pool.append(def)
					unit.gear[slot] = LootRoller.make_item(pool[rng.randi_range(0, pool.size() - 1)], legendary, stage, state.next_item_uid, rng, b)
					state.next_item_uid += 1
			var all_relics: Array[RelicDef] = []
			for m: MythicDef in catalog.mythic_roster.mythics:
				all_relics.append_array(m.relics)
			for i: int in mini(relic_count, all_relics.size()):
				var relic := MythicRules.make_relic(all_relics[i], stage, state.next_item_uid, catalog, b)
				if awaken > 0:
					state.relic_tiers[all_relics[i].id] = awaken
				state.next_item_uid += 1
				for unit: Unit in state.roster: # Like auto-equip: the first unit without a relic in that slot.
					if unit.gear[relic.slot] == null or not unit.gear[relic.slot].relic:
						unit.gear[relic.slot] = relic
						break
			var party: Array[Combatant] = []
			for slot: int in state.party.size():
				var unit := state.roster[state.party[slot]]
				var c := CombatantFactory.from_unit(slot, unit, catalog.find_unit(unit.def_id), asc, b)
				MasteryRules.apply(c, catalog.find_unit(unit.def_id), int(args.get("mastery", "0")), b)
				party.append(c)
			if args.has("vmax"):
				catalog.mythic_roster.vengeance_relics_max = int(args["vmax"])
			if args.has("thp"):
				catalog.mythic_roster.vengeance_tier_hp_pct = int(args["thp"])
				catalog.mythic_roster.vengeance_tier_damage_pct = int(args["tdmg"])
			if args.has("mshp"):
				catalog.mythic_roster.mastery_skill_hp_pct = int(args["mshp"])
			if args.has("vhp"):
				catalog.mythic_roster.vengeance_hp_pct = int(args["vhp"])
				catalog.mythic_roster.vengeance_damage_pct = int(args["vdmg"])
			var foe := MythicRules.spawn(mythic, party, stage, b, mini(relic_count, all_relics.size()), catalog.mythic_roster, MythicRules.tiers_owned(state))
			for slot: int in party.size():
				MythicRules.apply_relics(party[slot], state.roster[state.party[slot]], catalog, state.relic_tiers)
			if run == 0 and args.has("verbose"):
				for p: Combatant in party:
					print("  party %s hp %d raw %d red %d fill %d dodge %d" % [p.def_id, p.max_hp, HitResolver.raw_attack(p), p.reduction, p.atb_fill, p.dodge_pct])
				print("  foe hp %d raw %d red %d fill %d dodge %d" % [foe.max_hp, HitResolver.raw_attack(foe), foe.reduction, foe.atb_fill, foe.dodge_pct])
			var enemies: Array[Combatant] = [foe]
			var battle := Battle.new(stage, party, enemies, state.rng, b, catalog)
			battle.run(b.battle_max_ticks)
			ticks += battle.tick
			if battle.outcome == Battle.Outcome.VICTORY:
				wins += 1
			else:
				hp_left += foe.hp * 100 / foe.max_hp
		print("%s: level %d, %d relics: won %d / %d (%d%%), avg %d ticks, losses leave it at %d%% HP" % [
			mythic.id, level, relic_count, wins, runs, wins * 100 / runs, ticks / runs, hp_left / maxi(1, runs - wins)])
	quit(0)
