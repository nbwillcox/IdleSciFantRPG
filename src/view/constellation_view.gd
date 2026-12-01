class_name ConstellationView
extends OverlayPanel
## The Constellation (ARCHITECTURE.md section 21, change 80): Star Fragments on hand, the way
## to transcend (which opens TranscendConfirm), and the five constellations as star maps, one
## at a time behind five tabs. Choosing a star shows what it does, what it costs and why it can
## or cannot be bought; BUY buys it (Game.buy_star, which checks the price again and saves).
## Every figure comes from core rules (Constellation, TranscendRules). The Ascension chamber
## opens it (CONSTELLATION, or its key) and adds it beside itself in Overlays on first use.

const FRAME: Vector2 = Vector2(1500, 960)
const HEIGHT_SHARE: float = 0.94
const TITLE_TEXT: String = "CONSTELLATION"
const FRAGMENTS_TEXT: String = "%s STAR FRAGMENTS"
const FRAGMENTS_TIP: String = "%s Star Fragments. Transcending pays them; stars cost them."
const COUNT_TEXT: String = "TRANSCENDENCES %d   ·   STARS %d / %d"
const TRANSCEND_TEXT: String = "TRANSCEND"
const LOCKED_REASON: String = "Locked: transcending needs %d ascensions (you have %d)."
const LOCKED_STAGE_REASON: String = "Locked: transcending needs a run that reaches stage %d (your deepest since the last one is %d)."
const READY_REASON: String = "Ready: pays %s Star Fragments. You will confirm before anything resets."
const MODE_REASON: String = "Not from inside a rift, the Gauntlet, or a season run."
const TAB_TEXT: String = "%s  %d/%d"
const KEYSTONE_TAG: String = "KEYSTONE  ·  %s"
const STATUS_OWNED: String = "Owned."
const STATUS_LOCKED: String = "Needs %s first."
const STATUS_COST: String = "Costs %d Star Fragment%s. You have %s."
const STATUS_SHORT: String = "Costs %d Star Fragment%s. You have %s: %d more needed."
const STATUS_SEASON: String = "Stars belong to the main run: leave the season run to buy one."
const FIFTH_HINT: String = " Choose the fifth unit in UPGRADES."
const RESPEC_HINT: String = " Change it from the doctrine button in ASCEND."
const BUY_TEXT: String = "BUY FOR %d"
const OWNED_TEXT: String = "OWNED"
const DETAIL_WIDTH: float = 420.0
const MAP_SIZE: Vector2 = Vector2(660, 600)

var _fragments: Label
var _count: Label
var _transcend: Button
var _reason: Label
var _group: ButtonGroup = ButtonGroup.new()
var _tabs: Array[Button] = []
var _realm_line: Label
var _map: StarMap
var _detail: PanelContainer
var _name: Label
var _tag: Label
var _effect: Label
var _status: Label
var _buy: Button
var _realm: int = StarNodeDef.Realm.VANGUARD
var _selected: StringName = &""
var _confirm_panel: TranscendConfirm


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


func default_focus() -> Control:
	var star := _map.button(_selected) if _map != null else null
	return star if star != null else (_tabs[_realm] if not _tabs.is_empty() else null)


## The confirmation panel (made on first use, beside this one in Overlays).
func confirm_panel() -> TranscendConfirm:
	if _confirm_panel == null:
		_confirm_panel = TranscendConfirm.new()
		_confirm_panel.name = "TranscendConfirm"
		get_parent().add_child(_confirm_panel)
		_confirm_panel.transcended.connect(refresh)
	return _confirm_panel


func transcend_button() -> Button:
	return _transcend


func buy_button() -> Button:
	return _buy


func tab(realm: int) -> Button:
	return _tabs[realm]


func star_map() -> StarMap:
	return _map


func selected() -> StringName:
	return _selected


func status_text() -> String:
	return _status.text


func reason_text() -> String:
	return _reason.text


func fragments_text() -> String:
	return _fragments.text


func build() -> void:
	body.add_theme_constant_override(&"separation", 14)
	var top := flow_box(Flow.STACK_NARROW, 16)
	top.name = "Top"
	body.add_child(top)
	var purse := VBoxContainer.new()
	purse.add_theme_constant_override(&"separation", 0)
	purse.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fragments = RiftStyle.text("", RiftStyle.HEADING, 30, RiftStyle.color(Palette.RIFT_AMBER))
	_fragments.name = "Fragments"
	_fragments.mouse_filter = Control.MOUSE_FILTER_PASS
	var shard := PaintedIcons.rect(PaintedIcons.STAR_FRAGMENT, 44.0)
	if shard != null:
		purse.add_child(shard)
	purse.add_child(_fragments)
	_count = RiftStyle.para("", 18, RiftStyle.color(Palette.RIFT_TEXT_2))
	purse.add_child(_count)
	top.add_child(purse)
	var act := VBoxContainer.new()
	act.add_theme_constant_override(&"separation", 4)
	act.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_transcend = Button.new()
	_transcend.name = "Transcend"
	_transcend.text = TRANSCEND_TEXT
	_transcend.set_meta(UiNav.KEY_META, "transcend")
	RiftStyle.style_button(_transcend, Palette.RIFT_VIOLET, 24, RiftStyle.HEADING)
	_transcend.pressed.connect(_on_transcend_pressed)
	act.add_child(_transcend)
	_reason = RiftStyle.para("", 18, RiftStyle.color(Palette.RIFT_TEXT_2))
	_reason.name = "Reason"
	act.add_child(_reason)
	top.add_child(act)
	var tabs := HFlowContainer.new()
	tabs.name = "Tabs"
	tabs.add_theme_constant_override(&"h_separation", 8)
	tabs.add_theme_constant_override(&"v_separation", 8)
	body.add_child(tabs)
	for realm: int in StarNodeDef.Realm.size():
		var button := RiftKit.tab_button(Constellation.realm_name(realm).to_upper(), _group, 18)
		button.name = "Tab%d" % realm
		button.icon = PaintedIcons.texture(PaintedIcons.REALMS[realm])
		button.add_theme_constant_override(&"icon_max_width", 28) # Not expand_icon: a tab is as wide as its content, so an expanding icon gets no room.
		button.clip_text = false # A tab is as wide as its words: five of them wrap onto more lines instead of trimming.
		button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		button.set_meta(UiNav.KEY_META, "realm:%d" % realm)
		button.pressed.connect(_on_tab.bind(realm))
		tabs.add_child(button)
		_tabs.append(button)
	_realm_line = RiftStyle.para("", 19, RiftStyle.color(Palette.RIFT_TEXT))
	body.add_child(_realm_line)
	var main := flow_box(Flow.STACK_NARROW, 20)
	main.name = "Main"
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(main)
	_map = StarMap.new()
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.star_pressed.connect(_on_star)
	main.add_child(_map)
	_detail = PanelContainer.new()
	_detail.name = "Detail"
	_detail.add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_PANEL, 0.96),
		RiftStyle.color(Palette.RIFT_BORDER), 1, RiftStyle.BEVEL_CARD, 16.0))
	main.add_child(_detail)
	var words := VBoxContainer.new()
	words.add_theme_constant_override(&"separation", 8)
	_detail.add_child(words)
	_name = RiftStyle.para("", 26, RiftStyle.color(Palette.RIFT_TEXT))
	_name.theme_type_variation = RiftStyle.HEADING
	_name.name = "StarName"
	words.add_child(_name)
	_tag = RiftStyle.para("", 17, RiftStyle.color(Palette.RIFT_VIOLET))
	_tag.theme_type_variation = RiftStyle.CAPS
	words.add_child(_tag)
	_effect = RiftStyle.para("", 20, RiftStyle.color(Palette.RIFT_TEXT))
	_effect.name = "Effect"
	words.add_child(_effect)
	_status = RiftStyle.para("", 19, RiftStyle.color(Palette.RIFT_TEXT_2))
	_status.name = "Status"
	words.add_child(_status)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	words.add_child(gap)
	_buy = Button.new()
	_buy.name = "Buy"
	_buy.set_meta(UiNav.KEY_META, "buy_star")
	RiftStyle.style_button(_buy, Palette.RIFT_AMBER, 22, RiftStyle.HEADING)
	_buy.pressed.connect(_on_buy)
	words.add_child(_buy)


func apply_layout() -> void:
	title_label().add_theme_color_override(&"font_color", RiftStyle.color(Palette.RIFT_VIOLET))
	var narrow := Layout.narrow()
	_map.square = narrow
	_map.custom_minimum_size = Vector2(0.0, StarMap.MIN_HEIGHT) if narrow else MAP_SIZE
	_detail.custom_minimum_size.x = 0.0 if narrow else DETAIL_WIDTH
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_FILL
	for button: Button in [_transcend, _buy]:
		Layout.set_min(button, Vector2(0, maxf(56.0, Layout.touch_primary())))
	for button: Button in _tabs:
		Layout.set_min(button, Vector2(0, maxf(46.0, Layout.touch_min())))
	RiftStyle.refit(self)


func open() -> void:
	_selected = &""
	super.open()
	Audio.set_mode_family(Audio.CONSTELLATION_FAMILY) # Its own quiet track while the map is up.
	if not closed.is_connected(_on_closed_music):
		closed.connect(_on_closed_music)


func _on_closed_music() -> void:
	Audio.set_mode_family(&"")


func content_key() -> String:
	var state := Game.main_state()
	if state == null:
		return ""
	return "%d|%d|%d|%d|%d|%s|%d|%d" % [state.star_fragments, state.constellation.size(), state.transcends, state.ascension.count,
		_realm, _selected, int(_blocked()), TranscendRules.fragments_for(state, Data.balance)]


func refresh() -> void:
	var state := Game.main_state()
	if state == null or _map == null:
		return
	var b := Data.balance
	var all := Data.catalog.constellation
	_fragments.text = FRAGMENTS_TEXT % UiFormat.short_text(state.star_fragments)
	_fragments.tooltip_text = FRAGMENTS_TIP % UiFormat.int_text(state.star_fragments)
	_count.text = COUNT_TEXT % [state.transcends, state.constellation.size(), all.nodes.size()]
	var ready := TranscendRules.can_transcend(state, b)
	_transcend.disabled = not ready or _blocked()
	if _blocked():
		_reason.text = MODE_REASON
	elif ready:
		_reason.text = READY_REASON % UiFormat.short_text(TranscendRules.fragments_for(state, b))
	else:
		if state.ascension.count < b.transcend_min_ascensions:
			_reason.text = LOCKED_REASON % [b.transcend_min_ascensions, state.ascension.count]
		else:
			_reason.text = LOCKED_STAGE_REASON % [b.transcend_min_stage, state.transcend_best_stage]
	_transcend.tooltip_text = _reason.text
	_transcend.accessibility_description = _reason.text
	for realm: int in _tabs.size():
		var stars := all.of_realm(realm)
		var have := 0
		for def: StarNodeDef in stars:
			have += int(Constellation.owns(state, def.id))
		_tabs[realm].text = TAB_TEXT % [Constellation.realm_name(realm).to_upper(), have, stars.size()]
		_tabs[realm].set_pressed_no_signal(realm == _realm)
		_tabs[realm].accessibility_name = "%s: %d of %d stars" % [Constellation.realm_name(realm), have, stars.size()]
	_realm_line.text = Constellation.REALM_LINES[_realm]
	var shown := all.of_realm(_realm)
	_map.show_stars(shown)
	if all.find(_selected) == null or all.find(_selected).realm != _realm:
		_selected = _first_choice(state, shown)
	_map.show_state(state, _selected, b)
	_show_detail(state, all.find(_selected), b)


## The star a constellation opens on: the first that can be bought, else its first star.
func _first_choice(state: GameState, stars: Array[StarNodeDef]) -> StringName:
	for def: StarNodeDef in stars:
		if not Constellation.owns(state, def.id) and (def.requires == &"" or Constellation.owns(state, def.requires)):
			return def.id
	return stars[0].id if not stars.is_empty() else &""


func _show_detail(state: GameState, def: StarNodeDef, b: BalanceConfig) -> void:
	_detail.visible = def != null
	if def == null:
		return
	var realm := Constellation.realm_name(def.realm).to_upper()
	_name.text = def.display_name
	_tag.text = KEYSTONE_TAG % realm if def.keystone else realm
	_effect.text = Constellation.effect_text(def, b)
	var check := Constellation.check_buy(state, def.id, Data.catalog)
	var plural := "" if def.cost == 1 else "s"
	var held := UiFormat.short_text(state.star_fragments)
	match check:
		Constellation.Result.OWNED:
			_status.text = STATUS_OWNED + _owned_hint(state, def, b)
		Constellation.Result.LOCKED:
			_status.text = STATUS_LOCKED % Data.catalog.constellation.find(def.requires).display_name
		Constellation.Result.NOT_ENOUGH:
			_status.text = STATUS_SHORT % [def.cost, plural, held, def.cost - state.star_fragments]
		_:
			_status.text = STATUS_COST % [def.cost, plural, held]
	if Game.in_season and check == Constellation.Result.OK:
		_status.text = STATUS_SEASON
	_buy.text = OWNED_TEXT if check == Constellation.Result.OWNED else BUY_TEXT % def.cost
	_buy.disabled = check != Constellation.Result.OK or Game.in_season
	_buy.tooltip_text = _status.text
	_buy.accessibility_name = "Buy %s" % def.display_name
	_buy.accessibility_description = _status.text


## What an owned keystone still asks of the player, if anything.
func _owned_hint(state: GameState, def: StarNodeDef, b: BalanceConfig) -> String:
	if def.kind == StarNodeDef.Kind.FIFTH_SLOT and state.party.size() < Constellation.party_cap(state, Data.catalog, b) \
			and state.roster.size() > state.party.size():
		return FIFTH_HINT
	if def.kind == StarNodeDef.Kind.DOCTRINE_RESPEC and Doctrines.can_respec(state, Data.catalog):
		return RESPEC_HINT
	return ""


## Transcending is refused inside a mode (Game.transcend).
func _blocked() -> bool:
	return Game.in_season or Game.rift != null or Game.gauntlet != null


## Shows `realm`'s constellation (a tab press, or a test).
func show_realm(realm: int) -> void:
	_realm = clampi(realm, 0, _tabs.size() - 1)
	_selected = &""
	refresh()


## Chooses a star, as pressing it does.
func select(id: StringName) -> void:
	var def := Data.catalog.constellation.find(id)
	if def == null:
		return
	_realm = def.realm
	_selected = id
	refresh()


func _on_tab(realm: int) -> void:
	Audio.play_sfx(&"click")
	show_realm(realm)


func _on_star(id: StringName) -> void:
	Audio.play_sfx(&"click")
	select(id)


func _on_buy() -> void:
	if Game.buy_star(_selected) != Constellation.Result.OK:
		Audio.play_sfx(&"click")
		refresh()
		return
	Audio.play_sfx(&"star_buy")
	refresh()
	var star := _map.button(_selected)
	if star != null and UiNav.keyboard:
		star.grab_focus()


func _on_transcend_pressed() -> void:
	Audio.play_sfx(&"click")
	if not TranscendRules.can_transcend(Game.main_state(), Data.balance) or _blocked():
		refresh()
		return
	confirm_panel().open()
