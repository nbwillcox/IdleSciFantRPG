extends RiftPanel
## The Gear screen (ARCHITECTURE.md sections 3 and 12), in the Ascension chamber's family
## (RiftPanel). Header: emblem, GEAR, bag occupancy, gold. Under it one tab per roster unit (a
## grid that wraps for a full roster). About two thirds of the width is the inventory (filters,
## a sort, and a list that scrolls inside: GearRow per bag piece, each with its score change
## against the selected unit's worn piece in that slot); one third is the selected unit on its
## platform and its three worn pieces (GearSlotCard). A management footer holds the automation
## switches (RiftSwitch; every one is a run setting for the whole squad) and the bulk sales,
## which confirm first (SellConfirm).
##
## Each bag row carries its own actions: EQUIP, PROTECT (GearItem.protected, on that one piece;
## worn cards have the toggle too, since the mark goes with the piece when a swap sends it back
## to the bag), and SELL for that one piece. An ordinary piece sells at once; a protected piece
## or an artifact asks first, on its own (SellConfirm.Kind.ONE). JOURNAL opens the artifact
## journal (ArtifactJournal).
##
## Every rule comes from core: scores (GearMath, the auto-equip score), equipping (Game.equip,
## EquipRules: the swapped-out piece goes back to the bag), selling (Selling via Game), and the
## auto-sell unlock. Filters and sorts change only what is listed (GearSort). Rows are reused per
## piece (uid), so focus and the list's scroll stay put when loot lands or a piece is equipped.
##
## Mobile layout: the tabs wrap two or three to a row, the management block comes right under
## them (no scrolling to reach a sale), then the unit and its worn pieces (bonus stats folded
## behind a toggle), then the inventory; the page scrolls as one.

const SUBTITLE: String = "Equip your squad. Refine your arsenal."
const BAG_TEXT: String = "BAG  %s / %s"
const BAG_FULL_TEXT: String = "BAG  %s / %s  ·  FULL"
const GOLD_TEXT: String = "%s GOLD"
const GOLD_TIP: String = "Gold on hand: %s"
const TAB_TEXT: String = "%s  ·  LV %s"
const ITEMS_TEXT: String = "%d / %d items"
const ITEMS_FULL_TEXT: String = "%d / %d items  ·  full"
const COMPARE_TEXT: String = "Compared with %s's equipped gear. SCORE is this unit's auto-equip score."
const EMPTY_TITLE: String = "BAG EMPTY"
const EMPTY_LINE: String = "Gear drops from battles and lands here."
const NO_MATCH_TITLE: String = "NO %s"
const NO_MATCH_LINE: String = "Nothing in the bag fits this filter. %d other %s under All."
const FULL_TITLE: String = "BAG FULL"
const FULL_LINE: String = "When gear drops into a full bag, the bag's lowest-scoring piece is discarded (it may be the new one). Protected pieces are never discarded. Sell junk to make room."
const AUTO_EQUIP_TEXT: String = "AUTO-EQUIP UPGRADES"
const AUTO_JUNK_TEXT: String = "AUTO-SELL JUNK"
const AUTO_ARTIFACTS_TEXT: String = "AUTO-SELL ARTIFACTS"
const SCOPE_TEXT: String = "Whole squad  ·  saved with your run"
const AUTOMATION_TEXT: String = "AUTOMATION  ·  WHOLE SQUAD  ·  SAVED WITH YOUR RUN"
const AUTOMATION_LOCKED_TEXT: String = "AUTOMATION  ·  WHOLE SQUAD  ·  AUTO-SELL UNLOCKS AT ASCENSION %d"
const AUTO_EQUIP_TIP: String = "Puts on any bag piece that would raise a unit's score in its slot, active party first, then reserves. Runs when gear drops and when you turn it on."
const AUTO_JUNK_TIP: String = "Sells junk as it drops: bag pieces no unit on your roster would score higher with. Artifacts and protected pieces are kept. Turning it on sells today's junk at once."
const AUTO_ARTIFACTS_TIP: String = "Sells every artifact in the bag as it drops, after auto-equip. Equipped and protected artifacts are kept. You confirm before it turns on."
const LOCKED_REASON: String = "Unlocks at ascension %d (you have %d)"
const SELL_JUNK_TEXT: String = "SELL ALL JUNK  ·  %s  ·"
const NO_JUNK_TEXT: String = "NO JUNK TO SELL"
const SELL_ARTIFACTS_TEXT: String = "SELL ARTIFACTS  ·  %s  ·"
const NO_ARTIFACTS_TEXT: String = "NO ARTIFACTS TO SELL"
## The mobile layout: shorter captions with the same count and price.
const SELL_JUNK_SHORT: String = "SELL %s JUNK"
const SELL_ARTIFACTS_SHORT: String = "SELL %s ARTIFACTS"
const NO_JUNK_SHORT: String = "NO JUNK"
const NO_ARTIFACTS_SHORT: String = "NO ARTIFACTS"
const SALES_NOTE: String = "Sales apply to bag items only. Equipped gear and protected pieces are never sold in bulk."
const SUPPLIES_TEXT: String = "SUPPLIES"
const FORGE_TEXT: String = "FORGE"
const FORGE_TIP: String = "Salvage pieces into materials, reroll bonus stats, raise a tier, or reroll an artifact's effect. (%s)"
const SUPPLIES_TIP: String = "Consumables for manual command: what you hold, and a shop that sells them for gold."
const JOURNAL_TEXT: String = "JOURNAL"
const JOURNAL_TIP: String = "The artifact journal: every gear base and effect your squad has found as an artifact."
const DETAILS_SHOW: String = "SHOW STAT DETAILS"
const DETAILS_HIDE: String = "HIDE STAT DETAILS"
const SORT_TEXT: String = "SORT: %s"
const PEDESTAL: Vector2 = Vector2(124, 124)
const MOBILE_PEDESTAL: Vector2 = Vector2(112, 120)
const TAB_HEIGHT: float = 56.0
const TAB_COLUMNS_MAX: int = 5

var _selected: int = 0
var _filter: GearSort.Filter = GearSort.Filter.ALL
var _sort: GearSort.Sort = GearSort.Sort.TYPE
var _bag_chip: Label
var _tabs: GridContainer
var _tab_group: ButtonGroup
var _columns: BoxContainer
var _inv_col: VBoxContainer
var _inv_head: HBoxContainer
var _filter_row: BoxContainer
var _filter_group: ButtonGroup
var _filters: Array[Button] = []
var _sort_picker: OptionButton
var _journal_button: Button
var _journal_panel: ArtifactJournal
var _supplies_button: Button
var _supplies_panel: SuppliesView
var _forge_button: Button
var _forge_panel: ForgeView
var _full_notice: PanelContainer
var _empty_notice: PanelContainer
var _bag_scroll: ScrollContainer
## The bag's rows, one GearRow per listed piece (kept under this name for the nav tests).
var _bag_list: VBoxContainer
## Rows by piece: "uid#n" (n counts repeats, should two pieces ever share a uid).
var _rows: Dictionary[String, GearRow] = {}
var _compare_note: Label
var _divider: ColorRect
var _side_col: VBoxContainer
var _who: HBoxContainer
var _pedestal: UnitPedestal
var _who_name: Label
var _who_role: Label
var _details_toggle: Button
var _worn_scroll: ScrollContainer
var _worn: VBoxContainer
var _cards: Array[GearSlotCard] = []
var _footer: VBoxContainer
var _switch_row: BoxContainer
var _auto: RiftSwitch
var _auto_sell_junk: RiftSwitch
var _auto_sell_artifacts: RiftSwitch
var _automation_label: Label
var _switch_rules: Array[ColorRect] = []
var _sales_row: BoxContainer
var _sell: RiftPriceButton
var _sell_artifacts: RiftPriceButton
var _sales_rule: ColorRect
var _sales_note: Label
var _confirm_panel: SellConfirm


func title() -> String:
	return "GEAR"


func emblem_icon() -> String:
	return "gear_brass_cuirass.svg"


func subtitle_text() -> String:
	return SUBTITLE


func build_content() -> void:
	body.add_theme_constant_override(&"separation", 12)
	_bag_chip = add_chip()
	_tab_group = ButtonGroup.new()
	_tabs = GridContainer.new()
	_tabs.name = "Tabs"
	_tabs.add_theme_constant_override(&"h_separation", 14)
	_tabs.add_theme_constant_override(&"v_separation", 10)
	body.add_child(_tabs)
	_columns = BoxContainer.new()
	_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columns.add_theme_constant_override(&"separation", COLUMN_GAP)
	body.add_child(_columns)
	_build_inventory()
	_divider = RiftStyle.rule(true)
	_columns.add_child(_divider)
	_build_side()
	_build_footer()
	closed.connect(_on_closed)


func _build_inventory() -> void:
	_inv_col = VBoxContainer.new()
	_inv_col.name = "Inventory"
	_inv_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_col.size_flags_stretch_ratio = 2.0
	_inv_col.add_theme_constant_override(&"separation", 10)
	_columns.add_child(_inv_col)
	_inv_head = RiftKit.section_head("layers.svg", "INVENTORY", "")
	_inv_col.add_child(_inv_head)
	_filter_row = BoxContainer.new()
	_filter_row.name = "Filters"
	_filter_row.add_theme_constant_override(&"separation", 12)
	_inv_col.add_child(_filter_row)
	var chips := HFlowContainer.new()
	chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips.add_theme_constant_override(&"h_separation", 12)
	chips.add_theme_constant_override(&"v_separation", 8)
	_filter_row.add_child(chips)
	_filter_group = ButtonGroup.new()
	for filter: int in GearSort.Filter.size():
		var button := RiftKit.tab_button(GearSort.FILTER_NAMES[filter], _filter_group, 17)
		button.clip_text = false
		button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		button.name = "Filter_%s" % GearSort.FILTER_NAMES[filter]
		button.button_pressed = filter == _filter
		button.set_meta(UiNav.KEY_META, "filter:%d" % filter)
		button.accessibility_name = "Show %s" % GearSort.FILTER_NOUNS[filter]
		Layout.set_min(button, Vector2(120, 46))
		button.pressed.connect(_on_filter.bind(filter))
		chips.add_child(button)
		_filters.append(button)
	_sort_picker = OptionButton.new()
	_sort_picker.name = "Sort"
	for sort: int in GearSort.Sort.size():
		_sort_picker.add_item(SORT_TEXT % GearSort.SORT_NAMES[sort], sort)
	_sort_picker.select(_sort)
	_sort_picker.accessibility_name = "Sort the bag"
	_sort_picker.set_meta(UiNav.KEY_META, "sort")
	RiftStyle.style_button(_sort_picker, Palette.RIFT_TEAL, 17)
	_sort_picker.add_theme_icon_override(&"arrow", IconSources.texture("chevron_down.svg", 0.75))
	_sort_picker.add_theme_color_override(&"icon_normal_color", RiftStyle.color(Palette.RIFT_TEXT))
	_sort_picker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Layout.set_min(_sort_picker, Vector2(210, 46))
	_sort_picker.item_selected.connect(_on_sort)
	_filter_row.add_child(_sort_picker)
	_journal_button = Button.new()
	_journal_button.name = "Journal"
	_journal_button.text = JOURNAL_TEXT
	_journal_button.tooltip_text = JOURNAL_TIP
	_journal_button.accessibility_name = "Open the artifact journal"
	_journal_button.accessibility_description = JOURNAL_TIP
	_journal_button.set_meta(UiNav.KEY_META, "journal")
	RiftStyle.style_button(_journal_button, Palette.RIFT_TEAL, 17)
	_journal_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Layout.set_min(_journal_button, Vector2(130, 46))
	_journal_button.pressed.connect(_open_journal)
	_filter_row.add_child(_journal_button)
	_supplies_button = Button.new()
	_supplies_button.name = "Supplies"
	_supplies_button.text = SUPPLIES_TEXT
	_supplies_button.tooltip_text = SUPPLIES_TIP
	_supplies_button.set_meta(UiNav.KEY_META, "supplies")
	RiftStyle.style_button(_supplies_button, Palette.RIFT_TEAL, 17)
	_supplies_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Layout.set_min(_supplies_button, Vector2(130, 46))
	_supplies_button.pressed.connect(_open_supplies)
	_filter_row.add_child(_supplies_button)
	_forge_button = Button.new()
	_forge_button.name = "Forge"
	_forge_button.text = FORGE_TEXT
	_forge_button.tooltip_text = FORGE_TIP % Bindings.label(Bindings.FORGE)
	_forge_button.set_meta(UiNav.KEY_META, "forge")
	RiftStyle.style_button(_forge_button, Palette.RIFT_AMBER, 17)
	_forge_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Layout.set_min(_forge_button, Vector2(110, 46))
	_forge_button.pressed.connect(_open_forge)
	_filter_row.add_child(_forge_button)
	_full_notice = RiftKit.notice("warning.svg", Palette.RIFT_AMBER)
	_full_notice.name = "FullNotice"
	RiftKit.set_notice(_full_notice, "warning.svg", Palette.RIFT_AMBER, FULL_TITLE, FULL_LINE)
	_inv_col.add_child(_full_notice)
	_empty_notice = RiftKit.notice("info.svg", Palette.RIFT_TEAL)
	_empty_notice.name = "EmptyNotice"
	_inv_col.add_child(_empty_notice)
	_bag_scroll = rift_list()
	_bag_scroll.name = "BagScroll"
	_inv_col.add_child(_bag_scroll)
	_bag_list = VBoxContainer.new()
	_bag_list.name = "BagList"
	_bag_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_list.add_theme_constant_override(&"separation", 10)
	_bag_scroll.add_child(_bag_list)
	_compare_note = RiftStyle.para("", 18, RiftStyle.color(Palette.RIFT_TEXT_2))
	_compare_note.name = "CompareNote"
	_inv_col.add_child(_compare_note)


func _build_side() -> void:
	_side_col = VBoxContainer.new()
	_side_col.name = "Equipped"
	_side_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side_col.size_flags_stretch_ratio = 1.0
	_side_col.add_theme_constant_override(&"separation", 8)
	_columns.add_child(_side_col)
	_who = HBoxContainer.new()
	_who.add_theme_constant_override(&"separation", 16)
	_side_col.add_child(_who)
	_pedestal = UnitPedestal.new()
	_pedestal.custom_minimum_size = PEDESTAL
	_who.add_child(_pedestal)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override(&"separation", 2)
	_who.add_child(words)
	words.add_child(RiftStyle.text("EQUIPPED", RiftStyle.HEADING, 26, RiftStyle.color(Palette.RIFT_TEAL)))
	words.add_child(RiftStyle.rule(false, 0.6))
	_who_name = RiftStyle.para("", 28, RiftStyle.color(Palette.RIFT_TEXT))
	_who_name.theme_type_variation = RiftStyle.NAME
	words.add_child(_who_name)
	_who_role = RiftStyle.para("", 20, RiftStyle.color(Palette.RIFT_TEXT_2))
	words.add_child(_who_role)
	_details_toggle = Button.new()
	_details_toggle.name = "DetailsToggle"
	_details_toggle.toggle_mode = true
	_details_toggle.text = DETAILS_SHOW
	RiftStyle.style_button(_details_toggle, Palette.RIFT_TEAL, 17)
	_details_toggle.toggled.connect(_on_details_toggled)
	_side_col.add_child(_details_toggle)
	_worn_scroll = rift_list()
	_worn_scroll.name = "WornScroll"
	_side_col.add_child(_worn_scroll)
	_worn = VBoxContainer.new()
	_worn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_worn.add_theme_constant_override(&"separation", 10)
	_worn_scroll.add_child(_worn)
	for slot: int in DefEnums.GearSlot.size():
		var card := GearSlotCard.new(slot)
		card.protect_toggled.connect(_on_protect)
		_worn.add_child(card)
		_cards.append(card)


func _build_footer() -> void:
	_footer = VBoxContainer.new()
	_footer.name = "Management"
	_footer.add_theme_constant_override(&"separation", 8)
	body.add_child(_footer)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 14)
	head.add_child(RiftStyle.rule())
	_automation_label = RiftStyle.text(AUTOMATION_TEXT, RiftStyle.CAPS, 14, RiftStyle.color(Palette.RIFT_TEXT_2))
	_automation_label.name = "AutomationScope"
	_automation_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_automation_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_automation_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_automation_label.size_flags_stretch_ratio = 3.0
	head.add_child(_automation_label)
	head.add_child(RiftStyle.rule())
	_footer.add_child(head)
	_switch_row = BoxContainer.new()
	_switch_row.name = "Switches"
	_switch_row.add_theme_constant_override(&"separation", 18)
	_footer.add_child(_switch_row)
	_auto = _switch(AUTO_EQUIP_TEXT, AUTO_EQUIP_TIP, "AutoEquip")
	_auto.toggled.connect(_on_auto_equip)
	_auto_sell_junk = _switch(AUTO_JUNK_TEXT, AUTO_JUNK_TIP, "AutoSellJunk")
	_auto_sell_junk.toggled.connect(_on_auto_junk)
	_auto_sell_artifacts = _switch(AUTO_ARTIFACTS_TEXT, AUTO_ARTIFACTS_TIP, "AutoSellArtifacts")
	_auto_sell_artifacts.toggled.connect(_on_auto_artifacts)
	_footer.add_child(RiftStyle.rule(false, 0.6))
	_sales_row = BoxContainer.new()
	_sales_row.name = "Sales"
	_sales_row.add_theme_constant_override(&"separation", 18)
	_footer.add_child(_sales_row)
	_sell = RiftPriceButton.new("coin.svg", Palette.RIFT_AMBER, Palette.RIFT_AMBER, 21)
	_sell.name = "SellJunk"
	_sell.set_meta(UiNav.KEY_META, "sell_junk")
	_sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sell.pressed.connect(_open_sale.bind(SellConfirm.Kind.JUNK))
	_sales_row.add_child(_sell)
	_sell_artifacts = RiftPriceButton.new("coin.svg", Palette.RIFT_AMBER, Palette.RIFT_AMBER, 21)
	_sell_artifacts.name = "SellArtifacts"
	_sell_artifacts.set_meta(UiNav.KEY_META, "sell_artifacts")
	_sell_artifacts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sell_artifacts.pressed.connect(_open_sale.bind(SellConfirm.Kind.ARTIFACTS))
	_sales_row.add_child(_sell_artifacts)
	_sales_rule = RiftStyle.rule(true)
	_sales_row.add_child(_sales_rule)
	_sales_note = RiftStyle.para(SALES_NOTE, 18, RiftStyle.color(Palette.RIFT_TEXT_2))
	_sales_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sales_row.add_child(_sales_note)


## An automation switch in the switch row (the scope reads once, above the row).
func _switch(label: String, tip: String, node_name: String) -> RiftSwitch:
	if _switch_row.get_child_count() > 0:
		var line := RiftStyle.rule(true, 0.7)
		_switch_row.add_child(line)
		_switch_rules.append(line)
	var toggle := RiftSwitch.new(label, 20)
	toggle.name = node_name
	toggle.tooltip_text = tip
	toggle.scope = SCOPE_TEXT
	toggle.set_meta(UiNav.KEY_META, node_name)
	toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_switch_row.add_child(toggle)
	return toggle


# --- Layout -----------------------------------------------------------------------------

func layout_content() -> void:
	var mobile := Layout.mobile
	var narrow := Layout.narrow()
	_columns.vertical = mobile
	_columns.size_flags_vertical = Control.SIZE_FILL if mobile else Control.SIZE_EXPAND_FILL
	_columns.add_theme_constant_override(&"separation", 20 if mobile else COLUMN_GAP)
	_columns.move_child(_side_col, 0 if mobile else _columns.get_child_count() - 1)
	_divider.visible = not mobile
	# Mobile: the management block right under the tabs; desktop: a footer at the bottom.
	body.move_child(_footer, _tabs.get_index() + 1 if mobile else body.get_child_count() - 1)
	_filter_row.vertical = narrow
	# The switches and sales stack on a narrow phone; side by side elsewhere (on the mobile
	# layout the switch names wrap, so three fit a phone on its side).
	_switch_row.vertical = narrow
	for line: ColorRect in _switch_rules:
		line.visible = not narrow
	# Mobile: the sales come first in the block, then the switches (the sales are what a phone
	# reaches for); desktop: the switches, then the sales, as in the concept.
	# The scope line closes the block on mobile, so it never pushes a button below the fold.
	var scope_row := _automation_label.get_parent()
	_footer.move_child(scope_row, _footer.get_child_count() - 1 if mobile else 0)
	_footer.move_child(_sales_row, 0 if mobile else _footer.get_child_count() - 1)
	_footer.move_child(_switch_row, 2 if mobile else 1)
	_sales_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if mobile else HORIZONTAL_ALIGNMENT_LEFT
	_details_toggle.visible = mobile
	_pedestal.custom_minimum_size = MOBILE_PEDESTAL if mobile else PEDESTAL
	_side_col.size_flags_vertical = Control.SIZE_FILL if mobile else Control.SIZE_EXPAND_FILL
	_apply_details()
	for row: GearRow in _rows.values():
		row.set_compact(mobile)
	for toggle: RiftSwitch in [_auto, _auto_sell_junk, _auto_sell_artifacts]:
		# A long setting name wraps on a narrow screen instead of pushing the pill off it.
		toggle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if mobile else TextServer.AUTOWRAP_OFF
		toggle.refit()
	for button: RiftPriceButton in [_sell, _sell_artifacts]:
		Layout.set_min(button, Vector2(0, maxf(RiftPriceButton.HEIGHT, Layout.touch_primary())))
	_sell.reserve([(SELL_JUNK_SHORT if mobile else SELL_JUNK_TEXT).replace("%s", "##")], [NO_JUNK_SHORT if mobile else NO_JUNK_TEXT])
	_sell_artifacts.reserve([(SELL_ARTIFACTS_SHORT if mobile else SELL_ARTIFACTS_TEXT).replace("%s", "##")],
		[NO_ARTIFACTS_SHORT if mobile else NO_ARTIFACTS_TEXT])
	# The two sale buttons sit side by side wherever both fit (a phone on its side too); otherwise
	# they stack. Mobile: the note leaves the row and closes the block with the scope line, so no
	# button waits below the fold for it.
	var room := _inner_width()
	var both := _sell.custom_minimum_size.x + _sell_artifacts.custom_minimum_size.x + float(_sales_row.get_theme_constant(&"separation"))
	_sales_row.vertical = mobile and both > room
	_sales_rule.visible = not mobile
	var note_home: Control = _footer if mobile else _sales_row
	if _sales_note.get_parent() != note_home:
		_sales_note.reparent(note_home, false)
	if mobile:
		_footer.move_child(_sales_note, _automation_label.get_parent().get_index())
	for line: Control in [_automation_label.get_parent().get_child(0), _automation_label.get_parent().get_child(2)]:
		line.visible = not narrow
	UiFormat.reserve_width(amount_label(), [GOLD_TEXT])
	UiFormat.reserve_width(_bag_chip, [BAG_FULL_TEXT.replace("%s", "##")])
	if _built and visible and Game.state != null:
		rebuild()


## Desktop: up to five tabs a row with full names. Mobile: first names (the level reads in the
## equipped header and the tab's accessible name), four a row on a narrow phone, five on its side.
func _tab_columns(count: int) -> int:
	if not Layout.mobile:
		return clampi(count, 1, TAB_COLUMNS_MAX)
	return clampi(count, 1, 4 if Layout.narrow() else TAB_COLUMNS_MAX)


# --- State --------------------------------------------------------------------------------

## Changes whenever anything listed changes (gold alone only updates the readout).
func content_key() -> String:
	var state := Game.state
	var parts := PackedStringArray([str(_selected), str(_filter), str(_sort), str(state.auto_equip), str(state.auto_sell_junk),
		str(state.auto_sell_artifacts), str(state.lifetime_ascensions()), str(state.roster.size())])
	for unit: Unit in state.roster:
		parts.append(str(unit.level))
		for item: GearItem in unit.gear:
			parts.append(_piece_key(item) if item != null else "-")
	for item: GearItem in state.inventory.items:
		parts.append(_piece_key(item))
	return ",".join(parts)


## A piece in the content key: its uid, and its protection (the rows show it).
static func _piece_key(item: GearItem) -> String:
	return "%dp" % item.uid if item.protected else str(item.uid)


func refresh_light() -> void:
	var gold := Game.state.gold
	set_amount(GOLD_TEXT % UiFormat.short_text(gold), GOLD_TIP % UiFormat.int_text(gold))


func refresh() -> void:
	var state := Game.state
	var b := Data.balance
	var catalog := Data.catalog
	_selected = clampi(_selected, 0, state.roster.size() - 1)
	refresh_light()
	var bag := state.inventory.items.size()
	var full := bag >= b.inventory_max
	_bag_chip.text = (BAG_FULL_TEXT if full else BAG_TEXT) % [str(bag), str(b.inventory_max)]
	_bag_chip.add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_AMBER if full else Palette.RIFT_TEXT))
	_bag_chip.tooltip_text = "Bag: %d of %d spaces used." % [bag, b.inventory_max]
	(_inv_head.get_node("Caption") as Label).text = (ITEMS_FULL_TEXT if full else ITEMS_TEXT) % [bag, b.inventory_max]
	(_inv_head.get_node("Caption") as Label).visible = true
	_full_notice.visible = full
	_fill_tabs(state)
	var unit := state.roster[_selected]
	var def := catalog.find_unit(unit.def_id)
	_pedestal.texture = def.sprite
	_who_name.text = TAB_TEXT % [def.display_name, UiFormat.short_text(unit.level)]
	_who_role.text = "%s  ·  %s" % [UiFormat.channel_name(def.channel), UiFormat.flavor_name(def.flavor)]
	for card: GearSlotCard in _cards:
		var worn: GearItem = unit.gear[card.slot]
		card.show_item(worn, GearSort.score(state, _selected, worn, catalog, b), def.display_name, catalog, b)
	_fill_bag(state, def.display_name)
	_compare_note.text = COMPARE_TEXT % def.display_name
	_refresh_automation(state, b)
	_refresh_sales(state, catalog, b)
	_link_focus()


func _fill_tabs(state: GameState) -> void:
	var count := state.roster.size()
	while _tabs.get_child_count() < count:
		var tab := RiftKit.tab_button("", _tab_group, 20)
		var index := _tabs.get_child_count()
		tab.name = "Tab_%d" % index
		tab.set_meta(UiNav.KEY_META, "unit:%d" % index)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Layout.set_min(tab, Vector2(0, TAB_HEIGHT))
		tab.pressed.connect(_select.bind(index))
		_tabs.add_child(tab)
	while _tabs.get_child_count() > count:
		var extra := _tabs.get_child(_tabs.get_child_count() - 1)
		_tabs.remove_child(extra)
		extra.queue_free()
	_tabs.columns = _tab_columns(count)
	for index: int in count:
		var unit := state.roster[index]
		var def := Data.catalog.find_unit(unit.def_id)
		var tab := _tabs.get_child(index) as Button
		tab.text = def.display_name.get_slice(" ", 0) if Layout.mobile else TAB_TEXT % [def.display_name, UiFormat.short_text(unit.level)]
		tab.set_pressed_no_signal(index == _selected)
		tab.tooltip_text = UnitText.unit_tooltip(def, unit.level, Data.balance)
		tab.accessibility_name = "%s, level %d" % [def.display_name, unit.level]
		tab.accessibility_description = "Shows this unit's equipped gear and compares the bag with it."


func _fill_bag(state: GameState, unit_name: String) -> void:
	var catalog := Data.catalog
	var b := Data.balance
	var listed := GearSort.listed(state, _selected, _filter, _sort, catalog, b)
	var keys := PackedStringArray()
	var seen: Dictionary[int, int] = {}
	for item: GearItem in listed:
		seen[item.uid] = seen.get(item.uid, 0) + 1
		keys.append("%d#%d" % [item.uid, seen[item.uid]])
	for key: String in _rows.keys():
		if not keys.has(key):
			var gone := _rows[key]
			_rows.erase(key)
			_bag_list.remove_child(gone)
			gone.queue_free()
	var unit := state.roster[_selected]
	for index: int in listed.size():
		var item := listed[index]
		var row: GearRow = _rows.get(keys[index])
		if row == null:
			row = GearRow.new()
			row.equip_pressed.connect(_on_equip)
			row.protect_toggled.connect(_on_protect)
			row.sell_pressed.connect(_on_sell)
			_rows[keys[index]] = row
			_bag_list.add_child(row)
			row.set_compact(Layout.mobile)
		var worn: GearItem = unit.gear[item.slot]
		var worn_score := GearSort.score(state, _selected, worn, catalog, b)
		var item_score := GearSort.score(state, _selected, item, catalog, b)
		row.show_item(item, item_score - worn_score, item_score, worn, worn_score, Selling.is_junk(state, item, catalog, b), unit_name, catalog, b)
		_bag_list.move_child(row, index)
	var empty := listed.is_empty()
	_empty_notice.visible = empty
	_bag_scroll.visible = not empty
	if not empty:
		return
	var bag := state.inventory.items.size()
	if bag == 0:
		RiftKit.set_notice(_empty_notice, "info.svg", Palette.RIFT_TEAL, EMPTY_TITLE, EMPTY_LINE)
	else:
		RiftKit.set_notice(_empty_notice, "info.svg", Palette.RIFT_TEAL, NO_MATCH_TITLE % GearSort.FILTER_NAMES[_filter],
			NO_MATCH_LINE % [bag, "piece is" if bag == 1 else "pieces are"])


func _refresh_automation(state: GameState, b: BalanceConfig) -> void:
	_auto.show_state(state.auto_equip)
	var unlocked := Selling.auto_sell_unlocked(state, b)
	var reason := "" if unlocked else LOCKED_REASON % [b.auto_sell_ascensions, state.lifetime_ascensions()]
	_auto_sell_junk.show_state(state.auto_sell_junk, reason)
	_auto_sell_artifacts.show_state(state.auto_sell_artifacts, reason)
	# On a phone the locked switches give their room to the rest (the scope line says when they
	# unlock); on desktop they show, locked.
	for toggle: RiftSwitch in [_auto_sell_junk, _auto_sell_artifacts]:
		toggle.visible = unlocked or not Layout.mobile
	for line: ColorRect in _switch_rules:
		line.visible = not Layout.narrow()
	_automation_label.text = AUTOMATION_TEXT if unlocked else AUTOMATION_LOCKED_TEXT % b.auto_sell_ascensions


func _refresh_sales(state: GameState, catalog: Catalog, b: BalanceConfig) -> void:
	var narrow := Layout.mobile
	var junk := Selling.junk(state, catalog, b)
	var junk_gold := Selling.total_value(junk, catalog, b)
	_sell.disabled = junk.is_empty()
	if junk.is_empty():
		_sell.show_word(NO_JUNK_SHORT if narrow else NO_JUNK_TEXT)
		_sell.tooltip_text = "No bag piece is junk: every one would raise some unit's score."
	else:
		_sell.show_price((SELL_JUNK_SHORT if narrow else SELL_JUNK_TEXT) % UiFormat.short_text(junk.size()), "+%s" % UiFormat.short_text(junk_gold))
		_sell.tooltip_text = "Sell %d junk pieces for %s gold. Protected pieces are kept. You confirm first." % [junk.size(), UiFormat.int_text(junk_gold)]
	_sell.accessibility_name = "Sell all junk" if not junk.is_empty() else "No junk to sell"
	_sell.accessibility_description = _sell.tooltip_text
	var artifacts := Selling.artifacts(state)
	var artifact_gold := Selling.total_value(artifacts, catalog, b)
	_sell_artifacts.disabled = artifacts.is_empty()
	if artifacts.is_empty():
		_sell_artifacts.show_word(NO_ARTIFACTS_SHORT if narrow else NO_ARTIFACTS_TEXT)
		_sell_artifacts.tooltip_text = "No artifacts in the bag to sell. Equipped and protected artifacts are never sold here."
	else:
		_sell_artifacts.show_price((SELL_ARTIFACTS_SHORT if narrow else SELL_ARTIFACTS_TEXT) % UiFormat.short_text(artifacts.size()),
			"+%s" % UiFormat.short_text(artifact_gold))
		_sell_artifacts.tooltip_text = "Sell the bag's %d artifacts for %s gold. Equipped and protected artifacts are kept. You confirm first." % [artifacts.size(), UiFormat.int_text(artifact_gold)]
	_sell_artifacts.accessibility_name = "Sell bag artifacts" if not artifacts.is_empty() else "No artifacts to sell"
	_sell_artifacts.accessibility_description = _sell_artifacts.tooltip_text


func _link_focus() -> void:
	var tabs: Array[Control] = []
	tabs.assign(_tabs.get_children())
	UiNav.link_row(tabs, false)
	var filters: Array[Control] = []
	filters.assign(_filters)
	filters.append(_sort_picker)
	filters.append(_journal_button)
	filters.append(_supplies_button)
	filters.append(_forge_button)
	UiNav.link_row(filters, false)
	# Desktop: three columns (EQUIP, PROTECT, SELL), each row linked across. Mobile: EQUIP sits
	# over its row's PROTECT and SELL, so up and down walk EQUIP, PROTECT, the next EQUIP.
	var equips: Array[Control] = []
	var locks: Array[Control] = []
	var sells: Array[Control] = []
	var ladder: Array[Control] = []
	for node: Node in _bag_list.get_children():
		var row := node as GearRow
		equips.append(row.equip_button())
		locks.append(row.protect_button())
		sells.append(row.sell_button())
		ladder.append(row.equip_button())
		ladder.append(row.protect_button())
		var across: Array[Control] = [row.protect_button(), row.sell_button()]
		if not Layout.mobile:
			across.push_front(row.equip_button())
		UiNav.link_row(across, false)
	if Layout.mobile:
		UiNav.link_column(ladder, false)
	else:
		UiNav.link_column(equips, false)
		UiNav.link_column(locks, false)
	UiNav.link_column(sells, false)
	var worn: Array[Control] = []
	worn.assign(_cards)
	UiNav.link_column(worn, false)
	var worn_locks: Array[Control] = []
	for card: GearSlotCard in _cards:
		worn_locks.append(card.protect_button())
		UiNav.link_row([card, card.protect_button()] as Array[Control], false)
	UiNav.link_column(worn_locks, false)


func _apply_details() -> void:
	var show_all := not Layout.mobile or _details_toggle.button_pressed
	for card: GearSlotCard in _cards:
		card.set_details(show_all)


# --- Actions -------------------------------------------------------------------------------

func default_focus() -> Control:
	return _tabs.get_child(_selected) as Control if _selected < _tabs.get_child_count() else close_button()


## Selects roster unit `index` (its tab, the worn pieces and every comparison follow).
func select_unit(index: int) -> void:
	_select(index)


func _select(index: int) -> void:
	_selected = index
	_last_key = content_key()
	rebuild()


func _on_filter(filter: int) -> void:
	_filter = filter as GearSort.Filter
	_last_key = content_key()
	rebuild()


func _on_sort(index: int) -> void:
	_sort = _sort_picker.get_item_id(index) as GearSort.Sort
	_last_key = content_key()
	rebuild()


## EQUIP on a bag row: the piece must still be in the bag (Game.equip checks); the list keeps
## its scroll and focus moves to the row now in the same place.
func _on_equip(uid: int) -> void:
	Audio.play_sfx(&"click")
	Game.equip(_selected, uid)


## PROTECT on a bag row or a worn card: marks that one piece (Game.set_protected saves at once).
func _on_protect(uid: int, on: bool) -> void:
	Audio.play_sfx(&"click")
	Game.set_protected(uid, on)


## SELL on a bag row. An ordinary piece sells at once; a protected piece or an artifact asks
## first, on its own (SellConfirm), and only that confirmation can sell a protected piece.
func _on_sell(uid: int) -> void:
	Audio.play_sfx(&"click")
	var item := Game.state.inventory.find(uid)
	if item == null or item.relic:
		return
	if item.protected or item.is_artifact():
		confirm_panel().open_for_piece(uid)
	else:
		Game.sell_item(uid)


func _open_supplies() -> void:
	Audio.play_sfx(&"click")
	supplies_panel().open()


## The Supplies panel (made on first use, beside this panel in Overlays).
func supplies_panel() -> SuppliesView:
	if _supplies_panel == null:
		_supplies_panel = SuppliesView.new()
		_supplies_panel.name = "SuppliesView"
		get_parent().add_child(_supplies_panel)
	return _supplies_panel


func supplies_button() -> Button:
	return _supplies_button


func _open_forge() -> void:
	Audio.play_sfx(&"click")
	forge_panel().open()


## The Forge (made on first use, beside this panel in Overlays).
func forge_panel() -> ForgeView:
	if _forge_panel == null:
		_forge_panel = ForgeView.new()
		_forge_panel.name = "ForgeView"
		get_parent().add_child(_forge_panel)
	return _forge_panel


func forge_button() -> Button:
	return _forge_button


func _open_journal() -> void:
	Audio.play_sfx(&"click")
	journal_panel().open()


func _on_auto_equip(on: bool) -> void:
	Game.set_auto_equip(on)


func _on_auto_junk(on: bool) -> void:
	Game.set_auto_sell_junk(on)
	_auto_sell_junk.show_state(Game.state.auto_sell_junk, _auto_sell_junk.locked_reason)


## Turning auto-sell for artifacts on asks first (SellConfirm explains it and what it sells now);
## turning it off is immediate.
func _on_auto_artifacts(on: bool) -> void:
	if not on:
		Game.set_auto_sell_artifacts(false)
		return
	_auto_sell_artifacts.show_state(false, _auto_sell_artifacts.locked_reason)
	if Selling.auto_sell_unlocked(Game.state, Data.balance):
		confirm_panel().open_for(SellConfirm.Kind.AUTO_ARTIFACTS)


func _open_sale(kind: SellConfirm.Kind) -> void:
	Audio.play_sfx(&"click")
	confirm_panel().open_for(kind)


func _on_details_toggled(on: bool) -> void:
	_details_toggle.text = DETAILS_HIDE if on else DETAILS_SHOW
	_apply_details()


func _on_confirm_closed() -> void:
	if visible:
		_last_key = content_key()
		rebuild()


func _on_closed() -> void:
	if _confirm_panel != null and _confirm_panel.visible:
		_confirm_panel.close()
	if _journal_panel != null and _journal_panel.visible:
		_journal_panel.close()
	if _supplies_panel != null and _supplies_panel.visible:
		_supplies_panel.close()
	if _forge_panel != null and _forge_panel.visible:
		_forge_panel.close()


## The confirmation dialog (made on first use, beside this panel in Overlays).
func confirm_panel() -> SellConfirm:
	if _confirm_panel == null:
		_confirm_panel = SellConfirm.new()
		_confirm_panel.name = "SellConfirm"
		get_parent().add_child(_confirm_panel)
		_confirm_panel.closed.connect(_on_confirm_closed)
	return _confirm_panel


## The artifact journal (made on first use, beside this panel in Overlays).
func journal_panel() -> ArtifactJournal:
	if _journal_panel == null:
		_journal_panel = ArtifactJournal.new()
		_journal_panel.name = "ArtifactJournal"
		get_parent().add_child(_journal_panel)
	return _journal_panel


# --- For tests and tools -------------------------------------------------------------------

func journal_button() -> Button:
	return _journal_button



func selected_unit() -> int:
	return _selected


func set_filter(filter: GearSort.Filter) -> void:
	_filters[filter].button_pressed = true
	_on_filter(filter)


func set_sort(sort: GearSort.Sort) -> void:
	_sort_picker.select(sort)
	_on_sort(sort)


## The listed rows, top to bottom.
func rows() -> Array[GearRow]:
	var out: Array[GearRow] = []
	for child: Node in _bag_list.get_children():
		out.append(child as GearRow)
	return out


func row_for(uid: int) -> GearRow:
	return _rows.get("%d#1" % uid)


func tab(index: int) -> Button:
	return _tabs.get_child(index) as Button


func slot_card(slot: int) -> GearSlotCard:
	return _cards[slot]


func auto_equip_switch() -> RiftSwitch:
	return _auto


func auto_junk_switch() -> RiftSwitch:
	return _auto_sell_junk


func auto_artifacts_switch() -> RiftSwitch:
	return _auto_sell_artifacts


func sell_junk_button() -> RiftPriceButton:
	return _sell


func sell_artifacts_button() -> RiftPriceButton:
	return _sell_artifacts


func management() -> Control:
	return _footer


func empty_notice() -> PanelContainer:
	return _empty_notice


func full_notice() -> PanelContainer:
	return _full_notice


func bag_scroll() -> ScrollContainer:
	return _bag_scroll


func worn_scroll() -> ScrollContainer:
	return _worn_scroll
