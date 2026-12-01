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
