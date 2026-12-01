class_name MythicCodex
extends OverlayPanel
## The Mythic Codex (ARCHITECTURE.md section 21, change 81): every mythic boss, a dark silhouette
## until it has broken into one of this save's battles; then its art, name, lore, how often it
## was slain and how fast, the power its relics carry, and each relic's awakening tier. A held
## relic is awakened here (Game.awaken_relic: Void Cores and Mythic Echoes, one tier a press).
## The Records screen opens it (MYTHICS) and adds it beside itself in Overlays on first use.

const FRAME: Vector2 = Vector2(1240, 900)
const HEIGHT_SHARE: float = 0.94
const TITLE_TEXT: String = "MYTHIC CODEX"
const MET_TEXT: String = "%d of %d met  //  %d slain"
const PURSE_TEXT: String = "Mythic Echoes %s  //  Void Cores %s"
const PURSE_TIP: String = "A Mythic Echo is left by a mythic you have slain before, when you slay it again while you are playing. Void Cores come from rifts, the Gauntlet, and seasons."
const UNKNOWN_NAME: String = "UNKNOWN MYTHIC"
const UNKNOWN_LINE: String = "It has not found you yet. From %d ascensions, a mythic may break into any ordinary battle."
const NOT_SLAIN_TEXT: String = "Met, not yet slain"
const KILLS_ONCE: String = "Slain once"
const KILLS_TEXT: String = "Slain %s times"
const FASTEST_TEXT: String = "Fastest kill %s"
const POWER_TEXT: String = "POWER  //  %s"
const POWER_TIER_TEXT: String = "POWER  //  %s  //  TIER %s"
const RELIC_MISSING: String = "RELIC NOT YET FOUND"
const TIER_TEXT: String = "AWAKENING %s OF %s"
const TIER_NONE: String = "NOT AWAKENED"
const TIER_FULL: String = "FULLY AWAKENED"
const NEXT_TEXT: String = "Tier %s: its power strikes %d%% harder than it dropped, its own bonuses are %d%% greater."
const COST_TEXT: String = "%s Void Cores and %s Mythic Echo%s"
const AWAKEN_TEXT: String = "AWAKEN"
const SHORT_TIP: String = "You need %s."
const ART: Vector2 = Vector2(230, 230)
const ART_NARROW: float = 170.0
const ICON_PX: float = 56.0
const SILHOUETTE: Color = Color(0.02, 0.03, 0.05, 0.92)

var _summary: Label
var _purse: Label
var _list: VBoxContainer
var _cards: Dictionary[StringName, PanelContainer] = {}
var _buttons: Dictionary[StringName, Button] = {}
var _tiers: Dictionary[StringName, Label] = {}
var _shown_key: String = ""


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
		RiftStyle.color(Palette.RIFT_VIOLET, 0.6), 1, RiftStyle.BEVEL_FRAME))
	return surface


func build() -> void:
	body.add_theme_constant_override(&"separation", 12)
	var top := flow_box(Flow.STACK_NARROW, 6)
	top.name = "Top"
	body.add_child(top)
	_summary = RiftStyle.text("", RiftStyle.CAPS, 19, RiftStyle.color(Palette.RIFT_AMBER))
	_summary.name = "Summary"
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_summary)
	_purse = RiftStyle.text("", RiftStyle.CAPS, 19, RiftStyle.color(Palette.RIFT_TEAL))
	_purse.name = "Purse"
	_purse.tooltip_text = PURSE_TIP
	_purse.mouse_filter = Control.MOUSE_FILTER_PASS
	top.add_child(PaintedIcons.strip([PaintedIcons.MYTHIC_ECHO, PaintedIcons.VOID_CORE], 32.0))
	top.add_child(_purse)
	_list = VBoxContainer.new()
	_list.name = "Mythics"
	_list.add_theme_constant_override(&"separation", 12)
	body.add_child(_list)


func content_key() -> String:
	var state := Game.state
	if state == null:
		return ""
	return "%d:%d:%d:%d:%d:%d:%d:%s" % [state.mythic_kills.hash(), state.mythic_fastest.hash(), state.mythic_seen.hash(),
		state.relic_tiers.hash(), state.echoes, state.void_cores, MythicRules.owned_relics(state).size(), Layout.narrow()]


func refresh() -> void:
	var state := Game.state
	if state == null or _list == null:
		return
	var key := content_key()
	if key == _shown_key and _list.get_child_count() > 0:
		return
	_shown_key = key
	var focused: StringName = &""
	for id: StringName in _buttons:
		if _buttons[id].has_focus():
			focused = id
	clear_children(_list)
	_cards.clear()
	_buttons.clear()
	_tiers.clear()
	var roster := Data.catalog.mythic_roster
	var met := 0
	var slain := 0
	for mythic: MythicDef in roster.mythics:
		met += int(MythicRules.met(state, mythic))
		slain += int(MythicRules.kills(state, mythic) > 0)
		var card := _card(mythic, state)
		_cards[mythic.id] = card
		_list.add_child(card)
	# A thumb that starts on a card, a row, or an icon still scrolls the page under it.
	for node: Node in _list.find_children("*", "Control", true, false):
		var control := node as Control
		if not control is BaseButton and control.mouse_filter == Control.MOUSE_FILTER_STOP:
			control.mouse_filter = Control.MOUSE_FILTER_PASS
	_summary.text = MET_TEXT % [met, roster.mythics.size(), slain]
	_purse.text = PURSE_TEXT % [UiFormat.short_text(state.echoes), UiFormat.short_text(state.void_cores)]
	RiftStyle.refit(self)
	if focused != &"" and _buttons.has(focused) and UiNav.keyboard:
		_buttons[focused].grab_focus()


func apply_layout() -> void:
	title_label().add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_TEXT))
	_shown_key = "" # The art and the rows are sized for the layout: build them again.
	refresh()


func default_focus() -> Control:
	for id: StringName in _buttons:
		if not _buttons[id].disabled:
			return _buttons[id]
	return close_button()


func _card(mythic: MythicDef, state: GameState) -> PanelContainer:
	var met := MythicRules.met(state, mythic)
	var kills := MythicRules.kills(state, mythic)
	var card := PanelContainer.new()
	card.name = String(mythic.id)
	card.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.9),
		RiftStyle.color(Palette.RIFT_VIOLET if kills > 0 else Palette.RIFT_BORDER), 1, RiftStyle.BEVEL_CARD, 14.0))
	var row := _row(16) # Not flow_box: the cards are built again whenever the layout turns.
	row.name = "Row"
	card.add_child(row)
	var art := TextureRect.new()
	art.name = "Art"
	art.texture = mythic.enemy.sprite
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(ART_NARROW, ART_NARROW) if Layout.narrow() else ART
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	art.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	art.self_modulate = Color.WHITE if met else SILHOUETTE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(art)
	var column := VBoxContainer.new()
	column.name = "Text"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 6)
	row.add_child(column)
	var name_label := RiftStyle.text(mythic.enemy.display_name if met else UNKNOWN_NAME, RiftStyle.HEADING, 30,
		RiftStyle.color(Palette.RIFT_TEXT if met else Palette.RIFT_TEXT_2))
	name_label.name = "Name"
	column.add_child(name_label)
	if not met:
		var unknown := RiftStyle.para(UNKNOWN_LINE % Data.catalog.mythic_roster.min_ascensions, 19, RiftStyle.color(Palette.RIFT_TEXT_2))
		unknown.name = "Lore"
		column.add_child(unknown)
		return card
	var epithet := RiftStyle.text(mythic.title.to_upper(), RiftStyle.CAPS, 18, RiftStyle.color(Palette.RIFT_AMBER))
	epithet.name = "Title"
	column.add_child(epithet)
	var lore := RiftStyle.para("%s %s" % [mythic.lore, mythic.enemy.flavor_text], 19, RiftStyle.color(Palette.RIFT_TEXT_2))
	lore.name = "Lore"
	column.add_child(lore)
	var chips := chip_row()
	chips.name = "Chips"
	column.add_child(chips)
	var kills_chip := RiftKit.chip(kills_text(kills), 17, Palette.RIFT_TEXT if kills > 0 else Palette.RIFT_TEXT_2)
	kills_chip.name = "Kills"
	chips.add_child(kills_chip)
	var fastest := int(state.mythic_fastest.get(mythic.id, 0))
	if fastest > 0:
		var fast_chip := RiftKit.chip(FASTEST_TEXT % time_text(fastest, Data.balance), 17, Palette.RIFT_TEAL)
		fast_chip.name = "Fastest"
		chips.add_child(fast_chip)
	var best := 0
	for relic: RelicDef in mythic.relics:
		if MythicRules.owns(state, relic.id):
			best = maxi(best, MythicRules.tier(state, relic.id))
	var power := mythic.power_at(best)
	if power != null:
		var head := RiftStyle.text((POWER_TIER_TEXT % [power.display_name.to_upper(), RiftStyle.roman(best)]) if best > 0 else (POWER_TEXT % power.display_name.to_upper()),
			RiftStyle.CAPS, 17, RiftStyle.color(Palette.RIFT_VIOLET))
		head.name = "PowerHead"
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(head)
		var text := RiftStyle.para(power.description, 18, RiftStyle.color(Palette.RIFT_TEXT))
		text.name = "Power"
		column.add_child(text)
	for relic: RelicDef in mythic.relics:
		column.add_child(_relic_row(mythic, relic, state))
	return card


func _relic_row(mythic: MythicDef, relic: RelicDef, state: GameState) -> PanelContainer:
	var roster := Data.catalog.mythic_roster
	var item := _held(state, relic.id)
	var tier := MythicRules.tier(state, relic.id)
	var box := PanelContainer.new()
	box.name = "Relic_%s" % relic.id
	box.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_BG, 0.7),
		RiftStyle.color(Palette.RIFT_AMBER if tier > 0 else Palette.RIFT_BORDER, 0.8), 1, RiftStyle.BEVEL_CHIP, 10.0))
	var row := _row(12)
	box.add_child(row)
	var lead := HBoxContainer.new()
	lead.add_theme_constant_override(&"separation", 12)
	lead.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lead)
	var icon := ItemIcon.new(ICON_PX)
	icon.name = "Icon"
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if item != null:
		icon.show_item(item, Data.catalog)
	else:
		icon.show_empty(relic.slot)
	lead.add_child(icon)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 2)
	lead.add_child(column)
	var name_label := RiftStyle.text(relic.display_name if item != null else RELIC_MISSING, RiftStyle.NAME, 20,
		RiftStyle.color(Palette.RIFT_TEXT if item != null else Palette.RIFT_TEXT_2))
	name_label.name = "Name"
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(name_label)
	if item == null:
		return box
	var tier_label := RiftStyle.text(tier_text(tier, roster.max_tier()), RiftStyle.CAPS, 16, RiftStyle.color(Palette.RIFT_AMBER if tier > 0 else Palette.RIFT_TEXT_2))
	tier_label.name = "Tier"
	column.add_child(tier_label)
	_tiers[relic.id] = tier_label
	var bonus := RiftStyle.para(bonus_text(relic, tier, roster), 17, RiftStyle.color(Palette.RIFT_TEXT_2))
	bonus.name = "Bonus"
	column.add_child(bonus)
	if tier >= roster.max_tier():
		return box
	var next := RiftStyle.para(next_text(mythic, tier + 1, roster), 17, RiftStyle.color(Palette.RIFT_TEXT))
	next.name = "Next"
	column.add_child(next)
	var cost := MythicRules.awaken_cost(state, relic.id, Data.catalog)
	var can := MythicRules.check_awaken(state, relic.id, Data.catalog) == MythicRules.Awaken.OK
	var buy := VBoxContainer.new()
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.add_theme_constant_override(&"separation", 4)
	row.add_child(buy)
	var button := Button.new()
	button.name = "Awaken"
	button.text = AWAKEN_TEXT
	button.disabled = not can
	button.tooltip_text = "" if can else SHORT_TIP % cost_text(cost)
	button.set_meta(UiNav.KEY_META, "awaken:%s" % relic.id)
	RiftStyle.style_button(button, Palette.RIFT_AMBER, 20, RiftStyle.HEADING)
	button.custom_minimum_size = Vector2(170.0, maxf(48.0, Layout.touch_min()))
	button.pressed.connect(_on_awaken.bind(relic.id))
	buy.add_child(button)
	_buttons[relic.id] = button
	var cost_label := RiftStyle.para(cost_text(cost), 16, RiftStyle.color(Palette.RIFT_TEAL if can else Palette.RIFT_TEXT_2))
	cost_label.name = "Cost"
	cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_label.custom_minimum_size.x = 170.0
	buy.add_child(cost_label)
	return box


## A row on a wide screen, a column on a phone held upright.
static func _row(separation: int) -> BoxContainer:
	var box := BoxContainer.new()
	box.vertical = Layout.narrow()
	box.add_theme_constant_override(&"separation", separation)
	return box


func _on_awaken(relic_id: StringName) -> void:
	if Game.awaken_relic(relic_id) == MythicRules.Awaken.OK:
		Audio.play_sfx(&"level_up")
	else:
		Audio.play_sfx(&"click")


static func _held(state: GameState, relic_id: StringName) -> GearItem:
	for item: GearItem in MythicRules.owned_relics(state):
		if item.def_id == relic_id:
			return item
	return null


static func kills_text(kills: int) -> String:
	if kills <= 0:
		return NOT_SLAIN_TEXT
	return KILLS_ONCE if kills == 1 else KILLS_TEXT % UiFormat.short_text(kills)


## A battle's length at 1x, in seconds with one decimal ("12.4 s").
static func time_text(ticks: int, b: BalanceConfig) -> String:
	var tenths := ticks * 10 / maxi(1, b.ticks_per_second)
	return "%d.%d s" % [tenths / 10, tenths % 10]


static func tier_text(tier: int, top: int) -> String:
	if tier <= 0:
		return TIER_NONE
	return TIER_FULL if tier >= top else TIER_TEXT % [RiftStyle.roman(tier), RiftStyle.roman(top)]


## What the relic adds to its wearer at this tier ("+132% damage, +16% speed").
static func bonus_text(relic: RelicDef, tier: int, roster: MythicRoster) -> String:
	var scale := IntMath.PERCENT + roster.awaken_stat_pct * tier
	var parts := PackedStringArray()
	if relic.hp_pct > 0:
		parts.append("+%d%% HP" % IntMath.apply_pct(relic.hp_pct, scale))
	if relic.damage_pct > 0:
		parts.append("+%d%% damage" % IntMath.apply_pct(relic.damage_pct, scale))
	if relic.speed_pct > 0:
		parts.append("+%d%% speed" % IntMath.apply_pct(relic.speed_pct, scale))
	if relic.dodge_pct > 0:
		parts.append("+%d dodge" % relic.dodge_pct)
	return ", ".join(parts)


## What tier `tier` of a relic of `mythic` gives: the numbers, then what changes (if anything).
static func next_text(mythic: MythicDef, tier: int, roster: MythicRoster) -> String:
	var gain := 0
	if mythic.powers.size() > tier:
		var base := maxi(1, _strength(mythic.powers[0]))
		gain = (_strength(mythic.powers[tier]) * IntMath.PERCENT + base / 2) / base - IntMath.PERCENT
	var line := NEXT_TEXT % [RiftStyle.roman(tier), gain, roster.awaken_stat_pct * tier]
	var change := mythic.awaken_text[tier - 1] if tier - 1 < mythic.awaken_text.size() else ""
	return line if change == "" else "%s %s" % [line, change]


## The first blow of a power, as a measure of how much harder a tier strikes.
static func _strength(power: SkillDef) -> int:
	for effect: SkillEffect in power.effects:
		if effect.kind in [SkillEffect.Kind.DAMAGE_ALL, SkillEffect.Kind.MULTI_HIT, SkillEffect.Kind.HEAL_LOWEST, SkillEffect.Kind.HEAL_ALL]:
			return effect.pct
	return IntMath.PERCENT


static func cost_text(cost: Array[int]) -> String:
	return COST_TEXT % [UiFormat.short_text(cost[0]), UiFormat.short_text(cost[1]), "" if cost[1] == 1 else "es"]


func summary_text() -> String:
	return _summary.text


func purse_text() -> String:
	return _purse.text


func list() -> VBoxContainer:
	return _list


func card(mythic_id: StringName) -> PanelContainer:
	return _cards.get(mythic_id)


func awaken_button(relic_id: StringName) -> Button:
	return _buttons.get(relic_id)


func tier_label(relic_id: StringName) -> Label:
	return _tiers.get(relic_id)
