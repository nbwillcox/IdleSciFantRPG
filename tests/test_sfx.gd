extends "res://tests/test_case.gd"
## Sound effects (ARCHITECTURE.md section 11): attacks sound by attacker, skills have cues,
## every catalog sound loads, and files stay under the peak limit and within length bounds.

const PEAK_LIMIT: float = 0.72 ## tools/gen_sfx.gd caps peaks at -3 dBFS (0.708).
const ATTACK_MAX_S: float = 1.1 ## Attack sounds repeat fast; long tails would pile up.
const ANY_MAX_S: float = 2.5
const CINEMATIC_MAX_S: float = 4.0 ## Rare, big moments may ring out longer.
const CINEMATIC: Array[StringName] = [&"boss", &"boss_rumble", &"boss_explode", &"artifact", &"ascend", &"transcend", &"rift_open", &"awaken"]
const RATE: int = 44100
const MIN_S: float = 0.02
const PITCH_SPREAD_MAX: float = 1.1
const VOLUME_SPREAD_MAX_DB: float = 3.0
const VARIANT_DRAWS: int = 60
const BATTLE_TICKS: int = 3000


func _router() -> SfxRouter:
	return SfxRouter.new(Audio.catalog, catalog, balance.rare_drop_tier)


func _spawn(router: SfxRouter, id: int, def_id: StringName, flags: int) -> void:
	var ev := BattleEvent.make(BattleEvent.SPAWN, 0, id, 0, 100, flags)
	ev[BattleEvent.KEY_DEF] = def_id
	router.route(ev)


func _route(router: SfxRouter, kind: StringName, src: int, flags: int, def_id: StringName = &"", value: int = 0) -> StringName:
	var ev := BattleEvent.make(kind, 0, src, BattleEvent.NONE, value, flags)
	if def_id != &"":
		ev[BattleEvent.KEY_DEF] = def_id
	return router.route(ev)


## Every WAV behind a catalog name (each variant of a randomizer).
func _files(sfx_name: StringName) -> PackedStringArray:
	var stream: AudioStream = Audio.catalog.sfx[sfx_name]
	var out := PackedStringArray()
	if stream is AudioStreamRandomizer:
		var set := stream as AudioStreamRandomizer
		for i: int in set.streams_count:
			out.append(set.get_stream(i).resource_path)
	else:
		out.append(stream.resource_path)
	return out


func _attack_names() -> Array[StringName]:
	var sounds := Audio.catalog
	var out: Array[StringName] = [sounds.boss_attack_sfx, sounds.fallback_attack_sfx]
	out.append_array(sounds.party_attack_sfx)
	out.append_array(sounds.enemy_attack_sfx)
	return out


func test_every_channel_maps_to_a_sound() -> void:
	var sounds := Audio.catalog
	check_eq(sounds.party_attack_sfx.size(), DefEnums.Channel.size(), "a party sound per channel")
	check_eq(sounds.enemy_attack_sfx.size(), DefEnums.Channel.size(), "an enemy sound per channel")
	for sfx_name: StringName in _attack_names():
		check(sounds.sfx.has(sfx_name), "attack sound %s exists" % sfx_name)
	var party := {}
	for sfx_name: StringName in sounds.party_attack_sfx:
		party[sfx_name] = true
	check_eq(party.size(), DefEnums.Channel.size(), "melee, ranged, and caster sound different")
	check_eq(sounds.party_attack_sfx[DefEnums.Channel.RANGED], &"gunshot", "ranged units fire guns")
	check_eq(sounds.party_attack_sfx[DefEnums.Channel.MELEE], &"slash", "melee units slash")
	check_eq(sounds.party_attack_sfx[DefEnums.Channel.CASTER], &"spell", "casters cast")
	var router := _router()
	for def: UnitDef in catalog.units:
		check(sounds.sfx.has(router.attack_for(def.channel, false, false)), "%s has an attack sound" % def.id)
	for def: EnemyDef in catalog.enemies:
		check(sounds.sfx.has(router.attack_for(def.channel, true, def.is_boss)), "%s has an attack sound" % def.id)


func test_every_active_skill_has_a_cue() -> void:
	var sounds := Audio.catalog
	check_eq(sounds.skill_sfx.size(), SkillEffect.Kind.size(), "a cue slot per effect kind")
	check(sounds.sfx.has(sounds.skill_fallback_sfx), "fallback cue exists")
	var probe := SkillEffect.new()
	for kind: int in SkillEffect.Kind.size():
		probe.kind = kind as SkillEffect.Kind
		if probe.is_active_effect():
			check(sounds.sfx.has(sounds.skill_sfx[kind]), "active kind %d has a cue" % kind)
	var router := _router()
	for def: SkillDef in catalog.skills + catalog.enemy_skills:
		if def.kind == DefEnums.SkillKind.ACTIVE:
			check(sounds.sfx.has(router.skill_sfx(def.id)), "%s has a cue" % def.id)


func test_every_catalog_sound_loads() -> void:
	for sfx_name: StringName in Audio.catalog.sfx:
		var stream: AudioStream = Audio.catalog.sfx[sfx_name]
		check(stream != null, "%s loads" % sfx_name)
		if stream == null:
			continue
		if stream is AudioStreamRandomizer:
			var set := stream as AudioStreamRandomizer
			check(set.streams_count >= 2, "%s has variants" % sfx_name)
			check(set.random_pitch >= 1.0 and set.random_pitch <= PITCH_SPREAD_MAX, "%s pitch spread is small" % sfx_name)
			check(set.random_volume_offset_db >= 0.0 and set.random_volume_offset_db <= VOLUME_SPREAD_MAX_DB, "%s volume spread is small" % sfx_name)
			for i: int in set.streams_count:
				var variant := set.get_stream(i)
				check(variant is AudioStreamWAV and variant.get_length() > 0.0, "%s variant %d is a WAV" % [sfx_name, i])
		else:
			check(stream is AudioStreamWAV and stream.get_length() > 0.0, "%s is a WAV" % sfx_name)


func test_peaks_stay_under_the_limit() -> void:
	for sfx_name: StringName in Audio.catalog.sfx:
		for path: String in _files(sfx_name):
			var wav := AudioStreamWAV.load_from_file(path)
			check(wav != null and wav.format == AudioStreamWAV.FORMAT_16_BITS, "%s is 16-bit PCM" % path)
			if wav == null:
				continue
			var peak: int = 0
			for i: int in wav.data.size() / 2:
				peak = maxi(peak, absi(wav.data.decode_s16(i * 2)))
			check(peak <= int(PEAK_LIMIT * 32767.0), "%s peak %.2f under %.2f" % [path, peak / 32767.0, PEAK_LIMIT])


func test_lengths_stay_within_bounds() -> void:
	var attacks := _attack_names()
	for sfx_name: StringName in Audio.catalog.sfx:
		var cap := ATTACK_MAX_S if sfx_name in attacks else (CINEMATIC_MAX_S if sfx_name in CINEMATIC else ANY_MAX_S)
		for path: String in _files(sfx_name):
			var length: float = (load(path) as AudioStream).get_length()
			check(length >= MIN_S and length <= cap, "%s is %.2f s (%.2f-%.2f)" % [path, length, MIN_S, cap])


func test_every_sound_is_stereo_at_full_rate() -> void:
	var paths := PackedStringArray([Audio.catalog.boss_fanfare.resource_path])
	for sfx_name: StringName in Audio.catalog.sfx:
		paths.append_array(_files(sfx_name))
	for path: String in paths:
		var wav := AudioStreamWAV.load_from_file(path)
		check(wav != null and wav.stereo and wav.mix_rate == RATE, "%s is stereo at %d Hz" % [path, RATE])


func test_router_follows_the_attacker() -> void:
	var router := _router()
	var enemy := BattleEvent.FLAG_ENEMY
	check_eq(_route(router, BattleEvent.BATTLE_START, BattleEvent.NONE, 0), &"", "a plain battle starts quietly")
	_spawn(router, 0, &"juno_starshot", 0)
	_spawn(router, 1, &"brask_ironvane", 0)
	_spawn(router, 2, &"lyra_prismcore", 0)
	_spawn(router, 4, &"hex_turret", enemy)
	_spawn(router, 5, &"scrap_drone", enemy)
	_spawn(router, 6, &"null_warden", enemy | BattleEvent.FLAG_BOSS)
	check_eq(_route(router, BattleEvent.HIT, 0, 0), &"gunshot", "ranged hit")
	check_eq(_route(router, BattleEvent.HIT, 1, 0), &"slash", "melee hit")
	check_eq(_route(router, BattleEvent.HIT, 2, 0), &"spell", "caster hit")
	check_eq(_route(router, BattleEvent.HIT, 4, 0), &"enemy_hex", "caster enemy hit")
	check_eq(_route(router, BattleEvent.HIT, 5, 0), &"enemy_zap", "ranged enemy hit")
	check_eq(_route(router, BattleEvent.HIT, 6, 0), &"boss_slam", "boss hit")
	check_eq(_route(router, BattleEvent.DODGE, 0, 0), &"dodge", "a dodge whiffs")
	check_eq(router.attack_sfx(0), &"gunshot", "a dodged shot still fires")
	check_eq(_route(router, BattleEvent.KO, 0, enemy), &"ko_enemy", "an enemy falls")
	check_eq(_route(router, BattleEvent.KO, 4, 0), &"ko_party", "a party unit falls")
	check_eq(_route(router, BattleEvent.SHIELD, 6, 0), &"shield", "shield up")
	check_eq(_route(router, BattleEvent.ABSORB, 0, 0), &"absorb", "shield soaks a hit")
	check_eq(_route(router, BattleEvent.HEAL, 2, 0), &"heal", "heal")
	check_eq(_route(router, BattleEvent.DROP, 0, 0, &"", balance.rare_drop_tier), &"drop_rare", "rare drop")
	check_eq(_route(router, BattleEvent.DROP, 0, 0, &"", balance.rare_drop_tier - 1), &"drop", "plain drop")
	check_eq(_route(router, BattleEvent.DROP, 0, BattleEvent.FLAG_ARTIFACT, &"", balance.rare_drop_tier), &"artifact", "artifact")
	var cues: Dictionary[StringName, StringName] = {&"cleave": &"skill_sweep", &"twin_shot": &"skill", &"mending_pulse": &"heal",
		&"rift_call": &"summon", &"null_fury": &"enrage", &"overclock": &"enrage", &"bulwark_protocol": &"shield"}
	for skill_id: StringName in cues:
		check_eq(_route(router, BattleEvent.SKILL, 0, 0, skill_id), cues[skill_id], "%s cue" % skill_id)
	check_eq(_route(router, BattleEvent.BATTLE_START, BattleEvent.NONE, BattleEvent.FLAG_BOSS), &"boss", "boss stage sting")
	check_eq(_route(router, BattleEvent.HIT, 0, 0), Audio.catalog.fallback_attack_sfx, "a new battle forgets old combatants")


func test_real_battles_route_every_hit_to_its_attacker() -> void:
	var ids: Array[StringName] = [&"brask_ironvane", &"juno_starshot", &"lyra_prismcore", &"vex_hollowpoint"]
	var state := make_state(ids, 14, 8, 5)
	var loop := StageLoop.new(balance, catalog, state)
	var router := _router()
	var hits: int = 0
	var fallback: int = 0
	var missing := {}
	for _t: int in BATTLE_TICKS:
		loop.tick()
		for ev: Dictionary in loop.outbox:
			var sfx_name := router.route(ev)
			if sfx_name != &"" and not Audio.catalog.sfx.has(sfx_name):
				missing[sfx_name] = true
			if ev[BattleEvent.KEY_KIND] == BattleEvent.HIT:
				hits += 1
				if sfx_name == Audio.catalog.fallback_attack_sfx:
					fallback += 1
		loop.outbox.clear()
	check(hits > 100, "battles ran (%d hits)" % hits)
	check_eq(fallback, 0, "every hit (summons included) knows its attacker")
	check(missing.is_empty(), "every routed sound exists: %s" % str(missing.keys()))


func test_variants_never_repeat_back_to_back() -> void:
	var last: int = -1
	for _i: int in VARIANT_DRAWS:
		var pick := Audio.pick_variant(&"test_variants", 3)
		check(pick >= 0 and pick < 3, "variant in range")
		check(pick != last, "no immediate repeat")
		last = pick
	check_eq(Audio.pick_variant(&"test_single", 1), 0, "a single variant always plays")


func test_effects_in_one_frame_stack_quieter() -> void:
	Audio.set("_stack_frame", -1)
	var expected: int = 0
	for _i: int in 6:
		check_eq(int(Audio.stack_duck_db()), expected, "duck grows by sfx_stack_db per extra effect")
		expected = mini(expected + balance.sfx_stack_db, balance.sfx_stack_max_db)


func test_master_bus_has_a_limiter() -> void:
	var master := AudioServer.get_bus_index(&"Master")
	var found: bool = false
	for i: int in AudioServer.get_bus_effect_count(master):
		found = found or AudioServer.get_bus_effect(master, i) is AudioEffectHardLimiter
	check(found, "the desktop mix ends in a hard limiter")
