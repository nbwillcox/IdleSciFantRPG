extends OverlayPanel
## Ascension screen: requirement and bonus, the Rift Shards an ascension would pay, the Rift
## Perk shop, and a two-step confirm. Rules come from core (AscensionRules, RiftPerks); this
## view sends Game.ascend() and Game.buy_perk(). Keys start on the first perk, not on Ascend.

const CONFIRM_TEXT: String = "CONFIRM: ASCEND NOW"
const ASCEND_TEXT: String = "ASCEND"
const RESETS_TEXT: String = "Resets: unit levels and XP, all gear, and the stage counter."
const KEEPS_TEXT: String = "Keeps: your roster, environments, gold, upgrades, Rift Perks, and every ascension bonus."
## From keep_artifacts_ascensions, worn artifacts stay on and the bag's artifacts and junk sell.
const RESETS_KEEPING_TEXT: String = "Resets: unit levels and XP, the stage counter, and all gear but worn artifacts."
const KEEPS_KEEPING_TEXT: String = "Keeps: your roster, worn artifacts, environments, gold, upgrades, Rift Perks, and every ascension bonus."
## The numbers get a short line of their own, so they never rewrap the sentence above them.
const SALE_TEXT: String = "Sells first: the bag's artifacts and junk.\n%d pieces for %s gold."
const NO_SALE_TEXT: String = "Sells first: the bag's artifacts and junk.\nNothing to sell right now."
const SALE_TIP: String = "%s gold"
const KEEP_LATER_TEXT: String = "From ascension %d, ascending keeps worn artifacts and sells the bag's artifacts and junk."
const EMBLEM: Texture2D = preload("res://assets/ui/icons/ascend.svg")
const EMBLEM_SIZE: Vector2 = Vector2(84, 84)
const PROGRESS_HEIGHT: float = 6.0
const PERK_GAP: int = 12
const ASCEND_HEIGHT: float = 64.0
const SHARDS_FONT_SIZE: int = 22
## The shards line, as chips (%s a short number); and the perk buttons.
const SHARDS_TEXT: String = "%s RIFT SHARDS"
const PAYS_TEXT: String = "ASCENDING NOW PAYS +%s"
const RATE_TEXT: String = "(1 PER %d STAGES PUSHED THIS RUN)"
const BUY_TEXT: String = "BUY  %s"
const MAX_TEXT: String = "MAX"
const SHARDS_TIP: String = "Rift Shards: %s"
const PAYS_TIP: String = "Ascending now pays %s Rift Shards."
const COST_TIP: String = "Next level: %s Rift Shards."

var _status: Label
var _bonus: Label
var _resets: Label
var _keeps: Label
## What ascending sells first (from keep_artifacts_ascensions), or when that starts.
var _sale: Label
## Shards, what ascending pays, and the rate: chips, so a growing count never rewraps the line.
var _shards: HFlowContainer
var _shards_chip: Label
var _pays_chip: Label
var _rate_chip: Label
var _lore: Label
var _emblem: TextureRect
var _progress: StatBar
var _button: Button
var _armed: bool = false
var _perk_levels: Dictionary[StringName, Label] = {}
var _perk_buttons: Dictionary[StringName, Button] = {}


func title() -> String:
	return "ASCENSION"


func build() -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 28)
	body.add_child(top)
	_emblem = TextureRect.new()
	_emblem.texture = EMBLEM
	_emblem.custom_minimum_size = EMBLEM_SIZE
	_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(_emblem)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(info)
	_status = wrapped(_label(&"SubHeader"))
	_bonus = wrapped(_label(&"NameLabel"))
	_shards = chip_row()
	_shards_chip = _shards_label()
	_pays_chip = _shards_label()
	_rate_chip = _shards_label()
	info.add_child(_status)
	info.add_child(_bonus)
	info.add_child(_shards)
	_resets = wrapped(_label(&"Small"))
	_resets.text = RESETS_TEXT
	info.add_child(_resets)
	_keeps = wrapped(_label(&"Small"))
	_keeps.text = KEEPS_TEXT
	info.add_child(_keeps)
	_sale = wrapped(_label(&"Small"))
	_sale.mouse_filter = Control.MOUSE_FILTER_PASS
	info.add_child(_sale)
	_lore = _label(&"LogLabel")
	_lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lore.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_lore)
	body.add_child(HoloRule.new())
	var perk_header := wrapped(_label(&"SubHeader"))
	perk_header.text = "RIFT PERKS  ·  BOUGHT WITH SHARDS, KEPT FOREVER"
	body.add_child(perk_header)
	# A row of cards on desktop; a list on the mobile layout.
	var perks := flow_box(Flow.STACK_MOBILE, PERK_GAP)
	perks.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(perks)
	for def: RiftPerkDef in Data.catalog.perks:
		perks.add_child(_perk_card(def))
	UiNav.link_row(UiNav.focusables(perks))
	_progress = StatBar.new()
	_progress.fill_token = Palette.CYAN
	_progress.custom_minimum_size = Vector2(0, PROGRESS_HEIGHT)
	body.add_child(_progress)
	_button = Button.new()
	_button.custom_minimum_size = Vector2(0, ASCEND_HEIGHT)
	_button.pressed.connect(_on_pressed)
	body.add_child(_button)


## The Ascend button is a primary action: taller on the mobile layout.
func apply_layout() -> void:
	Layout.set_min(_button, Vector2(0, maxf(ASCEND_HEIGHT, Layout.touch_primary())))
	_emblem.visible = not Layout.narrow()
	UiFormat.reserve_width(_shards_chip, [SHARDS_TEXT])
	UiFormat.reserve_width(_pays_chip, [PAYS_TEXT])
	for buy: Button in _perk_buttons.values():
		UiFormat.reserve_width(buy, [BUY_TEXT, MAX_TEXT])


func open() -> void:
	_armed = false
	super.open()


func refresh() -> void:
	var state := Game.state
	var b := Data.balance
	var count := state.ascension.count
	var ready := AscensionRules.can_ascend(state, b)
	_status.text = "ASCENSIONS %d    HIGHEST LEVEL %d / %d%s" % [
		count, state.highest_level(), b.ascension_min_level, "    READY" if ready else ""]
	_bonus.text = "All stats +%d%%, XP +%d%% now.  After ascending: stats +%d%%, XP +%d%%." % [
		AscensionRules.stat_pct(count, b) - IntMath.PERCENT, AscensionRules.xp_pct(count, b) - IntMath.PERCENT,
		AscensionRules.stat_pct(count + 1, b) - IntMath.PERCENT, AscensionRules.xp_pct(count + 1, b) - IntMath.PERCENT]
	var pays := RiftPerks.shards_for_ascending(state, b)
	_shards_chip.text = SHARDS_TEXT % UiFormat.short_text(state.shards)
	_shards_chip.tooltip_text = SHARDS_TIP % UiFormat.int_text(state.shards)
	_pays_chip.text = PAYS_TEXT % UiFormat.short_text(pays)
	_pays_chip.tooltip_text = PAYS_TIP % UiFormat.int_text(pays)
	_rate_chip.text = RATE_TEXT % b.shard_stage_divisor
	_lore.text = Game.ascension_lore(count + 1)
	_refresh_keeping(state, b)
	_emblem.self_modulate = Palette.color(Palette.CYAN) if ready else Palette.color(Palette.TEXT_2) * Color(1, 1, 1, 0.5)
	_progress.set_values(mini(state.highest_level(), b.ascension_min_level), b.ascension_min_level)
	_button.disabled = not ready
	_button.text = CONFIRM_TEXT if _armed and ready else ASCEND_TEXT
	for def: RiftPerkDef in Data.catalog.perks:
		var level := RiftPerks.level(state, def.id)
		_perk_levels[def.id].text = ("Lv %d / %d" % [level, def.max_level]) if def.max_level > 0 else ("Lv %d" % level)
		var check := RiftPerks.check_buy(state, def.id, Data.catalog)
		var buy := _perk_buttons[def.id]
		buy.disabled = check != RiftPerks.Result.OK
		buy.text = MAX_TEXT if check == RiftPerks.Result.MAXED else BUY_TEXT % UiFormat.short_text(RiftPerks.next_cost(state, def))
		buy.tooltip_text = "" if check == RiftPerks.Result.MAXED else COST_TIP % UiFormat.int_text(RiftPerks.next_cost(state, def))


func _perk_card(def: RiftPerkDef) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = &"CardPanel"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Desktop: text over the buy button. Mobile layout: text beside it.
	var outer := flow_box(Flow.ROW_MOBILE)
	card.add_child(outer)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(column)
	var name_label := _label(&"NameLabel")
	name_label.text = def.display_name
	column.add_child(name_label)
	var level := _label(&"CapsLabel")
	column.add_child(level)
	_perk_levels[def.id] = level
	var text := _label(&"Small")
	text.text = def.description
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(text)
	var buy := Button.new()
	buy.pressed.connect(Game.buy_perk.bind(def.id))
	buy.pressed.connect(Audio.play_sfx.bind(&"click"))
	outer.add_child(buy)
	_perk_buttons[def.id] = buy
	card.tooltip_text = def.description
	return card


## The resets and keeps lines, and what ascending sells first, once worn artifacts stay on.
func _refresh_keeping(state: GameState, b: BalanceConfig) -> void:
	var keeping := Selling.keeps_artifacts(state, b)
	_resets.text = RESETS_KEEPING_TEXT if keeping else RESETS_TEXT
	_keeps.text = KEEPS_KEEPING_TEXT if keeping else KEEPS_TEXT
	_sale.tooltip_text = ""
	if not keeping:
		_sale.text = KEEP_LATER_TEXT % b.keep_artifacts_ascensions
		return
	var sale := Selling.ascension_sale(state, Data.catalog, b)
	var gold := Selling.total_value(sale, Data.catalog, b)
	_sale.text = SALE_TEXT % [sale.size(), UiFormat.short_text(gold)] if not sale.is_empty() else NO_SALE_TEXT
	if not sale.is_empty():
		_sale.tooltip_text = SALE_TIP % UiFormat.int_text(gold)


func _on_pressed() -> void:
	if not _armed:
		_armed = true
		refresh()
		return
	_armed = false
	Game.ascend()
	close()


## A chip of the shards line (it takes the pointer so its tooltip, the full figure, shows).
func _shards_label() -> Label:
	var chip := _label(&"CapsLabel")
	chip.add_theme_font_size_override(&"font_size", SHARDS_FONT_SIZE)
	chip.mouse_filter = Control.MOUSE_FILTER_PASS
	_shards.add_child(chip)
	return chip


func _label(variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	return label
