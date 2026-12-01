extends "res://tests/test_case.gd"
## The Mythic Codex on screen (ARCHITECTURE.md section 21, change 81): opened from Records, a
## silhouette until a mythic is met, then its record and relics; awakening from its rows; an
## Echo only for a repeat kill in active play.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const STAGE: int = 21
const PHONES: Array[Vector2] = [Vector2(360, 640), Vector2(390, 844), Vector2(844, 390)]

var _saved_state: GameState
var _saved_loop: StageLoop


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for _i: int in count:
		await _tree().process_frame


func _open() -> Control:
	_saved_state = Game.state
	_saved_loop = Game.loop
	ActivePlay.reset()
	UiNav.reset()
	Game.state = make_state(first_ids(4), 200, STAGE, 5)
	Game.state.ascension.count = 12
	Game.state.best_stage = STAGE
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(view)
	Game.stop()
	Game.call("_flush")
	return view


func _close(view: Control) -> void:
	Game.stop()
	view.get_parent().remove_child(view)
	view.free()
	Game.state = _saved_state
	Game.loop = _saved_loop
	MythicRules.forced = &""
	UiNav.reset()
	ActivePlay.reset()
	Layout.reset()


func _codex(view: Control) -> MythicCodex:
	var records: OverlayPanel = view.get_node("Overlays/Records")
	records.open()
	await _frames()
	var button: Button = records.call("mythics_button")
	button.pressed.emit()
	await _frames()
	return records.call("mythic_codex")


func _give(relic: RelicDef) -> void:
	var state := Game.state
	state.inventory.items.append(MythicRules.make_relic(relic, STAGE, state.next_item_uid, catalog, balance))
	state.next_item_uid += 1


func _text(card: Control, node: String) -> String:
	var label := card.find_child(node, true, false) as Label
	if label != null:
		return label.text
	var chip := card.find_child(node, true, false) as PanelContainer
	return RiftKit.chip_label(chip).text if chip != null else ""


func test_a_silhouette_until_met_then_its_record() -> void:
	var view := _open()
	var records: OverlayPanel = view.get_node("Overlays/Records")
	records.open()
	await _frames()
	var button: Button = records.call("mythics_button")
	check(button != null and button.is_visible_in_tree(), "Records has a MYTHICS button")
	button.pressed.emit()
	await _frames()
	var codex: MythicCodex = records.call("mythic_codex")
	check(codex.visible, "it opens the codex")
	var roster := catalog.mythic_roster
	check_eq(codex.summary_text(), MythicCodex.MET_TEXT % [0, roster.mythics.size(), 0], "nothing met yet (%s)" % codex.summary_text())
	for mythic: MythicDef in roster.mythics:
		var card := codex.card(mythic.id)
		check(card != null, "%s has a card" % mythic.id)
		var art := card.find_child("Art", true, false) as TextureRect
		check_eq(art.texture, mythic.enemy.sprite, "%s: its own shape" % mythic.id)
		check_eq(art.self_modulate, MythicCodex.SILHOUETTE, "%s: as a dark silhouette" % mythic.id)
		check_eq(_text(card, "Name"), MythicCodex.UNKNOWN_NAME, "%s: unnamed" % mythic.id)
		check(not _text(card, "Lore").contains(mythic.lore), "%s: its lore is kept back" % mythic.id)
		check(card.find_child("Kills", true, false) == null, "%s: no record" % mythic.id)
	# Met (it broke into a battle), not slain.
	var first: MythicDef = roster.mythics[0]
	MythicRules.note_met(Game.state, first)
	Events.state_changed.emit()
	await _frames()
	var card := codex.card(first.id)
	check_eq((card.find_child("Art", true, false) as TextureRect).self_modulate, Color.WHITE, "met: its art shows")
	check_eq(_text(card, "Name"), first.enemy.display_name, "and its name")
	check(_text(card, "Lore").contains(first.lore), "and its lore")
	check_eq(_text(card, "Kills"), MythicCodex.NOT_SLAIN_TEXT, "met, not slain")
	check(card.find_child("Fastest", true, false) == null, "no fastest kill yet")
	check_eq(_text(card.find_child("Relic_%s" % first.relics[0].id, true, false), "Name"), MythicCodex.RELIC_MISSING, "its relics are not found yet")
	check_eq(_text(card, "Power"), first.powers[0].description, "the power its relics carry is described")
	check_eq(codex.summary_text(), MythicCodex.MET_TEXT % [1, roster.mythics.size(), 0], "one met")
	check_eq(_text(codex.card(roster.mythics[1].id), "Name"), MythicCodex.UNKNOWN_NAME, "the other is still unknown")
	# Slain three times, the fastest in 12.4 seconds.
	Game.state.mythic_kills[first.id] = 3
	Game.state.mythic_fastest[first.id] = 124
	Events.state_changed.emit()
	await _frames()
	card = codex.card(first.id)
	check(_text(card, "Kills").contains("3"), "slain three times (%s)" % _text(card, "Kills"))
	check_eq(_text(card, "Fastest"), MythicCodex.FASTEST_TEXT % "12.4 s", "its fastest kill, in seconds at 1x")
	check_eq(MythicCodex.kills_text(1), MythicCodex.KILLS_ONCE, "one kill reads once")
	check_eq(codex.summary_text(), MythicCodex.MET_TEXT % [1, roster.mythics.size(), 1], "one slain")
	codex.close()
	records.close()
	await _frames()
	check(not codex.visible, "closing Records closes the codex with it")
	_close(view)


func test_a_relic_is_awakened_from_its_row() -> void:
	var view := _open()
	var roster := catalog.mythic_roster
	var mythic: MythicDef = roster.mythics[0]
	var relic: RelicDef = mythic.relics[0]
	_give(relic)
	Game.state.mythic_kills[mythic.id] = 2
	var codex: MythicCodex = await _codex(view)
	var button := codex.awaken_button(relic.id)
	check(button != null and button.is_visible_in_tree(), "a held relic has an AWAKEN button")
	check(button.disabled, "with nothing to pay it is off")
	check(button.tooltip_text.contains(str(roster.awaken_cores[0])), "and says what it needs (%s)" % button.tooltip_text)
	check_eq(codex.tier_label(relic.id).text, MythicCodex.TIER_NONE, "not awakened")
	check(codex.awaken_button(mythic.relics[1].id) == null, "a relic not held has none")
	Game.state.void_cores = roster.awaken_cores[0] + roster.awaken_cores[1]
	Game.state.echoes = roster.awaken_echoes[0] + roster.awaken_echoes[1]
	Events.state_changed.emit()
	await _frames()
	button = codex.awaken_button(relic.id)
	check(not button.disabled, "with the price in hand it is on")
	var row := codex.card(mythic.id).find_child("Relic_%s" % relic.id, true, false)
	check(_text(row, "Next").contains(MythicCodex.next_text(mythic, 1, roster)), "the row says what tier I gives")
	check(_text(row, "Cost").contains(str(roster.awaken_cores[0])), "and what it costs")
	button.pressed.emit()
	await _frames()
	check_eq(MythicRules.tier(Game.state, relic.id), 1, "a press awakens it one tier")
	check_eq([Game.state.void_cores, Game.state.echoes], [roster.awaken_cores[1], roster.awaken_echoes[1]], "and spends that tier's price")
	check_eq(codex.tier_label(relic.id).text, MythicCodex.TIER_TEXT % ["I", "V"], "the row shows tier I")
	check(_text(codex.card(mythic.id), "PowerHead").contains("TIER I"), "the power is shown as awakened")
	check_eq(_text(codex.card(mythic.id), "Power"), mythic.powers[1].description, "with that tier's description")
	check(codex.purse_text().contains(str(roster.awaken_cores[1])), "the purse shows what is left (%s)" % codex.purse_text())
	# Tier III changes how the power works, and the row says so before it is bought.
	Game.state.relic_tiers[relic.id] = 2
	Events.state_changed.emit()
	await _frames()
	row = codex.card(mythic.id).find_child("Relic_%s" % relic.id, true, false)
	check(mythic.awaken_text[2] != "" and _text(row, "Next").contains(mythic.awaken_text[2]), "tier III's change is spelled out")
	# The top tier: nothing left to buy.
	Game.state.relic_tiers[relic.id] = roster.max_tier()
	Events.state_changed.emit()
	await _frames()
	check(codex.awaken_button(relic.id) == null, "fully awakened, the button is gone")
	check_eq(codex.tier_label(relic.id).text, MythicCodex.TIER_FULL, "and the row says so")
	check(MythicCodex.bonus_text(relic, roster.max_tier(), roster) != MythicCodex.bonus_text(relic, 0, roster), "its bonuses read greater")
	_close(view)


func test_the_codex_fits_phones_and_the_keyboard() -> void:
	var view := _open()
	var roster := catalog.mythic_roster
	for mythic: MythicDef in roster.mythics:
		Game.state.mythic_kills[mythic.id] = 2
		for relic: RelicDef in mythic.relics:
			_give(relic)
	Game.state.void_cores = 5000
	Game.state.echoes = 50
	var records: OverlayPanel = view.get_node("Overlays/Records")
	var first_relic: StringName = roster.mythics[0].relics[0].id
	for css: Vector2 in PHONES:
		Layout.simulate(css, true)
		await _frames(4)
		var where := "%dx%d" % [int(css.x), int(css.y)]
		var safe := Layout.safe_rect()
		records.open()
		await _frames(3)
		var mythics: Button = records.call("mythics_button")
		check(mythics.is_visible_in_tree() and mythics.size.y >= Layout.touch_min() - 1.0, "%s: MYTHICS is thumb-sized" % where)
		check(safe.grow(1.0).encloses(mythics.get_global_rect()), "%s: MYTHICS is on the screen" % where)
		for other: Button in [records.close_button(), records.call("trophies_button"), records.call("seasons_button")]:
			check(not mythics.get_global_rect().intersects(other.get_global_rect()), "%s: and clear of %s" % [where, other.name])
		mythics.pressed.emit()
		await _frames(4)
		var codex: MythicCodex = records.call("mythic_codex")
		check(safe.grow(1.0).encloses(codex.frame().get_global_rect()), "%s: the codex is inside the safe area" % where)
		var button := codex.awaken_button(first_relic)
		check(button != null and button.size.y >= Layout.touch_min() - 1.0, "%s: AWAKEN is thumb-sized" % where)
		check(button.get_global_rect().position.x >= safe.position.x - 1.0 and button.get_global_rect().end.x <= safe.end.x + 1.0, "%s: AWAKEN is not off the side" % where)
		var card := codex.card(roster.mythics[0].id)
		check(card.get_global_rect().position.x >= safe.position.x - 1.0 and card.get_global_rect().end.x <= safe.end.x + 1.0, "%s: a card is not off the side" % where)
		var page: ScrollContainer = codex.get("_scroll")
		check(codex.scrolls_as_page() and page.get_v_scroll_bar().max_value > page.size.y + 1.0, "%s: the codex scrolls as one page, and there is more below" % where)
		page.scroll_vertical = 200
		await _frames(1)
		check_eq(page.scroll_vertical, 200, "%s: the page moves" % where)
		page.scroll_vertical = 0
		var stops: int = 0
		for node: Node in codex.list().find_children("*", "Control", true, false):
			stops += int(not node is BaseButton and (node as Control).mouse_filter == Control.MOUSE_FILTER_STOP)
		check_eq(stops, 0, "%s: nothing but a button swallows a drag, so the page scrolls from anywhere" % where)
		var title := records.title_label()
		var font := title.get_theme_font(&"font")
		var needed := font.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title.get_theme_font_size(&"font_size")).x
		check(title.size.x >= needed - 1.0, "%s: the Records title is not squeezed out by the buttons (%d of %d px)" % [where, int(title.size.x), int(needed)])
		codex.close()
		records.close()
		Layout.reset()
		await _frames(2)
	# Keyboard: the codex opens with a control focused, and a press keeps the focus on that relic.
	UiNav.keyboard = true
	var codex: MythicCodex = await _codex(view)
	var focus := codex.default_focus()
	check(focus is Button and not (focus as Button).disabled, "the codex has a control to focus")
	codex.awaken_button(first_relic).grab_focus()
	codex.awaken_button(first_relic).pressed.emit()
	await _frames()
	check_eq(MythicRules.tier(Game.state, first_relic), 1, "a press from the keyboard awakens")
	check(codex.awaken_button(first_relic).has_focus(), "and the focus stays on that relic's button")
	_close(view)


func _slay_forced(view: Control, id: StringName) -> void:
	MythicRules.forced = id
	Game.loop = StageLoop.new(balance, catalog, Game.state)
	for c: Combatant in Game.loop.battle.combatants:
		if c.side == DefEnums.Side.ENEMY:
			c.hp = 1
			c.dodge_pct = 0
	var guard := 0
	while Game.loop.phase == StageLoop.Phase.BATTLE and guard < 5000:
		Game.loop.tick()
		guard += 1
	Game.call("_flush")
	await _frames(2)
	check(view != null, "the view is still there")


func test_an_echo_needs_a_repeat_kill_in_active_play() -> void:
	var view := _open()
	ActivePlay.note_input()
	check(ActivePlay.is_active(), "the player is here")
	await _slay_forced(view, &"varkhul")
	check_eq(Game.state.mythic_kills.get(&"varkhul", 0), 1, "the first kill is written down")
	check(Game.state.mythic_seen.has(&"varkhul"), "and the meeting")
	check_eq(Game.state.echoes, 0, "a first kill leaves no Echo")
	var found: Array = []
	var logged: Array[bool] = []
	var listen := func(id: StringName, count: int) -> void:
		found.append([id, count])
		logged.append((view.get_node("LogPanel/BattleLog") as BattleLog).get_parsed_text().contains("Mythic Echo"))
	Events.echoes_found.connect(listen)
	await _slay_forced(view, &"varkhul")
	check_eq(Game.state.echoes, catalog.mythic_roster.echoes_per_kill, "a repeat kill in active play leaves one")
	check_eq(found, [[&"varkhul", catalog.mythic_roster.echoes_per_kill]], "the screen is told once")
	check_eq(logged, [true] as Array[bool], "and the log says so")
	ActivePlay.set_focused(false)
	check(not ActivePlay.is_active(), "the player is away")
	var before := Game.state.echoes
	await _slay_forced(view, &"varkhul")
	check_eq(Game.state.mythic_kills.get(&"varkhul", 0), 3, "a kill while away is still written down")
	check_eq(Game.state.echoes, before, "but it leaves no Echo")
	check_eq(found.size(), 1, "and nothing is announced")
	Events.echoes_found.disconnect(listen)
	_close(view)
