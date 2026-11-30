class_name GuideStrip
extends PanelContainer
## The battle screen's guidance (ARCHITECTURE.md section 12), in the Rift family's look: one
## objective line, and under it the Next strip: the cheapest thing gold buys next (with a meter
## that fills as the gold comes in, and READY in words once it is affordable) and what the next
## ascension unlocks (with the level it needs). A one-time hint, when one is due, takes the
## strip's place until it is dismissed (a click or tap on it) or its time runs out; each hint
## is shown once per run and kept in the save. Everything is read from Guide, which reads the
## run: this control owns no rule.

signal alert_pressed
const METER_SIZE: Vector2 = Vector2(72, 6)
const COIN_PX: float = 18.0
const ICON_PX: float = 20.0
const TEXT_PX: int = 20
const CAPS_PX: int = 17
const ROW_GAP: int = 6
const PART_GAP: int = 10
const READY_TEXT: String = "READY"
const OBJECTIVE_CAPTION: String = "OBJECTIVE"
const BUY_CAPTION: String = "NEXT BUY"
const BUY_CAPTION_COMPACT: String = "NEXT"
const UNLOCK_CAPTION: String = "NEXT UNLOCK"
const HINT_CAPTION: String = "HINT"
const DISMISS_TIP: String = "Click to dismiss. Each hint shows once."
const DISMISS_TIP_TOUCH: String = "Tap to dismiss. Each hint shows once."

var _rows: VBoxContainer
var _objective: Label
var _objective_count: Label
var _next_row: BoxContainer
var _buy_box: HBoxContainer
var _buy_caption: Label
var _unlock_caption: Label
var _buy_name: Label
var _buy_cost: Label
var _buy_meter: RiftMeter
var _buy_ready: Label
var _divider: ColorRect
var _unlock_box: HBoxContainer
var _unlock_name: Label
var _unlock_meter: RiftMeter
var _unlock_count: Label
var _hint: Button
var _alert: Button ## Something open now that the player may want (a rift): stays until cleared.
var _hint_id: StringName = &""
var _hint_left: float = 0.0
var _hint_gap: float = 0.0
var _compact: bool = false
var _roomy: bool = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_BG, 0.9),
		RiftStyle.color(Palette.RIFT_TEAL, 0.35), 1, RiftStyle.BEVEL_CARD, 12.0))
	_rows = VBoxContainer.new()
	_rows.name = "Rows"
	_rows.add_theme_constant_override(&"separation", ROW_GAP)
	_rows.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_rows)
	_build_objective()
	_build_next()
	_build_hint()
	Events.state_changed.connect(refresh)
	Events.show_event.connect(_on_show_event)
	Layout.changed.connect(apply_layout)
	set_process(false)
	apply_layout()


func _build_objective() -> void:
	var row := HBoxContainer.new()
	row.name = "ObjectiveRow"
	row.add_theme_constant_override(&"separation", PART_GAP)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	_rows.add_child(row)
	var mark := RiftStyle.icon("arrow.svg", ICON_PX, RiftStyle.color(Palette.RIFT_TEAL))
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mark)
	row.add_child(_caption(OBJECTIVE_CAPTION, Palette.RIFT_TEAL))
	_objective = RiftStyle.text("", RiftStyle.BODY, TEXT_PX, RiftStyle.color(Palette.RIFT_TEXT))
	_objective.name = "Objective"
	_objective.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_objective.clip_text = true
	_objective.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_objective.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_objective)
	_objective_count = RiftStyle.text("", RiftStyle.BODY, TEXT_PX, RiftStyle.color(Palette.RIFT_TEXT_2))
	_objective_count.name = "ObjectiveCount"
	row.add_child(_objective_count)


func _build_next() -> void:
	_next_row = BoxContainer.new()
	_next_row.name = "NextRow"
	_next_row.add_theme_constant_override(&"separation", PART_GAP)
	_next_row.mouse_filter = Control.MOUSE_FILTER_PASS
	_rows.add_child(_next_row)
	_buy_box = HBoxContainer.new()
	_buy_box.name = "Buy"
	_buy_box.add_theme_constant_override(&"separation", PART_GAP)
	_buy_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buy_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_next_row.add_child(_buy_box)
	_buy_caption = _caption(BUY_CAPTION, Palette.RIFT_AMBER)
	_buy_box.add_child(_buy_caption)
	_buy_name = RiftStyle.text("", RiftStyle.BODY, TEXT_PX, RiftStyle.color(Palette.RIFT_TEXT))
	_buy_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buy_name.clip_text = true
	_buy_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_buy_box.add_child(_buy_name)
	var coin := RiftStyle.icon("coin.svg", COIN_PX, RiftStyle.color(Palette.RIFT_AMBER))
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_buy_box.add_child(coin)
	_buy_cost = RiftStyle.text("", RiftStyle.BODY, TEXT_PX, RiftStyle.color(Palette.RIFT_AMBER))
	_buy_box.add_child(_buy_cost)
	_buy_meter = _meter(Palette.RIFT_AMBER)
	_buy_box.add_child(_buy_meter)
	_buy_ready = RiftStyle.text(READY_TEXT, RiftStyle.CAPS, CAPS_PX, RiftStyle.color(Palette.RIFT_TEAL))
	_buy_ready.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_buy_box.add_child(_buy_ready)
	_divider = RiftStyle.rule(true, 0.8)
	_next_row.add_child(_divider)
	_unlock_box = HBoxContainer.new()
	_unlock_box.name = "Unlock"
	_unlock_box.add_theme_constant_override(&"separation", PART_GAP)
	_unlock_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unlock_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_next_row.add_child(_unlock_box)
	_unlock_caption = _caption(UNLOCK_CAPTION, Palette.RIFT_TEAL)
	_unlock_box.add_child(_unlock_caption)
	_unlock_name = RiftStyle.text("", RiftStyle.BODY, TEXT_PX, RiftStyle.color(Palette.RIFT_TEXT))
	_unlock_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unlock_name.clip_text = true
	_unlock_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_unlock_box.add_child(_unlock_name)
	_unlock_meter = _meter(Palette.RIFT_TEAL)
	_unlock_box.add_child(_unlock_meter)
	_unlock_count = RiftStyle.text("", RiftStyle.BODY, TEXT_PX, RiftStyle.color(Palette.RIFT_TEXT_2))
	_unlock_box.add_child(_unlock_count)


func _build_hint() -> void:
	_hint = Button.new()
	_hint.name = "Hint"
	_hint.visible = false
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hint.icon = IconSources.texture("info.svg", 1.0)
	_hint.add_theme_constant_override(&"icon_max_width", int(ICON_PX) + 4)
	_hint.focus_mode = Control.FOCUS_NONE
	RiftStyle.style_button(_hint, Palette.RIFT_TEAL, TEXT_PX, RiftStyle.BODY)
	_hint.pressed.connect(dismiss_hint)
	_rows.add_child(_hint)
	_alert = Button.new()
	_alert.name = "Alert"
	_alert.visible = false
	_alert.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_alert.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_alert.focus_mode = Control.FOCUS_NONE
	RiftStyle.style_button(_alert, Palette.RIFT_VIOLET, TEXT_PX, RiftStyle.BODY)
	_alert.pressed.connect(func() -> void: alert_pressed.emit())
	_rows.add_child(_alert)


## Shows a standing alert the player can press ("" takes it away). It sits under the guide's
## rows, thumb-sized like the hint, and stays until it is cleared.
func set_alert(text: String, tip: String = "") -> void:
	if _alert.text == text and _alert.visible == (not text.is_empty()):
		return
	_alert.text = text
	_alert.tooltip_text = tip
	_alert.visible = not text.is_empty()


func alert_button() -> Button:
	return _alert


func _caption(text: String, token: StringName) -> Label:
	var label := RiftStyle.text(text, RiftStyle.CAPS, CAPS_PX, RiftStyle.color(token))
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label


func _meter(token: StringName) -> RiftMeter:
	var meter := RiftMeter.new()
	meter.fill = token
	meter.custom_minimum_size = METER_SIZE
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return meter


## Compact (phones): one short Next line. Names shorten ("Recruit", "Ascension 1"), the
## objective drops the menu it points at, the unlock half drops its caption and meter, and the
## level count says how far it is.
func set_compact(on: bool) -> void:
	_compact = on
	_buy_caption.text = BUY_CAPTION_COMPACT if on else BUY_CAPTION
	_unlock_caption.visible = not on
	_fit_meters()
	refresh()


## Stacked (desktop): Next buy over Next unlock, each with its full name; otherwise side by
## side on one line. `roomy` says whether the unlock line has room for its meter.
func set_stacked(on: bool, roomy: bool = true) -> void:
	_next_row.vertical = on
	_divider.visible = not on
	_roomy = roomy
	_fit_meters()


## The unlock meter gives its room up when the strip is narrow or compact (the level count
## beside it says the same thing).
func _fit_meters() -> void:
	_unlock_meter.visible = not _compact and _roomy


func apply_layout() -> void:
	RiftStyle.refit(self)
	_hint.tooltip_text = DISMISS_TIP_TOUCH if Layout.mobile else DISMISS_TIP
	refresh()


func _on_show_event(ev: Dictionary) -> void:
	# Records move without a menu change (a wipe, a first drop): look again when a battle ends.
	var kind: StringName = ev[BattleEvent.KEY_KIND]
	if kind == BattleEvent.STAGE or kind == BattleEvent.BATTLE_START or kind == BattleEvent.DROP:
		refresh()


## Reads the run and shows the objective, the next buy, the next unlock, and any hint due.
func refresh() -> void:
	var state := Game.state
	if state == null or _objective == null:
		return
	var b := Data.balance
	var goal := Guide.objective(state, Data.catalog, b)
	var words := str(goal[Guide.KEY_TEXT])
	# A phone's line is short: the menu an objective points at ("(UPGRADES)") stays in the tip.
	_put(_objective, words.get_slice(" (", 0) if _compact else words)
	_objective.tooltip_text = words
	var need := int(goal[Guide.KEY_NEED])
	_put(_objective_count, _count_text(goal) if need > 0 else "")
	_objective_count.visible = need > 0
	var buy := Guide.next_buy(state, Data.catalog, b)
	_buy_box.visible = not buy.is_empty()
	if not buy.is_empty():
		var cost := int(buy[Guide.KEY_COST])
		_put(_buy_name, _buy_label(buy))
		_put(_buy_cost, UiFormat.short_text(cost))
		_buy_meter.set_values(clampi(state.gold, 0, cost), cost)
		_buy_meter.visible = state.gold < cost
		_buy_ready.visible = state.gold >= cost
		_buy_box.tooltip_text = "%s costs %s gold. You have %s." % [buy[Guide.KEY_NAME], UiFormat.int_text(cost), UiFormat.int_text(state.gold)]
	var unlock := Guide.next_unlock(state, Data.catalog, b)
	_unlock_box.visible = not unlock.is_empty()
	_divider.visible = not unlock.is_empty() and not buy.is_empty() and not _next_row.vertical
	if not unlock.is_empty():
		var names: PackedStringArray = unlock[Guide.KEY_NAMES]
		var target := int(unlock[Guide.KEY_ASCENSION])
		var full := "Ascension %d: %s" % [target, ", ".join(names)]
		_put(_unlock_name, ("Ascension %d" % target) if _compact else full)
		var level := mini(state.highest_level(), b.ascension_min_level)
		_unlock_meter.set_values(level, b.ascension_min_level)
		_put(_unlock_count, "Lv %d / %d" % [level, b.ascension_min_level])
		_unlock_box.tooltip_text = "%s. Ascend from level %d (your highest is %d)." % [full, b.ascension_min_level, state.highest_level()]
	_next_row.visible = _hint_id == &"" and (not buy.is_empty() or not unlock.is_empty())
	_offer_hint()


static func _count_text(goal: Dictionary) -> String:
	var have := int(goal[Guide.KEY_HAVE])
	var need := int(goal[Guide.KEY_NEED])
	match goal[Guide.KEY_ID]:
		Guide.FIRST_UPGRADE, Guide.SECOND_UNIT:
			return "%s gold" % UiFormat.short_text(need)
		Guide.ASCEND_LEVEL:
			return "Lv %d / %d" % [mini(have, need), need]
		Guide.FIRST_BOSS, Guide.NEXT_BOSS:
			return "Stage %d / %d" % [mini(have, need), need]
	return "%d / %d" % [mini(have, need), need]


func _buy_label(buy: Dictionary) -> String:
	if not _compact:
		return str(buy[Guide.KEY_NAME])
	return "Recruit" if buy[Guide.KEY_KIND] == Guide.BUY_HIRE else "Upgrade"


static func _put(label: Label, text: String) -> void:
	if label.text != text:
		label.text = text


# --- Hints -----------------------------------------------------------------------------------

## Shows the most pressing hint that is due, unless one is up, the welcome panel has not been
## closed yet, or the last one only just went.
func _offer_hint() -> void:
	if _hint_id != &"" or _hint_gap > 0.0 or not Game.intro_seen or Game.is_catching_up():
		return
	var due := Guide.due_hints(Game.state, Data.catalog, Data.balance)
	if due.is_empty():
		return
	_hint_id = due[0]
	Game.mark_hint(_hint_id)
	_hint.text = "%s  %s" % [HINT_CAPTION, Guide.hint_text(_hint_id, Game.state, Data.catalog, Data.balance)]
	_hint.visible = true
	_next_row.visible = false
	_hint_left = Data.balance.hint_hold_ms / 1000.0
	set_process(true)


## Puts the hint away (the player clicked it, or its time ran out). It does not come back.
func dismiss_hint() -> void:
	if _hint_id == &"":
		return
	_hint_id = &""
	_hint.visible = false
	_hint_gap = Data.balance.hint_gap_ms / 1000.0
	set_process(true)
	refresh()


func _process(delta: float) -> void:
	if _hint_id != &"":
		_hint_left -= delta
		if _hint_left <= 0.0:
			dismiss_hint()
		return
	_hint_gap -= delta
	if _hint_gap <= 0.0:
		_hint_gap = 0.0
		set_process(false)
		refresh()


## The hint on show (&"" for none).
func hint_id() -> StringName:
	return _hint_id


func hint_button() -> Button:
	return _hint


func objective_text() -> String:
	return _objective.text


func objective_count_text() -> String:
	return _objective_count.text if _objective_count.visible else ""


## "Recruit a unit 150" or "... READY"; "" when there is nothing to buy.
func buy_text() -> String:
	if not _buy_box.visible:
		return ""
	return "%s %s%s" % [_buy_name.text, _buy_cost.text, " " + READY_TEXT if _buy_ready.visible else ""]


func buy_fraction() -> float:
	return _buy_meter.fraction()


## "Ascension 1: 2x speed, Blitz"; "" once nothing is left to unlock.
func unlock_text() -> String:
	return _unlock_name.text if _unlock_box.visible else ""


func unlock_count_text() -> String:
	return _unlock_count.text if _unlock_box.visible else ""


func is_next_shown() -> bool:
	return _next_row.visible
