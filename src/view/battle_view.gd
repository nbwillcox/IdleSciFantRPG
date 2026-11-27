extends Control
## Battle scene. Reads sim events from Events and sends commands to Game.
## Never computes damage, gold, drops, or XP: every number shown arrives in an event.

const MS_PER_SECOND: float = 1000.0
const TITLE_SCENE: String = "res://src/scenes/title.tscn"
const BOSS_TAG: String = "BOSS"
const DODGE_TEXT: String = "DODGE"
const CALLOUT_FONT_SIZE: int = 26
const DODGE_FONT_SIZE: int = 28

@onready var _party_root: Control = $Field/Party
@onready var _enemy_root: Control = $Field/Enemies
@onready var _stage_label: Label = $TopBar/StageLabel
@onready var _boss_label: Label = $TopBar/BossLabel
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
@onready var _records_panel: OverlayPanel = $Overlays/Records
@onready var _backup_panel: OverlayPanel = $Overlays/Backup
@onready var _intro_panel: OverlayPanel = $Overlays/Intro
@onready var _top_bar: Control = $TopBar
@onready var _sound_hint: Label = $SoundHint

var _party_slots: Array[UnitSlotView] = []
var _enemy_slots: Array[UnitSlotView] = []
var _slots_by_id: Dictionary[int, UnitSlotView] = {}
var _atb_max: int = 1
var _flash_seconds: float = 0.0
var _shake_px: float = 0.0
var _stage: int = 0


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
	# Browsers keep audio locked until the first click or key press; say so on the web build.
	_sound_hint.visible = OS.has_feature("web") and Audio.playback_enabled
	_speed_bar.setup(b.speed_options)
	_coin.self_modulate = Palette.color(Palette.AMBER)
	_settings_panel.set(&"in_game", true)
	_settings_panel.connect(&"main_menu_requested", _go_to_title)
	_settings_panel.connect(&"backup_requested", _backup_panel.open)
	_backup_panel.connect(&"restored", _go_to_title)
	($TopBar/MenuBar/RecordsButton as Button).pressed.connect(_records_panel.open)
	_speed_bar.speed_selected.connect(Game.set_speed)
	Events.speed_changed.connect(_speed_bar.show_multiplier)
	Events.sim_event.connect(_on_sim_event)
	Events.atb_updated.connect(_on_atb_updated)
	Events.state_changed.connect(_refresh_gold)
	_gear_button.pressed.connect(_gear_panel.open)
	_upgrades_button.pressed.connect(_recruit_panel.open)
	_ascend_button.pressed.connect(_ascension_panel.open)
	_settings_button.pressed.connect(_settings_panel.open)
	for child: Node in $TopBar/MenuBar.get_children():
		if child is Button:
			(child as Button).pressed.connect(Audio.play_sfx.bind(&"click"))
	_clear_field()
	Game.start()
	_refresh_gold()
	Events.run_reset.connect(_on_run_reset)
	if not Game.intro_seen:
		_intro_panel.open()
	var panel := Game.dev_arg("--open=")
	if not panel.is_empty() and has_node("Overlays/" + panel):
		(get_node("Overlays/" + panel) as OverlayPanel).open()


func _input(event: InputEvent) -> void:
	if _sound_hint.visible and (event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch):
		_sound_hint.visible = false


func _go_to_title() -> void:
	Game.leave_run()
	get_tree().change_scene_to_file(TITLE_SCENE)


func _on_run_reset() -> void:
	_log.clear_lines()
	_refresh_gold()
	_intro_panel.open()


func party_slots() -> Array[UnitSlotView]:
	return _party_slots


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
			_stage = value
			_stage_label.text = "STAGE %d" % value
			_boss_label.visible = boss
			_log.push_line("Stage %d%s begins." % [value, " boss fight" if boss else ""])
		BattleEvent.SPAWN:
			_spawn(ev, src, dst, value)
			if int(ev[BattleEvent.KEY_TICK]) > 0:
				_log.push_line("%s joins the fight." % _name(src))
		BattleEvent.HIT:
			var target: UnitSlotView = _slots_by_id.get(dst)
			if target != null:
				target.apply_damage(value)
				target.sprite.flash(_flash_seconds, _shake_px if Settings.get_bool(Settings.SCREEN_SHAKE) else 0.0)
				if Settings.get_bool(Settings.DAMAGE_NUMBERS):
					_float_text(target, str(value), Palette.MAGENTA)
			_log.push_line("%s hits %s for %d." % [_name(src), _name(dst), value])
		BattleEvent.SKILL:
			var user: UnitSlotView = _slots_by_id.get(src)
			var skill := Data.catalog.find_skill(ev.get(BattleEvent.KEY_DEF, &""))
			var skill_name := skill.display_name if skill != null else "a skill"
			if user != null:
				_float_text(user, skill_name.to_upper(), Palette.CYAN, CALLOUT_FONT_SIZE)
			_log.push_line("%s uses %s." % [_name(src), UiFormat.colored(skill_name, Palette.color(Palette.CYAN))])
		BattleEvent.HEAL:
			var target: UnitSlotView = _slots_by_id.get(dst)
			if target != null:
				target.apply_heal(value)
				_float_text(target, "+%d" % value, Palette.LIME)
			_log.push_line("%s mends %s for %d." % [_name(src), _name(dst), value])
		BattleEvent.SHIELD:
			var shielded: UnitSlotView = _slots_by_id.get(dst)
			if shielded != null:
				shielded.add_shield(value)
				_float_text(shielded, "+%d SHIELD" % value, Palette.TEXT, CALLOUT_FONT_SIZE)
			_log.push_line("%s raises a shield of %d." % [_name(dst), value])
		BattleEvent.ABSORB:
			var guard: UnitSlotView = _slots_by_id.get(dst)
			if guard != null:
				guard.absorb(value)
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
			_log.push_line("%s is down." % _name(dst))
		BattleEvent.VICTORY:
			_log.push_line("Victory. Stage %d cleared." % value)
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
			if enemy != null and Settings.get_bool(Settings.DAMAGE_NUMBERS):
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
		BattleEvent.SELL:
			_log.push_line("Sold %d junk piece%s for %s gold." % [src, "" if src == 1 else "s", UiFormat.colored(UiFormat.int_text(value), Palette.color(Palette.AMBER))])
		BattleEvent.RECRUIT:
			var def := Data.catalog.find_unit(ev[BattleEvent.KEY_DEF])
			_log.push_line("%s joins the roster." % (def.display_name if def != null else "A recruit"))
		BattleEvent.EQUIP:
			var unit := Game.state.roster[src] if src < Game.state.roster.size() else null
			if unit != null:
				_log.push_line("%s equips an upgrade." % Data.catalog.find_unit(unit.def_id).display_name)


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
	var slot := slots[slot_index]
	slot.occupy(id, name_text, tag, enemy, boss, max_hp, art)
	slot.tooltip_text = _slot_tooltip(def_id, enemy, boss, slot_index)
	_slots_by_id[id] = slot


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


func _on_level_up(party_slot: int, level: int) -> void:
	if party_slot < 0 or party_slot >= _party_slots.size():
		_log.push_line("A reserve unit reaches level %d." % level)
		return
	var slot := _party_slots[party_slot]
	_float_text(slot, "LEVEL %d" % level, Palette.CYAN)
	_log.push_line("%s reaches level %d." % [slot.display_name, level])


func _float_text(slot: UnitSlotView, text: String, token: StringName, font_size: int = 0) -> void:
	_numbers.spawn(text, slot.number_anchor() - _numbers.global_position, token, font_size)


func _name(id: int) -> String:
	var slot: UnitSlotView = _slots_by_id.get(id)
	return slot.display_name if slot != null else "?"


func _clear_field() -> void:
	_slots_by_id.clear()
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
