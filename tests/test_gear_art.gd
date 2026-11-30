extends "res://tests/test_case.gd"
## Gear art (ARCHITECTURE.md section 18, "Gear art"): the extracted icons and their manifest,
## art chosen by gear base id only, the shared ItemIcon with its artifact layers read from the
## item's own flag, fallbacks and diagnostics for missing art, the Gear screen and tooltips using
## it, and the artifact rules the art must not touch (saves, sales, ascension keeping).
##
## Tests that wait for a frame are coroutines (the runner awaits them).

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const MANIFEST: String = "res://art/gear_icons/manifest.json"
const MAPPING: String = "res://tools/gear_icons/mapping.json"
const ARTIFACT_TIER: int = 6
const ICON_SIDE: int = 256


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for _i: int in count:
		await _tree().process_frame


func _json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	check(not text.is_empty(), "%s reads" % path)
	var data: Variant = JSON.parse_string(text)
	return data if data is Dictionary else {}


func _item(gear_id: StringName, tier: int, uid: int) -> GearItem:
	var rng := RandomNumberGenerator.new()
	rng.seed = uid
	return LootRoller.make_item(catalog.find_gear(gear_id), catalog.rarity(tier), 20, uid, rng, balance)


## Width and height from a PNG's IHDR (no image decode, so no editor warnings).
func _png_size(path: String) -> Vector2i:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 24 or bytes.slice(1, 4).get_string_from_ascii() != "PNG":
		return Vector2i.ZERO
	bytes = bytes.slice(16, 24)
	bytes.reverse()
	return Vector2i(bytes.decode_u32(4), bytes.decode_u32(0))


func test_manifest_lists_every_extracted_icon() -> void:
	var manifest := _json(MANIFEST)
	var sheets: Array = manifest.get("sheets", [])
	check_eq(sheets.size(), 8, "eight sheets are configured")
	check_eq(int(manifest.get("expected_icon_count", 0)), 192, "the full set is 192 icons")
	var found := 0
	for sheet: Dictionary in sheets:
		if sheet["source"] != null:
			found += 1
			check(FileAccess.file_exists("res://" + str(sheet["source"])), "%s source is kept" % sheet["id"])
			check_eq(int(sheet["icons"]), 24, "%s gives 24 icons" % sheet["id"])
	var icons: Array = manifest.get("icons", [])
	check_eq(icons.size(), found * 24, "one icon per cell of every sheet found")
	check_eq(int(manifest.get("icon_count", 0)), icons.size(), "the count matches the list")
	var ids: Dictionary[String, bool] = {}
	for icon: Dictionary in icons:
		var id := str(icon["id"])
		check(not ids.has(id), "%s is listed once" % id)
		ids[id] = true
		check_eq(id, "%s_r%02d_c%02d" % [icon["sheet"], icon["row"], icon["column"]], "%s name follows its cell" % id)
		check_eq(str(icon["output"]), "art/gear_icons/%s.png" % id, "%s output path" % id)
		check_eq(_png_size("res://" + str(icon["output"])), Vector2i(ICON_SIDE, ICON_SIDE), "%s is 256 x 256" % id)
		var cell: Array = icon["cell"]
		var bounds: Array = icon["bounds"]
		check(int(bounds[2]) > int(bounds[0]) and int(bounds[3]) > int(bounds[1]), "%s has bounds" % id)
		check(not str(icon["type"]).is_empty() and not str(icon["description"]).is_empty(), "%s is described" % id)
		check(int(cell[2]) - int(cell[0]) > 0, "%s has a cell" % id)


func test_cells_cover_each_sheet_exactly() -> void:
	var by_sheet: Dictionary[String, Array] = {}
	for icon: Dictionary in _json(MANIFEST).get("icons", []):
		var cells: Array = by_sheet.get_or_add(str(icon["sheet"]), [])
		cells.append(icon)
	check(not by_sheet.is_empty(), "some sheets were extracted")
	for sheet: String in by_sheet:
		var cells: Array = by_sheet[sheet]
		var size: Array = cells[0]["source_size"]
		var area := 0
		for icon: Dictionary in cells:
			var c: Array = icon["cell"]
			var col := int(icon["column"]) - 1
			var row := int(icon["row"]) - 1
			# round(column x width / 8) and round(row x height / 3), half up.
			check_eq(int(c[0]), floori(col * float(size[0]) / 8.0 + 0.5), "%s left edge" % icon["id"])
			check_eq(int(c[3]), floori((row + 1) * float(size[1]) / 3.0 + 0.5), "%s bottom edge" % icon["id"])
			area += (int(c[2]) - int(c[0])) * (int(c[3]) - int(c[1]))
		check_eq(area, int(size[0]) * int(size[1]), "%s cells cover every pixel once" % sheet)


func test_every_gear_base_is_mapped_by_its_id() -> void:
	var mapping: Dictionary = _json(MAPPING).get("gear", {})
	var manifest := _json(MANIFEST)
	var icon_ids: Dictionary[String, bool] = {}
	for icon: Dictionary in manifest.get("icons", []):
		icon_ids[str(icon["id"])] = true
	for def: GearDef in catalog.gear:
		check(mapping.has(String(def.id)), "%s has a mapping entry" % def.id)
		var entry: Dictionary = mapping.get(String(def.id), {})
		if entry.get("icon") == null:
			check(not str(entry.get("pending", "")).is_empty(), "%s says which sheet it waits for" % def.id)
			check(not GearArt.has_art(def.id), "%s ships no stale art" % def.id)
			continue
		check(icon_ids.has(str(entry["icon"])), "%s maps to an extracted icon" % def.id)
		check(GearArt.has_art(def.id), "%s art ships at %s" % [def.id, GearArt.path(def.id)])
		check_eq(GearArt.texture(def.id).get_width(), ICON_SIDE, "%s art is 256 px" % def.id)
	for def_id: String in ["arc_blade", "sigil_revolver", "rivet_maul", "rune_harness", "brass_cuirass", "ion_band"]:
		check(GearArt.has_art(StringName(def_id)), "%s has painted art" % def_id)


func test_art_follows_the_base_not_rarity_flag_or_instance() -> void:
	var plain := _item(&"sigil_revolver", 1, 501)
	var second := _item(&"sigil_revolver", 4, 502)
	var artifact := _item(&"sigil_revolver", ARTIFACT_TIER, 503)
	check(plain.uid != second.uid, "two Sigil Revolvers are two pieces")
	var icons: Array[ItemIcon] = []
	for item: GearItem in [plain, second, artifact]:
		var icon := ItemIcon.new(64.0)
		icon.show_item(item, catalog)
		icons.append(icon)
	for icon: ItemIcon in icons:
		check(icon.is_painted(), "painted art")
		check(icon.art_texture() == GearArt.texture(&"sigil_revolver"), "the base's one texture")
		check_eq(icon.art_modulate(), Color.WHITE, "art keeps its own colours (no rarity tint)")
	# Showing the same piece again never picks different art.
	icons[0].show_item(plain, catalog)
	check(icons[0].art_texture() == GearArt.texture(&"sigil_revolver"), "stable on refresh")
	for icon: ItemIcon in icons:
		icon.free()


func test_artifact_layers_follow_the_flag_only() -> void:
	# Ember Sigil's art is a red crystal; an ordinary one is not an artifact.
	var red_art := _item(&"ember_sigil", 2, 601)
	check(not red_art.is_artifact(), "red art, ordinary piece")
	# Arc Blade's art is cyan; a glowing one is an artifact.
	var cyan_artifact := _item(&"arc_blade", ARTIFACT_TIER, 602)
	check(cyan_artifact.is_artifact(), "cyan art, artifact piece")
	# The flag alone decides, whatever the rarity says.
	var flagged := _item(&"arc_blade", 1, 603)
	flagged.special = true
	var unflagged := _item(&"arc_blade", ARTIFACT_TIER, 604)
	unflagged.special = false
	var cases: Array = [[red_art, false], [cyan_artifact, true], [flagged, true], [unflagged, false]]
	for case: Array in cases:
		var item: GearItem = case[0]
		var icon := ItemIcon.new(64.0)
		icon.show_item(item, catalog)
		check_eq(icon.artifact_shown(), case[1], "%s tier %d special %s" % [item.def_id, item.tier, item.special])
		check_eq(icon.custom_minimum_size, Vector2(64, 64), "the square never grows")
		icon.free()


func test_missing_art_falls_back_and_is_marked_in_debug() -> void:
	var was := GearArt.diagnostics
	var unknown := _item(&"arc_blade", 2, 701)
	unknown.def_id = &"prototype_lance"
	var hostile := _item(&"arc_blade", 2, 702)
	hostile.def_id = &"../../project"
	for item: GearItem in [unknown, hostile]:
		check(not GearArt.has_art(item.def_id), "%s has no art" % item.def_id)
		GearArt.diagnostics = true
		var icon := ItemIcon.new(64.0)
		icon.show_item(item, catalog)
		check(not icon.is_painted(), "falls back to a line icon")
		check(icon.art_texture() != null, "the weapon slot's line icon shows")
		check(icon.diagnostic_shown(), "debug builds mark the missing art")
		GearArt.diagnostics = false
		icon.show_item(item, catalog)
		check(not icon.diagnostic_shown(), "release builds show the plain fallback")
		icon.free()
	GearArt.diagnostics = was
	var painted := ItemIcon.new(64.0)
	painted.show_item(_item(&"arc_blade", 2, 703), catalog)
	check(not painted.diagnostic_shown(), "painted art is never marked")
	painted.show_empty(DefEnums.GearSlot.ARMOR)
	check(not painted.diagnostic_shown() and not painted.is_painted(), "an empty slot is neither")
	painted.free()


func test_saves_carry_no_art_and_reload_the_same_picture() -> void:
	var state := make_state(first_ids(balance.party_size), 10, 1, 77)
	var items := [_item(&"sigil_revolver", 2, 801), _item(&"sigil_revolver", ARTIFACT_TIER, 802), _item(&"ember_sigil", 3, 803)]
	for item: GearItem in items:
		state.inventory.items.append(item)
	state.roster[0].gear[DefEnums.GearSlot.WEAPON] = _item(&"rivet_maul", ARTIFACT_TIER, 804)
	var dict := state.to_dict()
	var expected_keys := ["uid", "def", "slot", "main_stat", "main_ability", "tier", "ilvl", "main",
		"affix_abilities", "affix_values", "special"]
	var keys: Array = ((dict["gear"] as Array)[0] as Dictionary).keys()
	keys.sort()
	expected_keys.sort()
	check_eq(keys, expected_keys, "a saved piece keeps the same fields (no art in the save)")
	var copy := GameState.from_dict(JSON.parse_string(JSON.stringify(dict)))
	check_eq(copy.inventory.items.size(), 3, "every piece reloads")
	for i: int in items.size():
		var before: GearItem = items[i]
		var after: GearItem = copy.inventory.items[i]
		check_eq(after.uid, before.uid, "same piece")
		check_eq(after.is_artifact(), before.is_artifact(), "artifact flag survives")
		var a := ItemIcon.new(64.0)
		var b := ItemIcon.new(64.0)
		a.show_item(before, catalog)
		b.show_item(after, catalog)
		check(a.art_texture() == b.art_texture() and a.artifact_shown() == b.artifact_shown(), "same picture after reload")
		a.free()
		b.free()
	check(copy.roster[0].gear[DefEnums.GearSlot.WEAPON].is_artifact(), "worn artifact reloads as one")


func test_artifact_keeping_starts_with_the_sixth_ascension() -> void:
	# Keeping checks the count before it rises: ascending from 4 (the fifth ascension) resets
	# worn artifacts; ascending from 5 (the sixth) is the first that keeps them.
	check_eq(balance.keep_artifacts_ascensions, 5, "the threshold")
	var state := make_state(first_ids(balance.party_size), balance.ascension_min_level, 1, 99)
	state.ascension.count = balance.keep_artifacts_ascensions - 1
	var worn := _item(&"arc_blade", ARTIFACT_TIER, 901)
	state.roster[0].gear[DefEnums.GearSlot.WEAPON] = worn
	check(AscensionRules.ascend(state, balance, catalog) >= 0, "fifth ascension")
	check_eq(state.ascension.count, 5, "five ascensions done")
	check(state.roster[0].gear[DefEnums.GearSlot.WEAPON] == null, "the fifth still resets worn artifacts")
	check(Selling.keeps_artifacts(state, balance), "keeping is now unlocked")
	state.roster[0].gear[DefEnums.GearSlot.WEAPON] = worn
	for unit: Unit in state.roster:
		unit.level = balance.ascension_min_level
	check(AscensionRules.ascend(state, balance, catalog) >= 0, "sixth ascension")
	check(state.roster[0].gear[DefEnums.GearSlot.WEAPON] == worn, "the sixth keeps the worn artifact")


func test_artifact_sales_skip_worn_pieces_and_leave_automation_off() -> void:
	var state := make_state(first_ids(balance.party_size), 30, 1, 55)
	var worn := _item(&"arc_blade", ARTIFACT_TIER, 1001)
	state.roster[0].gear[DefEnums.GearSlot.WEAPON] = worn
	var bag := _item(&"ember_sigil", ARTIFACT_TIER, 1002)
	var red_ordinary := _item(&"ember_sigil", 2, 1003)
	state.inventory.items.append_array([bag, red_ordinary])
	var eligible := Selling.eligible(state, true, catalog, balance)
	check_eq(eligible.size(), 1, "only the bag artifact")
	check(eligible[0] == bag, "the worn artifact and red-art ordinary piece are not artifacts for sale")
	check(not state.auto_sell_artifacts, "auto-selling artifacts stays off")
	var uids := PackedInt32Array([bag.uid])
	var first := Selling.sell_confirmed(state, uids, true, catalog, balance)
	check_eq(first[0], 1, "the confirmed sale sells once")
	var again := Selling.sell_confirmed(state, uids, true, catalog, balance)
	check_eq(again[0], -1, "repeating it sells nothing (the set changed)")
	check(state.roster[0].gear[DefEnums.GearSlot.WEAPON] == worn, "the worn artifact stays on")


## The Gear screen shows every piece through ItemIcon: duplicates stay two rows with one art,
## artifacts carry the layers and the ARTIFACT badge, and tooltips show the picture.
func test_gear_screen_uses_item_icons() -> void:
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	Game.stop()
	var saved_state := Game.state
	var saved_loop := Game.loop
	var state := make_state(first_ids(balance.party_size), 20, 1, 31)
	var revolver_a := _item(&"sigil_revolver", 2, 1101)
	var revolver_b := _item(&"sigil_revolver", 2, 1102)
	var artifact := _item(&"arc_blade", ARTIFACT_TIER, 1103)
	var armor := _item(&"brass_cuirass", 3, 1104)
	state.inventory.items.append_array([revolver_a, revolver_b, artifact, armor])
	state.roster[0].gear[DefEnums.GearSlot.ACCESSORY] = _item(&"ember_sigil", ARTIFACT_TIER, 1105)
	Game.state = state
	Game.loop = StageLoop.new(balance, catalog, state)
	var gear: OverlayPanel = view.get_node("Overlays/Gear")
	gear.open()
	await _frames(3)
	var row_a: GearRow = gear.call("row_for", revolver_a.uid)
	var row_b: GearRow = gear.call("row_for", revolver_b.uid)
	check(row_a != null and row_b != null and row_a != row_b, "two Sigil Revolvers, two rows")
	if row_a != null and row_b != null:
		check(row_a.icon().art_texture() == row_b.icon().art_texture(), "sharing one base icon")
		check(not row_a.icon().artifact_shown() and not row_a.artifact_badge_shown(), "ordinary row: no artifact layers")
		check_eq(row_a.icon().size, Vector2(GearRow.TILE_PX, GearRow.TILE_PX), "the icon keeps its square")
	var art_row: GearRow = gear.call("row_for", artifact.uid)
	if art_row != null:
		check(art_row.icon().artifact_shown() and art_row.artifact_badge_shown(), "artifact row: layers and badge")
		check_eq(art_row.icon().size, Vector2(GearRow.TILE_PX, GearRow.TILE_PX), "same square for an artifact")
		var tip: Control = art_row.call("_make_custom_tooltip", art_row.tooltip_text)
		check(tip != null and tip.find_child("ArtifactBadge", true, false) != null, "tooltip shows the ARTIFACT badge")
		var words := tip.find_child("Words", true, false) as Label if tip != null else null
		check(words != null and words.text == GearText.badge_text(artifact, catalog) and words.text.contains("OVERCHARGE"), "badge names the effect")
		check(art_row.tooltip_text.contains(Artifacts.line_for(artifact, catalog, balance))
			and art_row.tooltip_text.contains("+%d%% damage" % balance.artifact_damage_pct), "text tooltip says what it does")
		if tip != null:
			tip.free()
	var armor_row: GearRow = gear.call("row_for", armor.uid)
	if armor_row != null:
		check(armor_row.icon().is_painted() and armor_row.icon().art_texture() == GearArt.texture(&"brass_cuirass"), "armor shows its painted art")
	var card: GearSlotCard = gear.call("slot_card", DefEnums.GearSlot.ACCESSORY)
	check(card.icon().artifact_shown() and card.artifact_shown(), "worn artifact: layers and badge")
	check(card.icon().is_painted(), "worn piece shows its art")
	var empty_card: GearSlotCard = gear.call("slot_card", DefEnums.GearSlot.ARMOR)
	check(not empty_card.icon().artifact_shown() and not empty_card.icon().is_painted(), "empty slot: plain frame")
	# Selling artifacts lists each piece it would sell; the worn artifact is not among them.
	(gear.call("sell_artifacts_button") as Button).pressed.emit()
	await _frames()
	var confirm: SellConfirm = gear.call("confirm_panel")
	check(confirm.visible and confirm.kind == SellConfirm.Kind.ARTIFACTS, "the sale asks first")
	check_eq(confirm.listed_uids(), PackedInt32Array([artifact.uid]), "it lists exactly the bag artifact")
	check_eq(confirm.shown_uids(), confirm.listed_uids(), "the list is the confirmed set")
	check(state.inventory.find(artifact.uid) != null, "nothing sold yet")
	confirm.close()
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	Game.state = saved_state
	Game.loop = saved_loop
	UiNav.reset()
	Layout.reset()
