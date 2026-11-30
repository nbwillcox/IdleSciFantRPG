extends RefCounted
## Art gallery manifest (ARCHITECTURE.md section 18): every image under res://assets (audio
## skipped), sorted into tabs. Art a definition points at (unit and enemy sprites, environment
## plates) takes its name, tags, and caption from that definition. Any other image falls back to
## its folder's tab and a name made from its file name, so new art lands in the gallery without
## editing this file. Used by tools/gen_gallery.gd and tests/test_gallery.gd.

const ASSETS_DIR: String = "res://assets/"
const SKIP_DIRS: PackedStringArray = ["res://assets/audio/"]
const IMAGE_EXTENSIONS: PackedStringArray = ["webp", "png", "jpg", "jpeg", "svg"]
const ART_DIR: String = "art/"

const HEROES: String = "heroes"
const ENEMIES: String = "enemies"
const BOSSES: String = "bosses"
const BACKGROUNDS: String = "backgrounds"
const GEAR: String = "gear"
const ICONS: String = "icons"
const BRAND: String = "brand"
const MORE: String = "more"

## Tabs in page order. `shape` tells the page how to frame the art.
const TABS: Array[Dictionary] = [
	{"id": HEROES, "label": "Heroes", "shape": "sprite",
		"blurb": "Every operative you can recruit, with their combat channel and tech flavor."},
	{"id": ENEMIES, "label": "Enemies", "shape": "sprite",
		"blurb": "The rift's regulars, in the order they start showing up."},
	{"id": BOSSES, "label": "Bosses", "shape": "sprite",
		"blurb": "The guardians who take turns holding the boss stages."},
	{"id": BACKGROUNDS, "label": "Backgrounds", "shape": "plate",
		"blurb": "Battlefield plates, in the order they unlock."},
	{"id": GEAR, "label": "Gear", "shape": "sprite",
		"blurb": "Painted art for each gear base. Every piece of a base shares it, whatever its rarity."},
	{"id": ICONS, "label": "Icons", "shape": "icon",
		"blurb": "Hand-drawn interface icons."},
	{"id": BRAND, "label": "Brand", "shape": "brand",
		"blurb": "The game icon and the splash screen you see while it starts."},
	{"id": MORE, "label": "More", "shape": "sprite",
		"blurb": "Other art made for the game."},
]

const MYTHIC_ORDER: int = 1000000 ## Mythic bosses and relics list after everything else in their tabs.

## Tab for images no definition points at, by folder (first matching prefix wins).
const FOLDER_TABS: Array[Array] = [
	["res://assets/sprites/units/", HEROES],
	["res://assets/sprites/enemies/", ENEMIES],
	["res://assets/bg/", BACKGROUNDS],
	["res://assets/gear/", GEAR],
	["res://assets/ui/", ICONS],
	["res://assets/brand/", BRAND],
]


## Every gallery image path under res://assets, sorted.
static func image_paths() -> PackedStringArray:
	var out := PackedStringArray()
	_scan(ASSETS_DIR, out)
	out.sort()
	return out


## {"tabs": [{id, label, shape, blurb, items: [...]}, ...]}; empty tabs are left out. Each item:
## id, name, tab, path (res://), file (relative to the page), width, height, tags, skills, text.
static func build(catalog: Catalog) -> Dictionary:
	var by_path: Dictionary[String, Dictionary] = _catalog_items(catalog)
	var extras: Array[Dictionary] = []
	for path: String in image_paths():
		if by_path.has(path):
			continue
		extras.append(_item(path, _folder_tab(path), path.get_file().get_basename().capitalize(), [], [], "", 0))
	var tabs: Array[Dictionary] = []
	for tab: Dictionary in TABS:
		var items: Array[Dictionary] = []
		for item: Dictionary in by_path.values():
			if item["tab"] == tab["id"]:
				items.append(item)
		items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a["order"] < b["order"] if a["order"] != b["order"] else a["path"] < b["path"])
		for item: Dictionary in extras:
			if item["tab"] == tab["id"]:
				items.append(item)
		if items.is_empty():
			continue
		for item: Dictionary in items:
			item.erase("order")
		var entry := tab.duplicate()
		entry["items"] = items
		tabs.append(entry)
	return {"tabs": tabs}


## The tab an image lands in when no definition points at it.
static func _folder_tab(path: String) -> String:
	for rule: Array in FOLDER_TABS:
		if path.begins_with(str(rule[0])):
			return str(rule[1])
	return MORE


static func _catalog_items(catalog: Catalog) -> Dictionary[String, Dictionary]:
	var out: Dictionary[String, Dictionary] = {}
	for i: int in catalog.units.size():
		var def: UnitDef = catalog.units[i]
		if def.sprite != null:
			out[def.sprite.resource_path] = _item(def.sprite.resource_path, HEROES, def.display_name,
				[_channel(def.channel), _flavor(def.flavor)], _skill_names(def.skills), def.flavor_text, i)
	for i: int in catalog.enemies.size():
		var def: EnemyDef = catalog.enemies[i]
		if def.sprite == null:
			continue
		if def.is_boss:
			out[def.sprite.resource_path] = _item(def.sprite.resource_path, BOSSES, def.display_name,
				["Boss", _channel(def.channel)], _skill_names(def.skills), def.flavor_text, i)
		else:
			# Enemies list in the order they join the spawn table.
			var from_stage: int = maxi(def.min_stage, 1)
			out[def.sprite.resource_path] = _item(def.sprite.resource_path, ENEMIES, def.display_name,
				[_channel(def.channel), "Stage %d+" % from_stage], _skill_names(def.skills), def.flavor_text,
				from_stage * catalog.enemies.size() + i)
	for i: int in catalog.environments.size():
		var def: EnvironmentDef = catalog.environments[i]
		if def.plate == null:
			continue
		var unlock: String = "Stage %d+" % def.unlock_stage if def.unlock_stage > 1 else "From the start"
		out[def.plate.resource_path] = _item(def.plate.resource_path, BACKGROUNDS, def.display_name,
			[String(def.music_family).capitalize(), unlock], [], def.flavor_text,
			def.unlock_stage * catalog.environments.size() + i)
	for i: int in catalog.gear.size():
		var gear: GearDef = catalog.gear[i]
		var art := GearArt.path(gear.id)
		if ResourceLoader.exists(art):
			out[art] = _item(art, GEAR, gear.display_name, [_slot(gear.slot)], [], "",
				gear.slot * catalog.gear.size() + i)
	if catalog.mythic_roster != null:
		var mythics := catalog.mythic_roster.mythics
		for i: int in mythics.size():
			var mythic: MythicDef = mythics[i]
			var def := mythic.enemy
			if def.sprite != null:
				out[def.sprite.resource_path] = _item(def.sprite.resource_path, BOSSES, def.display_name,
					["Mythic", mythic.title, _channel(def.channel)], _skill_names(def.skills), mythic.lore,
					MYTHIC_ORDER + i)
			for j: int in mythic.relics.size():
				var relic: RelicDef = mythic.relics[j]
				var icon := GearArt.path(relic.id)
				if ResourceLoader.exists(icon):
					out[icon] = _item(icon, GEAR, relic.display_name, ["Mythic relic", _slot(relic.slot), relic.power.display_name],
						[], relic.flavor_text, MYTHIC_ORDER + i * mythic.relics.size() + j)
	return out


static func _item(path: String, tab: String, display_name: String, tags: Array, skills: Array,
		text: String, order: int) -> Dictionary:
	var size := _image_size(path)
	return {
		"id": path.get_file().get_basename(),
		"name": display_name,
		"tab": tab,
		"path": path,
		"file": ART_DIR + tab + "/" + path.get_file(),
		"width": size.x,
		"height": size.y,
		"tags": tags,
		"skills": skills,
		"text": text.strip_edges(),
		"order": order,
	}


## Size of the imported texture (no warnings, unlike loading the source file as an Image).
static func _image_size(path: String) -> Vector2i:
	var texture := load(path) as Texture2D
	return Vector2i(texture.get_width(), texture.get_height()) if texture != null else Vector2i.ZERO


static func _slot(slot: DefEnums.GearSlot) -> String:
	return String(DefEnums.GearSlot.keys()[slot]).capitalize()


static func _channel(channel: DefEnums.Channel) -> String:
	return String(DefEnums.Channel.keys()[channel]).capitalize()


static func _flavor(flavor: DefEnums.Flavor) -> String:
	return String(DefEnums.Flavor.keys()[flavor]).capitalize()


static func _skill_names(skills: Array[SkillDef]) -> Array:
	var out: Array = []
	for skill: SkillDef in skills:
		if skill != null and not skill.display_name.is_empty():
			out.append(skill.display_name)
	return out


static func _scan(dir_path: String, out: PackedStringArray) -> void:
	if dir_path in SKIP_DIRS:
		return
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for file: String in dir.get_files():
		if file.get_extension().to_lower() in IMAGE_EXTENSIONS:
			out.append(dir_path + file)
	for sub: String in dir.get_directories():
		_scan(dir_path + sub + "/", out)
