class_name ForgeView
extends OverlayPanel
## The Forge on screen (ARCHITECTURE.md section 21, change 87): every piece that can be forged,
## worn first, then the bag. Pressing a piece opens it in place: REROLL (with one bonus stat
## held by a lock), RAISE TIER, REROLL EFFECT for an artifact, and SALVAGE for a bag piece. Each
## action shows what the piece would become (GearCompare, from ForgeRules.preview: the result
## itself, not a guess) and its price, and one press applies it. SALVAGE ALL JUNK is the bulk
## action. The Gear screen opens it (FORGE, or its key) and adds it beside itself in Overlays.

const FRAME: Vector2 = Vector2(1240, 900)
const HEIGHT_SHARE: float = 0.94
const TITLE_TEXT: String = "FORGE"
const RULE_TEXT: String = "Every change is shown before you pay. One press applies it."
const PURSE_TEXT: String = "Gold %s  //  Void Cores %s  //  %s"
const PIECES_HEAD: String = "PIECES"
const NO_PIECES: String = "Nothing to forge yet: the squad wears no gear and the bag is empty."
const WORN_TEXT: String = "%s  ·  %s  ·  worn by %s"
const BAG_TEXT: String = "%s  ·  %s  ·  in the bag"
const JUNK_TEXT: String = "SALVAGE ALL JUNK  ·  %d"
const JUNK_SURE_TEXT: String = "SURE? SALVAGE %d"
const NO_JUNK_TEXT: String = "NO JUNK TO SALVAGE"
const JUNK_TIP: String = "Turns every junk piece in the bag into materials (%s). Protected pieces, artifacts and relics are kept. Press twice."
const REROLL_HEAD: String = "REROLL BONUS STATS"
const REROLL_TEXT: String = "REROLL"
const LOCK_TEXT: String = "LOCK %s"
const LOCKED_TEXT: String = "LOCKED: %s"
const LOCK_TIP: String = "Hold this bonus stat through the reroll (%d Void Cores)."
const TIER_HEAD: String = "RAISE TIER"
const TIER_TEXT: String = "RAISE TIER"
const EFFECT_HEAD: String = "REROLL EFFECT"
const EFFECT_TEXT: String = "REROLL EFFECT"
const SALVAGE_HEAD: String = "SALVAGE"
const SALVAGE_TEXT: String = "SALVAGE"
const SALVAGE_SURE_TEXT: String = "SURE? SALVAGE"
const SALVAGE_LINE: String = "Breaks this piece down for %s. It pays no gold."
const SALVAGE_PROTECTED_LINE: String = "This piece is protected: press twice to salvage it anyway."
const BECOMES_TEXT: String = "Becomes: %s"
const COST_TEXT: String = "Costs %s."
const SHORT_TEXT: String = "You need %s."
const FREE_TEXT: String = "nothing"
const NO_STATS_TEXT: String = "This piece has no bonus stat to reroll."
const TIER_TOP_TEXT: String = "This piece is at the highest tier a forge can reach."
const TIER_DONE_TEXT: String = "This piece's tier has already been raised."
const TIER_ARTIFACT_TEXT: String = "An artifact has no higher tier."
const BUTTON_WIDTH: float = 210.0

var _rule: Label
var _purse: Label
var _junk: Button
var _list: VBoxContainer
var _selected: int = -1 ## The uid of the piece that is open.
var _lock: int = ForgeRules.NO_LOCK
var _junk_armed: bool = false
var _salvage_armed: bool = false
var _shown_key: String = ""
var _pieces: Dictionary[int, Button] = {}
var _actions: Dictionary[int, Button] = {} ## By ForgeRules.Action.
var _previews: Dictionary[int, Label] = {}
var _costs: Dictionary[int, Label] = {}
var _locks: Array[Button] = []
var _salvage: Button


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
		RiftStyle.color(Palette.RIFT_AMBER, 0.6), 1, RiftStyle.BEVEL_FRAME))
	return surface


func build() -> void:
	body.add_theme_constant_override(&"separation", 12)
	_rule = RiftStyle.para(RULE_TEXT, 20, RiftStyle.color(Palette.RIFT_AMBER))
	_rule.name = "Rule"
	body.add_child(_rule)
	_purse = RiftStyle.para("", 19, RiftStyle.color(Palette.RIFT_TEXT))
	_purse.name = "Purse"
	var purse_icons: Array[StringName] = [PaintedIcons.VOID_CORE]
	purse_icons.append_array(PaintedIcons.MATERIALS)
	body.add_child(PaintedIcons.strip(purse_icons, 36.0))
	body.add_child(_purse)
	_junk = Button.new()
	_junk.name = "SalvageJunk"
	_junk.set_meta(UiNav.KEY_META, "salvage_junk")
	_junk.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	RiftStyle.style_button(_junk, Palette.RIFT_TEAL, 19, RiftStyle.HEADING)
	_junk.pressed.connect(_on_junk)
	body.add_child(_junk)
	body.add_child(RiftKit.section_head("gear.svg", PIECES_HEAD, ""))
	_list = VBoxContainer.new()
	_list.name = "Pieces"
	_list.add_theme_constant_override(&"separation", 8)
	body.add_child(_list)


func content_key() -> String:
	var state := Game.state
	if state == null:
		return ""
	var parts := PackedStringArray([str(_selected), str(_lock), str(_junk_armed), str(_salvage_armed), str(Layout.narrow()),
		str(state.gold), str(state.void_cores), str(Array(state.materials))])
	for item: GearItem in Artifacts.all_pieces(state):
		parts.append("%d:%d:%d:%d:%s:%s:%s" % [item.uid, item.tier, item.rerolls, item.tier_ups, item.effect, item.protected, Array(item.affix_abilities)])
	parts.append(str(Selling.junk(state, Data.catalog, Data.balance).size()))
	return ",".join(parts)


func refresh() -> void:
	var state := Game.state
	if state == null or _list == null:
		return
	var key := content_key()
	if key == _shown_key and _list.get_child_count() > 0:
		return
	_shown_key = key
	_rebuild(state)


func apply_layout() -> void:
	title_label().add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_TEXT))
	_shown_key = ""
	refresh()


func default_focus() -> Control:
	if _pieces.has(_selected):
		return _pieces[_selected]
	for uid: int in _pieces:
		return _pieces[uid]
	return close_button()


## Opens the Forge on one piece (the Gear screen's rows could ask for this).
func open_for(uid: int) -> void:
	_select(uid)
	open()


func _select(uid: int) -> void:
	_selected = uid
	_lock = ForgeRules.NO_LOCK
	_salvage_armed = false
	_junk_armed = false


func _rebuild(state: GameState) -> void:
	var b := Data.balance
	var catalog := Data.catalog
	var focused := ""
	var holder := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if holder != null and holder.has_meta(UiNav.KEY_META) and is_ancestor_of(holder):
		focused = str(holder.get_meta(UiNav.KEY_META))
	clear_children(_list)
	_pieces.clear()
	_actions.clear()
	_previews.clear()
	_costs.clear()
	_locks.clear()
	_salvage = null
	_purse.text = PURSE_TEXT % [UiFormat.short_text(state.gold), UiFormat.short_text(state.void_cores), ExpeditionsView.purse_text(state)]
	var junk := Selling.junk(state, catalog, b)
	_junk.disabled = junk.is_empty()
	_junk.text = NO_JUNK_TEXT if junk.is_empty() else (JUNK_SURE_TEXT if _junk_armed else JUNK_TEXT) % junk.size()
	_junk.tooltip_text = "" if junk.is_empty() else JUNK_TIP % materials_text(ForgeRules.junk_yield(state, catalog, b))
	_junk.accessibility_description = _junk.tooltip_text
	_junk.custom_minimum_size = Vector2(0.0, maxf(48.0, Layout.touch_min()))
	var shown := 0
	for unit: Unit in state.roster:
		for item: GearItem in unit.gear:
			if item != null and not item.relic:
				_add_piece(state, item, catalog.find_unit(unit.def_id).display_name)
				shown += 1
	for item: GearItem in state.inventory.items:
		if not item.relic:
			_add_piece(state, item, "")
			shown += 1
	if shown == 0:
		var none := RiftStyle.para(NO_PIECES, 19, RiftStyle.color(Palette.RIFT_TEXT_2))
		none.name = "NoPieces"
		_list.add_child(none)
	for node: Node in _list.find_children("*", "Control", true, false):
		var control := node as Control
		if not control is BaseButton and control.mouse_filter == Control.MOUSE_FILTER_STOP:
			control.mouse_filter = Control.MOUSE_FILTER_PASS
	RiftStyle.refit(self)
	if focused != "" and UiNav.keyboard:
		for node: Node in find_children("*", "BaseButton", true, false):
			if node.has_meta(UiNav.KEY_META) and str(node.get_meta(UiNav.KEY_META)) == focused and not (node as BaseButton).disabled:
				(node as Control).grab_focus()
				return
		default_focus().grab_focus()


func _add_piece(state: GameState, item: GearItem, wearer: String) -> void:
	var catalog := Data.catalog
	var open := item.uid == _selected
	var pick := Button.new()
	pick.name = "Piece_%d" % item.uid
	var rarity := catalog.rarity(item.tier).display_name
	pick.text = (WORN_TEXT % [GearText.item_name(item, catalog), rarity, wearer]) if not wearer.is_empty() else BAG_TEXT % [GearText.item_name(item, catalog), rarity]
	pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
	pick.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pick.custom_minimum_size = Vector2(0.0, maxf(48.0, Layout.touch_min()))
	pick.tooltip_text = GearText.stat_line(item)
	pick.set_meta(UiNav.KEY_META, "piece:%d" % item.uid)
	RiftStyle.style_button(pick, Palette.RIFT_AMBER if open else Palette.RIFT_TEAL, 18)
	pick.pressed.connect(_on_piece.bind(item.uid))
	_list.add_child(pick)
	_pieces[item.uid] = pick
	if not open:
		return
	var box := PanelContainer.new()
	box.name = "Detail"
	box.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.96), RiftStyle.color(Palette.RIFT_AMBER, 0.8), 1, RiftStyle.BEVEL_CARD, 10.0))
	_list.add_child(box)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	box.add_child(column)
	var stats := RiftStyle.para(GearText.stat_line(item), 18, RiftStyle.color(Palette.RIFT_TEXT))
	stats.name = "Stats"
	column.add_child(stats)
	_add_action(state, column, item, ForgeRules.Action.REROLL, REROLL_HEAD, REROLL_TEXT)
	_add_action(state, column, item, ForgeRules.Action.TIER_UP, TIER_HEAD, TIER_TEXT)
	if item.is_artifact():
		_add_action(state, column, item, ForgeRules.Action.EFFECT, EFFECT_HEAD, EFFECT_TEXT)
	if wearer.is_empty():
		_add_salvage(column, item)


func _add_action(state: GameState, into: VBoxContainer, item: GearItem, action: ForgeRules.Action, head: String, word: String) -> void:
	var b := Data.balance
	var catalog := Data.catalog
	var lock := _lock if action == ForgeRules.Action.REROLL else ForgeRules.NO_LOCK
	var fit := ForgeRules.fits(item, action, lock, catalog, b)
	into.add_child(RiftStyle.rule(false, 0.5))
	var title_label_ := RiftStyle.text(head, RiftStyle.CAPS, 18, RiftStyle.color(Palette.RIFT_TEAL))
	into.add_child(title_label_)
	if fit != ForgeRules.Result.OK:
		var why := RiftStyle.para(reason_text(item, action, catalog, b), 18, RiftStyle.color(Palette.RIFT_TEXT_2))
		why.name = "Reason_%d" % action
		into.add_child(why)
		return
	if action == ForgeRules.Action.REROLL and item.affix_abilities.size() >= 2:
		var locks := HFlowContainer.new()
		locks.name = "Locks"
		locks.add_theme_constant_override(&"h_separation", 8)
		locks.add_theme_constant_override(&"v_separation", 6)
		into.add_child(locks)
		for i: int in item.affix_abilities.size():
			var name_of := UiFormat.ability_name(item.affix_abilities[i] as AbilityBlock.Ability)
			var hold := Button.new()
			hold.name = "Lock_%d" % i
			hold.toggle_mode = true
			hold.set_pressed_no_signal(_lock == i)
			hold.text = (LOCKED_TEXT if _lock == i else LOCK_TEXT) % name_of
			hold.tooltip_text = LOCK_TIP % b.forge_lock_cores
			hold.accessibility_description = hold.tooltip_text
			hold.custom_minimum_size = Vector2(0.0, maxf(44.0, Layout.touch_min()))
			hold.set_meta(UiNav.KEY_META, "lock:%d" % i)
			RiftStyle.style_button(hold, Palette.RIFT_VIOLET if _lock == i else Palette.RIFT_TEAL, 16)
			hold.pressed.connect(_on_lock.bind(i))
			locks.add_child(hold)
			_locks.append(hold)
	var made := ForgeRules.preview(state, item, action, lock, catalog, b)
	var price := ForgeRules.cost(item, action, lock, catalog, b)
	var can := ForgeRules.can_pay(state, price)
	var row := _row(12)
	into.add_child(row)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override(&"separation", 2)
	row.add_child(words)
	var becomes := RiftStyle.para(BECOMES_TEXT % preview_text(item, made, catalog, b), 18, RiftStyle.color(Palette.RIFT_TEXT))
	becomes.name = "Preview_%d" % action
	words.add_child(becomes)
	_previews[action] = becomes
	var costs := RiftStyle.para((COST_TEXT if can else COST_TEXT + " " + SHORT_TEXT % short_text(state, price)) % cost_text(price), 18,
		RiftStyle.color(Palette.RIFT_TEAL if can else Palette.RIFT_AMBER))
	costs.name = "Cost_%d" % action
	words.add_child(costs)
	_costs[action] = costs
	var button := Button.new()
	button.name = "Action_%d" % action
	button.text = word
	button.disabled = not can
	button.tooltip_text = "" if can else SHORT_TEXT % short_text(state, price)
	button.accessibility_description = button.tooltip_text
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size = Vector2(BUTTON_WIDTH, maxf(48.0, Layout.touch_min()))
	button.set_meta(UiNav.KEY_META, "forge:%d" % action)
	RiftStyle.style_button(button, Palette.RIFT_AMBER, 19, RiftStyle.HEADING)
	button.pressed.connect(_on_action.bind(action))
	row.add_child(button)
	_actions[action] = button


func _add_salvage(into: VBoxContainer, item: GearItem) -> void:
	into.add_child(RiftStyle.rule(false, 0.5))
	into.add_child(RiftStyle.text(SALVAGE_HEAD, RiftStyle.CAPS, 18, RiftStyle.color(Palette.RIFT_TEAL)))
	var row := _row(12)
	into.add_child(row)
	var line := SALVAGE_LINE % materials_text(ForgeRules.salvage_yield(item, Data.balance))
	if item.protected:
		line += " " + SALVAGE_PROTECTED_LINE
	var words := RiftStyle.para(line, 18, RiftStyle.color(Palette.RIFT_TEXT))
	words.name = "SalvageLine"
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	_salvage = Button.new()
	_salvage.name = "Salvage"
	_salvage.text = SALVAGE_SURE_TEXT if _salvage_armed else SALVAGE_TEXT
	_salvage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_salvage.custom_minimum_size = Vector2(BUTTON_WIDTH, maxf(48.0, Layout.touch_min()))
	_salvage.set_meta(UiNav.KEY_META, "salvage")
	RiftStyle.style_button(_salvage, Palette.RIFT_TEAL, 19, RiftStyle.HEADING)
	_salvage.pressed.connect(_on_salvage)
	row.add_child(_salvage)


## A row on a wide screen, a column on a phone held upright.
static func _row(separation: int) -> BoxContainer:
	var box := BoxContainer.new()
	box.vertical = Layout.narrow()
	box.add_theme_constant_override(&"separation", separation)
	return box


func _on_piece(uid: int) -> void:
	Audio.play_sfx(&"click")
	_select(-1 if _selected == uid else uid)
	refresh()


func _on_lock(index: int) -> void:
	Audio.play_sfx(&"click")
	_lock = ForgeRules.NO_LOCK if _lock == index else index
	refresh()


func _on_action(action: ForgeRules.Action) -> void:
	var lock := _lock if action == ForgeRules.Action.REROLL else ForgeRules.NO_LOCK
	var result := Game.forge(_selected, action, lock)
	Audio.play_sfx(&"forge_ok" if result == ForgeRules.Result.OK else &"forge_fail")
	if result == ForgeRules.Result.OK and action == ForgeRules.Action.REROLL:
		_lock = ForgeRules.NO_LOCK # The stats have moved: a lock is chosen again.
	refresh()


func _on_salvage() -> void:
	Audio.play_sfx(&"click")
	var item := Game.state.inventory.find(_selected)
	if item == null:
		return
	if item.protected and not _salvage_armed:
		_salvage_armed = true
		refresh()
		return
	if Game.salvage_one(_selected, _salvage_armed) == ForgeRules.Salvage.DONE:
		_select(-1)
	refresh()


func _on_junk() -> void:
	Audio.play_sfx(&"click")
	if not _junk_armed:
		_junk_armed = true
		refresh()
		return
	_junk_armed = false
	Game.salvage_junk()
	if Game.state.inventory.find(_selected) == null and Artifacts.find_piece(Game.state, _selected) == null:
		_select(-1)
	refresh()


## "2 Aether Coil, 1 Riftglass Shard" ("nothing" for none).
static func materials_text(amounts: PackedInt32Array) -> String:
	var parts := PackedStringArray()
	for grade: int in mini(Materials.GRADES, amounts.size()):
		if amounts[grade] > 0:
			parts.append("%s %s" % [UiFormat.short_text(amounts[grade]), Materials.name_of(grade)])
	return ", ".join(parts) if not parts.is_empty() else FREE_TEXT


## "4 Aether Coil, 1.2K gold, 5 Void Cores"
static func cost_text(price: ForgeRules.Cost) -> String:
	var parts := PackedStringArray()
	for grade: int in Materials.GRADES:
		if price.materials[grade] > 0:
			parts.append("%s %s" % [UiFormat.short_text(price.materials[grade]), Materials.name_of(grade)])
	if price.gold > 0:
		parts.append("%s gold" % UiFormat.short_text(price.gold))
	if price.cores > 0:
		parts.append("%s Void Core%s" % [UiFormat.short_text(price.cores), "" if price.cores == 1 else "s"])
	return ", ".join(parts) if not parts.is_empty() else FREE_TEXT


## What of a price the save is short of, in the same words.
static func short_text(state: GameState, price: ForgeRules.Cost) -> String:
	var missing := ForgeRules.Cost.new()
	missing.gold = maxi(0, price.gold - state.gold)
	missing.cores = maxi(0, price.cores - state.void_cores)
	for grade: int in Materials.GRADES:
		missing.materials[grade] = maxi(0, price.materials[grade] - Materials.count(state, grade))
	return cost_text(missing) + " more"


## What the action does to the piece, through GearCompare: each stat that changes, on one line.
static func preview_text(item: GearItem, made: GearItem, catalog: Catalog, b: BalanceConfig) -> String:
	var parts := PackedStringArray()
	if made.tier != item.tier:
		parts.append("%s to %s" % [catalog.rarity(item.tier).display_name, catalog.rarity(made.tier).display_name])
	parts.append_array(GearCompare.lines(made, item, catalog, b))
	return "; ".join(parts)


## Why an action does not fit this piece.
static func reason_text(item: GearItem, action: ForgeRules.Action, catalog: Catalog, b: BalanceConfig) -> String:
	match action:
		ForgeRules.Action.REROLL:
			return NO_STATS_TEXT
		ForgeRules.Action.TIER_UP:
			if item.is_artifact():
				return TIER_ARTIFACT_TEXT
			return TIER_DONE_TEXT if item.tier_ups >= b.forge_tier_ups and item.tier < ForgeRules.top_tier(catalog) else TIER_TOP_TEXT
	return ""


# --- For tests and tools --------------------------------------------------------------------

func rule_label() -> Label:
	return _rule


func purse_label() -> Label:
	return _purse


func junk_button() -> Button:
	return _junk


func piece_button(uid: int) -> Button:
	return _pieces.get(uid)


func piece_count() -> int:
	return _pieces.size()


func action_button(action: ForgeRules.Action) -> Button:
	return _actions.get(action)


func preview_label(action: ForgeRules.Action) -> Label:
	return _previews.get(action)


func cost_label(action: ForgeRules.Action) -> Label:
	return _costs.get(action)


func lock_buttons() -> Array[Button]:
	return _locks


func salvage_button() -> Button:
	return _salvage


func selected() -> int:
	return _selected


func reason_label(action: ForgeRules.Action) -> Label:
	return _list.find_child("Reason_%d" % action, true, false) as Label
