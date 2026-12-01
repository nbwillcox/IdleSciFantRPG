extends "res://tests/test_case.gd"
## The endgame pass's painted art and sounds (ARCHITECTURE.md section 21, changes 89 and 90):
## the rift's three skies show only inside a rift, the Constellation map has its backdrop, and
## every new sound is a real cue in the catalog.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const PLATES: Array[String] = ["rift_ember", "rift_void", "rift_abyss", "constellation_backdrop"]
const SOUNDS: Array[StringName] = [&"menu_open", &"menu_confirm", &"menu_cancel", &"item_heal", &"item_revive", &"item_bomb", &"rift_open",
	&"rift_close", &"transcend", &"star_buy", &"forge_ok", &"forge_fail", &"mastery", &"awaken", &"lore", &"expedition_back"]
const PLATE_BUDGET: int = 160 * 1024


func test_the_extra_plates_are_real_and_small() -> void:
	for id: String in PLATES:
		var path := "res://assets/bg/extra/%s.webp" % id
		var plate := load(path) as Texture2D
		check(plate != null and plate.get_width() == 1600 and plate.get_height() == 900, "%s is a 1600 x 900 plate" % id)
		check(FileAccess.get_file_as_bytes(path).size() <= PLATE_BUDGET, "%s is within its size budget" % id)
	check(StarMap.BACKDROP != null, "the Constellation map has a backdrop")


func test_a_plate_layer_shows_an_override_in_place_of_its_environment() -> void:
	var layer := PlateLayer.new()
	layer.show_env(catalog.environments[0])
	check(layer.override == null, "an ordinary layer shows its environment")
	var backdrop := EnvBackdrop.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(backdrop)
	var sky := load("res://assets/bg/extra/rift_void.webp") as Texture2D
	check(backdrop.override_plate() == null, "the battle's backdrop starts with none")
	backdrop.show_override(sky)
	check(backdrop.override_plate() == sky, "inside a rift it shows the rift's sky")
	backdrop.show_override(null)
	check(backdrop.override_plate() == null, "and the environment again once the rift is left")
	backdrop.free()
	layer.free()


func test_every_new_sound_is_in_the_catalog() -> void:
	for cue: StringName in SOUNDS:
		check(Audio.catalog.sfx.has(cue) and Audio.catalog.sfx[cue] != null, "%s is a real cue" % cue)
	var router := SfxRouter.new(Audio.catalog, catalog, balance.rare_drop_tier)
	var revive: StringName = &""
	var bomb: StringName = &""
	var heal: StringName = &""
	for def: ConsumableDef in catalog.consumables:
		if def.kind == ConsumableDef.Kind.REVIVE_PCT:
			revive = def.id
		elif def.kind == ConsumableDef.Kind.DAMAGE_ALL_PCT:
			bomb = def.id
		elif def.kind == ConsumableDef.Kind.HEAL_PCT:
			heal = def.id
	for pair: Array in [[revive, &"item_revive"], [bomb, &"item_bomb"], [heal, &"item_heal"]]:
		var ev := BattleEvent.make(BattleEvent.ITEM, 0, 0, 0, 0, 0)
		ev[BattleEvent.KEY_DEF] = pair[0]
		check_eq(router.route(ev), pair[1], "%s plays %s" % [pair[0], pair[1]])
	check_eq(router.route(BattleEvent.make(BattleEvent.TRANSCEND, 0, 0, 0, 3, 0)), &"transcend", "a transcendence has its own cue")
	check_eq(router.route(BattleEvent.make(BattleEvent.ASCEND, 0, 0, 0, 3, 0)), &"ascend", "an ascension keeps its own")


func test_every_painted_icon_exists_and_is_small() -> void:
	var ids: Array[StringName] = [PaintedIcons.VOID_CORE, PaintedIcons.STAR_FRAGMENT, PaintedIcons.MYTHIC_ECHO]
	ids.append_array(PaintedIcons.MATERIALS)
	ids.append_array(PaintedIcons.REALMS)
	for def: ConsumableDef in catalog.consumables:
		ids.append(def.id)
	for def: RiftModifierDef in catalog.rift_modifiers:
		ids.append(def.id)
	check_eq(ids.size(), 28, "twenty-eight painted icons are asked for")
	check_eq(PaintedIcons.MATERIALS.size(), Materials.GRADES, "one per material grade")
	check_eq(PaintedIcons.REALMS.size(), StarNodeDef.Realm.size(), "one per constellation")
	for id: StringName in ids:
		var art := PaintedIcons.texture(id)
		check(art != null and art.get_width() == 128 and art.get_height() == 128, "%s is a 128 px icon" % id)
		check(FileAccess.get_file_as_bytes(PaintedIcons.DIR + String(id) + ".webp").size() <= 16 * 1024, "%s is small" % id)
	check(PaintedIcons.rect(&"no_such_icon", 32.0) == null, "a missing icon is simply absent")
	var strip := PaintedIcons.strip([&"void_core", &"no_such_icon", &"aether_coil"], 32.0)
	check_eq(strip.get_child_count(), 2, "a strip holds the icons that exist")
	PaintedIcons.fill(strip, [], 32.0)
	check(not strip.visible, "and hides when it has none")
	strip.free()


func test_modes_with_music_of_their_own_play_over_the_environment() -> void:
	for family: StringName in [Audio.RIFT_FAMILY, Audio.GAUNTLET_FAMILY, Audio.CONSTELLATION_FAMILY]:
		var tracks := Audio.catalog.tracks_for(family)
		check_eq(tracks.size(), 1, "%s has a track" % family)
		check(FileAccess.file_exists(tracks[0].stream_path), "%s's file is there" % family)
	var before := Audio.mode_family()
	Audio.set_mode_family(Audio.RIFT_FAMILY)
	check_eq(Audio.call("_base_family"), Audio.RIFT_FAMILY, "inside a rift the rift's family is what plays between bosses")
	Audio.set_mode_family(&"no_such_family")
	check(Audio.call("_base_family") != &"no_such_family", "a family without a track falls back to the environment's")
	Audio.set_mode_family(before)
