class_name ArtifactJournal
extends OverlayPanel
## The artifact journal (ARCHITECTURE.md section 3): what this save has discovered, kept apart
## from the pieces themselves. Every gear base is listed with how many artifacts of it were ever
## found (GameState.journal_bases), and every artifact effect with how often it was found
## (GameState.journal_effects); an effect not found yet keeps its name and sentence back.
## Selling, replacing, or losing a piece changes nothing here. Reads only; the counting is
## Artifacts.note_found. The Gear screen opens it (JOURNAL) and adds it beside itself in Overlays
## on first use.

const FRAME: Vector2 = Vector2(1240, 880)
const HEIGHT_SHARE: float = 0.92
const TILE_PX: float = 56.0
const TILE_WIDTH: float = 278.0
const TITLE_TEXT: String = "ARTIFACT JOURNAL"
const INTRO: String = "Every artifact your squad finds is noted here: its gear base and its effect. An entry stays for good, whatever happens to the piece."
const BASES_TITLE: String = "GEAR BASES"
const BASES_COUNT: String = "%d of %d found"
const EFFECTS_TITLE: String = "EFFECTS"
const EFFECTS_COUNT: String = "%d of %d discovered"
const FOUND_ONCE: String = "Found once"
const FOUND_TIMES: String = "Found %s times"
const NOT_FOUND: String = "Not found yet"
const UNKNOWN_NAME: String = "UNDISCOVERED"
const UNKNOWN_TEXT: String = "Find an artifact with this effect to learn what it does."

var _intro: Label
var _bases_head: HBoxContainer
var _bases: HFlowContainer
var _effects_head: HBoxContainer
var _effects: VBoxContainer


func title() -> String:
	return TITLE_TEXT


func frame_size() -> Vector2:
	var view := Layout.viewport_size() if is_inside_tree() else Vector2(1920, 1080)
	return Vector2(minf(FRAME.x, floorf(view.x * HEIGHT_SHARE)), minf(FRAME.y, floorf(view.y * HEIGHT_SHARE)))


func scrolls_on_desktop() -> bool:
	return true


func frame_surface() -> Control:
	var surface := Panel.new()
	surface.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_BG, 1.0),
		Color(ItemIcon.ARTIFACT_RED, 0.55), 1, RiftStyle.BEVEL_FRAME))
	return surface


func build() -> void:
	body.add_theme_constant_override(&"separation", 14)
	_intro = RiftStyle.para(INTRO, 20, RiftStyle.color(Palette.RIFT_TEXT_2))
	body.add_child(_intro)
	_bases_head = RiftKit.section_head("layers.svg", BASES_TITLE, "")
	body.add_child(_bases_head)
	_bases = HFlowContainer.new()
	_bases.name = "Bases"
	_bases.add_theme_constant_override(&"h_separation", 12)
	_bases.add_theme_constant_override(&"v_separation", 10)
	body.add_child(_bases)
	_effects_head = RiftKit.section_head("layers.svg", EFFECTS_TITLE, "")
	body.add_child(_effects_head)
	_effects = VBoxContainer.new()
	_effects.name = "Effects"
	_effects.add_theme_constant_override(&"separation", 8)
	body.add_child(_effects)


func apply_layout() -> void:
	title_label().add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_TEXT))
	RiftStyle.refit(self)
	if _built and visible and Game.state != null:
		rebuild()


## Changes when an entry does.
func content_key() -> String:
	var state := Game.state
	var parts := PackedStringArray()
	for def: GearDef in Data.catalog.gear:
		parts.append(str(Artifacts.base_count(state, def.id)))
	for def: ArtifactEffectDef in Data.catalog.artifact_effects:
		parts.append(str(Artifacts.effect_count(state, def.id)))
	return ",".join(parts)


func refresh() -> void:
	var state := Game.state
	var catalog := Data.catalog
	clear_children(_bases)
	clear_children(_effects)
	var tier := _artifact_tier(catalog)
	var found: int = 0
	for def: GearDef in _by_slot(catalog):
		var count := Artifacts.base_count(state, def.id)
		if count > 0:
			found += 1
		_bases.add_child(_base_tile(def, count, tier, catalog))
	_caption(_bases_head, BASES_COUNT % [found, catalog.gear.size()])
	var known: int = 0
	for def: ArtifactEffectDef in catalog.artifact_effects:
		var count := Artifacts.effect_count(state, def.id)
		if count > 0:
			known += 1
		_effects.add_child(_effect_row(def, count))
	_caption(_effects_head, EFFECTS_COUNT % [known, catalog.artifact_effects.size()])
	RiftStyle.refit(self)


## "Found once", "Found 12 times", or "Not found yet".
static func count_text(count: int) -> String:
	if count <= 0:
		return NOT_FOUND
	return FOUND_ONCE if count == 1 else FOUND_TIMES % UiFormat.short_text(count)


## The entries shown, by node name ("Base_arc_blade", "Effect_overcharge"), for tests.
func entry(node_name: String) -> Control:
	var node := _bases.find_child(node_name, false, false)
	if node == null or node.is_queued_for_deletion():
		node = _effects.find_child(node_name, false, false)
	return node as Control if node != null and not node.is_queued_for_deletion() else null


## An entry's words, top to bottom, joined by line breaks.
func entry_text(node_name: String) -> String:
	var node := entry(node_name)
	if node == null:
		return ""
	var out := PackedStringArray()
	for label: Node in node.find_children("*", "Label", true, false):
		out.append((label as Label).text)
	return "\n".join(out)


func bases_caption() -> String:
	return (_bases_head.get_node("Caption") as Label).text


func effects_caption() -> String:
	return (_effects_head.get_node("Caption") as Label).text


static func _caption(head: HBoxContainer, value: String) -> void:
	var label := head.get_node("Caption") as Label
	label.text = value
	label.visible = true


## The gear bases, weapons first, then armor, then accessories, each in catalog order.
static func _by_slot(catalog: Catalog) -> Array[GearDef]:
	var out: Array[GearDef] = []
	for slot: int in DefEnums.GearSlot.size():
		for def: GearDef in catalog.gear:
			if def.slot == slot:
				out.append(def)
	return out


## The rarity tier artifacts drop at (the first that carries a special effect).
static func _artifact_tier(catalog: Catalog) -> int:
	for rarity: RarityDef in catalog.rarities:
		if rarity.has_special_effect:
			return rarity.tier
	return catalog.rarities[catalog.rarities.size() - 1].tier


## One gear base: its picture with the artifact layers once found (an empty frame before), its
## name, its slot, and how often it was found.
func _base_tile(def: GearDef, count: int, tier: int, catalog: Catalog) -> PanelContainer:
	var seen := count > 0
	var box := PanelContainer.new()
	box.name = "Base_%s" % def.id
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.custom_minimum_size = Vector2(0.0 if Layout.narrow() else TILE_WIDTH, 0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL if Layout.narrow() else Control.SIZE_FILL
	box.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.96),
		Color(ItemIcon.ARTIFACT_RED, 0.5) if seen else RiftStyle.color(Palette.RIFT_BORDER), 1, RiftStyle.BEVEL_CARD, 10.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	box.add_child(row)
	var icon := ItemIcon.new(TILE_PX)
	if seen:
		var shown := GearItem.new()
		shown.def_id = def.id
		shown.slot = def.slot
		shown.tier = tier
		shown.special = true
		icon.show_item(shown, catalog)
	else:
		icon.show_empty(def.slot)
	row.add_child(icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override(&"separation", 0)
	row.add_child(words)
	var name_label := RiftStyle.para(def.display_name, 21, RiftStyle.color(Palette.RIFT_TEXT if seen else Palette.RIFT_TEXT_2))
	name_label.theme_type_variation = RiftStyle.NAME
	words.add_child(name_label)
	words.add_child(RiftStyle.text(UiFormat.slot_name(def.slot).to_upper(), RiftStyle.CAPS, 14, RiftStyle.color(Palette.RIFT_TEXT_2)))
	words.add_child(RiftStyle.para(count_text(count), 17, RiftStyle.color(Palette.RIFT_TEXT if seen else Palette.RIFT_TEXT_2)))
	box.tooltip_text = "%s (%s): %s as an artifact." % [def.display_name, UiFormat.slot_name(def.slot).to_lower(), count_text(count).to_lower()]
	return box


## One effect: its name and the sentence used everywhere (Artifacts.effect_text) once found;
## before that, only that there is one more to find.
func _effect_row(def: ArtifactEffectDef, count: int) -> PanelContainer:
	var seen := count > 0
	var box := PanelContainer.new()
	box.name = "Effect_%s" % def.id
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.96),
		Color(ItemIcon.ARTIFACT_RED, 0.5) if seen else RiftStyle.color(Palette.RIFT_BORDER), 1, RiftStyle.BEVEL_CARD, 10.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	box.add_child(row)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override(&"separation", 0)
	row.add_child(words)
	words.add_child(RiftStyle.text(def.display_name.to_upper() if seen else UNKNOWN_NAME, RiftStyle.CAPS, 19,
		RiftStyle.color(Palette.RIFT_TEXT if seen else Palette.RIFT_TEXT_2)))
	var sentence := Artifacts.effect_text(def)
	words.add_child(RiftStyle.para((sentence.left(1).to_upper() + sentence.substr(1) + ".") if seen else UNKNOWN_TEXT, 19,
		RiftStyle.color(Palette.RIFT_TEXT if seen else Palette.RIFT_TEXT_2)))
	if seen:
		# How it works and what it combines with, in the same words as the gear tooltips.
		words.add_child(RiftStyle.para(" ".join(Artifacts.effect_notes(def, Data.balance)), 17, RiftStyle.color(Palette.RIFT_TEXT_2)))
	var tally := RiftStyle.text(count_text(count), RiftStyle.BODY, 17, RiftStyle.color(Palette.RIFT_TEXT_2))
	tally.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tally)
	box.tooltip_text = "%s. %s.\n%s" % [Artifacts.effect_line(def), count_text(count), "\n".join(Artifacts.effect_notes(def, Data.balance))] if seen else UNKNOWN_TEXT
	return box
