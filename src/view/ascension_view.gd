extends OverlayPanel
## The Ascension chamber (ARCHITECTURE.md sections 8 and 12). The header holds the emblem, the
## title, the ascension count and the Rift Shards on hand. Below, two thirds of the width is the
## Rift Perk gallery (PerkCard, three columns by two rows) and one third the next ascension: what
## it pays (kept apart from the shards on hand: a projection is never spendable), the stat and XP
## bonus now and after, what resets and what stays, the artifact milestone, the level requirement,
## and Ascend, which opens AscendConfirm. Every number comes from core rules (AscensionRules,
## RiftPerks, Selling) and Game; the view only sends Game.buy_perk() and, through the confirm,
## Game.ascend(). Keys start on the first perk, not on Ascend.
##
## Desktop: a nearly opaque obsidian frame, 90% of the window wide up to MAX_FRAME, that scrolls
## inside when the window is short. Mobile layout: the summary comes first with what resets and
## stays folded behind a toggle, then the cards in two columns, or one on a narrow screen.

const WIDTH_SHARE: float = 0.9
const HEIGHT_SHARE: float = 0.94
const MAX_FRAME: Vector2 = Vector2(1728, 1012)
const MARGIN: int = 32
const FRAME_ALPHA: float = 0.99
const COLUMN_GAP: int = 32
const GRID_GAP: int = 16
## The narrowest a card may get before the mobile grid drops a column.
const CARD_MIN_MOBILE: float = 320.0
const TITLE_PX: int = 44
const ASCEND_HEIGHT: float = 72.0
const EMBLEM_PX: float = 76.0
## The emblem's glow breathes over this many seconds (off with reduce motion).
const BREATH_SECONDS: float = 3.2

const SUBTITLE_TEXT: String = "Permanent power. Every new beginning."
const COUNT_TEXT: String = "ASCENSIONS %d"
const SHARDS_TEXT: String = "%s RIFT SHARDS"
const SHARDS_CAPTION: String = "Available to spend"
const SHARDS_TIP: String = "Rift Shards on hand: %s"
const PERKS_TITLE: String = "PERMANENT RIFT PERKS"
const PERKS_SUBTITLE: String = "Purchased with shards. Kept forever."
const NEXT_TITLE: String = "NEXT ASCENSION"
const REWARD_TEXT: String = "+%s RIFT SHARDS"
const REWARD_RULE: String = "1 per %d stages pushed this run"
const PRESSURE_TIP: String = "Rift Pressure: every ascension makes the next run's enemies tougher. Your own bonus always grows faster."
const REWARD_TIP: String = "This run began at stage %d and reached stage %d: %d stages pushed, 1 Rift Shard per %d.\nPaid when you ascend; not part of the shards you can spend now."
const RESETS_TEXT: String = "Unit levels & XP  ·  Gear  ·  Stage"
const RESETS_KEEPING_TEXT: String = "Unit levels & XP  ·  Gear, except worn artifacts  ·  Stage"
const KEEPS_TEXT: String = "Roster  ·  Environments  ·  Gold  ·  Upgrades  ·  Rift Perks and shards  ·  Ascension bonuses"
const KEEPS_KEEPING_TEXT: String = "Roster  ·  Worn artifacts  ·  Environments  ·  Gold  ·  Upgrades  ·  Rift Perks and shards  ·  Ascension bonuses"
const MILESTONE_TITLE: String = "ASCENSION %s"
const MILESTONE_KEEP: String = "Keep worn artifacts."
const MILESTONE_SELL: String = "Bag artifacts and junk are sold."
const MILESTONE_KEEPING: String = "Worn artifacts stay on their units."
const MILESTONE_LATER: String = "Applies once you have ascended %d times (%d so far)."
const MILESTONE_NOW: String = "Applies to this ascension."
const LOCKED_CHIP: String = "LOCKED"
const ACTIVE_CHIP: String = "ACTIVE"
## What ascending sells first (from keep_artifacts_ascensions); %s a short number.
const SALE_TEXT: String = "Sells first: %d piece%s for %s gold."
const NO_SALE_TEXT: String = "Sells first: nothing in the bag right now."
const SALE_TIP: String = "%s gold"
const LEVEL_TITLE: String = "HIGHEST LEVEL"
const LEVEL_TIP: String = "The highest level of any unit in your roster. Ascension opens when any unit reaches level %d."
const ASCEND_TEXT: String = "ASCEND"
const CONSTELLATION_TEXT: String = "CONSTELLATION"
const CONSTELLATION_HELD: String = "CONSTELLATION  ·  %s FRAGMENTS"
const CONSTELLATION_READY: String = "CONSTELLATION  ·  TRANSCEND READY"
const CONSTELLATION_TIP: String = "Spend Star Fragments on permanent stars, and transcend again (%s)."
const CONSTELLATION_READY_TIP: String = "You can transcend: a deeper reset that pays Star Fragments for permanent stars (%s)."
const CONSTELLATION_LOCKED_TIP: String = "The layer above ascension. Transcending needs %d ascensions (you have %d) and a run that reaches stage %d. Look at the stars any time (%s)."
const LOCKED_TEXT: String = "Locked: a unit must reach level %d (highest is %d)."
const READY_TEXT: String = "Ready. You will confirm before anything resets."
const DETAILS_SHOW: String = "SHOW WHAT RESETS"
const DETAILS_HIDE: String = "HIDE DETAILS"
const ASCEND_ICON: String = "ascend.svg"
const DOCTRINE_CHOOSE: String = "DOCTRINE: CHOOSE ONE"
const DOCTRINE_CHOSEN: String = "DOCTRINE: %s"
const DOCTRINE_LOCKED: String = "DOCTRINE: ASCENSION %d"
const DOCTRINE_CHOOSE_TIP: String = "Choose your squad's doctrine: one permanent choice that changes how every unit fights."
const DOCTRINE_CHOSEN_TIP: String = "Your doctrine, chosen for good: %s"
const DOCTRINE_LOCKED_TIP: String = "Doctrines open at Ascension %d. One permanent choice that changes how every unit fights; you can read them now."
const LOCK_ICON: String = "lock.svg"

var _shade: ColorRect
var _emblem: Control
var _glow: TextureRect
var _subtitle: Label
var _title_box: VBoxContainer
var _badge: PanelContainer
var _spacer: Control
var _count_label: Label
var _meta: HBoxContainer
var _shards_label: Label
var _strip: HFlowContainer
var _columns: BoxContainer
var _perks_col: VBoxContainer
var _divider: ColorRect
var _summary_col: BoxContainer
## The summary's two blocks: what ascending brings, then the requirement and Ascend. Stacked,
## except side by side when a stacked (mobile) layout is wide enough.
var _sum_a: VBoxContainer
var _sum_b: VBoxContainer
var _surface_style: StyleBoxFlat
var _grid: GridContainer
var _cards: Dictionary[StringName, PerkCard] = {}
var _next_head: HBoxContainer
var _from: Label
var _to: Label
var _reward: PanelContainer
var _reward_label: Label
var _reward_rule: Label
var _table: PanelContainer
var _stats_now: Label
var _stats_after: Label
var _xp_now: Label
var _xp_after: Label
var _pressure_now: Label
var _pressure_after: Label
var _details_toggle: Button
var _details: VBoxContainer
var _resets: Label
var _keeps: Label
var _milestone: PanelContainer
var _milestone_title: Label
var _milestone_chip: Label
var _milestone_chip_icon: TextureRect
var _milestone_line: Label
## What ascending sells first (from keep_artifacts_ascensions), or the second milestone line.
var _sale: Label
var _milestone_foot: Label
var _push: Control
var _level_box: VBoxContainer
var _level_label: Label
var _meter: RiftMeter
var _pct: Label
var _button: Button
var _reason: Label
var _reason_row: HBoxContainer
var _reason_lock: TextureRect
var _footer: HBoxContainer
var _lore: Label
var _confirm_panel: AscendConfirm
var _doctrine_button: Button
var _doctrine_panel: DoctrinePanel
var _constellation_button: Button
var _constellation_panel: ConstellationView
var _perks_head: HBoxContainer
var _breath: float = 0.0


func title() -> String:
	return "ASCENSION"


## 90% of the window, up to MAX_FRAME (the mobile layout fills the safe area instead).
func frame_size() -> Vector2:
	var view := Layout.viewport_size() if is_inside_tree() else Vector2(1920, 1080)
	return Vector2(minf(view.x * WIDTH_SHARE, MAX_FRAME.x), minf(view.y * HEIGHT_SHARE, MAX_FRAME.y)).floor()


func frame_margin() -> int:
	return MARGIN


func scrolls_on_desktop() -> bool:
	return true


## A nearly opaque obsidian surface with a faint teal edge: text never sits on glass or scanlines.
func frame_surface() -> Control:
	var surface := Panel.new()
	_surface_style = RiftStyle.box(RiftStyle.color(Palette.RIFT_BG, FRAME_ALPHA), RiftStyle.color(Palette.RIFT_TEAL, 0.45), 1, RiftStyle.BEVEL_FRAME)
	surface.add_theme_stylebox_override(&"panel", _surface_style)
	return surface


## Key focus starts on the first perk's buy button.
func default_focus() -> Control:
	for def: RiftPerkDef in Data.catalog.perks:
		return _cards[def.id].buy_button()
	return close_button()


## The confirmation panel (made on first use, beside this one in Overlays).
func confirm_panel() -> AscendConfirm:
	if _confirm_panel == null:
		_confirm_panel = AscendConfirm.new()
		_confirm_panel.name = "AscendConfirm"
		get_parent().add_child(_confirm_panel)
		_confirm_panel.ascended.connect(close)
	return _confirm_panel


## The doctrine dialog (made on first use, beside this panel in Overlays).
func doctrine_panel() -> DoctrinePanel:
	if _doctrine_panel == null:
		_doctrine_panel = DoctrinePanel.new()
		_doctrine_panel.name = "DoctrinePanel"
		get_parent().add_child(_doctrine_panel)
	return _doctrine_panel


func doctrine_button() -> Button:
	return _doctrine_button


## The Constellation (made on first use, beside this panel in Overlays).
func constellation_panel() -> ConstellationView:
	if _constellation_panel == null:
		_constellation_panel = ConstellationView.new()
		_constellation_panel.name = "Constellation"
		get_parent().add_child(_constellation_panel)
	return _constellation_panel


func constellation_button() -> Button:
	return _constellation_button


func card(id: StringName) -> PerkCard:
	return _cards.get(id)


func ascend_button() -> Button:
	return _button


func build() -> void:
	# A darker veil than other panels: the observatory stays visible, the chamber reads first.
	_shade = ColorRect.new()
	_shade.color = RiftStyle.color(Palette.RIFT_BG, 0.35)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	move_child(_shade, 1)
	_build_header()
	body.add_theme_constant_override(&"separation", 16)
	_strip = HFlowContainer.new()
	_strip.add_theme_constant_override(&"h_separation", 16)
	_strip.add_theme_constant_override(&"v_separation", 8)
	body.add_child(_strip)
	_columns = BoxContainer.new()
	_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columns.add_theme_constant_override(&"separation", COLUMN_GAP)
	body.add_child(_columns)
	_perks_col = VBoxContainer.new()
	_perks_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_perks_col.size_flags_stretch_ratio = 2.0
	_perks_col.add_theme_constant_override(&"separation", 16)
	_columns.add_child(_perks_col)
	_divider = RiftStyle.rule(true)
	_columns.add_child(_divider)
	_summary_col = BoxContainer.new()
	_summary_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary_col.size_flags_stretch_ratio = 1.0
	_summary_col.add_theme_constant_override(&"separation", 10)
	_columns.add_child(_summary_col)
	_sum_a = VBoxContainer.new()
	_sum_b = VBoxContainer.new()
	for block: VBoxContainer in [_sum_a, _sum_b]:
		block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		block.add_theme_constant_override(&"separation", 10)
	_build_perks()
	_build_summary()
	_footer = HBoxContainer.new()
	_footer.add_theme_constant_override(&"separation", 20)
	_footer.add_child(RiftStyle.rule())
	_lore = RiftStyle.text("", RiftStyle.BODY, 20, RiftStyle.color(Palette.RIFT_TEXT_2))
	_lore.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lore.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lore.size_flags_stretch_ratio = 4.0
	_footer.add_child(_lore)
	_footer.add_child(RiftStyle.rule())
	body.add_child(_footer)
	set_process(false)


func _build_header() -> void:
	var head := header()
	var title_node := title_label()
	head.add_theme_constant_override(&"separation", 20)
	head.remove_child(title_node)
	_emblem = Control.new()
	_emblem.custom_minimum_size = Vector2(EMBLEM_PX, EMBLEM_PX)
	_emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow = TextureRect.new()
	_glow.texture = _glow_texture()
	_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_emblem.add_child(_glow)
	var mark := RiftStyle.icon(ASCEND_ICON, EMBLEM_PX * 0.72, RiftStyle.color(Palette.RIFT_TEAL))
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_emblem.add_child(mark)
	head.add_child(_emblem)
	_title_box = VBoxContainer.new()
	_title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_box.add_theme_constant_override(&"separation", 0)
	head.add_child(_title_box)
	title_node.size_flags_horizontal = Control.SIZE_FILL
	_title_box.add_child(title_node)
	_subtitle = RiftStyle.text(SUBTITLE_TEXT, RiftStyle.BODY, 21, RiftStyle.color(Palette.RIFT_TEXT_2))
	_title_box.add_child(_subtitle)
	_badge = PanelContainer.new()
	_badge.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.9),
		RiftStyle.color(Palette.RIFT_TEXT_2, 0.45), 1, RiftStyle.BEVEL_CHIP, 10.0))
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_count_label = RiftStyle.text("", RiftStyle.CAPS, 18, RiftStyle.color(Palette.RIFT_TEXT))
	_badge.add_child(_count_label)
	head.add_child(_badge)
	_spacer = Control.new()
	_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_spacer)
	_meta = HBoxContainer.new()
	_meta.add_theme_constant_override(&"separation", 14)
	_meta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_meta.mouse_filter = Control.MOUSE_FILTER_PASS
	_meta.add_child(RiftStyle.icon("shard.svg", 46.0, RiftStyle.color(Palette.RIFT_VIOLET)))
	var amounts := VBoxContainer.new()
	amounts.add_theme_constant_override(&"separation", 0)
	amounts.alignment = BoxContainer.ALIGNMENT_CENTER
	_meta.add_child(amounts)
	_shards_label = RiftStyle.text("", RiftStyle.CAPS, 30, RiftStyle.color(Palette.RIFT_TEXT))
	_shards_label.mouse_filter = Control.MOUSE_FILTER_PASS
	amounts.add_child(_shards_label)
	amounts.add_child(RiftStyle.text(SHARDS_CAPTION, RiftStyle.BODY, 19, RiftStyle.color(Palette.RIFT_TEXT_2)))
	head.add_child(_meta)
	head.move_child(close_button(), -1)
	close_button().accessibility_name = "Close Ascension"


func _build_perks() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 14)
	var mark := RiftStyle.icon("layers.svg", 36.0, RiftStyle.color(Palette.RIFT_TEAL))
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(mark)
	var words := VBoxContainer.new()
	words.add_theme_constant_override(&"separation", 0)
	words.add_child(RiftStyle.text(PERKS_TITLE, RiftStyle.HEADING, 24, RiftStyle.color(Palette.RIFT_TEAL)))
	words.add_child(RiftStyle.text(PERKS_SUBTITLE, RiftStyle.BODY, 20, RiftStyle.color(Palette.RIFT_TEXT_2)))
	head.add_child(words)
	head.add_child(RiftStyle.rule(false, 0.8))
	_perks_head = head
	_perks_col.add_child(head)
	# The one permanent choice sits with the permanent perks: beside their heading on desktop,
	# on its own line under it on the mobile layout.
	_doctrine_button = Button.new()
	_doctrine_button.name = "Doctrine"
	_doctrine_button.set_meta(UiNav.KEY_META, "doctrine")
	_doctrine_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	RiftStyle.style_button(_doctrine_button, Palette.RIFT_VIOLET, 18)
	Layout.set_min(_doctrine_button, Vector2(0, 46))
	_doctrine_button.pressed.connect(_on_doctrine_pressed)
	head.add_child(_doctrine_button)
	# The layer above this one: Star Fragments, the Constellation, and the way to transcend.
	_constellation_button = Button.new()
	_constellation_button.name = "ConstellationButton"
	_constellation_button.set_meta(UiNav.KEY_META, "constellation")
	_constellation_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	RiftStyle.style_button(_constellation_button, Palette.RIFT_AMBER, 18)
	Layout.set_min(_constellation_button, Vector2(0, 46))
	_constellation_button.pressed.connect(_on_constellation_pressed)
	head.add_child(_constellation_button)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override(&"h_separation", GRID_GAP)
	_grid.add_theme_constant_override(&"v_separation", GRID_GAP)
	_perks_col.add_child(_grid)
	for def: RiftPerkDef in Data.catalog.perks:
		var perk := PerkCard.new(def)
		perk.buy_pressed.connect(_on_buy)
		perk.settled.connect(_on_settled)
		_grid.add_child(perk)
		_cards[def.id] = perk


func _build_summary() -> void:
	_next_head = HBoxContainer.new()
	_next_head.add_theme_constant_override(&"separation", 14)
	var mark := RiftStyle.icon(ASCEND_ICON, 34.0, RiftStyle.color(Palette.RIFT_TEAL))
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_next_head.add_child(mark)
	var words := VBoxContainer.new()
	words.add_theme_constant_override(&"separation", 2)
	words.add_child(RiftStyle.text(NEXT_TITLE, RiftStyle.HEADING, 22, RiftStyle.color(Palette.RIFT_TEAL)))
	var numerals := HBoxContainer.new()
	numerals.add_theme_constant_override(&"separation", 16)
	_from = RiftStyle.text("", RiftStyle.HEADING, 34, RiftStyle.color(Palette.RIFT_TEXT_2))
	numerals.add_child(_from)
	var arrow := RiftStyle.icon("arrow.svg", 30.0, RiftStyle.color(Palette.RIFT_TEXT_2))
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	numerals.add_child(arrow)
	_to = RiftStyle.text("", RiftStyle.HEADING, 34, RiftStyle.color(Palette.RIFT_TEAL))
	numerals.add_child(_to)
	words.add_child(numerals)
	_next_head.add_child(words)
	_sum_a.add_child(_next_head)

	_reward = PanelContainer.new()
	_reward.mouse_filter = Control.MOUSE_FILTER_PASS
	_reward.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_VIOLET, 0.12),
		RiftStyle.color(Palette.RIFT_VIOLET, 0.7), 1, RiftStyle.BEVEL_CARD, 10.0))
	var reward_row := HBoxContainer.new()
	reward_row.add_theme_constant_override(&"separation", 14)
	reward_row.add_child(RiftStyle.icon("shard.svg", 48.0, RiftStyle.color(Palette.RIFT_VIOLET)))
	var reward_words := VBoxContainer.new()
	reward_words.alignment = BoxContainer.ALIGNMENT_CENTER
	reward_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reward_words.add_theme_constant_override(&"separation", 0)
	_reward_label = RiftStyle.text("", RiftStyle.CAPS, 28, RiftStyle.color(Palette.RIFT_TEXT))
	reward_words.add_child(_reward_label)
	_reward_rule = RiftStyle.para("", 19, RiftStyle.color(Palette.RIFT_TEXT_2))
	reward_words.add_child(_reward_rule)
	reward_row.add_child(reward_words)
	_reward.add_child(reward_row)
	_sum_a.add_child(_reward)

	_table = PanelContainer.new()
	_table.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.8),
		RiftStyle.color(Palette.RIFT_BORDER), 1, RiftStyle.BEVEL_CHIP, 10.0))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 14)
	grid.add_theme_constant_override(&"v_separation", 4)
	_table.add_child(grid)
	grid.add_child(Control.new())
	grid.add_child(_cell("NOW", RiftStyle.CAPS, 15, Palette.RIFT_TEXT_2))
	grid.add_child(Control.new())
	grid.add_child(_cell("AFTER", RiftStyle.CAPS, 15, Palette.RIFT_TEXT_2))
	var stats_name := _cell("All stats", RiftStyle.NAME, 21, Palette.RIFT_TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	stats_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(stats_name)
	_stats_now = _cell("", RiftStyle.NAME, 22, Palette.RIFT_TEXT)
	grid.add_child(_stats_now)
	grid.add_child(RiftStyle.icon("arrow.svg", 20.0, RiftStyle.color(Palette.RIFT_TEXT_2)))
	_stats_after = _cell("", RiftStyle.NAME, 22, Palette.RIFT_TEAL)
	grid.add_child(_stats_after)
	grid.add_child(_cell("XP bonus", RiftStyle.NAME, 21, Palette.RIFT_TEXT, HORIZONTAL_ALIGNMENT_LEFT))
	_xp_now = _cell("", RiftStyle.NAME, 22, Palette.RIFT_TEXT)
	grid.add_child(_xp_now)
	grid.add_child(RiftStyle.icon("arrow.svg", 20.0, RiftStyle.color(Palette.RIFT_TEXT_2)))
	_xp_after = _cell("", RiftStyle.NAME, 22, Palette.RIFT_TEAL)
	grid.add_child(_xp_after)
	# Rift Pressure: what the next run's enemies gain. Not a reward, so it is not in teal.
	var pressure_name := _cell("Enemy HP and attack", RiftStyle.NAME, 17, Palette.RIFT_TEXT_2, HORIZONTAL_ALIGNMENT_LEFT)
	pressure_name.tooltip_text = PRESSURE_TIP
	pressure_name.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.add_child(pressure_name)
	_pressure_now = _cell("", RiftStyle.NAME, 17, Palette.RIFT_TEXT_2)
	grid.add_child(_pressure_now)
	grid.add_child(RiftStyle.icon("arrow.svg", 20.0, RiftStyle.color(Palette.RIFT_TEXT_2)))
	_pressure_after = _cell("", RiftStyle.NAME, 17, Palette.RIFT_TEXT)
	grid.add_child(_pressure_after)
	_sum_a.add_child(_table)

	_details_toggle = Button.new()
	_details_toggle.name = "DetailsToggle"
	_details_toggle.toggle_mode = true
	_details_toggle.text = DETAILS_SHOW
	RiftStyle.style_button(_details_toggle, Palette.RIFT_TEAL, 17)
	_details_toggle.toggled.connect(_on_details_toggled)
	_details_toggle.pressed.connect(Audio.play_sfx.bind(&"click"))
	_sum_a.add_child(_details_toggle)

	_details = VBoxContainer.new()
	_details.add_theme_constant_override(&"separation", 12)
	_resets = _consequence(_details, "reset.svg", "RESETS", Palette.RIFT_AMBER)
	_keeps = _consequence(_details, "layers.svg", "KEEPS", Palette.RIFT_TEAL)
	_build_milestone()
	_sum_a.add_child(_details)

	_push = Control.new()
	_push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_push.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_summary_col.add_child(_sum_a)
	_summary_col.add_child(_push)
	_summary_col.add_child(_sum_b)

	_level_box = VBoxContainer.new()
	_level_box.add_theme_constant_override(&"separation", 6)
	_level_box.mouse_filter = Control.MOUSE_FILTER_PASS
	var level_row := HBoxContainer.new()
	var level_title := RiftStyle.text(LEVEL_TITLE, RiftStyle.CAPS, 17, RiftStyle.color(Palette.RIFT_TEXT_2))
	level_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_row.add_child(level_title)
	_level_label = RiftStyle.text("", RiftStyle.NAME, 22, RiftStyle.color(Palette.RIFT_TEXT))
	level_row.add_child(_level_label)
	_level_box.add_child(level_row)
	var meter_row := HBoxContainer.new()
	meter_row.add_theme_constant_override(&"separation", 12)
	_meter = RiftMeter.new()
	_meter.custom_minimum_size = Vector2(0, 8)
	_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meter_row.add_child(_meter)
	_pct = RiftStyle.text("", RiftStyle.NAME, 20, RiftStyle.color(Palette.RIFT_TEXT))
	_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	meter_row.add_child(_pct)
	_level_box.add_child(meter_row)
	_sum_b.add_child(_level_box)

	_button = Button.new()
	_button.name = "AscendAction"
	_button.text = ASCEND_TEXT
	RiftStyle.style_button(_button, Palette.RIFT_TEAL, 30, RiftStyle.HEADING)
	_button.pressed.connect(_on_ascend_pressed)
	_button.accessibility_name = "Ascend"
	_sum_b.add_child(_button)
	# The reason under Ascend, with a lock while it is locked (not only the dimmed button says so).
	_reason_row = HBoxContainer.new()
	_reason_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_reason_row.add_theme_constant_override(&"separation", 8)
	_reason_lock = RiftStyle.icon(LOCK_ICON, 18.0, RiftStyle.color(Palette.RIFT_TEXT_2))
	_reason_lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_reason_row.add_child(_reason_lock)
	_reason = RiftStyle.text("", RiftStyle.BODY, 18, RiftStyle.color(Palette.RIFT_TEXT_2))
	_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reason_row.add_child(_reason)
	_sum_b.add_child(_reason_row)


func _build_milestone() -> void:
	var amber := RiftStyle.color(Palette.RIFT_AMBER)
	_milestone = PanelContainer.new()
	_milestone.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_AMBER, 0.08),
		RiftStyle.color(Palette.RIFT_AMBER, 0.75), 1, RiftStyle.BEVEL_CARD, 14.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	_milestone.add_child(row)
	var badge := Control.new()
	badge.custom_minimum_size = Vector2(60, 60)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var laurel := RiftStyle.icon("laurel.svg", 60.0, amber)
	laurel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	badge.add_child(laurel)
	var numeral := RiftStyle.text(RiftStyle.roman(Data.balance.keep_artifacts_ascensions), RiftStyle.HEADING, 22, amber)
	numeral.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	numeral.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numeral.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(numeral)
	row.add_child(badge)
	var line := RiftStyle.rule(true)
	line.color = RiftStyle.color(Palette.RIFT_AMBER, 0.4)
	row.add_child(line)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override(&"separation", 2)
	row.add_child(words)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 8)
	_milestone_title = RiftStyle.text(MILESTONE_TITLE % RiftStyle.roman(Data.balance.keep_artifacts_ascensions), RiftStyle.CAPS, 19, amber)
	_milestone_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_milestone_title)
	_milestone_chip_icon = RiftStyle.icon(LOCK_ICON, 18.0, amber)
	_milestone_chip_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_milestone_chip_icon)
	_milestone_chip = RiftStyle.text("", RiftStyle.CAPS, 15, amber)
	top.add_child(_milestone_chip)
	words.add_child(top)
	_milestone_line = RiftStyle.para("", 19, RiftStyle.color(Palette.RIFT_TEXT))
	words.add_child(_milestone_line)
	_sale = RiftStyle.para("", 18, RiftStyle.color(Palette.RIFT_TEXT_2))
	_sale.mouse_filter = Control.MOUSE_FILTER_PASS
	words.add_child(_sale)
	_milestone_foot = RiftStyle.para("", 17, RiftStyle.color(Palette.RIFT_TEXT_2))
	words.add_child(_milestone_foot)
	_details.add_child(_milestone)


## A RESETS or KEEPS row: icon, a colored word (the icon and word say it, not only the color),
## and the list. Returns the list label.
func _consequence(parent: Control, file: String, word: String, token: StringName) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	var mark := RiftStyle.icon(file, 26.0, RiftStyle.color(token))
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(mark)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override(&"separation", 0)
	words.add_child(RiftStyle.text(word, RiftStyle.CAPS, 17, RiftStyle.color(token)))
	var list := RiftStyle.para("", 19, RiftStyle.color(Palette.RIFT_TEXT))
	words.add_child(list)
	row.add_child(words)
	parent.add_child(row)
	return list


## A table cell: figures and column heads align right, row names left.
func _cell(value: String, variation: StringName, px: int, token: StringName,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_RIGHT) -> Label:
	var label := RiftStyle.text(value, variation, px, RiftStyle.color(token))
	label.horizontal_alignment = align
	return label


func _glow_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, RiftStyle.color(Palette.RIFT_VIOLET, 0.5))
	gradient.set_color(1, RiftStyle.color(Palette.RIFT_VIOLET, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	return texture


## Desktop: header row with everything, columns side by side, details open. Mobile: the count
## and shards drop under the title, the summary leads, details fold, the grid narrows.
func apply_layout() -> void:
	var mobile := Layout.mobile
	var narrow := Layout.narrow()
	var title_node := title_label()
	title_node.add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_TEAL))
	if not mobile:
		title_node.add_theme_font_size_override(&"font_size", TITLE_PX)
	_emblem.visible = not narrow
	_subtitle.visible = not narrow
	_spacer.visible = not mobile
	_title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL if mobile else Control.SIZE_FILL
	# Opaque on a phone, where the frame covers the whole battle; text never sits on a see-through
	# surface either way.
	_surface_style.bg_color = RiftStyle.color(Palette.RIFT_BG, 1.0 if mobile else FRAME_ALPHA)
	var head := header()
	var home: Control = _strip if mobile else head
	for piece: Control in [_badge, _meta]:
		if piece.get_parent() != home:
			piece.reparent(home, false)
	if mobile:
		_strip.move_child(_badge, 0)
	else:
		head.move_child(_badge, _title_box.get_index() + 1)
		head.move_child(_meta, -1)
		head.move_child(close_button(), -1)
	_strip.visible = mobile
	var doctrine_home: Control = _perks_col if mobile else _perks_head
	for button: Button in [_doctrine_button, _constellation_button]:
		if button.get_parent() != doctrine_home:
			button.reparent(doctrine_home, false)
	if mobile:
		_perks_col.move_child(_doctrine_button, _perks_head.get_index() + 1)
		_perks_col.move_child(_constellation_button, _perks_head.get_index() + 2)
	_columns.vertical = mobile
	_columns.add_theme_constant_override(&"separation", 20 if mobile else COLUMN_GAP)
	_columns.move_child(_summary_col, 0 if mobile else _columns.get_child_count() - 1)
	_divider.visible = not mobile
	_grid.columns = _grid_columns()
	_perks_col.size_flags_vertical = Control.SIZE_FILL if mobile else Control.SIZE_EXPAND_FILL
	_columns.size_flags_vertical = Control.SIZE_FILL if mobile else Control.SIZE_EXPAND_FILL
	# Desktop: what resets sits with the rewards, Ascend at the bottom. Mobile: Ascend comes right
	# after the bonus table and the folded details follow it.
	var details_home: VBoxContainer = _sum_b if mobile else _sum_a
	for piece: Control in [_details_toggle, _details]:
		if piece.get_parent() != details_home:
			piece.reparent(details_home, false)
	var stacked_width := frame().custom_minimum_size.x - 2.0 * OverlayPanel.MOBILE_MARGIN
	_summary_col.vertical = not mobile or stacked_width < float(Layout.token(&"narrow_max"))
	_summary_col.add_theme_constant_override(&"separation", 10 if _summary_col.vertical else COLUMN_GAP)
	_details_toggle.visible = mobile
	_details.visible = not mobile or _details_toggle.button_pressed
	_push.visible = not mobile
	_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if mobile else TextServer.AUTOWRAP_OFF
	_reason.size_flags_horizontal = Control.SIZE_EXPAND_FILL if mobile else Control.SIZE_SHRINK_CENTER
	Layout.set_min(_button, Vector2(0, maxf(ASCEND_HEIGHT, Layout.touch_primary())))
	RiftStyle.refit(self)
	for perk: PerkCard in _cards.values():
		perk.refit()
	UiFormat.reserve_width(_shards_label, [SHARDS_TEXT])
	UiFormat.reserve_width(_reward_label, [REWARD_TEXT])


## Three columns on desktop; on the mobile layout as many as fit CARD_MIN_MOBILE (at most three).
func _grid_columns() -> int:
	if not Layout.mobile:
		return 3
	var width := frame().custom_minimum_size.x - 2.0 * OverlayPanel.MOBILE_MARGIN
	return clampi(int((width + GRID_GAP) / (CARD_MIN_MOBILE + GRID_GAP)), 1, 3)


func open() -> void:
	super.open()
	_breath = 0.0
	set_process(not Settings.get_bool(Settings.REDUCE_MOTION))
	_glow.modulate.a = 1.0


func close() -> void:
	if _confirm_panel != null and _confirm_panel.visible:
		_confirm_panel.close()
	if _doctrine_panel != null and _doctrine_panel.visible:
		_doctrine_panel.close()
	set_process(false)
	super.close()


func _process(delta: float) -> void:
	if not visible:
		set_process(false)
		return
	_breath = fmod(_breath + delta, BREATH_SECONDS)
	_glow.modulate.a = 0.7 + 0.3 * sin(_breath / BREATH_SECONDS * TAU)


## Changes whenever anything shown changes, so the gold ticks of battle leave the panel alone.
func content_key() -> String:
	var state := Game.state
	var b := Data.balance
	var parts := PackedStringArray()
	for value: int in [state.ascension.count, state.shards, state.highest_level(), state.best_stage, Game.main_state().star_fragments, Game.main_state().transcends,
			state.run_start_stage, state.run_best_stage]:
		parts.append(str(value))
	parts.append(String(state.doctrine))
	for def: RiftPerkDef in Data.catalog.perks:
		parts.append(str(RiftPerks.level(state, def.id)))
	if Selling.keeps_artifacts(state, b):
		var sale := Selling.ascension_sale(state, Data.catalog, b)
		parts.append("%d:%d" % [sale.size(), Selling.total_value(sale, Data.catalog, b)])
	return "|".join(parts)


func refresh() -> void:
	var state := Game.state
	var b := Data.balance
	var catalog := Data.catalog
	var count := state.ascension.count
	var ready := AscensionRules.can_ascend(state, b)
	_count_label.text = COUNT_TEXT % count
	_shards_label.text = SHARDS_TEXT % UiFormat.short_text(state.shards)
	_shards_label.tooltip_text = SHARDS_TIP % UiFormat.int_text(state.shards)
	_from.text = RiftStyle.roman(count)
	_to.text = RiftStyle.roman(count + 1)
	var pays := RiftPerks.shards_for_ascending(state, b)
	_reward_label.text = REWARD_TEXT % UiFormat.short_text(pays)
	_reward_rule.text = REWARD_RULE % b.shard_stage_divisor
	_reward.tooltip_text = REWARD_TIP % [state.run_start_stage, state.run_best_stage,
		maxi(0, state.run_best_stage - state.run_start_stage), b.shard_stage_divisor]
	_stats_now.text = _pct_text(AscensionRules.stat_pct(count, b))
	_stats_after.text = _pct_text(AscensionRules.stat_pct(count + 1, b))
	_xp_now.text = _pct_text(AscensionRules.xp_pct(count, b))
	_xp_after.text = _pct_text(AscensionRules.xp_pct(count + 1, b))
	var pressure := TranscendRules.pressure_ascensions(state, b) # The count, and what transcending added for good.
	_pressure_now.text = _pct_text(EnemyScaling.pressure_pct(pressure, b))
	_pressure_after.text = _pct_text(EnemyScaling.pressure_pct(pressure + 1, b))
	_refresh_keeping(state, b)
	var level := state.highest_level()
	var need := b.ascension_min_level
	_level_label.text = "%d / %d" % [level, need]
	_meter.set_values(mini(level, need), need)
	_pct.text = "%d%%" % (mini(level, need) * 100 / maxi(1, need))
	_level_box.tooltip_text = LEVEL_TIP % need
	_button.disabled = not ready
	_reason_lock.visible = not ready
	_reason.text = READY_TEXT if ready else LOCKED_TEXT % [need, level]
	_button.tooltip_text = _reason.text
	_button.accessibility_description = _reason.text
	_lore.text = Game.ascension_lore(count + 1)
	var doctrine := Doctrines.chosen(state, catalog)
	if doctrine != null:
		_doctrine_button.text = DOCTRINE_CHOSEN % doctrine.display_name.to_upper()
		_doctrine_button.tooltip_text = DOCTRINE_CHOSEN_TIP % " ".join(Doctrines.effect_lines(doctrine))
	elif Doctrines.is_unlocked(state, b):
		_doctrine_button.text = DOCTRINE_CHOOSE
		_doctrine_button.tooltip_text = DOCTRINE_CHOOSE_TIP
	else:
		_doctrine_button.text = DOCTRINE_LOCKED % b.doctrine_unlock_ascensions
		_doctrine_button.tooltip_text = DOCTRINE_LOCKED_TIP % b.doctrine_unlock_ascensions
	_doctrine_button.accessibility_name = _doctrine_button.text.capitalize()
	_doctrine_button.accessibility_description = _doctrine_button.tooltip_text
	var main := Game.main_state()
	var key := Bindings.label(Bindings.CONSTELLATION)
	if main.transcends > 0 or main.star_fragments > 0:
		_constellation_button.text = CONSTELLATION_HELD % UiFormat.short_text(main.star_fragments)
		_constellation_button.tooltip_text = CONSTELLATION_TIP % key
	elif TranscendRules.can_transcend(main, b):
		_constellation_button.text = CONSTELLATION_READY
		_constellation_button.tooltip_text = CONSTELLATION_READY_TIP % key
	else:
		_constellation_button.text = CONSTELLATION_TEXT
		_constellation_button.tooltip_text = CONSTELLATION_LOCKED_TIP % [b.transcend_min_ascensions, main.ascension.count, b.transcend_min_stage, key]
	_constellation_button.accessibility_name = _constellation_button.text.capitalize()
	_constellation_button.accessibility_description = _constellation_button.tooltip_text
	for def: RiftPerkDef in catalog.perks:
		_cards[def.id].refresh(state, catalog, b)


## What resets and stays, and the artifact milestone: locked (when it starts) or active (what
## this ascension sells first). Keeping applies once the count already reached
## keep_artifacts_ascensions (Selling.keeps_artifacts), so the ascension after that one is the
## first to keep.
func _refresh_keeping(state: GameState, b: BalanceConfig) -> void:
	var keeping := Selling.keeps_artifacts(state, b)
	_resets.text = RESETS_KEEPING_TEXT if keeping else RESETS_TEXT
	_keeps.text = KEEPS_KEEPING_TEXT if keeping else KEEPS_TEXT
	_milestone_chip.text = ACTIVE_CHIP if keeping else LOCKED_CHIP
	_milestone_chip_icon.texture = IconSources.texture("check.svg" if keeping else LOCK_ICON, 1.0)
	_sale.tooltip_text = ""
	if not keeping:
		_milestone_line.text = MILESTONE_KEEP
		_sale.text = MILESTONE_SELL
		_milestone_foot.text = MILESTONE_LATER % [b.keep_artifacts_ascensions, state.lifetime_ascensions()]
		return
	_milestone_line.text = MILESTONE_KEEPING
	var sale := Selling.ascension_sale(state, Data.catalog, b)
	var gold := Selling.total_value(sale, Data.catalog, b)
	_sale.text = SALE_TEXT % [sale.size(), "" if sale.size() == 1 else "s", UiFormat.short_text(gold)] if not sale.is_empty() else NO_SALE_TEXT
	if not sale.is_empty():
		_sale.tooltip_text = SALE_TIP % UiFormat.int_text(gold)
	_milestone_foot.text = MILESTONE_NOW


static func _pct_text(pct: int) -> String:
	return "+%s%%" % UiFormat.short_text(pct - IntMath.PERCENT)


func _on_buy(id: StringName) -> void:
	var perk := _cards[id]
	if perk.is_busy():
		return
	Audio.play_sfx(&"click")
	if Game.buy_perk(id) != RiftPerks.Result.OK:
		perk.refresh(Game.state, Data.catalog, Data.balance)
		return
	perk.begin_busy()


func _on_settled(id: StringName) -> void:
	_cards[id].refresh(Game.state, Data.catalog, Data.balance)


func _on_ascend_pressed() -> void:
	Audio.play_sfx(&"click")
	if not AscensionRules.can_ascend(Game.state, Data.balance):
		refresh()
		return
	confirm_panel().open()


func _on_constellation_pressed() -> void:
	Audio.play_sfx(&"click")
	constellation_panel().open()


## Opens the doctrine dialog: to choose (once unlocked), or to read what is locked or chosen.
func _on_doctrine_pressed() -> void:
	Audio.play_sfx(&"click")
	doctrine_panel().open()


func _on_details_toggled(on: bool) -> void:
	_details_toggle.text = DETAILS_HIDE if on else DETAILS_SHOW
	_details.visible = not Layout.mobile or on
