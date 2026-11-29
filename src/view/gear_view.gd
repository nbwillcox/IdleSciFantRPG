extends OverlayPanel
## Gear screen: pick a roster unit, see what it wears, and equip pieces from the bag.
## Scores come from Game (core rules); this view only lists and sends equip commands.
## Keys: the unit bar is a row; worn pieces are focusable so their tooltips show; the bag
## scrolls to the focused piece.

const UNIT_BUTTON_SIZE: Vector2 = Vector2(0, 52)
const EQUIPPED_WIDTH: float = 600.0
const EMPTY_TEXT: String = "Empty"
const EQUIP_TEXT: String = "EQUIP"
const PULSE_SPEED: float = 3.0
const PULSE_DEPTH: float = 0.3
const PORTRAIT_HEIGHT: float = 230.0
const MOBILE_PORTRAIT_HEIGHT: float = 150.0
## Desktop: the portrait gives up height, down to this, before the worn pieces have to scroll.
const PORTRAIT_MIN_HEIGHT: float = 110.0
const EQUIP_META: StringName = &"equip_button"
const SELL_ARTIFACTS_TIP: String = "Sells every artifact in the bag for about 10x what other gear fetches. Worn artifacts are kept. Press twice to confirm."
const SELL_TIP: String = "Sells every bag piece that would not improve any unit on your roster. Artifacts are kept."
const AUTO_SELL_JUNK_TEXT: String = "Auto-sell junk"
const AUTO_SELL_ARTIFACTS_TEXT: String = "Auto-sell artifacts"
const AUTO_SELL_JUNK_TIP: String = "Sells junk as it drops: bag pieces no unit on your roster would use. Artifacts are kept."
const AUTO_SELL_ARTIFACTS_TIP: String = "Sells every artifact in the bag as it drops. Auto-equip puts on any upgrade first, and worn artifacts are kept."
## Button texts: %d a count, %s a short number (UiFormat.short_text). Each button keeps the width
## of its widest text, so a new total never moves the row.
const SELL_JUNK_TEXT: String = "SELL ALL JUNK  (%d  ·  +%s GOLD)"
const NO_JUNK_TEXT: String = "NO JUNK TO SELL"
const SELL_ARTIFACTS_TEXT: String = "SELL ARTIFACTS  (%d  ·  +%s GOLD)"
const CONFIRM_ARTIFACTS_TEXT: String = "CONFIRM: SELL %d FOR %s GOLD?"
const NO_ARTIFACTS_TEXT: String = "NO ARTIFACTS TO SELL"
const VALUE_TIP: String = "\nTotal: %s gold."
## A unit button's level, and a bag row's score change, keep room for this many digits.
const LEVEL_TEXT: String = "%s  Lv %s"
const LEVEL_DIGITS: int = 3
const CHANGE_FORMATS: PackedStringArray = ["+%s", "-%s"]

var _selected: int = 0
var _unit_bar: HFlowContainer
var _left: VBoxContainer
var _actions: HFlowContainer
var _worn_scroll: ScrollContainer
var _equipped: VBoxContainer
var _bag_title: Label
var _bag_list: VBoxContainer
var _auto: CheckButton
## Auto-sell toggles, shown from auto_sell_ascensions.
var _auto_sell_junk: CheckButton
var _auto_sell_artifacts: CheckButton
## Holds both auto-sell toggles: one row that wraps whole onto its own line (a column on a
## narrow layout).
var _auto_sell_row: BoxContainer
var _portrait: HoloPortrait
var _sell: Button
var _sell_artifacts: Button
## True after the first press of the artifact button; the second press sells. Any change to
## the bag (or closing the panel) asks again.
var _artifacts_armed: bool = false
var _glowing: Array[CanvasItem] = []
var _time: float = 0.0


func title() -> String:
	return "GEAR"


func build() -> void:
	# The unit buttons wrap onto more rows when they run out of width (a full roster, a phone).
	_unit_bar = HFlowContainer.new()
	body.add_child(_unit_bar)
	# The action row (auto-equip and the sell buttons) sits under the unit buttons, above the
	# gear lists, so selling never needs a scroll. One row on desktop; the sell buttons wrap
	# under the toggle when the panel is narrow.
	_actions = HFlowContainer.new()
	body.add_child(_actions)
	_auto = CheckButton.new()
	_auto.text = "Auto-equip upgrades"
	_auto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_auto.toggled.connect(Game.set_auto_equip)
	_actions.add_child(_auto)
	_sell = Button.new()
	_sell.tooltip_text = SELL_TIP
	_sell.pressed.connect(Game.sell_junk)
	_actions.add_child(_sell)
	_sell_artifacts = Button.new()
	_sell_artifacts.tooltip_text = SELL_ARTIFACTS_TIP
	_sell_artifacts.set_meta(UiNav.KEY_META, "sell_artifacts")
	_sell_artifacts.pressed.connect(_on_sell_artifacts)
	_actions.add_child(_sell_artifacts)
	# The auto-sell toggles (from auto_sell_ascensions) come last, together: they wrap under
	# the buttons.
	_auto_sell_row = flow_box(Flow.STACK_NARROW)
	_auto_sell_row.visible = false
	_actions.add_child(_auto_sell_row)
	_auto_sell_junk = _toggle(AUTO_SELL_JUNK_TEXT, AUTO_SELL_JUNK_TIP, Game.set_auto_sell_junk)
	_auto_sell_artifacts = _toggle(AUTO_SELL_ARTIFACTS_TEXT, AUTO_SELL_ARTIFACTS_TIP, Game.set_auto_sell_artifacts)
	var columns := flow_box()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(columns)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(EQUIPPED_WIDTH, 0)
	columns.add_child(left)
	_left = left
	_portrait = HoloPortrait.new()
	_portrait.custom_minimum_size = Vector2(0, PORTRAIT_HEIGHT)
	left.add_child(_portrait)
	left.add_child(_sub_header("EQUIPPED"))
	# Worn artifacts' stat lines wrap and make the cards taller than the panel has room for.
	# The portrait shrinks to make room (_fit_portrait); past that the worn pieces scroll
	# inside the panel instead of running past the frame.
	_worn_scroll = list_scroll()
	left.add_child(_worn_scroll)
	_equipped = VBoxContainer.new()
	_equipped.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_worn_scroll.add_child(_equipped)
	_worn_scroll.resized.connect(_queue_fit_portrait)
	_equipped.minimum_size_changed.connect(_queue_fit_portrait)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(right)
	_bag_title = _sub_header("")
	right.add_child(_bag_title)
	var scroll := list_scroll()
	right.add_child(scroll)
	_bag_list = VBoxContainer.new()
	_bag_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_bag_list)
	closed.connect(func() -> void: _artifacts_armed = false)


## The mobile layout drops the fixed column width and shortens the portrait. The sell buttons
## get room for their widest texts in the current fonts.
func apply_layout() -> void:
	var mobile := Layout.mobile
	var count := UiFormat.DIGIT_SLOT.repeat(2) # The bag holds under 100 pieces.
	UiFormat.reserve_width(_sell, [SELL_JUNK_TEXT.replace("%d", count), NO_JUNK_TEXT])
	UiFormat.reserve_width(_sell_artifacts, [SELL_ARTIFACTS_TEXT.replace("%d", count),
		CONFIRM_ARTIFACTS_TEXT.replace("%d", count), NO_ARTIFACTS_TEXT])
	_left.custom_minimum_size = Vector2(0.0 if mobile else EQUIPPED_WIDTH, 0)
	_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL if mobile else Control.SIZE_FILL
	_portrait.custom_minimum_size = Vector2(0, MOBILE_PORTRAIT_HEIGHT if mobile else PORTRAIT_HEIGHT)
	if _built and visible and Game.state != null:
		rebuild()


func _queue_fit_portrait() -> void:
	_fit_portrait.call_deferred()


## Desktop: the portrait is PORTRAIT_HEIGHT tall unless the worn pieces need the room; then it
## shrinks, never under PORTRAIT_MIN_HEIGHT. The portrait and the worn list share a fixed height
## (the list takes what the portrait leaves), so this settles in one step.
func _fit_portrait() -> void:
	if Layout.mobile or not is_visible_in_tree():
		return
	var room := _portrait.size.y + _worn_scroll.size.y
	var want := clampf(room - _equipped.get_combined_minimum_size().y, PORTRAIT_MIN_HEIGHT, PORTRAIT_HEIGHT)
	if absf(_portrait.custom_minimum_size.y - want) > 0.5:
		_portrait.custom_minimum_size = Vector2(0, want)


## The row with the auto-equip toggle and the sell buttons.
func action_row() -> Control:
	return _actions


func refresh() -> void:
	var state := Game.state
	_selected = clampi(_selected, 0, state.roster.size() - 1)
	_glowing.clear()
	_fill_unit_bar(state)
	_fill_equipped(state.roster[_selected])
	_portrait.texture = Data.catalog.find_unit(state.roster[_selected].def_id).sprite
	_portrait.queue_redraw()
	_fill_bag(state)
	_auto.set_pressed_no_signal(state.auto_equip)
	var auto_sell := Selling.auto_sell_unlocked(state, Data.balance)
	_auto_sell_row.visible = auto_sell
	_auto_sell_junk.set_pressed_no_signal(state.auto_sell_junk)
	_auto_sell_artifacts.set_pressed_no_signal(state.auto_sell_artifacts)
	var junk_count := Selling.junk(state, Data.catalog, Data.balance).size()
	_sell.disabled = junk_count == 0
	var junk_value := Selling.junk_value(state, Data.catalog, Data.balance)
	_sell.text = SELL_JUNK_TEXT % [junk_count, UiFormat.short_text(junk_value)] if junk_count > 0 else NO_JUNK_TEXT
	_sell.tooltip_text = SELL_TIP + (VALUE_TIP % UiFormat.int_text(junk_value) if junk_count > 0 else "")
	_artifacts_armed = false
	_refresh_artifact_button(state)


func _refresh_artifact_button(state: GameState) -> void:
	var artifacts := Selling.artifacts(state)
	_sell_artifacts.disabled = artifacts.is_empty()
	_sell_artifacts.visible = not artifacts.is_empty() or state.artifacts_seen
	var value := Selling.total_value(artifacts, Data.catalog, Data.balance)
	var gold := UiFormat.short_text(value)
	_sell_artifacts.tooltip_text = SELL_ARTIFACTS_TIP + ("" if artifacts.is_empty() else VALUE_TIP % UiFormat.int_text(value))
	if artifacts.is_empty():
		_sell_artifacts.text = NO_ARTIFACTS_TEXT
	elif _artifacts_armed:
		_sell_artifacts.text = CONFIRM_ARTIFACTS_TEXT % [artifacts.size(), gold]
	else:
		_sell_artifacts.text = SELL_ARTIFACTS_TEXT % [artifacts.size(), gold]


func _on_sell_artifacts() -> void:
	if not _artifacts_armed:
		_artifacts_armed = true
		_refresh_artifact_button(Game.state)
		return
	_artifacts_armed = false
	Game.sell_artifacts()


func default_focus() -> Control:
	return _unit_bar.get_child(_selected) as Control if _selected < _unit_bar.get_child_count() else null


func content_key() -> String:
	var state := Game.state
	var parts := PackedStringArray([str(_selected), str(state.auto_equip), str(state.auto_sell_junk),
		str(state.auto_sell_artifacts), str(Selling.auto_sell_unlocked(state, Data.balance))])
	for unit: Unit in state.roster:
		parts.append(str(unit.level))
		for item: GearItem in unit.gear:
			parts.append(str(item.uid) if item != null else "-")
	for item: GearItem in state.inventory.items:
		parts.append(str(item.uid))
	return ",".join(parts)


func _process(delta: float) -> void:
	if _glowing.is_empty():
		return
	_time += delta
	var glow := 1.0 + PULSE_DEPTH * (0.5 + 0.5 * sin(_time * PULSE_SPEED))
	for item: CanvasItem in _glowing:
		item.self_modulate = Color(glow, glow, glow)


func _fill_unit_bar(state: GameState) -> void:
	clear_children(_unit_bar)
	for index: int in state.roster.size():
		var unit := state.roster[index]
		var button := Button.new()
		button.toggle_mode = true
		button.button_pressed = index == _selected
		button.set_meta(UiNav.KEY_META, "unit:%d" % index)
		button.custom_minimum_size = UNIT_BUTTON_SIZE
		var unit_name := Data.catalog.find_unit(unit.def_id).display_name
		var shown_name := unit_name.get_slice(" ", 0) if Layout.narrow() else unit_name
		button.text = LEVEL_TEXT % [shown_name, unit.level]
		button.pressed.connect(_select.bind(index))
		button.tooltip_text = UnitText.unit_tooltip(Data.catalog.find_unit(unit.def_id), unit.level, Data.balance)
		_unit_bar.add_child(button)
		# Room for a three-digit level, so a level-up never rewraps the unit buttons.
		UiFormat.reserve_width(button, [LEVEL_TEXT % [shown_name, UiFormat.DIGIT_SLOT.repeat(LEVEL_DIGITS)]])
	var row: Array[Control] = []
	row.assign(_unit_bar.get_children())
	UiNav.link_row(row)


func _fill_equipped(unit: Unit) -> void:
	clear_children(_equipped)
	for slot: int in DefEnums.GearSlot.size():
		var card := PanelContainer.new()
		card.theme_type_variation = &"CardPanel"
		# Focusable so keys can show the worn piece's tooltip.
		card.focus_mode = Control.FOCUS_ALL
		card.set_meta(UiNav.KEY_META, "worn:%d" % slot)
		var column := VBoxContainer.new()
		card.add_child(column)
		column.add_child(_small(UiFormat.slot_name(slot).to_upper()))
		var item: GearItem = unit.gear[slot]
		column.add_child(_item_name_label(item))
		if item != null:
			column.add_child(_wrapping(_small(GearText.stat_line(item))))
			card.tooltip_text = "%s\nScore for this unit: %s" % [GearText.tooltip(item, Data.catalog, Data.balance), UiFormat.int_text(Game.item_score(_selected, item))]
		_equipped.add_child(card)


func _fill_bag(state: GameState) -> void:
	clear_children(_bag_list)
	_bag_title.text = "BAG  %d / %d" % [state.inventory.items.size(), Data.balance.inventory_max]
	var unit := state.roster[_selected]
	var scored: Array[Array] = []
	for item: GearItem in state.inventory.items:
		scored.append([Game.item_score(_selected, item), item])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var buttons: Array[Control] = []
	for entry: Array in scored:
		var item: GearItem = entry[1]
		var worn: GearItem = unit.gear[item.slot]
		var worn_score: int = Game.item_score(_selected, worn) if worn != null else 0
		var row := _bag_row(item, entry[0] - worn_score)
		row.tooltip_text = "%s\nScore for this unit: %s (worn: %s)" % [GearText.tooltip(item, Data.catalog, Data.balance), UiFormat.int_text(entry[0]), UiFormat.int_text(worn_score)]
		if Selling.is_junk(state, item, Data.catalog, Data.balance):
			row.tooltip_text += "\nJunk: no unit would use it. Sells for %s gold." % UiFormat.int_text(Selling.value(item, Data.catalog, Data.balance))
		_bag_list.add_child(row)
		buttons.append(row.get_meta(EQUIP_META) as Control)
	UiNav.link_column(buttons, false)


func _bag_row(item: GearItem, delta: int) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = &"CardPanel"
	var row := HBoxContainer.new()
	card.add_child(row)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	text.add_child(_item_name_label(item))
	text.add_child(_wrapping(_small(GearText.stat_line(item, true))))
	var change := Label.new()
	change.theme_type_variation = &"SubHeader"
	change.text = ("+" + UiFormat.short_text(delta)) if delta > 0 else UiFormat.short_text(delta)
	change.add_theme_color_override(&"font_color", Palette.color(Palette.LIME if delta > 0 else Palette.TEXT_2))
	# A fixed, right-aligned column: every row's EQUIP button lines up.
	change.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(change)
	UiFormat.reserve_width(change, CHANGE_FORMATS)

	var equip := Button.new()
	equip.text = EQUIP_TEXT
	equip.set_meta(UiNav.KEY_META, "bag:%d" % item.uid)
	equip.pressed.connect(Game.equip.bind(_selected, item.uid))
	row.add_child(equip)
	card.set_meta(EQUIP_META, equip)
	return card


func _item_name_label(item: GearItem) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"NameLabel"
	if item == null:
		label.text = EMPTY_TEXT
		label.add_theme_color_override(&"font_color", Palette.color(Palette.TEXT_2))
		return label
	label.text = GearText.item_name(item, Data.catalog)
	_wrapping(label)
	label.add_theme_color_override(&"font_color", GearText.rarity_color(item.tier, Data.catalog))
	if item.special:
		_glowing.append(label)
	return label


## An auto-sell toggle in the action row.
func _toggle(text: String, tip: String, on_toggled: Callable) -> CheckButton:
	var toggle := CheckButton.new()
	toggle.text = text
	toggle.tooltip_text = tip
	toggle.toggled.connect(on_toggled)
	_auto_sell_row.add_child(toggle)
	return toggle


func _select(index: int) -> void:
	_selected = index
	_last_key = content_key()
	rebuild()


func _sub_header(text: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"SubHeader"
	label.text = text
	return label


func _small(text: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"Small"
	label.text = text
	return label


## Lets a label wrap inside its column instead of widening the panel past the screen edge.
func _wrapping(label: Label) -> Label:
	return wrapped(label)
