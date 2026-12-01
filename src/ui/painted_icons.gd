class_name PaintedIcons
extends RefCounted
## The painted icons of the endgame pass (assets/ui/painted/<id>.webp, tools/comfy/gen_icons.py):
## currencies, materials, consumables (by ConsumableDef id), rift modifiers (by RiftModifierDef
## id), and the five constellations. An icon decorates words that already say the thing; a
## missing one simply leaves the words.

const DIR: String = "res://assets/ui/painted/"
const VOID_CORE: StringName = &"void_core"
const STAR_FRAGMENT: StringName = &"star_fragment"
const MYTHIC_ECHO: StringName = &"mythic_echo"
const MATERIALS: Array[StringName] = [&"scrap_plating", &"aether_coil", &"riftglass_shard"]
const REALMS: Array[StringName] = [&"realm_vanguard", &"realm_tempest", &"realm_fang", &"realm_hemlock", &"realm_oracle"]

static var _cache: Dictionary[StringName, Texture2D] = {}


static func texture(id: StringName) -> Texture2D:
	if not _cache.has(id):
		var path := DIR + String(id) + ".webp"
		_cache[id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _cache[id]


## One icon at `px`, or null when there is no painting for `id`.
static func rect(id: StringName, px: float) -> TextureRect:
	var art := texture(id)
	if art == null:
		return null
	var out := TextureRect.new()
	out.name = "Icon_%s" % id
	out.texture = art
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	out.custom_minimum_size = Vector2(px, px)
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return out


## A row of icons (those that exist), to sit beside or above the words that name them.
static func strip(ids: Array[StringName], px: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Icons"
	row.add_theme_constant_override(&"separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill(row, ids, px)
	return row


## Replaces a strip's icons.
static func fill(row: HBoxContainer, ids: Array[StringName], px: float) -> void:
	for child: Node in row.get_children():
		row.remove_child(child)
		child.queue_free()
	for id: StringName in ids:
		var icon := rect(id, px)
		if icon != null:
			row.add_child(icon)
	row.visible = row.get_child_count() > 0
