extends "res://tests/test_case.gd"
## Art gallery (ARCHITECTURE.md section 18): every image under assets/ reaches the gallery,
## catalog art lands in the right tab under its in-game name, the page ships, and the menus link it.

const Manifest = preload("res://tools/gallery/gallery_manifest.gd")
const TITLE_SCENE: String = "res://src/scenes/title.tscn"
const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"


func _items(manifest: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for tab: Dictionary in manifest["tabs"]:
		for item: Dictionary in tab["items"]:
			out.append(item)
	return out


func _item_for(manifest: Dictionary, path: String) -> Dictionary:
	for item: Dictionary in _items(manifest):
		if item["path"] == path:
			return item
	return {}


func test_every_asset_image_is_in_the_gallery_once() -> void:
	var paths := Manifest.image_paths()
	check(paths.size() >= 40, "found the game's art (%d images)" % paths.size())
	for path: String in paths:
		check(not path.begins_with("res://assets/audio/"), "%s is not audio" % path)
	var seen: Dictionary[String, int] = {}
	for item: Dictionary in _items(Manifest.build(catalog)):
		seen[str(item["path"])] = seen.get(str(item["path"]), 0) + 1
	for path: String in paths:
		check_eq(seen.get(path, 0), 1, "%s appears once" % path)
	check_eq(seen.size(), paths.size(), "nothing but asset images")


func test_catalog_art_lands_in_its_tab_with_its_name() -> void:
	var manifest := Manifest.build(catalog)
	for def: UnitDef in catalog.units:
		var item := _item_for(manifest, def.sprite.resource_path)
		check_eq(item.get("tab"), Manifest.HEROES, "%s is a hero" % def.id)
		check_eq(item.get("name"), def.display_name, "%s shows its in-game name" % def.id)
		check(not str(item.get("text", "")).is_empty(), "%s has its flavor text" % def.id)
	for def: EnemyDef in catalog.enemies:
		var item := _item_for(manifest, def.sprite.resource_path)
		check_eq(item.get("tab"), Manifest.BOSSES if def.is_boss else Manifest.ENEMIES, "%s tab" % def.id)
		check_eq(item.get("name"), def.display_name, "%s name" % def.id)
	for def: EnvironmentDef in catalog.environments:
		var item := _item_for(manifest, def.plate.resource_path)
		check_eq(item.get("tab"), Manifest.BACKGROUNDS, "%s is a background" % def.id)
		check_eq(item.get("name"), def.display_name, "%s name" % def.id)
	for def: GearDef in catalog.gear:
		if not GearArt.has_art(def.id):
			continue
		var item := _item_for(manifest, GearArt.path(def.id))
		check_eq(item.get("tab"), Manifest.GEAR, "%s art is gear" % def.id)
		check_eq(item.get("name"), def.display_name, "%s name" % def.id)
	var tab_ids: Array[String] = []
	for tab: Dictionary in manifest["tabs"]:
		tab_ids.append(str(tab["id"]))
	var expected: Array[String] = [Manifest.HEROES, Manifest.ENEMIES, Manifest.BOSSES, Manifest.BACKGROUNDS,
		Manifest.GEAR, Manifest.ICONS, Manifest.BRAND]
	check_eq(tab_ids, expected, "tabs in page order, empty ones left out")


func test_items_are_complete_and_files_do_not_collide() -> void:
	var files: Dictionary[String, bool] = {}
	for tab: Dictionary in Manifest.build(catalog)["tabs"]:
		var ids: Dictionary[String, bool] = {}
		for item: Dictionary in tab["items"]:
			var file := str(item["file"])
			check(not str(item["name"]).is_empty(), "%s has a name" % file)
			check(int(item["width"]) > 0 and int(item["height"]) > 0, "%s has a size" % file)
			check(file.begins_with("art/%s/" % tab["id"]), "%s sits in its tab folder" % file)
			check(not files.has(file), "%s is unique" % file)
			check(not ids.has(str(item["id"])), "%s id is unique in its tab" % item["id"])
			files[file] = true
			ids[str(item["id"])] = true


func test_new_art_falls_back_to_its_folder_tab() -> void:
	check_eq(Manifest._folder_tab("res://assets/sprites/units/new_hero.webp"), Manifest.HEROES, "new unit sprite")
	check_eq(Manifest._folder_tab("res://assets/sprites/enemies/new_foe.png"), Manifest.ENEMIES, "new enemy sprite")
	check_eq(Manifest._folder_tab("res://assets/bg/new_zone.webp"), Manifest.BACKGROUNDS, "new plate")
	check_eq(Manifest._folder_tab("res://assets/gear/new_blade.png"), Manifest.GEAR, "new gear art")
	check_eq(Manifest._folder_tab("res://assets/ui/icons/new.svg"), Manifest.ICONS, "new icon")
	check_eq(Manifest._folder_tab("res://assets/brand/logo.png"), Manifest.BRAND, "new brand art")
	check_eq(Manifest._folder_tab("res://assets/key_art/poster.png"), Manifest.MORE, "anything else")


func test_gallery_page_and_deploy_step_ship() -> void:
	for file: String in ["index.html", "gallery.css", "gallery.js"]:
		check(FileAccess.file_exists("res://web/gallery/" + file), "web/gallery/%s exists" % file)
	var html := FileAccess.get_file_as_string("res://web/gallery/index.html")
	check(html.contains("art.js") and html.contains("gallery.js"), "page loads the manifest and script")
	var workflow := FileAccess.get_file_as_string("res://.github/workflows/pages.yml")
	check(workflow.contains("res://tools/gen_gallery.gd") and workflow.contains("build/web/gallery"),
		"every deploy rebuilds the gallery")


func test_menus_link_the_gallery() -> void:
	check_eq(GalleryLink.url(), GalleryLink.PAGES_URL, "desktop builds open the live gallery")
	var tree := Engine.get_main_loop() as SceneTree
	var title: Control = (load(TITLE_SCENE) as PackedScene).instantiate()
	tree.root.add_child(title)
	var button: Button = title.get("_gallery")
	check(button != null and button.text == GalleryLink.BUTTON_TEXT, "title menu has Art Gallery")
	var title_settings: OverlayPanel = title.get("_settings")
	title_settings.open()
	check(not (title_settings.get("_gallery") as Button).visible, "title Settings leaves it to the menu")
	title_settings.close()
	title.get_parent().remove_child(title)
	title.free()
	var battle: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	tree.root.add_child(battle)
	var settings: OverlayPanel = battle.get_node("Overlays/Settings")
	settings.open()
	check((settings.get("_gallery") as Button).visible, "in-game menu has Art Gallery")
	settings.close()
	Game.stop()
	battle.get_parent().remove_child(battle)
	battle.free()
