extends Control
## Battle scene. Reads sim events from Events and sends commands to Game.
## Never computes damage, gold, drops, or XP: every number shown arrives in an event.

const MS_PER_SECOND: float = 1000.0
const TITLE_SCENE: String = "res://src/scenes/title.tscn"
const BOSS_TAG: String = "BOSS"
const DODGE_TEXT: String = "DODGE"
const CALLOUT_FONT_SIZE: int = 26
const DODGE_FONT_SIZE: int = 28
## The top bar's nav buttons drop their words when the menu would come closer than this to the
## gold readout (narrow windows).
const MENU_GAP_PX: float = 24.0
## Spark shape for an attacker's channel (party units and regular enemies), by DefEnums.Channel.
const CHANNEL_SPARKS: Array[HitSparkPool.Kind] = [HitSparkPool.Kind.SLASH, HitSparkPool.Kind.SHOT, HitSparkPool.Kind.SPELL]
## Where a boss stands (its enemy slot's position in the field): low in the front column, so
## its larger art fits under the top bar with summoned adds beside it.
const BOSS_SLOT_POSITION: Vector2 = Vector2(1150.0, 620.0)
const BOSS_INFO_FADE_S: float = 1.2 ## A defeated boss's name and bars fade over this long.
const HOLD_PAD_S: float = 0.3 ## Extra quiet after the fanfare before the next stage.
## Effects scale with the art they land on: a regular unit's art box is FX_REFERENCE_PX tall.
const FX_REFERENCE_PX: float = 190.0
const FX_SIZE_MIN: float = 0.7
const FX_SIZE_MAX: float = 1.5
## Enemies warp in over this long (bosses slower, summoned adds out of a portal).
const ENEMY_WARP_S: float = 0.35
const BOSS_WARP_S: float = 1.1
const SUMMON_WARP_S: float = 0.5

@onready var _party_root: Control = $Field/Party
@onready var _enemy_root: Control = $Field/Enemies
@onready var _stage_label: Label = $TopBar/StageLabel
@onready var _boss_label: Label = $TopBar/BossLabel
@onready var _regroup_label: Label = $TopBar/RegroupLabel
@onready var _speed_bar: SpeedBar = $TopBar/MenuBar/SpeedBar
@onready var _log: BattleLog = $LogPanel/BattleLog
@onready var _numbers: DamageNumberPool = $DamageNumbers
@onready var _gold_label: Label = $TopBar/GoldLabel
@onready var _gear_button: Button = $TopBar/MenuBar/GearButton
@onready var _gear_panel: OverlayPanel = $Overlays/Gear
@onready var _upgrades_button: Button = $TopBar/MenuBar/UpgradesButton
@onready var _recruit_panel: OverlayPanel = $Overlays/Recruit
@onready var _ascend_button: Button = $TopBar/MenuBar/AscendButton
@onready var _ascension_panel: OverlayPanel = $Overlays/Ascension
@onready var _settings_button: Button = $TopBar/MenuBar/SettingsButton
@onready var _settings_panel: OverlayPanel = $Overlays/Settings
@onready var _coin: TextureRect = $TopBar/CoinIcon
@onready var _records_button: Button = $TopBar/MenuBar/RecordsButton
@onready var _records_panel: OverlayPanel = $Overlays/Records
@onready var _backup_panel: OverlayPanel = $Overlays/Backup
@onready var _controls_panel: OverlayPanel = $Overlays/Controls
@onready var _intro_panel: OverlayPanel = $Overlays/Intro
@onready var _top_bar: Control = $TopBar
@onready var _sound_hint: Label = $SoundHint
@onready var _field: Control = $Field
@onready var _menu_bar: Control = $TopBar/MenuBar
@onready var _blitz_button: Button = $TopBar/MenuBar/BlitzButton
@onready var _auto_button: Button = $TopBar/MenuBar/AutoBlitzButton

var _party_slots: Array[UnitSlotView] = []
var _enemy_slots: Array[UnitSlotView] = []
var _slots_by_id: Dictionary[int, UnitSlotView] = {}
var _atb_max: int = 1
var _flash_seconds: float = 0.0
var _shake_px: float = 0.0
var _stage: int = 0
var _sparks: HitSparkPool
var _skill_fx: SkillFxPool
var _boss_def: EnemyDef
var _boss_card: BossCard
var _boss_intro_pending: bool = false
var _defeat_fx: BossDefeatFx
var _boss_victory_pending: bool = false
var _info_tween: Tween
var _slot_home: Dictionary[UnitSlotView, Vector2] = {}
## This battle's combatants, from spawn events: spark kind by attacker id, enemies, bosses.
var _spark_by_id: Dictionary[int, int] = {}
var _enemy_ids: Dictionary[int, bool] = {}
var _boss_ids: Dictionary[int, bool] = {}
var _shake_left: float = 0.0
var _shake_total: float = 0.0
var _shake_amp: float = 0.0
var _field_home: Vector2 = Vector2.ZERO
## Battle hotkeys (section 12): the top-bar button each action presses, and its panel.
var _hotkeys: Dictionary[StringName, Button] = {}
var _panel_for: Dictionary[Button, OverlayPanel] = {}
## Hotkey actions held down now, so a held trigger or key counts once.
var _held: Dictionary[StringName, bool] = {}
## Blitz (section 12): speed streaks behind the units and the callouts over the field.
var _blitz_streaks: BlitzStreaks
var _blitz_callout: BlitzCallout
## The words on the top bar's nav buttons, dropped when the window is too narrow for them, and
## the menu's width with them.
var _nav_words: Dictionary[Button, String] = {}
var _menu_full_width: float = 0.0


func _ready() -> void:
	var b := Data.balance
	_atb_max = b.atb_max
	_flash_seconds = b.hit_flash_ms / MS_PER_SECOND
	_shake_px = b.hit_shake_px
	_party_slots = _collect_slots(_party_root)
	_enemy_slots = _collect_slots(_enemy_root)
	_log.max_lines = b.log_lines
	_numbers.setup(b.damage_number_pool, b.damage_number_life_ms / MS_PER_SECOND, b.damage_number_rise_px)
	_numbers.min_y = _top_bar.size.y
	_sparks = HitSparkPool.new()
	_sparks.name = "HitSparks"
	_numbers.add_sibling(_sparks)
	move_child(_sparks, _numbers.get_index())
	_sparks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sparks.setup(b.hit_spark_pool)
	_skill_fx = SkillFxPool.new()
	_skill_fx.name = "SkillFx"
	_numbers.add_sibling(_skill_fx)
	move_child(_skill_fx, _sparks.get_index())
	_skill_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_skill_fx.setup(SkillFxPool.POOL)
	_defeat_fx = BossDefeatFx.new()
	_defeat_fx.name = "BossDefeatFx"
	_numbers.add_sibling(_defeat_fx)
	move_child(_defeat_fx, _numbers.get_index())
	_defeat_fx.jolted.connect(shake_field)
	_defeat_fx.cue.connect(Audio.play_sfx)
	_defeat_fx.finished.connect(_on_boss_defeat_finished)
	for slot: UnitSlotView in _enemy_slots:
		_slot_home[slot] = slot.position
	_boss_card = BossCard.new()
	_boss_card.name = "BossCard"
	$Overlays.add_sibling(_boss_card)
	move_child(_boss_card, $Overlays.get_index())
	_boss_card.setup(b.boss_card_ms / MS_PER_SECOND)
	set_process(false)
	# Browsers keep audio locked until the first click or key press; say so on the web build.
	_sound_hint.visible = OS.has_feature("web") and Audio.playback_enabled
	_speed_bar.setup(b.speed_options)
	_coin.self_modulate = Palette.color(Palette.AMBER)
	_settings_panel.set(&"in_game", true)
	_settings_panel.connect(&"main_menu_requested", _go_to_title)
	_settings_panel.connect(&"backup_requested", _backup_panel.open)
	_settings_panel.connect(&"controls_requested", _controls_panel.open)
	_backup_panel.connect(&"restored", _go_to_title)
	_records_button.pressed.connect(_records_panel.open)
	_speed_bar.speed_selected.connect(Game.set_speed)
	Events.speed_changed.connect(_speed_bar.show_multiplier)
	Events.sim_event.connect(_on_sim_event)
	Events.atb_updated.connect(_on_atb_updated)
	Events.state_changed.connect(_refresh_gold)
	_gear_button.pressed.connect(_gear_panel.open)
	_upgrades_button.pressed.connect(_recruit_panel.open)
	_ascend_button.pressed.connect(_ascension_panel.open)
	_settings_button.pressed.connect(_settings_panel.open)
	for child: Node in _menu_bar.get_children():
		if child is Button:
			(child as Button).pressed.connect(Audio.play_sfx.bind(&"click"))
	# Keys: the top bar is the battle's base scope (any arrow or d-pad press wakes it on Gear).
	UiNav.link_row(UiNav.focusables(_menu_bar))
	UiNav.enter(_menu_bar)
	_setup_hotkeys()
	_clear_field()
	Game.start()
	_refresh_gold()
	Events.run_reset.connect(_on_run_reset)
	if not Game.intro_seen:
		_intro_panel.open()
	var panel := Game.dev_arg("--open=")
	if not panel.is_empty() and has_node("Overlays/" + panel):
		(get_node("Overlays/" + panel) as OverlayPanel).open()
	_setup_blitz()
	_top_bar.resized.connect(_fit_top_bar)
	_measure_top_bar()


## Battle hotkeys (Bindings) act here, before menu navigation sees the input. An input that
## also moves focus, confirms, or backs out in menus (d-pad, Esc) is a hotkey only while no
## panel is open; inside a panel it keeps its menu job. Triggers and sticks count once per push.
func _input(event: InputEvent) -> void:
	if _sound_hint.visible and (event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch):
		_sound_hint.visible = false
	if event is InputEventMouse:
		return
	for action: StringName in Bindings.BATTLE:
		if not event.is_action(action, true):
			continue
		var pressed := event.is_action_pressed(action, false, true)
		var was_held: bool = _held.get(action, false)
		_held[action] = pressed
		if pressed and not was_held and _hotkey_applies(event):
			get_viewport().set_input_as_handled()
			_on_hotkey(action, event)
			return


func _hotkey_applies(event: InputEvent) -> bool:
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:
		return false
	return not Bindings.is_menu_input(event) or UiNav.top_scope() == _menu_bar


func _on_hotkey(action: StringName, event: InputEvent) -> void:
	if action == Bindings.SPEED_UP or action == Bindings.SPEED_DOWN:
		var step := 1 if action == Bindings.SPEED_UP else -1
		var index := clampi(Game.speed_index + step, 0, Data.balance.speed_options.size() - 1)
		if index != Game.speed_index:
			Game.set_speed(index)
		return
	if action == Bindings.BLITZ or action == Bindings.AUTO_BLITZ:
		_press_blitz(action == Bindings.AUTO_BLITZ)
		return
	# A gamepad player gets key focus in the panel, as if they had pressed through the top bar.
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		UiNav.use_keys()
	_press_hotkey(_hotkeys[action])


func _setup_hotkeys() -> void:
	var entries: Array[Array] = [[Bindings.GEAR, _gear_button, _gear_panel],
		[Bindings.UPGRADES, _upgrades_button, _recruit_panel],
		[Bindings.ASCENSION, _ascend_button, _ascension_panel],
		[Bindings.RECORDS, _records_button, _records_panel],
		[Bindings.SETTINGS, _settings_button, _settings_panel]]
	for entry: Array in entries:
		var button: Button = entry[1]
		_hotkeys[entry[0]] = button
		_panel_for[button] = entry[2]
	_refresh_hotkey_hints()
	Events.bindings_changed.connect(_refresh_hotkey_hints)


## Top-bar tooltips name the current bindings: "Gear (I / D-pad Left)".
func _refresh_hotkey_hints() -> void:
	for action: StringName in _hotkeys:
		_hotkeys[action].tooltip_text = "%s (%s)" % [Bindings.NAMES[action], Bindings.label(action)]
	_speed_bar.set_hint("Speed (%s faster, %s slower)" % [Bindings.label(Bindings.SPEED_UP),
		Bindings.label(Bindings.SPEED_DOWN)])
	_refresh_blitz()


## Opens the button's panel as a click would. Pressed again, the hotkey closes that panel; from
## another top-bar panel it switches. Other panels (welcome, backup, offline summary) ignore it.
func _press_hotkey(button: Button) -> void:
	var panel: OverlayPanel = _panel_for[button]
	var top := UiNav.top_scope()
	if top == panel:
		panel.close()
		return
	if top != _menu_bar:
		var open_panel := top as OverlayPanel
		if open_panel == null or not _panel_for.values().has(open_panel):
			return
		open_panel.close()
	if button.disabled or not button.is_visible_in_tree():
		return
	# In key mode, closing the panel hands focus back to this button.
	if UiNav.keyboard:
		button.grab_focus()
	button.pressed.emit()


func _go_to_title() -> void:
	Game.leave_run()
	get_tree().change_scene_to_file(TITLE_SCENE)


func _on_run_reset() -> void:
	_log.clear_lines()
	_refresh_gold()
	_intro_panel.open()


func party_slots() -> Array[UnitSlotView]:
	return _party_slots


## The top-bar REGROUP n/N chip for a battle start; returns its text ("" when hidden). The
## sim marks each regroup fight, so a stage repeated after a wipe never looks like a stall.
func _show_regroup(start: Dictionary) -> String:
	var fight: int = start.get(BattleEvent.KEY_REGROUP, 0)
	var total: int = Data.balance.regroup_victories
	_regroup_label.visible = fight > 0
	if fight <= 0:
		return ""
	_regroup_label.text = "REGROUP %d/%d" % [fight, total]
	_regroup_label.tooltip_text = "Regrouping after a wipe: the squad fights this stage %d times, then pushes on." % total
	return _regroup_label.text


func enemy_slots() -> Array[UnitSlotView]:
	return _enemy_slots


func _on_sim_event(ev: Dictionary) -> void:
	var kind: StringName = ev[BattleEvent.KEY_KIND]
	var src: int = ev[BattleEvent.KEY_SRC]
	var dst: int = ev[BattleEvent.KEY_DST]
	var value: int = ev[BattleEvent.KEY_VALUE]
	match kind:
		BattleEvent.BATTLE_START:
			var boss := BattleEvent.has_flag(ev, BattleEvent.FLAG_BOSS)
			_clear_field()
			_boss_intro_pending = boss
			if not boss:
				_boss_card.dismiss()
			_stage = value
			_stage_label.text = "STAGE %d" % value
			_boss_label.visible = boss
			var regroup := _show_regroup(ev)
			_log.push_line("Stage %d%s begins%s." % [value, " boss fight" if boss else "", " (%s)" % regroup.to_lower() if regroup != "" else ""])
		BattleEvent.SPAWN:
			_spawn(ev, src, dst, value)
			if _boss_intro_pending and BattleEvent.has_flag(ev, BattleEvent.FLAG_BOSS):
				_boss_intro_pending = false
				_boss_def = Data.catalog.find_enemy(ev.get(BattleEvent.KEY_DEF, &""))
				if _boss_def != null:
					_boss_card.show_boss(_boss_def, _stage)
			if int(ev[BattleEvent.KEY_TICK]) > 0:
				_log.push_line("%s joins the fight." % _name(src))
		BattleEvent.HIT:
			var target: UnitSlotView = _slots_by_id.get(dst)
			if target != null:
				target.apply_damage(value)
				target.sprite.flash(_flash_seconds, 0.0 if Settings.get_bool(Settings.REDUCE_MOTION) else _shake_px)
				_sparks.spawn(_spark_by_id.get(src, HitSparkPool.Kind.SHOT), target.spark_anchor() - _sparks.global_position, _enemy_ids.has(src), _fx_size(target))
				if _boss_ids.has(src):
					shake_field()
				if Settings.get_bool(Settings.DAMAGE_NUMBERS):
					_float_text(target, str(value), Palette.MAGENTA)
			_log.push_line("%s hits %s for %d." % [_name(src), _name(dst), value])
		BattleEvent.SKILL:
			var user: UnitSlotView = _slots_by_id.get(src)
			var skill := Data.catalog.find_skill(ev.get(BattleEvent.KEY_DEF, &""))
			var skill_name := skill.display_name if skill != null else "a skill"
			if user != null:
				_float_text(user, skill_name.to_upper(), Palette.CYAN, CALLOUT_FONT_SIZE)
				_skill_effect(SkillFxPool.Kind.ENRAGE if _is_enrage(skill) else SkillFxPool.Kind.CAST, user)
			_log.push_line("%s uses %s." % [_name(src), UiFormat.colored(skill_name, Palette.color(Palette.CYAN))])
		BattleEvent.HEAL:
			var target: UnitSlotView = _slots_by_id.get(dst)
			if target != null:
				target.apply_heal(value)
				_float_text(target, "+%d" % value, Palette.LIME)
				_skill_effect(SkillFxPool.Kind.HEAL, target)
			_log.push_line("%s mends %s for %d." % [_name(src), _name(dst), value])
		BattleEvent.SHIELD:
			var shielded: UnitSlotView = _slots_by_id.get(dst)
			if shielded != null:
				shielded.add_shield(value)
				_float_text(shielded, "+%d SHIELD" % value, Palette.TEXT, CALLOUT_FONT_SIZE)
				_skill_effect(SkillFxPool.Kind.SHIELD, shielded)
			_log.push_line("%s raises a shield of %d." % [_name(dst), value])
		BattleEvent.ABSORB:
			var guard: UnitSlotView = _slots_by_id.get(dst)
			if guard != null:
				guard.absorb(value)
				_sparks.spawn(HitSparkPool.Kind.GUARD, guard.spark_anchor() - _sparks.global_position, _enemy_ids.has(src), _fx_size(guard))
				if Settings.get_bool(Settings.DAMAGE_NUMBERS):
					_float_text(guard, str(value), Palette.TEXT_2, DODGE_FONT_SIZE)
		BattleEvent.DODGE:
			var target: UnitSlotView = _slots_by_id.get(dst)
			if target != null and Settings.get_bool(Settings.DAMAGE_NUMBERS):
				_float_text(target, DODGE_TEXT, Palette.TEXT_2, DODGE_FONT_SIZE)
			_log.push_line("%s dodges %s." % [_name(dst), _name(src)])
		BattleEvent.KO:
			var target: UnitSlotView = _slots_by_id.get(dst)
			if target != null:
				target.knock_out()
				if _boss_ids.has(dst):
					_begin_boss_defeat(target)
				else:
					_sparks.spawn(HitSparkPool.Kind.KO, target.spark_anchor() - _sparks.global_position, _enemy_ids.has(dst), _fx_size(target))
			_log.push_line("%s is down." % _name(dst))
		BattleEvent.VICTORY:
			_log.push_line("Victory. Stage %d cleared." % value)
			if BattleEvent.has_flag(ev, BattleEvent.FLAG_BOSS):
				_on_boss_victory()
		BattleEvent.WIPE:
			_log.push_line("Party wiped at stage %d." % value)
		BattleEvent.TIMEOUT:
			_log.push_line("Time ran out.")
		BattleEvent.STAGE:
			if BattleEvent.has_flag(ev, BattleEvent.FLAG_REGROUP):
				_log.push_line("Regrouping at stage %d: %d more wins before pushing on." % [value, Game.state.stage.regroup_left])
			else:
				_log.push_line("Next up: stage %d." % value)
		BattleEvent.LEVEL_UP:
			_on_level_up(dst, value)
		BattleEvent.GOLD:
			var enemy: UnitSlotView = _slots_by_id.get(dst)
			if enemy != null:
				_skill_fx.spawn(SkillFxPool.Kind.COIN, enemy.number_anchor() - _skill_fx.global_position, enemy.feet_anchor() - _skill_fx.global_position, true, _fx_size(enemy))
				if Settings.get_bool(Settings.DAMAGE_NUMBERS):
					_float_text(enemy, "+%d" % value, Palette.AMBER)
		BattleEvent.DROP:
			_on_drop(ev, value)
		BattleEvent.DISCARD:
			_log.push_line("Bag full: discarded %s." % GearText.log_name(ev[BattleEvent.KEY_DEF], value, _stage, Data.catalog))
		BattleEvent.UNLOCK:
			var env: StringName = ev[BattleEvent.KEY_DEF]
			for def: EnvironmentDef in Data.catalog.environments:
				if def.id == env:
					_log.push_line("New environment unlocked: %s." % UiFormat.colored(def.display_name, Palette.color(Palette.CYAN)))
		BattleEvent.ASCEND:
			_log.push_line("[b]Ascension %d.[/b] The rift folds the road back to stage %d. +%d Rift Shards." % [value, Game.state.stage.stage, src])
			if value == Data.balance.blitz_unlock_ascensions:
				_log.push_line("%s unlocked: rush every stage to the next boss (%s)." % [UiFormat.colored("Blitz", Palette.color(Palette.CYAN)), Bindings.label(Bindings.BLITZ)])
			if value == Data.balance.blitz_auto_ascensions:
				_log.push_line("%s unlocked: AUTO starts every rush by itself, boss to boss (%s)." % [UiFormat.colored("Auto blitz", Palette.color(Palette.CYAN)), Bindings.label(Bindings.AUTO_BLITZ)])
		BattleEvent.SELL:
			var what := ("artifact%s" if BattleEvent.has_flag(ev, BattleEvent.FLAG_ARTIFACT) else "junk piece%s") % ("" if src == 1 else "s")
			_log.push_line("Sold %d %s for %s gold." % [src, what, UiFormat.colored(UiFormat.int_text(value), Palette.color(Palette.AMBER))])
		BattleEvent.RECRUIT:
			var def := Data.catalog.find_unit(ev[BattleEvent.KEY_DEF])
			_log.push_line("%s joins the roster." % (def.display_name if def != null else "A recruit"))
		BattleEvent.EQUIP:
			var unit := Game.state.roster[src] if src < Game.state.roster.size() else null
			if unit != null:
				_log.push_line("%s equips an upgrade." % Data.catalog.find_unit(unit.def_id).display_name)
		BattleEvent.BLITZ:
			var lead := "[b]Auto blitz:[/b]" if Game.auto_blitz else "[b]Blitz![/b]"
			_log.push_line("%s The squad rushes for the stage %d boss." % [UiFormat.colored(lead, Palette.color(Palette.CYAN)), value])
		BattleEvent.BLITZ_END:
			_log_blitz_end(ev)


func _on_atb_updated(gauges: PackedInt32Array) -> void:
	for id: int in _slots_by_id:
		if id < gauges.size():
			_slots_by_id[id].set_atb(gauges[id], _atb_max)


func _spawn(ev: Dictionary, id: int, slot_index: int, max_hp: int) -> void:
	var enemy := BattleEvent.has_flag(ev, BattleEvent.FLAG_ENEMY)
	var boss := BattleEvent.has_flag(ev, BattleEvent.FLAG_BOSS)
	var slots := _enemy_slots if enemy else _party_slots
	if slot_index < 0 or slot_index >= slots.size():
		return
	var def_id: StringName = ev.get(BattleEvent.KEY_DEF, &"")
	var name_text := String(def_id)
	var channel := DefEnums.Channel.MELEE
	var art: Texture2D = null
	if enemy:
		var enemy_def := Data.catalog.find_enemy(def_id)
		if enemy_def != null:
			name_text = enemy_def.display_name
			channel = enemy_def.channel
			art = enemy_def.sprite
	else:
		var unit_def := Data.catalog.find_unit(def_id)
		if unit_def != null:
			name_text = unit_def.display_name
			channel = unit_def.channel
			art = unit_def.sprite
	var tag: String = BOSS_TAG if boss else str(DefEnums.Channel.find_key(channel))
	_spark_by_id[id] = HitSparkPool.Kind.SLAM if boss else CHANNEL_SPARKS[channel]
	if enemy:
		_enemy_ids[id] = true
	if boss:
		_boss_ids[id] = true
	var slot := slots[slot_index]
	if boss and enemy:
		slot.position = BOSS_SLOT_POSITION
	slot.occupy(id, name_text, tag, enemy, boss, max_hp, art)
	slot.tooltip_text = _slot_tooltip(def_id, enemy, boss, slot_index)
	_slots_by_id[id] = slot
	if enemy:
		_warp_in(slot, boss, int(ev[BattleEvent.KEY_TICK]) > 0)


## Enemies warp in: drawn up from the ground behind a magenta scanline band (bosses slowly); an
## enemy summoned mid-fight steps out of a rift portal. Reduce motion shows them at once.
func _warp_in(slot: UnitSlotView, boss: bool, summoned: bool) -> void:
	if summoned:
		_skill_effect(SkillFxPool.Kind.PORTAL, slot)
	if Settings.get_bool(Settings.REDUCE_MOTION):
		return
	var seconds := BOSS_WARP_S if boss else (SUMMON_WARP_S if summoned else ENEMY_WARP_S)
	slot.sprite.materialize(seconds, Palette.color(Palette.MAGENTA))


## Effect scale for a slot: its drawn art's height against a regular unit's.
func _fx_size(slot: UnitSlotView) -> float:
	return clampf(slot.sprite.art_rect().size.y / FX_REFERENCE_PX, FX_SIZE_MIN, FX_SIZE_MAX)


## A skill or status effect on `slot` (its art's middle and its feet).
func _skill_effect(kind: SkillFxPool.Kind, slot: UnitSlotView) -> void:
	var origin := _skill_fx.global_position
	_skill_fx.spawn(kind, slot.spark_anchor() - origin, slot.feet_anchor() - origin, slot.is_enemy, _fx_size(slot))


## True when `skill` enrages its user (raises its own damage for the fight).
static func _is_enrage(skill: SkillDef) -> bool:
	if skill == null:
		return false
	for effect: SkillEffect in skill.effects:
		if effect.kind == SkillEffect.Kind.SELF_DAMAGE_PCT:
			return true
	return false


func _slot_tooltip(def_id: StringName, enemy: bool, boss: bool, slot_index: int) -> String:
	if enemy:
		var enemy_def := Data.catalog.find_enemy(def_id)
		return UnitText.enemy_tooltip(enemy_def, _stage, boss) if enemy_def != null else ""
	var unit_def := Data.catalog.find_unit(def_id)
	if unit_def == null or Game.state == null or slot_index >= Game.state.party.size():
		return ""
	return UnitText.unit_tooltip(unit_def, Game.state.roster[Game.state.party[slot_index]].level, Data.balance)


func _on_drop(ev: Dictionary, tier: int) -> void:
	var name := GearText.log_name(ev[BattleEvent.KEY_DEF], tier, _stage, Data.catalog)
	if BattleEvent.has_flag(ev, BattleEvent.FLAG_FIRST):
		_log.push_line("[b]Something answers from the rift: an artifact.[/b]")
	_log.push_line("Dropped %s." % name)


func _refresh_gold() -> void:
	if Game.state != null:
		_gold_label.text = UiFormat.int_text(Game.state.gold)
		_fit_top_bar()


func _on_level_up(party_slot: int, level: int) -> void:
	if party_slot < 0 or party_slot >= _party_slots.size():
		_log.push_line("A reserve unit reaches level %d." % level)
		return
	var slot := _party_slots[party_slot]
	_float_text(slot, "LEVEL %d" % level, Palette.CYAN)
	if slot.combatant_id != BattleEvent.NONE:
		_skill_effect(SkillFxPool.Kind.LEVEL_UP, slot)
	_log.push_line("%s reaches level %d." % [slot.display_name, level])


func _float_text(slot: UnitSlotView, text: String, token: StringName, font_size: int = 0) -> void:
	_numbers.spawn(text, slot.number_anchor() - _numbers.global_position, token, font_size)


func _name(id: int) -> String:
	var slot: UnitSlotView = _slots_by_id.get(id)
	return slot.display_name if slot != null else "?"


## The boss falls: its defeat sequence starts and its name and bars fade.
func _begin_boss_defeat(slot: UnitSlotView) -> void:
	_defeat_fx.play(slot.sprite, Settings.get_bool(Settings.REDUCE_MOTION))
	if _info_tween != null:
		_info_tween.kill()
	_info_tween = create_tween()
	_info_tween.tween_method(slot.fade_info, 1.0, 0.0, BOSS_INFO_FADE_S)


## A boss battle is won: the next stage waits for the defeat sequence and the fanfare. The
## intermission runs under the fanfare's end, so the next battle starts as it finishes.
func _on_boss_victory() -> void:
	_boss_victory_pending = true
	var b := Data.balance
	var intermission_s := float(b.intermission_ticks) / (b.ticks_per_second * Game.speed_multiplier())
	var fx_left := _defeat_fx.time_left()
	Game.hold(maxf(fx_left, fx_left + Audio.fanfare_length() + HOLD_PAD_S - intermission_s))
	if not _defeat_fx.is_playing():
		_on_boss_defeat_finished()


func _on_boss_defeat_finished() -> void:
	if not _boss_victory_pending:
		return
	_boss_victory_pending = false
	Audio.play_fanfare()
	if _boss_def != null:
		_boss_card.show_victory(_boss_def, _stage)


func is_boss_defeat_playing() -> bool:
	return _defeat_fx.is_playing()


## Shakes the battlefield lightly when the heavy-hit shake setting is on (never with reduce motion).
func shake_field() -> void:
	if not Settings.get_bool(Settings.SCREEN_SHAKE) or Settings.get_bool(Settings.REDUCE_MOTION):
		return
	if _shake_left <= 0.0:
		_field_home = _field.position
	_shake_total = Data.balance.screen_shake_ms / MS_PER_SECOND
	_shake_left = _shake_total
	_shake_amp = Data.balance.screen_shake_px
	set_process(true)


func is_shaking() -> bool:
	return _shake_left > 0.0


func _process(delta: float) -> void:
	_shake_left -= delta
	if _shake_left <= 0.0:
		_shake_left = 0.0
		_field.position = _field_home
		set_process(false)
		return
	var amp := _shake_amp * _shake_left / _shake_total
	_field.position = _field_home + Vector2(randf_range(-amp, amp), randf_range(-amp, amp))


func _clear_field() -> void:
	if _defeat_fx != null:
		_defeat_fx.cancel()
	if _info_tween != null:
		_info_tween.kill()
		_info_tween = null
	_boss_victory_pending = false
	_boss_def = null
	for slot: UnitSlotView in _slot_home:
		slot.position = _slot_home[slot]
	_slots_by_id.clear()
	_spark_by_id.clear()
	_enemy_ids.clear()
	_boss_ids.clear()
	for slot: UnitSlotView in _party_slots:
		slot.show_empty(false)
	for slot: UnitSlotView in _enemy_slots:
		slot.show_empty(true)


func _collect_slots(root: Control) -> Array[UnitSlotView]:
	var out: Array[UnitSlotView] = []
	for child: Node in root.get_children():
		if child is UnitSlotView:
			out.append(child)
	return out


# --- Top bar fit ---------------------------------------------------------------------------

## Measures the menu with its words (again when a blitz button comes or goes), then fits it.
func _measure_top_bar() -> void:
	if _nav_words.is_empty():
		for button: Button in [_gear_button, _upgrades_button, _ascend_button, _blitz_button, _auto_button]:
			_nav_words[button] = button.text
	_show_nav_words(true)
	_menu_full_width = _menu_bar.get_combined_minimum_size().x
	_fit_top_bar()


## Narrow windows (4:3) drop the words from the nav buttons and keep their icons whenever the
## menu would run into the gold readout; tooltips still name every button.
func _fit_top_bar() -> void:
	if _nav_words.is_empty():
		return
	var gold_end := _gold_label.position.x + _gold_label.get_minimum_size().x + MENU_GAP_PX
	var compact := _menu_full_width > _top_bar.size.x + _menu_bar.offset_right - gold_end
	if compact != is_top_bar_compact():
		_show_nav_words(not compact)


func _show_nav_words(shown: bool) -> void:
	for button: Button in _nav_words:
		button.text = _nav_words[button] if shown else ""


func is_top_bar_compact() -> bool:
	return _gear_button.text.is_empty()


# --- Blitz ---------------------------------------------------------------------------------

## The streaks go right behind the units, the callouts over the field and under the menus. The
## BLITZ button follows the run: hidden until unlocked, pressed while a rush runs.
func _setup_blitz() -> void:
	_blitz_streaks = BlitzStreaks.new()
	_blitz_streaks.name = "BlitzStreaks"
	_field.add_sibling(_blitz_streaks)
	move_child(_blitz_streaks, _field.get_index())
	_blitz_callout = BlitzCallout.new()
	_blitz_callout.name = "BlitzCallout"
	$Overlays.add_sibling(_blitz_callout)
	move_child(_blitz_callout, $Overlays.get_index())
	_blitz_callout.cue.connect(Audio.play_sfx)
	_blitz_button.pressed.connect(_on_blitz_pressed)
	_auto_button.pressed.connect(_on_auto_pressed)
	Events.blitz_changed.connect(_on_blitz_changed)
	Events.state_changed.connect(_refresh_blitz)
	if Game.is_blitzing():
		_blitz_callout.sync(true)
		_on_blitz_changed(true)
	_refresh_blitz()


func _on_blitz_changed(active: bool) -> void:
	_blitz_streaks.set_active(active)
	_refresh_blitz()


func _on_blitz_pressed() -> void:
	Game.toggle_blitz()
	_refresh_blitz()


func _on_auto_pressed() -> void:
	Game.set_auto_blitz(not Game.auto_blitz)
	_refresh_blitz()


## The blitz hotkeys work like the buttons, in battle or from a top-bar panel; the welcome,
## Backup, Controls, and offline panels ignore them.
func _press_blitz(auto: bool) -> void:
	var top := UiNav.top_scope()
	if top != _menu_bar and not _panel_for.values().has(top):
		return
	var button := _auto_button if auto else _blitz_button
	if button.disabled or not button.is_visible_in_tree():
		return
	if auto:
		_on_auto_pressed()
	else:
		_on_blitz_pressed()


## The BLITZ button: hidden until the first ascension; pressed while a rush runs (press again
## to stop it); otherwise disabled while a rush cannot start, its tooltip saying why. The AUTO
## button: hidden until the second ascension; pressed while auto blitz is on.
func _refresh_blitz() -> void:
	if Game.state == null or _blitz_button == null:
		return
	var b := Data.balance
	var unlocked := Blitz.is_unlocked(Game.state, b)
	var auto_unlocked := Blitz.is_auto_unlocked(Game.state, b)
	if _blitz_button.visible != unlocked or _auto_button.visible != auto_unlocked:
		_blitz_button.visible = unlocked
		_auto_button.visible = auto_unlocked
		UiNav.link_row(UiNav.focusables(_menu_bar))
		_measure_top_bar()
	_refresh_auto(auto_unlocked)
	var key := Bindings.label(Bindings.BLITZ)
	var stage := Game.state.stage.stage
	var tip: String
	if Game.is_blitzing():
		_blitz_button.set_pressed_no_signal(true)
		_blitz_button.disabled = false
		tip = "Blitz (%s): rushing to the stage %d boss at %dx. Press to stop%s." % [key, Game.loop.blitz.target, b.blitz_speed, " (and turn auto blitz off)" if Game.auto_blitz else ""]
	else:
		_blitz_button.set_pressed_no_signal(false)
		var check := Game.blitz_check()
		_blitz_button.disabled = check != Blitz.Result.OK
		match check:
			Blitz.Result.BOSS_NEXT:
				tip = "Blitz (%s): beat the stage %d boss first." % [key, stage]
			Blitz.Result.WAIT:
				tip = "Blitz (%s): ready once the boss fanfare ends." % key
			_:
				tip = "Blitz (%s): rush every stage to the stage %d boss at %dx, then back to your speed." % [key, Blitz.boss_ahead(stage, b), b.blitz_speed]
	if _blitz_button.tooltip_text != tip:
		_blitz_button.tooltip_text = tip


func _refresh_auto(unlocked: bool) -> void:
	_auto_button.set_pressed_no_signal(unlocked and Game.auto_blitz)
	var key := Bindings.label(Bindings.AUTO_BLITZ)
	var tip := "Auto blitz (%s): on. Every stage after a boss starts a rush by itself, so the squad races boss to boss. Press to turn off." % key
	if not Game.auto_blitz:
		tip = "Auto blitz (%s): start every rush by itself, so the squad races from boss to boss; bosses stay at your speed." % key
	if _auto_button.tooltip_text != tip:
		_auto_button.tooltip_text = tip


## The log line when a rush ends: what it won, or where it broke.
func _log_blitz_end(ev: Dictionary) -> void:
	var summary: Dictionary = ev.get(BattleEvent.KEY_SUMMARY, {})
	var wins := int(summary.get("stages_cleared", 0))
	match int(ev[BattleEvent.KEY_SRC]):
		Blitz.End.BOSS:
			var gold := UiFormat.colored(UiFormat.int_text(int(summary.get("gold", 0))), Palette.color(Palette.AMBER))
			_log.push_line("Blitz complete: %d wins, %d level-ups, +%s gold. The stage %d boss awaits." % [wins, int(summary.get("level_ups", 0)), gold, int(summary.get("end_stage", 0))])
		Blitz.End.WIPE:
			_log.push_line("Blitz broken at stage %d after %d wins: the squad regroups." % [int(ev[BattleEvent.KEY_DST]), wins])
		_:
			_log.push_line("Blitz stopped after %d wins." % wins)
