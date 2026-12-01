extends Control
## Battle scene. Reads sim events from Events and sends commands to Game.
## Never computes damage, gold, drops, or XP: every number shown arrives in an event.

const MS_PER_SECOND: float = 1000.0
const TITLE_SCENE: String = "res://src/scenes/title.tscn"
const BOSS_TAG: String = "BOSS"
const DODGE_TEXT: String = "DODGE"
const MASTERY_LINE: String = "%s reaches mastery %d."
## The far side of a rift: one of three skies, by the rift's number (tools/comfy/gen_extras.py).
const RIFT_PLATES: Array[Texture2D] = [preload("res://assets/bg/extra/rift_ember.webp"), preload("res://assets/bg/extra/rift_void.webp"),
	preload("res://assets/bg/extra/rift_abyss.webp")]
const LORE_LINE: String = "[b]New lore: %s.[/b] Read it in RECORDS (%s)."
const EXPEDITION_BACK_LINE: String = "[b]%s is back from the %s.[/b] Claim it in EXPEDITIONS (%s)."
const MASTERY_SKILL_LINE: String = "%s reaches mastery %d and learns %s."
const MASTERY_AWAKEN_LINE: String = "%s awakens: %s."
const MASTERY_SFX: StringName = &"mastery"
const AWAKEN_SFX: StringName = &"awaken"
const CALLOUT_FONT_SIZE: int = 26
const DODGE_FONT_SIZE: int = 28
## The top bar's nav buttons drop their words when the menu would come closer than this to the
## gold readout (narrow windows).
const MENU_GAP_PX: float = 24.0
const MENU_ICON_PX: int = 26 ## Desktop top-bar icons (the art is 32): nine buttons fit a 1920 bar with their words.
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
## Mobile layout (ARCHITECTURE.md section 12; Layout says when). A phone held upright: a status
## strip on top, the action dock at the bottom under a one-line log ticker, enemies above the
## party. A phone on its side: one top bar (status, actions, pause), the ticker at the bottom,
## and the desktop formation scaled to fit.
const PAUSE_ICON: Texture2D = preload("res://assets/ui/icons/pause.svg")
const STRIP_HEIGHT: float = 72.0
const TICKER_HEIGHT: float = 44.0
const TICKER_OPEN_HEIGHT: float = 150.0
const DOCK_PAD: float = 6.0
const FIELD_GAP: float = 4.0
const MOBILE_STAGE_SIZE: int = 26
const STAGE_WIDTH: float = 190.0
const GOLD_WIDTH: float = 230.0
const COIN_PX: float = 28.0
const FIELD_SIZE: Vector2 = Vector2(1920, 1080)
const FIELD_SCALE_MAX: float = 1.25
## The desktop formation's box in the field (every slot, and a boss's art), fitted to a phone on
## its side.
const FORMATION_RECT: Rect2 = Rect2(230, 100, 1540, 836)
## Floating numbers follow the field's scale by this much (they stay large enough to read).
const NUMBER_SCALE_BOOST: float = 1.45
const NUMBER_SCALE_MIN: float = 0.62
const STRIP_ICON_PX: int = 40
## The upright formation, in a box this size centered in the field: enemies above (back row,
## then the front three with the middle one forward), the party below (front pair, back pair).
const PORTRAIT_BOX: Vector2 = Vector2(700, 1144)
const PORTRAIT_PARTY: Array[Vector2] = [Vector2(95, 590), Vector2(35, 860), Vector2(365, 590), Vector2(425, 860)]
## With the Fifth Seat filled: three in the right column on the wide field, three in the lower row upright.
const FIVE_HOME: Array[Vector2] = [Vector2(560, 130), Vector2(240, 257), Vector2(560, 385), Vector2(240, 513), Vector2(560, 640)]
const PORTRAIT_FIVE: Array[Vector2] = [Vector2(95, 590), Vector2(-45, 860), Vector2(365, 590), Vector2(445, 860), Vector2(200, 860)]
const FREE_HAND_LINE: String = "Free Hand: %s acts again."
const TRANSCEND_LINE: String = "[b]Transcendence %d.[/b] Ascensions, shards and perks are given back to the rift. +%s Star Fragments: spend them in the Constellation (%s)."
const TRANSCEND_SOLD_LINE: String = "Transcending sold %d piece%s of gear for %s gold; relics stay."
const PORTRAIT_ENEMIES: Array[Vector2] = [Vector2(200, 300), Vector2(50, 0), Vector2(350, 0), Vector2(0, 250), Vector2(400, 250)]
const PORTRAIT_BOSS: Vector2 = Vector2(200, 300)
const SOUND_HINT_TEXT: String = "CLICK ANYWHERE TO TURN ON SOUND"
const MOBILE_SOUND_HINT_TEXT: String = "TAP ANYWHERE FOR SOUND"
const PAUSE_TIP: String = "Pause: resume, records, settings, save and exit."
const GOLD_TIP: String = "Gold: %s"
## Floating numbers for critical hits and Bleed (section 6, "Triggers").
const CRIT_NUMBER: String = "%s!"
const BLEED_NUMBER: String = "%s bleed"
## A hit held to a boss's hit cap says so, in words.
const CAPPED_NUMBER: String = "%s CAPPED"
const RIFT_TEAR_RECT: Rect2 = Rect2(905.0, 70.0, 110.0, 300.0) ## Field coordinates: over the gap between the two sides.
const RIFT_OPEN_LINE: String = "[b]RIFT INCURSION: %s.[/b] %s of play to enter it: open MODES (%s)."
const RIFT_CLOSED_LINE: String = "The rift closed."
const RIFT_OPEN_ALERT: String = "RIFT OPEN  %s  %s   ENTER"
const RIFT_INSIDE_ALERT: String = "IN THE RIFT  wave %d of %d   MODES"
const RIFT_ALERT_TIP: String = "Opens MODES, where a rift is entered and left."
const RIFT_STAGE_TEXT: String = "RIFT %d/%d"
const RIFT_BOSS_TEXT: String = "RIFT BOSS"
const RIFT_END_LINES: Dictionary[int, String] = {
	RiftRun.Result.CLEARED: "[b]Rift cleared.[/b] %s Void Cores earned.",
	RiftRun.Result.WIPED: "The rift threw the squad out. %s Void Cores kept.",
	RiftRun.Result.LEFT: "The squad left the rift. %s Void Cores kept.",
}
const SEASON_ALERT: String = "SEASON RUN  %s left   MODES"
const GAUNTLET_STAGE_TEXT: String = "GAUNTLET %d/%d"
const GAUNTLET_WAVE_LINE: String = "Gauntlet wave %d of %d: %s."
const GAUNTLET_INSIDE_ALERT: String = "IN THE GAUNTLET  wave %d of %d   MODES"
const GAUNTLET_PAUSED_ALERT: String = "GAUNTLET PAUSED at wave %d   RESUME"
const GAUNTLET_END_LINES: Dictionary[int, String] = {
	GauntletRun.Result.CLEARED: "[b]The Gauntlet is cleared: wave %d.[/b] %s Void Cores earned.",
	GauntletRun.Result.WIPED: "The Gauntlet ends at wave %d. %s Void Cores earned.",
	GauntletRun.Result.ABANDONED: "The Gauntlet run is given up at wave %d. %s Void Cores earned.",
}
const MANUAL_TIP: String = "Manual command (%s): choose each unit's action yourself. %s"
const COMMAND_MENU_WIDTH: float = 250.0
const COMMAND_MENU_AT: Vector2 = Vector2(866.0, 300.0) ## Field coordinates: the gap between the two sides.
const COMMAND_MENU_GAP: float = 8.0
const COMMAND_ROWS_SIDE: float = 150.0 ## A phone on its side: the one row's height.
const COMMAND_ROWS: float = 216.0 ## Upright phones: the height the command window keeps, so the field never jumps.
const ACTIVE_DOT_GAP: float = 8.0 ## Between the active-play dot and the stage it sits beside.
const CHIP_GAP: float = 16.0 ## Between the stage text and the BOSS/REGROUP chip after it (desktop).
const BLEED_CALLOUT: String = "BLEED x%d"
## Loot notices: a dropped piece against what its best user wears (drop_versus).
const DROP_UPGRADE: String = "Upgrade for %s: %s."
const DROP_UPGRADE_PLAIN: String = "Upgrade for %s."
const DROP_NO_UPGRADE: String = "No upgrade for %s: %s."
const DROP_SAME: String = "Same stats as %s wears."
## Long-press tips for the dock on the mobile layout (no keys to name there).
const MOBILE_TIPS: Dictionary[StringName, String] = {
	Bindings.GEAR: "Gear: see what each unit wears, equip pieces from the bag, sell junk.",
	Bindings.UPGRADES: "Upgrades: buy permanent boosts, hire units, pick who fights.",
	Bindings.ASCENSION: "Ascend: start over from stage 1 with a permanent bonus, and spend Rift Shards.",
}
const MOBILE_SPEED_TIP: String = "Speed: tap to step through the speeds."
## The guide (objective and Next strip): on desktop it sits bottom right, level with the log's
## bottom edge, no wider than GUIDE_WIDTH and never over the log, its two Next lines stacked
## (the unlock line keeps its meter from GUIDE_METER_FROM wide). On a phone held upright it takes its own height (at least
## GUIDE_ROWS_MIN) under the status strip; on its side it lies over the field's free top-left corner.
const GUIDE_WIDTH: float = 600.0
const GUIDE_METER_FROM: float = 480.0
const GUIDE_EDGE: float = 24.0
const GUIDE_GAP: float = 16.0
const GUIDE_ROWS_MIN: float = 84.0
const GUIDE_SIDEWAYS_WIDTH: float = 330.0
const BLITZ_LOCK_TEXT: String = "Blitz unlocks at Ascension %d."
const AUTO_BLITZ_LOCK_TEXT: String = "Auto blitz unlocks at Ascension %d."

@onready var _party_root: Control = $Field/Party
@onready var _enemy_root: Control = $Field/Enemies
@onready var _stage_label: Label = $TopBar/StageLabel
var _active_dot: ActiveDot
var _placing_menu: bool = false
var _guide_stowed: bool = false ## The command window has the guide's rows (upright, manual on).
var _manual_laid_out: bool = false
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
@onready var _modes_button: Button = $TopBar/MenuBar/ModesButton
@onready var _modes_panel: OverlayPanel = $Overlays/Modes
var _rift_tear: RiftTear
var _rift_was_open: bool = false
var _rift_entered: bool = false
@onready var _backup_panel: OverlayPanel = $Overlays/Backup
@onready var _controls_panel: OverlayPanel = $Overlays/Controls
@onready var _intro_panel: OverlayPanel = $Overlays/Intro
@onready var _top_bar: Control = $TopBar
@onready var _sound_hint: Label = $SoundHint
@onready var _field: Control = $Field
@onready var _menu_bar: Control = $TopBar/MenuBar
@onready var _blitz_button: Button = $TopBar/MenuBar/BlitzButton
@onready var _auto_button: Button = $TopBar/MenuBar/AutoBlitzButton
@onready var _manual_button: Button = $TopBar/MenuBar/ManualButton
var _command_menu: CommandMenu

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
var _presence: SuperPresence
var _super_ids: Dictionary[int, bool] = {}
var _boss_victory_pending: bool = false
var _mythic_victory: MythicVictory
var _mythic_relic_uid: int = BattleEvent.NONE ## The relic this battle's mythic dropped, if any.
var _mythic_shards: int = 0 ## Rift Shards this battle's mythic paid.
var _info_tween: Tween
## The blow last shown (attacker, target, kind): a hit that follows a shield's soak of the
## same blow is one strike, with one step from the attacker.
var _last_strike: Array = [BattleEvent.NONE, BattleEvent.NONE, &""]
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
## Mobile layout pieces, and each moved control's desktop place (anchors and offsets).
var _pause_button: Button
var _pause_panel: PauseView
var _arcade_button: Button
var _dock_glass: GlassPanel
var _desktop_place: Dictionary[Control, PackedFloat32Array] = {}
var _party_home: Array[Vector2] = []
var _five_placed: bool = false ## Whether the slots stand in the five-unit formation.
var _transcended: bool = false ## A transcendence was just reported: the sale that follows is its own.
var _enemy_home: Array[Vector2] = []
var _boss_slot: UnitSlotView
var _log_open: bool = false
var _bar_bottom: float = 0.0
## Buttons the mobile layout moves into the pause menu (their hotkeys still work).
var _stowed: Array[Button] = []
var _nav_icons: Dictionary[Button, Texture2D] = {}
var _guide: GuideStrip


func _ready() -> void:
	var b := Data.balance
	_atb_max = b.atb_max
	_flash_seconds = b.hit_flash_ms / MS_PER_SECOND
	_shake_px = b.hit_shake_px
	_party_slots = _collect_slots(_party_root)
	_enemy_slots = _collect_slots(_enemy_root)
	_log.max_lines = b.log_lines
	# A loot notice's comparison carries a hint with every stat (drop_versus): let hover reach it.
	_log.mouse_filter = Control.MOUSE_FILTER_PASS
	Events.achievement_unlocked.connect(_on_achievement)
	_active_dot = ActiveDot.new()
	_active_dot.name = "ActiveDot"
	_stage_label.add_child(_active_dot)
	_stage_label.item_rect_changed.connect(_place_active_dot)
	_place_active_dot.call_deferred()
	if not Game.rebalance_note().is_empty():
		_log.push_line(Game.rebalance_note())
		Game.rebalance_note_shown()
	var clock_note := Game.take_clock_note()
	if not clock_note.is_empty():
		_log.push_line(clock_note)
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
	_presence = SuperPresence.new()
	_presence.name = "SuperPresence"
	_numbers.add_sibling(_presence)
	move_child(_presence, _sparks.get_index())
	_defeat_fx = BossDefeatFx.new()
	_defeat_fx.name = "BossDefeatFx"
	_numbers.add_sibling(_defeat_fx)
	move_child(_defeat_fx, _numbers.get_index())
	_defeat_fx.jolted.connect(shake_field)
	_defeat_fx.cue.connect(Audio.play_sfx)
	_defeat_fx.finished.connect(_on_boss_defeat_finished)
	for slot: UnitSlotView in _enemy_slots:
		_slot_home[slot] = slot.position
		_enemy_home.append(slot.position)
	for slot: UnitSlotView in _party_slots:
		_party_home.append(slot.position)
	_boss_card = BossCard.new()
	_boss_card.name = "BossCard"
	$Overlays.add_sibling(_boss_card)
	move_child(_boss_card, $Overlays.get_index())
	_boss_card.setup(b.boss_card_ms / MS_PER_SECOND)
	_mythic_victory = MythicVictory.new()
	_mythic_victory.name = "MythicVictory"
	$Overlays.add_sibling(_mythic_victory)
	move_child(_mythic_victory, $Overlays.get_index())
	_mythic_victory.cue.connect(Audio.play_sfx)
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
	_modes_button.pressed.connect(_modes_panel.open)
	_speed_bar.speed_selected.connect(Game.set_speed)
	_speed_bar.locked_pressed.connect(_say_locked)
	Events.speed_changed.connect(_speed_bar.show_multiplier)
	Events.state_changed.connect(_refresh_speed_locks)
	Events.show_event.connect(_on_sim_event)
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
	Events.run_swapped.connect(_on_run_swapped)
	if not Game.intro_seen:
		_intro_panel.open()
	var panel := Game.dev_arg("--open=")
	if not panel.is_empty() and has_node("Overlays/" + panel):
		(get_node("Overlays/" + panel) as OverlayPanel).open()
	_setup_blitz()
	_setup_guide()
	_setup_rifts()
	_top_bar.resized.connect(_fit_top_bar)
	_measure_top_bar()
	_setup_mobile()


## Battle hotkeys (Bindings) act here, before menu navigation sees the input. An input that
## also moves focus, confirms, or backs out in menus (d-pad, Esc) is a hotkey only while no
## panel is open; inside a panel it keeps its menu job. Triggers and sticks count once per push.
func _input(event: InputEvent) -> void:
	if _sound_hint.visible and (event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch):
		_sound_hint.visible = false
		_log.visible = true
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
	if not Bindings.is_menu_input(event) or UiNav.top_scope() == _menu_bar:
		return true
	# The command window is part of the battle; while it aims at a target, Back and the arrows are its own.
	return UiNav.top_scope() == _command_menu and _command_menu.mode != CommandMenu.Mode.TARGET


func _on_hotkey(action: StringName, event: InputEvent) -> void:
	if action == Bindings.SPEED_UP or action == Bindings.SPEED_DOWN:
		# A faster speed that is still locked says when it unlocks.
		if not Game.step_speed(1 if action == Bindings.SPEED_UP else -1) and action == Bindings.SPEED_UP:
			_say_locked(Game.next_speed_lock_text())
		return
	if action == Bindings.BLITZ or action == Bindings.AUTO_BLITZ:
		_press_blitz(action == Bindings.AUTO_BLITZ)
		return
	if action == Bindings.MANUAL:
		_on_manual_pressed()
		return
	if action == Bindings.CONSTELLATION:
		_open_constellation(event)
		return
	if action == Bindings.EXPEDITIONS:
		_open_owned(event, _recruit_panel, "expeditions_panel")
		return
	if action == Bindings.FORGE:
		_open_owned(event, _gear_panel, "forge_panel")
		return
	# A gamepad player gets key focus in the panel, as if they had pressed through the top bar.
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		UiNav.use_keys()
	_press_hotkey(_hotkeys[action])


## The Constellation's key. The Ascension chamber owns that panel, so it opens through it:
## from the battle screen or from the chamber; pressed again, it closes.
func _open_constellation(event: InputEvent) -> void:
	var chamber: OverlayPanel = _ascension_panel
	var panel: OverlayPanel = chamber.call("constellation_panel")
	var top := UiNav.top_scope()
	if top == panel:
		panel.close()
		return
	if top != _menu_bar and top != _command_menu and top != chamber:
		return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		UiNav.use_keys()
	panel.open()


## Whether the Constellation screen is up (its ambient track plays then).
func _stars_open() -> bool:
	return Audio.mode_family() == Audio.CONSTELLATION_FAMILY


## The key of a panel another screen owns (Expeditions under Upgrades, the Forge under Gear): it
## opens from the battle screen or from its owner; pressed again, it closes.
func _open_owned(event: InputEvent, owner_panel: OverlayPanel, getter: String) -> void:
	var panel: OverlayPanel = owner_panel.call(getter)
	var top := UiNav.top_scope()
	if top == panel:
		panel.close()
		return
	if top != _menu_bar and top != _command_menu and top != owner_panel:
		return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		UiNav.use_keys()
	panel.open()


func _setup_hotkeys() -> void:
	var entries: Array[Array] = [[Bindings.GEAR, _gear_button, _gear_panel],
		[Bindings.UPGRADES, _upgrades_button, _recruit_panel],
		[Bindings.ASCENSION, _ascend_button, _ascension_panel],
		[Bindings.RECORDS, _records_button, _records_panel],
		[Bindings.MODES, _modes_button, _modes_panel],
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
		if Layout.mobile and MOBILE_TIPS.has(action):
			_hotkeys[action].tooltip_text = MOBILE_TIPS[action]
	_speed_bar.set_hint(MOBILE_SPEED_TIP if Layout.mobile else "Speed (%s faster, %s slower)" % [
		Bindings.label(Bindings.SPEED_UP), Bindings.label(Bindings.SPEED_DOWN)])
	_refresh_speed_locks()
	_refresh_blitz()


## Speeds the run has not unlocked stay in the bar, greyed, each naming its unlock.
func _refresh_speed_locks() -> void:
	if Game.state == null:
		return
	var reasons := PackedStringArray()
	for index: int in Data.balance.speed_options.size():
		reasons.append(Game.speed_lock_text(index))
	_speed_bar.set_locks(reasons)


## The log says when a locked control unlocks ("2x unlocks at Ascension 1.").
func _say_locked(text: String) -> void:
	if not text.is_empty():
		_log.push_line(text)


## Opens the button's panel as a click would. Pressed again, the hotkey closes that panel; from
## another top-bar panel it switches. Other panels (welcome, backup, offline summary) ignore it.
func _press_hotkey(button: Button) -> void:
	var panel: OverlayPanel = _panel_for[button]
	var top := UiNav.top_scope()
	if top == panel:
		panel.close()
		return
	if top != _menu_bar and top != _command_menu:
		var open_panel := top as OverlayPanel
		if open_panel == null or not _panel_for.values().has(open_panel):
			return
		open_panel.close()
	if button.disabled or (not button.is_visible_in_tree() and not _stowed.has(button)):
		return
	# In key mode, closing the panel hands focus back to this button.
	if UiNav.keyboard:
		button.grab_focus()
	button.pressed.emit()


func _go_to_title() -> void:
	Game.leave_run()
	get_tree().change_scene_to_file(TITLE_SCENE)


## A season run came on screen, or the main run came back: a clean log and the right purse,
## but no welcome (that is for a new game).
func _on_run_swapped() -> void:
	_log.clear_lines()
	_refresh_gold()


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
			if _five_placed != (Game.state.party.size() > Data.balance.party_size and not Game.in_season):
				_place_slots(Layout.upright()) # The Fifth Seat was filled or emptied: the squad stands differently.
			_boss_intro_pending = boss
			if not boss:
				_boss_card.dismiss()
			_mythic_victory.dismiss()
			_mythic_relic_uid = BattleEvent.NONE
			_mythic_shards = 0
			_stage = value
			_stage_label.text = "STAGE %d" % value
			_place_active_dot()
			_boss_label.visible = boss
			var regroup := _show_regroup(ev)
			_place_chips()
			_log.push_line("Stage %d%s begins%s." % [value, " boss fight" if boss else "", " (%s)" % regroup.to_lower() if regroup != "" else ""])
		BattleEvent.SPAWN:
			_spawn(ev, src, dst, value)
			if _boss_intro_pending and BattleEvent.has_flag(ev, BattleEvent.FLAG_BOSS):
				_boss_intro_pending = false
				_boss_def = Data.catalog.find_enemy(ev.get(BattleEvent.KEY_DEF, &""))
				var super_boss := _boss_def != null and _boss_def.is_super
				if _boss_def != null:
					_boss_card.show_boss(_boss_def, _stage)
				if super_boss:
					_presence.set_active(true)
					Audio.play_sfx(&"boss_rumble")
					Layout.haptic(Layout.HAPTIC_STRONG)
				Game.hold(boss_entrance_seconds(super_boss))
			if int(ev[BattleEvent.KEY_TICK]) > 0:
				_log.push_line("%s joins the fight." % _name(src))
		BattleEvent.HIT:
			var target: UnitSlotView = _slots_by_id.get(dst)
			var crit := BattleEvent.has_flag(ev, BattleEvent.FLAG_CRIT)
			var chain := BattleEvent.has_flag(ev, BattleEvent.FLAG_CHAIN)
			var bleed := BattleEvent.has_flag(ev, BattleEvent.FLAG_BLEED)
			# A chain's jump and Bleed are not swings: the attacker does not step for them.
			if not chain and not bleed and _last_strike != [src, dst, BattleEvent.ABSORB]:
				_strike_step(src, dst)
			_last_strike = [src, dst, kind]
			if target != null:
				target.apply_damage(value)
				if not bleed:
					target.sprite.flash(_flash_seconds, 0.0 if Settings.get_bool(Settings.REDUCE_MOTION) else _shake_px)
					_sparks.spawn(_spark_by_id.get(src, HitSparkPool.Kind.SHOT), target.spark_anchor() - _sparks.global_position, _enemy_ids.has(src), _fx_size(target))
				if _boss_ids.has(src) and not bleed:
					shake_field()
				if _super_ids.has(src) and not bleed:
					_presence.impact()
				if Settings.get_bool(Settings.DAMAGE_NUMBERS):
					# In words and size, never colour alone: a critical hit is larger and ends in "!",
					# Bleed is smaller and says so.
					if bleed:
						_float_text(target, BLEED_NUMBER % UiFormat.short_text(value), Palette.MAGENTA, DODGE_FONT_SIZE)
					elif BattleEvent.has_flag(ev, BattleEvent.FLAG_CAPPED):
						_float_text(target, CAPPED_NUMBER % UiFormat.short_text(value), Palette.AMBER, CALLOUT_FONT_SIZE)
					else:
						_float_text(target, (CRIT_NUMBER if crit else "%s") % UiFormat.short_text(value), Palette.MAGENTA,
							CALLOUT_FONT_SIZE if crit or _super_ids.has(src) else 0)
			if crit:
				_log.push_line("%s lands a critical hit on %s for %s." % [_name(src), _name(dst), UiFormat.short_text(value)])
			elif chain:
				_log.push_line("%s's hit chains to %s for %s." % [_name(src), _name(dst), UiFormat.short_text(value)])
			elif not bleed: # Bleed ticks every second: its numbers show it, the log stays readable.
				_log.push_line("%s hits %s for %s." % [_name(src), _name(dst), UiFormat.short_text(value)])
		BattleEvent.BLEED:
			var bleeder: UnitSlotView = _slots_by_id.get(dst)
			if bleeder != null:
				var before := bleeder.bleed
				bleeder.set_bleed(value)
				if value > before and Settings.get_bool(Settings.DAMAGE_NUMBERS):
					_float_text(bleeder, BLEED_CALLOUT % value, Palette.TEXT_2, DODGE_FONT_SIZE)
				if before == 0 and value > 0:
					_log.push_line("%s is bleeding." % _name(dst))
				elif value == 0 and before > 0:
					_log.push_line("%s stops bleeding." % _name(dst))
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
				_float_text(target, "+" + UiFormat.short_text(value), Palette.LIME)
				_skill_effect(SkillFxPool.Kind.HEAL, target)
			_log.push_line("%s mends %s for %s." % [_name(src), _name(dst), UiFormat.short_text(value)])
		BattleEvent.SHIELD:
			var shielded: UnitSlotView = _slots_by_id.get(dst)
			if shielded != null:
				shielded.add_shield(value)
				_float_text(shielded, "+%s SHIELD" % UiFormat.short_text(value), Palette.TEXT, CALLOUT_FONT_SIZE)
				_skill_effect(SkillFxPool.Kind.SHIELD, shielded)
			_log.push_line("%s raises a shield of %s." % [_name(dst), UiFormat.short_text(value)])
		BattleEvent.ABSORB:
			var guard: UnitSlotView = _slots_by_id.get(dst)
			_strike_step(src, dst)
			_last_strike = [src, dst, kind]
			if guard != null:
				guard.absorb(value)
				_sparks.spawn(HitSparkPool.Kind.GUARD, guard.spark_anchor() - _sparks.global_position, _enemy_ids.has(src), _fx_size(guard))
				if Settings.get_bool(Settings.DAMAGE_NUMBERS):
					_float_text(guard, UiFormat.short_text(value), Palette.TEXT_2, DODGE_FONT_SIZE)
		BattleEvent.ITEM:
			var used := Data.catalog.find_consumable(StringName(ev.get(BattleEvent.KEY_DEF, &"")))
			if used != null:
				_log.push_line(("%s uses %s on %s." % [_name(src), used.display_name, _name(dst)]) if dst != BattleEvent.NONE else ("%s uses %s." % [_name(src), used.display_name]))
		BattleEvent.REVIVE:
			var risen: UnitSlotView = _slots_by_id.get(dst)
			if risen != null:
				risen.revive(value)
			_log.push_line("%s is back in the fight." % _name(dst))
		BattleEvent.CARRIED:
			var hurt: UnitSlotView = _slots_by_id.get(dst)
			if hurt != null:
				hurt.set_hp(value)
		BattleEvent.GAUNTLET_WAVE:
			_stage_label.text = GAUNTLET_STAGE_TEXT % [value, dst]
			_place_active_dot()
			_place_chips()
			var wave_boss := Data.catalog.find_enemy(StringName(ev.get(BattleEvent.KEY_DEF, &"")))
			_log.push_line(GAUNTLET_WAVE_LINE % [value, dst, wave_boss.display_name if wave_boss != null else ""])
			_refresh_rift()
		BattleEvent.GAUNTLET_END:
			_log.push_line(String(GAUNTLET_END_LINES.get(src, "")) % [dst, UiFormat.short_text(value)])
		BattleEvent.RIFT_WAVE:
			_stage_label.text = RIFT_BOSS_TEXT if BattleEvent.has_flag(ev, BattleEvent.FLAG_BOSS) else RIFT_STAGE_TEXT % [value, dst]
			_place_active_dot()
			_place_chips()
			_refresh_rift()
		BattleEvent.RIFT_END:
			_log.push_line(String(RIFT_END_LINES.get(src, "")) % UiFormat.short_text(value))
		BattleEvent.ENRAGE:
			_log.push_line("%s enrages!" % _name(src))
		BattleEvent.FLED:
			_log.push_line("The squad falls back a stage.")
		BattleEvent.DODGE:
			var target: UnitSlotView = _slots_by_id.get(dst)
			_strike_step(src, dst)
			_last_strike = [src, dst, kind]
			if target != null and Settings.get_bool(Settings.DAMAGE_NUMBERS):
				_float_text(target, DODGE_TEXT, Palette.TEXT_2, DODGE_FONT_SIZE)
			_log.push_line("%s dodges %s." % [_name(dst), _name(src)])
		BattleEvent.KO:
			var target: UnitSlotView = _slots_by_id.get(dst)
			if target != null:
				target.knock_out()
				if _boss_ids.has(dst):
					_begin_boss_defeat(target)
					Layout.haptic(Layout.HAPTIC_STRONG)
				else:
					_sparks.spawn(HitSparkPool.Kind.KO, target.spark_anchor() - _sparks.global_position, _enemy_ids.has(dst), _fx_size(target))
			_log.push_line("%s is down." % _name(dst))
		BattleEvent.VICTORY:
			_log.push_line("Victory." if (Game.rift != null or Game.gauntlet != null) else "Victory. Stage %d cleared." % value) # A mode's waves are not stages.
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
					_float_text(enemy, "+" + UiFormat.short_text(value), Palette.AMBER)
		BattleEvent.DROP:
			_on_drop(ev, value)
		BattleEvent.MYTHIC_SHARDS:
			_mythic_shards = value
			_log.push_line("[b]A mythic falls.[/b] +%d Rift Shards." % value)
		BattleEvent.DISCARD:
			_log.push_line("Bag full: discarded %s." % GearText.log_name(ev[BattleEvent.KEY_DEF], value, _stage, Data.catalog))
		BattleEvent.UNLOCK:
			var env: StringName = ev[BattleEvent.KEY_DEF]
			for def: EnvironmentDef in Data.catalog.environments:
				if def.id == env:
					_log.push_line("New environment unlocked: %s." % UiFormat.colored(def.display_name, Palette.color(Palette.CYAN)))
		BattleEvent.ASCEND:
			Layout.haptic(Layout.HAPTIC_STRONG)
			_log.push_line("[b]Ascension %d.[/b] The rift folds the road back to stage %d. +%s Rift Shards." % [value, Game.state.stage.stage, UiFormat.short_text(src)])
			for index: int in range(1, Data.balance.speed_options.size()):
				if SpeedRules.unlock_at(index, Data.balance) == value:
					_log.push_line("%s unlocked: pick it on the speed bar (%s)." % [UiFormat.colored("%dx speed" % Data.balance.speed_options[index], Palette.color(Palette.CYAN)), Bindings.label(Bindings.SPEED_UP)])
			if value == Data.balance.blitz_unlock_ascensions:
				_log.push_line("%s unlocked: rush every stage to the next boss (%s)." % [UiFormat.colored("Blitz", Palette.color(Palette.CYAN)), Bindings.label(Bindings.BLITZ)])
			if value == Data.balance.blitz_auto_ascensions:
				_log.push_line("%s unlocked: AUTO starts every rush by itself, boss to boss (%s)." % [UiFormat.colored("Auto blitz", Palette.color(Palette.CYAN)), Bindings.label(Bindings.AUTO_BLITZ)])
			if value == Data.balance.auto_sell_ascensions:
				_log.push_line("%s unlocked: turn it on in Gear to sell junk and spare artifacts as they drop." % UiFormat.colored("Auto-sell", Palette.color(Palette.CYAN)))
			if value == Data.balance.keep_artifacts_ascensions:
				_log.push_line("%s unlocked: from now on, ascending keeps worn artifacts and sells the bag's artifacts and junk." % UiFormat.colored("Artifact keeping", Palette.color(Palette.CYAN)))
		BattleEvent.TRANSCEND:
			Layout.haptic(Layout.HAPTIC_STRONG)
			_transcended = true
			_log.push_line(TRANSCEND_LINE % [value, UiFormat.short_text(src), Bindings.label(Bindings.CONSTELLATION)])
		BattleEvent.READY:
			if BattleEvent.has_flag(ev, BattleEvent.FLAG_FREE):
				_log.push_line(FREE_HAND_LINE % _name(src))
		BattleEvent.SELL:
			var gold := UiFormat.colored(UiFormat.short_text(value), Palette.color(Palette.AMBER))
			if BattleEvent.has_flag(ev, BattleEvent.FLAG_ASCEND) and _transcended:
				_transcended = false
				_log.push_line(TRANSCEND_SOLD_LINE % [src, "" if src == 1 else "s", gold])
			elif BattleEvent.has_flag(ev, BattleEvent.FLAG_ASCEND):
				_log.push_line("Ascending sold %d bag piece%s for %s gold; worn artifacts stay on." % [src, "" if src == 1 else "s", gold])
			else:
				var what := ("artifact%s" if BattleEvent.has_flag(ev, BattleEvent.FLAG_ARTIFACT) else "junk piece%s") % ("" if src == 1 else "s")
				var verb := "Auto-sold" if BattleEvent.has_flag(ev, BattleEvent.FLAG_AUTO) else "Sold"
				_log.push_line("%s %d %s for %s gold." % [verb, src, what, gold])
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
	var super_boss := enemy and BattleEvent.has_flag(ev, BattleEvent.FLAG_SUPER)
	if super_boss:
		_super_ids[id] = true
	var slot := slots[slot_index]
	if boss and enemy:
		_boss_slot = slot
		slot.position = _boss_position()
	slot.sprite.is_super = super_boss
	slot.sprite.super_scale = UnitSprite.SUPER_UPRIGHT_SCALE if Layout.upright() else UnitSprite.SUPER_SCALE
	slot.occupy(id, name_text, tag, enemy, boss, max_hp, art)
	slot.sprite.set_awakened(not enemy and BattleEvent.has_flag(ev, BattleEvent.FLAG_AWAKENED))
	slot.tooltip_text = _slot_tooltip(def_id, enemy, boss, slot_index)
	_slots_by_id[id] = slot
	if enemy:
		_warp_in(slot, boss, int(ev[BattleEvent.KEY_TICK]) > 0)


## How long the fight waits for a boss's entrance (its warp-in and card): shorter under reduce
## motion, where the boss is simply there; a super boss's arrival takes super_entrance_ms.
func boss_entrance_seconds(super_boss: bool = false) -> float:
	var b := Data.balance
	if Settings.get_bool(Settings.REDUCE_MOTION):
		return b.boss_entrance_reduced_ms / MS_PER_SECOND
	return (b.super_entrance_ms if super_boss else b.boss_entrance_ms) / MS_PER_SECOND


## Enemies warp in: drawn up from the ground behind a magenta scanline band (bosses slowly); an
## enemy summoned mid-fight steps out of a rift portal. Reduce motion shows them at once.
func _warp_in(slot: UnitSlotView, boss: bool, summoned: bool) -> void:
	if summoned:
		_skill_effect(SkillFxPool.Kind.PORTAL, slot)
	if Settings.get_bool(Settings.REDUCE_MOTION):
		return
	var seconds := BOSS_WARP_S if boss else (SUMMON_WARP_S if summoned else ENEMY_WARP_S)
	slot.sprite.materialize(seconds, Palette.color(Palette.MAGENTA))


## The attacker steps toward its target as it strikes, so a turn shows who took it. Reduce
## motion keeps everyone still.
func _strike_step(attacker_id: int, target_id: int) -> void:
	if Settings.get_bool(Settings.REDUCE_MOTION):
		return
	var attacker: UnitSlotView = _slots_by_id.get(attacker_id)
	var target: UnitSlotView = _slots_by_id.get(target_id)
	if attacker == null or target == null or attacker == target:
		return
	var b := Data.balance
	attacker.sprite.lunge(target.spark_anchor() - attacker.spark_anchor(), b.lunge_px, b.lunge_ms / MS_PER_SECOND)


## Effect scale for a slot: its drawn art's height against a regular unit's.
func _fx_size(slot: UnitSlotView) -> float:
	return clampf(slot.sprite.art_rect().size.y / FX_REFERENCE_PX, FX_SIZE_MIN, FX_SIZE_MAX) * _field.scale.x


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
	return UnitText.unit_tooltip(unit_def, Game.state.roster[Game.state.party[slot_index]].level, Data.balance, MasteryRules.level(Game.state, def_id, Data.balance))


## An achievement earned in play: its title and what earned it, in the log.
func _on_achievement(id: StringName) -> void:
	var def := Data.catalog.find_achievement(id)
	if def == null:
		return
	Layout.haptic(Layout.HAPTIC_MEDIUM)
	_log.push_line("[b]Achievement: %s.[/b] %s" % [UiFormat.colored(def.title, Palette.color(Palette.CYAN)), def.description])


## A loot notice: the piece, how it compares with what its best user wears (the verdict by the
## auto-equip score and the one change that matters most; hovering it lists every stat,
## GearCompare), and for an artifact its effect in the same sentence the Gear screen uses.
func _on_drop(ev: Dictionary, tier: int) -> void:
	var item := _drop_item(ev)
	var name := GearText.log_item(item, Data.catalog) if item != null else GearText.log_name(ev[BattleEvent.KEY_DEF], tier, _stage, Data.catalog)
	if BattleEvent.has_flag(ev, BattleEvent.FLAG_MYTHIC):
		_mythic_relic_uid = ev[BattleEvent.KEY_SRC]
		var relic := MythicRules.find_relic(Data.catalog, ev[BattleEvent.KEY_DEF])
		Layout.haptic(Layout.HAPTIC_STRONG)
		_log.push_line("[b]Mythic relic: %s.[/b] It is yours forever, and it wields %s." % [
			UiFormat.colored(relic.display_name if relic != null else name, GearText.rarity_color(tier, Data.catalog)),
			relic.power.display_name if relic != null and relic.power != null else "a mythic power"])
		if _mythic_victory.is_showing():
			_mythic_victory.set_relic(_find_item(_mythic_relic_uid))
		return
	if BattleEvent.has_flag(ev, BattleEvent.FLAG_ARTIFACT) or BattleEvent.has_flag(ev, BattleEvent.FLAG_FIRST):
		Layout.haptic(Layout.HAPTIC_MEDIUM)
	if BattleEvent.has_flag(ev, BattleEvent.FLAG_FIRST):
		_log.push_line("[b]Something answers from the rift: an artifact.[/b]")
	var versus := drop_versus(ev, item)
	if BattleEvent.has_flag(ev, BattleEvent.FLAG_ARTIFACT):
		# In words too, so an artifact never rests on its red name alone.
		_log.push_line("Dropped %s, an artifact.%s" % [name, versus])
		var effect := GearText.effect_line(item, Data.catalog, Data.balance) if item != null else ""
		if not effect.is_empty():
			_log.push_line("%s." % effect)
	else:
		_log.push_line("Dropped %s.%s" % [name, versus])


## The dropped piece itself, when the event carries it (StageLoop does); null otherwise.
static func _drop_item(ev: Dictionary) -> GearItem:
	var data: Variant = ev.get(BattleEvent.KEY_ITEM)
	return GearItem.from_dict(data) if data is Dictionary else null


## " Upgrade for Kael: +12 POWER." for a drop event: the piece against what its best user wore
## when it dropped. The verdict follows the auto-equip score, in words; the words carry a hint
## with the whole stat-by-stat difference. "" when the event names no user.
func drop_versus(ev: Dictionary, item: GearItem) -> String:
	if item == null or Game.state == null or not ev.get(BattleEvent.KEY_VERSUS) is Dictionary:
		return ""
	var versus: Dictionary = ev[BattleEvent.KEY_VERSUS]
	var index := int(versus.get(BattleEvent.KEY_UNIT, -1))
	if index < 0 or index >= Game.state.roster.size():
		return ""
	var def := Data.catalog.find_unit(Game.state.roster[index].def_id)
	if def == null:
		return ""
	var worn_data: Variant = versus.get(BattleEvent.KEY_WORN)
	var worn: GearItem = GearItem.from_dict(worn_data) if worn_data is Dictionary else null
	var who := def.display_name.get_slice(" ", 0)
	var gain := GearMath.item_score(item, def.channel, Data.balance) - (GearMath.item_score(worn, def.channel, Data.balance) if worn != null else 0)
	var headline := GearCompare.headline(item, worn, Data.catalog, Data.balance)
	var words := DROP_SAME % who
	if gain > 0:
		words = DROP_UPGRADE % [who, headline] if not headline.is_empty() else DROP_UPGRADE_PLAIN % who
	elif not headline.is_empty():
		words = DROP_NO_UPGRADE % [who, headline]
	var block := GearCompare.block(item, worn, def.display_name, Data.catalog, Data.balance)
	var color := Palette.color(Palette.CYAN) if gain > 0 else Palette.color(Palette.TEXT_2)
	# A quoted hint keeps its line breaks and apostrophes; it cannot hold a quote or a bracket.
	return " [hint=\"%s\"]%s[/hint]" % [block.replace("\"", "'").replace("[", "(").replace("]", ")"), UiFormat.colored(words, color)]


## The readout's box is sized for the widest short number (_apply_layout), so a new total
## never moves the coin or the menu beside it; the full figure is in its tooltip.
func _refresh_gold() -> void:
	if Game.state != null:
		_gold_label.text = UiFormat.short_text(Game.state.gold)
		_gold_label.tooltip_text = GOLD_TIP % UiFormat.int_text(Game.state.gold)


func _on_level_up(party_slot: int, level: int) -> void:
	if party_slot < 0 or party_slot >= _party_slots.size():
		_log.push_line("A reserve unit reaches level %d." % level)
		return
	var slot := _party_slots[party_slot]
	_float_text(slot, "LEVEL %d" % level, Palette.CYAN)
	if slot.combatant_id != BattleEvent.NONE:
		_skill_effect(SkillFxPool.Kind.LEVEL_UP, slot)
	_log.push_line("%s reaches level %d." % [slot.display_name, level])


## Manual command: the MANUAL toggle (also M / LB, and the pause menu on phones) and the
## command window. The window is a sibling under every panel, like the callouts.
func _setup_manual() -> void:
	_command_menu = CommandMenu.new()
	_command_menu.name = "CommandMenu"
	_command_menu.visible = false
	_command_menu.slots = _slots_by_id
	_command_menu.name_of = _name
	$Overlays.add_sibling(_command_menu)
	move_child(_command_menu, $Overlays.get_index())
	_command_menu.narrated.connect(_log.push_line)
	_command_menu.resized.connect(_place_command_menu)
	# A wrapped line has no height until it has a width: place again once the window knows its own.
	_command_menu.minimum_size_changed.connect(_place_command_menu, CONNECT_DEFERRED)
	_manual_button.pressed.connect(_on_manual_pressed)
	for slot: UnitSlotView in _party_slots + _enemy_slots:
		slot.gui_input.connect(_on_slot_input.bind(slot))
	Events.state_changed.connect(_refresh_manual)
	Events.supply_found.connect(_on_supply_found)
	Events.echoes_found.connect(_on_echoes_found)
	Events.mastery_reached.connect(_on_mastery_reached)
	Events.expedition_returned.connect(_on_expedition_returned)
	Events.lore_unlocked.connect(_on_lore_unlocked)
	_refresh_manual()


func command_menu() -> CommandMenu:
	return _command_menu


## Rift Incursions on the battle screen: a tear over the field while one is open, and a
## standing alert in the guide that opens MODES (where it is entered and left).
func _setup_rifts() -> void:
	_rift_tear = RiftTear.new()
	_rift_tear.name = "RiftTear"
	_rift_tear.visible = false
	_field.add_child(_rift_tear)
	_field.move_child(_rift_tear, 0)
	_rift_tear.position = RIFT_TEAR_RECT.position
	_rift_tear.size = RIFT_TEAR_RECT.size
	_guide.alert_pressed.connect(_modes_panel.open)
	Events.rift_changed.connect(_refresh_rift)
	var clock := Timer.new() # The alert's countdown is in whole seconds of play.
	clock.name = "RiftClock"
	clock.wait_time = 1.0
	clock.autostart = true
	clock.timeout.connect(_refresh_rift)
	add_child(clock)
	_rift_was_open = Game.state != null and RiftRules.is_open(Game.state)
	_refresh_rift()


func _refresh_rift() -> void:
	var state := Game.state
	if state == null or _rift_tear == null:
		return
	var inside := Game.rift != null
	if not _stars_open():
		Audio.set_mode_family(Audio.RIFT_FAMILY if inside else (Audio.GAUNTLET_FAMILY if Game.gauntlet != null else &""))
	($Backdrop as EnvBackdrop).show_override(RIFT_PLATES[state.rift_count % RIFT_PLATES.size()] if inside else null)
	var open := RiftRules.is_open(state)
	_rift_tear.visible = open and not inside
	if open and not _rift_was_open:
		var rules := RiftRules.offered(state, Data.catalog, Data.balance, 1)
		_log.push_line(RIFT_OPEN_LINE % [rules[0].display_name if not rules.is_empty() else "", ModesView.clock_text(RiftRules.seconds_left(state)), Bindings.label(Bindings.MODES)])
		Layout.haptic(Layout.HAPTIC_STRONG)
		Audio.play_sfx(&"rift_open")
	elif _rift_was_open and not open and not inside and not _rift_entered:
		_log.push_line(RIFT_CLOSED_LINE)
		Audio.play_sfx(&"rift_close")
	_rift_was_open = open
	_rift_entered = inside
	if Game.in_season:
		_guide.set_alert(SEASON_ALERT % ModesView.long_clock_text(SeasonRules.seconds_left(Game.main_state(), Data.balance, state)), RIFT_ALERT_TIP)
	elif Game.gauntlet != null:
		_guide.set_alert(GAUNTLET_INSIDE_ALERT % [Game.gauntlet.wave, Game.gauntlet.waves], RIFT_ALERT_TIP)
	elif inside:
		_guide.set_alert(RIFT_INSIDE_ALERT % [Game.rift.wave, Game.rift.waves + 1], RIFT_ALERT_TIP)
	elif open:
		var offered := RiftRules.offered(state, Data.catalog, Data.balance, 1)
		_guide.set_alert(RIFT_OPEN_ALERT % [offered[0].display_name if not offered.is_empty() else "", ModesView.clock_text(RiftRules.seconds_left(state))], RIFT_ALERT_TIP)
	elif GauntletRules.has_run(state):
		_guide.set_alert(GAUNTLET_PAUSED_ALERT % GauntletRules.paused_wave(state), RIFT_ALERT_TIP)
	else:
		_guide.set_alert("")


func rift_tear() -> RiftTear:
	return _rift_tear


func _on_supply_found(id: StringName) -> void:
	var def := Data.catalog.find_consumable(id)
	if def != null:
		_log.push_line("The boss left a %s (%d held)." % [def.display_name, Supplies.count(Game.state, id)])


## A lore entry was unlocked while the player is here: one quiet line in the log.
func _on_lore_unlocked(id: StringName) -> void:
	var def := Data.catalog.find_lore(id)
	if def != null:
		_log.push_line(LORE_LINE % [def.title, Bindings.label(Bindings.RECORDS)])
		Audio.play_sfx(&"lore")


## An expedition's time is up: the log says who is back and where to claim it.
func _on_expedition_returned(dest_id: StringName, unit_id: StringName) -> void:
	var dest := Data.catalog.find_expedition(dest_id)
	var unit := Data.catalog.find_unit(unit_id)
	if dest == null or unit == null:
		return
	_log.push_line(EXPEDITION_BACK_LINE % [unit.display_name, dest.display_name, Bindings.label(Bindings.EXPEDITIONS)])
	Audio.play_sfx(&"expedition_back")


## A fielded unit reached a new mastery level: a line in the log that names what it unlocked,
## and a callout over the unit if it is on the field.
func _on_mastery_reached(unit_id: StringName, level: int) -> void:
	var def := Data.catalog.find_unit(unit_id)
	if def == null:
		return
	var b := Data.balance
	var line := MASTERY_LINE % [def.display_name, level]
	if level == b.mastery_skill_level and def.mastery_skill != null:
		line = MASTERY_SKILL_LINE % [def.display_name, level, def.mastery_skill.display_name]
	elif MasteryRules.is_awakened(level, b):
		line = MASTERY_AWAKEN_LINE % [def.display_name, def.awakened_passive.display_name if def.awakened_passive != null else ""]
	_log.push_line(line)
	Audio.play_sfx(AWAKEN_SFX if MasteryRules.is_awakened(level, b) else MASTERY_SFX)
	for slot: UnitSlotView in _party_slots:
		if slot.combatant_id != BattleEvent.NONE and slot.display_name == def.display_name:
			_float_text(slot, UnitText.mastery_title(level, b), Palette.AMBER)
			_skill_effect(SkillFxPool.Kind.LEVEL_UP, slot)


func _on_echoes_found(mythic_id: StringName, count: int) -> void:
	var mythic := MythicRules.roster_find(Data.catalog, mythic_id)
	if mythic != null and count > 0:
		_log.push_line("%s left %d Mythic Echo%s (%d held)." % [mythic.enemy.display_name, count, "" if count == 1 else "es", Game.state.echoes])


func _on_manual_pressed() -> void:
	Audio.play_sfx(&"click")
	if not Game.toggle_manual():
		_say_locked(Game.MANUAL_AWAY_TEXT)
	_refresh_manual()


func _refresh_manual() -> void:
	_manual_button.set_pressed_no_signal(Game.manual)
	var tip := MANUAL_TIP % [Bindings.label(Bindings.MANUAL), "ON" if Game.manual else "OFF"]
	if _manual_button.tooltip_text != tip:
		_manual_button.tooltip_text = tip
	_refresh_speed_locks()
	if Layout.mobile and _manual_laid_out != Game.manual:
		_apply_layout() # Upright, the field makes room for the command window.
	_manual_laid_out = Game.manual
	_place_command_menu()


## A tap or click on a unit while a target is being chosen moves the cursor there.
func _on_slot_input(event: InputEvent, slot: UnitSlotView) -> void:
	var pressed := (event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT) or event is InputEventScreenTouch
	if pressed and event.is_pressed() and _command_menu.mode == CommandMenu.Mode.TARGET:
		_command_menu.tap_unit(slot.combatant_id)


## Desktop: a column in the gap between the squad and the enemies. Phones: a row across the
## screen, just above the ticker.
func _place_command_menu() -> void:
	if _command_menu == null or _placing_menu:
		return
	_placing_menu = true
	var mobile := Layout.mobile
	_command_menu.set_shape(CommandMenu.Shape.COLUMN if not mobile else (CommandMenu.Shape.FLOW if Layout.upright() else CommandMenu.Shape.ROW))
	if mobile and Layout.upright():
		# In the guide's place under the status strip; the field was fitted below these rows.
		var safe := Layout.safe_rect()
		_command_menu.custom_minimum_size.y = COMMAND_ROWS
		_command_menu.size = Vector2(safe.size.x - 8.0, COMMAND_ROWS)
		_command_menu.position = Vector2(safe.position.x + 4.0, _bar_bottom + FIELD_GAP)
	elif mobile:
		var safe := Layout.safe_rect()
		var margin := float(Layout.margin())
		# On its side: one row above the ticker; the field was fitted above these rows.
		_command_menu.custom_minimum_size.y = COMMAND_ROWS_SIDE
		_command_menu.size = Vector2(safe.size.x - 2.0 * margin, COMMAND_ROWS_SIDE)
		var log_top := ($LogPanel as Control).get_global_rect().position.y
		_command_menu.position = Vector2(safe.position.x + margin, log_top - _command_menu.size.y - COMMAND_MENU_GAP)
	else:
		_command_menu.custom_minimum_size.y = 0.0
		_command_menu.size = Vector2(COMMAND_MENU_WIDTH, 0.0)
		_command_menu.position = _field.get_global_transform() * COMMAND_MENU_AT
	_placing_menu = false


## The active-play dot sits just left of the stage where the bar has room (desktop), and just
## after the stage's text where the label starts at the screen's edge (phones).
func _place_active_dot() -> void:
	if _active_dot == null:
		return
	var reach := ActiveDot.DIAMETER + ACTIVE_DOT_GAP
	var room := _stage_label.global_position.x - Layout.safe_rect().position.x
	var x := -reach
	if room < reach + ACTIVE_DOT_GAP:
		var font := _stage_label.get_theme_font(&"font")
		var text_width := font.get_string_size(_stage_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _stage_label.get_theme_font_size(&"font_size")).x
		x = text_width + ACTIVE_DOT_GAP
	_active_dot.position = Vector2(x, (_stage_label.size.y - ActiveDot.DIAMETER) * 0.5)


func _float_text(slot: UnitSlotView, text: String, token: StringName, font_size: int = 0) -> void:
	_numbers.spawn(text, slot.number_anchor() - _numbers.global_position, token, font_size)


func _name(id: int) -> String:
	var slot: UnitSlotView = _slots_by_id.get(id)
	return slot.display_name if slot != null else "?"


## The boss falls: its defeat sequence starts and its name and bars fade.
func _begin_boss_defeat(slot: UnitSlotView) -> void:
	_defeat_fx.play(slot.sprite, Settings.get_bool(Settings.REDUCE_MOTION), slot.sprite.is_super)
	_presence.set_active(false)
	if _info_tween != null:
		_info_tween.kill()
	_info_tween = create_tween()
	_info_tween.tween_method(slot.fade_info, 1.0, 0.0, BOSS_INFO_FADE_S)


## A boss battle is won: the next stage waits for the defeat sequence and the fanfare. The
## intermission runs under the fanfare's end, so the next battle starts as it finishes; the
## driver measures that against the speed of the moment (Game.hold_through), so changing speed
## while the fanfare plays never cuts it short.
func _on_boss_victory() -> void:
	_boss_victory_pending = true
	var fx_left := _defeat_fx.time_left()
	Game.hold(fx_left)
	var after := Audio.fanfare_length()
	if _fallen_mythic() != null:
		after = maxf(after, MythicVictory.duration())
	Game.hold_through(fx_left + after + HOLD_PAD_S)
	if not _defeat_fx.is_playing():
		_on_boss_defeat_finished()


func _on_boss_defeat_finished() -> void:
	if not _boss_victory_pending:
		return
	_boss_victory_pending = false
	Audio.play_fanfare()
	var mythic := _fallen_mythic()
	if mythic != null:
		_boss_card.dismiss()
		_mythic_victory.show_mythic(mythic, _find_item(_mythic_relic_uid), _mythic_shards)
	elif _boss_def != null:
		_boss_card.show_victory(_boss_def, _stage)


## The mythic boss this battle was fought against, or null.
func _fallen_mythic() -> MythicDef:
	return MythicRules.roster_find(Data.catalog, _boss_def.id) if _boss_def != null else null


## The player's gear piece with this uid (worn or in the bag), or null.
func _find_item(uid: int) -> GearItem:
	if uid == BattleEvent.NONE or Game.state == null:
		return null
	var item := Game.state.inventory.find(uid)
	if item != null:
		return item
	for unit: Unit in Game.state.roster:
		for worn: GearItem in unit.gear:
			if worn != null and worn.uid == uid:
				return worn
	return null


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
	if _presence != null:
		_presence.clear()
	_super_ids.clear()
	if _info_tween != null:
		_info_tween.kill()
		_info_tween = null
	_boss_victory_pending = false
	_boss_def = null
	_boss_slot = null
	for slot: UnitSlotView in _slot_home:
		slot.position = _slot_home[slot]
	_slots_by_id.clear()
	_last_strike = [BattleEvent.NONE, BattleEvent.NONE, &""]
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


# --- Guide ---------------------------------------------------------------------------------

## The objective line and the Next strip (GuideStrip) go over the field and under the menus.
func _setup_guide() -> void:
	_guide = GuideStrip.new()
	_guide.name = "Guide"
	$Overlays.add_sibling(_guide)
	move_child(_guide, $Overlays.get_index())
	resized.connect(_place_guide)
	_intro_panel.closed.connect(_on_intro_closed)


func guide() -> GuideStrip:
	return _guide


## The first hint waits for the welcome panel: once it closes, look again.
func _on_intro_closed() -> void:
	Game.intro_seen = true
	_guide.refresh()


## Desktop: bottom right, growing up from the log's bottom edge, clear of the log.

func _place_guide() -> void:
	if _guide == null or Layout.mobile:
		return
	var log_end: float = ($LogPanel as Control).offset_right
	var width := clampf(size.x - log_end - GUIDE_GAP - GUIDE_EDGE, 0.0, GUIDE_WIDTH)
	_guide.set_compact(false)
	_guide.set_stacked(true, width >= GUIDE_METER_FROM)
	_guide.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_guide.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_place(_guide, Rect2(1, 1, 0, 0), -GUIDE_EDGE - width, -GUIDE_EDGE, -GUIDE_EDGE, -GUIDE_EDGE)


# --- Top bar fit ---------------------------------------------------------------------------

## Measures the menu with its words (again when a blitz button comes or goes), then fits it.
func _measure_top_bar() -> void:
	if not Layout.mobile: # The desktop icon size is part of what is measured.
		for child: Node in _menu_bar.get_children():
			if child is Button:
				(child as Button).add_theme_constant_override(&"icon_max_width", MENU_ICON_PX)
	if _nav_words.is_empty():
		for button: Button in [_gear_button, _upgrades_button, _ascend_button, _blitz_button, _auto_button]:
			_nav_words[button] = button.text
	_show_nav_words(true)
	if not Layout.mobile:
		_modes_button.visible = true # Measured with every button in.
	_menu_full_width = _menu_bar.get_combined_minimum_size().x
	_fit_top_bar()


## Narrow windows (4:3) drop the words from the nav buttons and keep their icons whenever the
## menu would run into the gold readout; tooltips still name every button.
func _fit_top_bar() -> void:
	if _nav_words.is_empty():
		return
	var gold_end := _gold_label.position.x + _gold_label.get_combined_minimum_size().x + MENU_GAP_PX
	var compact := _menu_full_width > _top_bar.size.x + _menu_bar.offset_right - gold_end
	if Layout.upright():
		# The dock: the words go when the buttons would not fit across the screen.
		compact = _menu_full_width > _menu_bar.size.x
	if compact != is_top_bar_compact():
		_show_nav_words(not compact)
	# A narrow desktop bar has no room for a ninth button: MODES goes (O, the guide's rift alert,
	# and its tooltip still reach it), as it does on phones.
	if not Layout.mobile:
		_modes_button.visible = not compact


func _show_nav_words(shown: bool) -> void:
	for button: Button in _nav_words:
		button.text = _nav_words[button] if shown else ""


func is_top_bar_compact() -> bool:
	return _gear_button.text.is_empty()


# --- Blitz ---------------------------------------------------------------------------------

## The streaks go right behind the units, the callouts over the field and under the menus. The
## BLITZ button follows the run: greyed with its unlock named until unlocked, pressed while a
## rush runs.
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
	_setup_manual()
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
	if top != _menu_bar and top != _command_menu and not _panel_for.values().has(top):
		return
	var button := _auto_button if auto else _blitz_button
	if not (Blitz.is_auto_unlocked(Game.state, Data.balance) if auto else Blitz.is_unlocked(Game.state, Data.balance)):
		_say_locked(_blitz_lock_text(auto))
		return
	if button.disabled or not button.is_visible_in_tree():
		return
	if auto:
		_on_auto_pressed()
	else:
		_on_blitz_pressed()


## The BLITZ button: always in the bar. Until the first ascension it is greyed and its tooltip
## names the unlock; then it is pressed while a rush runs (press again to stop it), otherwise
## disabled while a rush cannot start, its tooltip saying why. The AUTO button: the same from
## the second ascension; pressed while auto blitz is on.
func _refresh_blitz() -> void:
	if Game.state == null or _blitz_button == null:
		return
	var b := Data.balance
	var unlocked := Blitz.is_unlocked(Game.state, b)
	var auto_unlocked := Blitz.is_auto_unlocked(Game.state, b)
	_refresh_auto(auto_unlocked)
	var key := Bindings.label(Bindings.BLITZ)
	var stage := Game.state.stage.stage
	var tip: String
	if not unlocked:
		_blitz_button.set_pressed_no_signal(false)
		_blitz_button.disabled = true
		tip = "%s Rush every stage to the next boss at %dx (%s)." % [_blitz_lock_text(false), b.blitz_speed, key]
	elif Game.is_blitzing():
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


## The sentence naming when Blitz (or auto blitz) unlocks.
func _blitz_lock_text(auto: bool) -> String:
	var b := Data.balance
	return AUTO_BLITZ_LOCK_TEXT % b.blitz_auto_ascensions if auto else BLITZ_LOCK_TEXT % b.blitz_unlock_ascensions


func _refresh_auto(unlocked: bool) -> void:
	_auto_button.set_pressed_no_signal(unlocked and Game.auto_blitz)
	_auto_button.disabled = not unlocked
	var key := Bindings.label(Bindings.AUTO_BLITZ)
	var tip := "Auto blitz (%s): on. Every stage after a boss starts a rush by itself, so the squad races boss to boss. Press to turn off." % key
	if not unlocked:
		tip = "%s Every rush then starts by itself, boss to boss (%s)." % [_blitz_lock_text(true), key]
	elif not Game.auto_blitz:
		tip = "Auto blitz (%s): start every rush by itself, so the squad races from boss to boss; bosses stay at your speed." % key
	if _auto_button.tooltip_text != tip:
		_auto_button.tooltip_text = tip


## The log line when a rush ends: what it won, or where it broke.
func _log_blitz_end(ev: Dictionary) -> void:
	var summary: Dictionary = ev.get(BattleEvent.KEY_SUMMARY, {})
	var wins := int(summary.get("stages_cleared", 0))
	match int(ev[BattleEvent.KEY_SRC]):
		Blitz.End.BOSS:
			var gold := UiFormat.colored(UiFormat.short_text(int(summary.get("gold", 0))), Palette.color(Palette.AMBER))
			_log.push_line("Blitz complete: %d wins, %d level-ups, +%s gold. The stage %d boss awaits." % [wins, int(summary.get("level_ups", 0)), gold, int(summary.get("end_stage", 0))])
		Blitz.End.WIPE:
			_log.push_line("Blitz broken at stage %d after %d wins: the squad regroups." % [int(ev[BattleEvent.KEY_DST]), wins])
		_:
			_log.push_line("Blitz stopped after %d wins." % wins)


# --- Mobile layout -------------------------------------------------------------------------

## Builds the pieces only the mobile layout shows (pause button and menu, dock glass), notes
## where the desktop layout keeps everything, and lays the screen out for the current layout.
func _setup_mobile() -> void:
	for control: Control in [_top_bar, $TopBar/Glass, _stage_label, _boss_label, _regroup_label, _coin, _gold_label,
			_menu_bar, $LogPanel, _log, _sound_hint, _field]:
		_desktop_place[control] = PackedFloat32Array([control.anchor_left, control.anchor_top, control.anchor_right,
			control.anchor_bottom, control.offset_left, control.offset_top, control.offset_right, control.offset_bottom])
	_dock_glass = GlassPanel.new()
	_dock_glass.name = "DockGlass"
	_dock_glass.frosted = false
	_dock_glass.visible = false
	_top_bar.add_child(_dock_glass)
	_top_bar.move_child(_dock_glass, 1)
	_pause_button = Button.new()
	_pause_button.name = "PauseButton"
	_pause_button.theme_type_variation = &"NavButton"
	_pause_button.icon = PAUSE_ICON
	_pause_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_button.tooltip_text = PAUSE_TIP
	_pause_button.focus_mode = Control.FOCUS_NONE
	_pause_button.visible = false
	_pause_button.pressed.connect(Audio.play_sfx.bind(&"click"))
	_pause_button.pressed.connect(_open_pause)
	_top_bar.add_child(_pause_button)
	if ArcadeLink.embedded():
		# The desktop layout has no pause menu: inside the arcade it gets this one extra entry.
		_arcade_button = Button.new()
		_arcade_button.name = "ArcadeButton"
		_arcade_button.theme_type_variation = &"NavButton"
		_arcade_button.text = ArcadeLink.BUTTON_TEXT
		_arcade_button.pressed.connect(Audio.play_sfx.bind(&"click"))
		_arcade_button.pressed.connect(ArcadeLink.exit)
		_menu_bar.add_child(_arcade_button)
	_pause_panel = PauseView.new()
	_pause_panel.name = "Pause"
	$Overlays.add_child(_pause_panel)
	_pause_panel.chosen.connect(_on_pause_choice)
	$LogPanel.gui_input.connect(_on_log_input)
	_stowed = [_records_button, _settings_button, _manual_button, _modes_button] # MANUAL and MODES are in the pause menu on phones.
	for button: Button in [_gear_button, _upgrades_button, _ascend_button, _blitz_button, _auto_button, _pause_button]:
		_nav_icons[button] = button.icon
	Layout.changed.connect(_apply_layout)
	_apply_layout()


func _open_pause() -> void:
	_pause_panel.open()


func pause_button() -> Button:
	return _pause_button


func pause_panel() -> PauseView:
	return _pause_panel


func _on_pause_choice(id: StringName) -> void:
	match id:
		PauseView.GEAR:
			_gear_panel.open()
		PauseView.RECORDS:
			_records_panel.open()
		PauseView.SETTINGS:
			_settings_panel.open()
		PauseView.CONTROLS:
			_controls_panel.open()
		PauseView.MANUAL:
			_on_manual_pressed()
		PauseView.MODES:
			_modes_panel.open()
		PauseView.ARCADE:
			ArcadeLink.exit()
		PauseView.MAIN_MENU:
			_go_to_title()


## A tap on the ticker opens it into the full log; another closes it.
func _on_log_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if not Layout.mobile or click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	_log_open = not _log_open
	Audio.play_sfx(&"click")
	_apply_layout()


func is_log_open() -> bool:
	return _log_open


## Where the usable field starts under the top bar or strip (floating numbers stop here).
func bar_bottom() -> float:
	return _bar_bottom


func _place(control: Control, anchors: Rect2, left: float, top: float, right: float, bottom: float) -> void:
	control.anchor_left = anchors.position.x
	control.anchor_top = anchors.position.y
	control.anchor_right = anchors.end.x
	control.anchor_bottom = anchors.end.y
	control.offset_left = left
	control.offset_top = top
	control.offset_right = right
	control.offset_bottom = bottom


func _restore_place(control: Control) -> void:
	var p := _desktop_place[control]
	_place(control, Rect2(p[0], p[1], p[2] - p[0], p[3] - p[1]), p[4], p[5], p[6], p[7])


## Lays the battle screen out for the current layout. Desktop: everything back where the scene
## put it. Mobile: the strip, dock, ticker, and a field scaled (and, upright, re-formed) to fit.
func _apply_layout() -> void:
	var mobile := Layout.mobile
	var narrow := Layout.upright()
	_shake_left = 0.0
	set_process(false)
	_pause_button.visible = mobile
	if _arcade_button != null:
		_arcade_button.visible = not mobile
	_dock_glass.visible = narrow
	_speed_bar.set_compact(mobile)
	_speed_bar.set_stacked(narrow)
	for button: Button in _stowed:
		button.visible = not mobile
	($TopBar/MenuBar/Divider as Control).visible = not mobile
	($TopBar/MenuBar/Divider2 as Control).visible = not mobile
	for button: Button in _nav_icons:
		button.icon = Layout.sharp_icon(_nav_icons[button])
	_pause_button.add_theme_constant_override(&"icon_max_width", STRIP_ICON_PX)
	for button: Button in [_gear_button, _upgrades_button, _ascend_button, _blitz_button, _auto_button]:
		button.theme_type_variation = &"DockButton" if mobile else &"NavButton"
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_FILL
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if narrow else HORIZONTAL_ALIGNMENT_LEFT
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP if narrow else VERTICAL_ALIGNMENT_CENTER
	_speed_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_FILL
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE if mobile else Control.MOUSE_FILTER_STOP
	($LogPanel as Control).mouse_filter = Control.MOUSE_FILTER_STOP if mobile else Control.MOUSE_FILTER_IGNORE
	($LogPanel as Control).clip_contents = mobile
	_sound_hint.text = MOBILE_SOUND_HINT_TEXT if mobile else SOUND_HINT_TEXT
	_sound_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if mobile else HORIZONTAL_ALIGNMENT_RIGHT
	UiFormat.reserve_width(_gold_label, ["%s"])
	if mobile:
		_stage_label.add_theme_font_size_override(&"font_size", MOBILE_STAGE_SIZE)
		for child: Node in _menu_bar.get_children():
			if child is Button:
				(child as Button).remove_theme_constant_override(&"icon_max_width")
	else:
		_stage_label.remove_theme_font_size_override(&"font_size")
		_log_open = false
	_log.tail = 1 if mobile and not _log_open else 0
	if mobile:
		# The dock is measured at its tallest, with the buttons' words on (they go again below
		# if six do not fit across).
		if not _nav_words.is_empty():
			_show_nav_words(true)
		_place_mobile(narrow)
	else:
		for control: Control in _desktop_place:
			_restore_place(control)
		_field.pivot_offset = Vector2.ZERO
		_field.scale = Vector2.ONE
		for child: Node in _menu_bar.get_children(): # Nine buttons share the bar: slightly smaller icons.
			if child is Button:
				(child as Button).add_theme_constant_override(&"icon_max_width", MENU_ICON_PX)
		if _guide_stowed:
			_guide_stowed = false
			_guide.visible = true
		_bar_bottom = _desktop_place[_top_bar][7]
		_blitz_callout.min_top = 0.0
		($Backdrop as EnvBackdrop).place_label(EnvBackdrop.LABEL_MARGIN, true)
		_place_guide()
	_log.visible = not (mobile and _sound_hint.visible)
	_numbers.min_y = _bar_bottom
	var fit := _field.scale.x
	_numbers.size_scale = clampf(fit * NUMBER_SCALE_BOOST, NUMBER_SCALE_MIN, 1.0) if mobile else 1.0
	_numbers.font_floor = Layout.token(&"font_min") if mobile else 0
	for slot: UnitSlotView in _party_slots + _enemy_slots:
		slot.set_field_scale(fit, Layout.token(&"font_min") if mobile else 0)
	_place_slots(narrow)
	_place_chips()
	_place_gold()
	if not _hotkeys.is_empty():
		_refresh_hotkey_hints()
	UiNav.link_row(UiNav.focusables(_menu_bar))
	_place_command_menu()
	# Button sizes settle at the end of the frame (Layout grows them for thumbs): measure then.
	_measure_top_bar.call_deferred()


func _place_mobile(narrow: bool) -> void:
	var view := Layout.viewport_size()
	var inset := Layout.insets
	var edge := Layout.margin()
	var strip := inset.y + STRIP_HEIGHT
	var dock_row := maxf(Layout.touch_primary(), _menu_bar.get_combined_minimum_size().y)
	var dock := (dock_row + DOCK_PAD * 2.0 + inset.w) if narrow else 0.0
	var ticker := TICKER_OPEN_HEIGHT if _log_open else TICKER_HEIGHT
	var ticker_bottom := dock if narrow else inset.w
	_guide.set_compact(true)
	_guide.set_stacked(false)
	var guide_rows := (maxf(GUIDE_ROWS_MIN, _guide.get_combined_minimum_size().y) + FIELD_GAP) if narrow else 0.0
	# Upright, the command window takes the guide's rows while manual command is on, and the
	# field is fitted under it, so it never covers a unit.
	_guide_stowed = Game.manual and _command_menu != null
	_guide.visible = not _guide_stowed
	if _guide_stowed and narrow:
		guide_rows = COMMAND_ROWS + FIELD_GAP
	_guide.grow_horizontal = Control.GROW_DIRECTION_END
	_guide.grow_vertical = Control.GROW_DIRECTION_END
	if narrow:
		_place(_guide, Rect2(0, 0, 1, 0), inset.x + 4.0, strip + FIELD_GAP, -(inset.z + 4.0), strip + FIELD_GAP)
	else:
		_place(_guide, Rect2(0, 0, 0, 0), inset.x + edge, strip + 34.0, inset.x + edge + GUIDE_SIDEWAYS_WIDTH, strip + 34.0)
	_bar_bottom = strip
	# The bar hosts both the strip (top) and, upright, the dock (bottom), so it covers the screen
	# and lets touches through; its glass is only the strip.
	_place(_top_bar, Rect2(0, 0, 1, 1), 0, 0, 0, 0)
	_place($TopBar/Glass, Rect2(0, 0, 1, 0), 0, 0, 0, strip)
	_place(_dock_glass, Rect2(0, 1, 1, 0), 0, -dock, 0, 0)
	var pause_w := Layout.touch_primary()
	_place(_pause_button, Rect2(1, 0, 0, 0), -(inset.z + 4.0 + pause_w), inset.y, -(inset.z + 4.0), strip)
	_place(_stage_label, Rect2(0, 0, 0, 0), inset.x + edge, inset.y + 4.0, inset.x + edge + STAGE_WIDTH, inset.y + 38.0)
	if narrow:
		# Gold sits beside the pause button in a box as wide as the widest short number, so
		# the coin before it stays put; the actions are the dock.
		var gold_right := view.x - inset.z - 4.0 - pause_w - 12.0
		var gold_left := gold_right - _gold_label.get_combined_minimum_size().x
		_place(_gold_label, Rect2(0, 0, 0, 0), gold_left, inset.y + 12.0, gold_right, inset.y + 60.0)
		_place(_menu_bar, Rect2(0, 1, 1, 0), inset.x + 4.0, -(dock - DOCK_PAD), -(inset.z + 4.0), -(inset.w + DOCK_PAD))
	else:
		# One top bar: stage, gold, then the actions up to the pause button.
		var gold_left := inset.x + edge + STAGE_WIDTH + COIN_PX + 12.0
		_place(_gold_label, Rect2(0, 0, 0, 0), gold_left, inset.y + 12.0, gold_left + GOLD_WIDTH, inset.y + 60.0)
		_place(_menu_bar, Rect2(1, 0, 0, 0), -(inset.z + 8.0 + pause_w) - 900.0, inset.y, -(inset.z + 8.0 + pause_w), strip)
	_place($LogPanel, Rect2(0, 1, 1, 0), inset.x, -(ticker_bottom + ticker), -inset.z, -ticker_bottom)
	_place(_log, Rect2(0, 0, 1, 1), 12.0, 8.0, -12.0, -6.0)
	# The sound hint takes the ticker's line until the first tap (the field has no spare row).
	_place(_sound_hint, Rect2(0, 1, 1, 0), inset.x, -(ticker_bottom + TICKER_HEIGHT), -inset.z, -ticker_bottom)
	_blitz_callout.min_top = strip + 8.0
	($Backdrop as EnvBackdrop).place_label(Vector2(inset.x + edge, strip + 4.0), not narrow)
	# The field: the formation's box scaled into the room between the bars, about its middle.
	# On its side, manual command's row sits above the ticker and the field keeps clear of it.
	var command_rows := (COMMAND_ROWS_SIDE + COMMAND_MENU_GAP) if (not narrow and Game.manual and _command_menu != null) else 0.0
	var room := Rect2(inset.x, strip + FIELD_GAP + guide_rows, view.x - inset.x - inset.z,
		view.y - strip - FIELD_GAP * 2.0 - guide_rows - ticker_bottom - TICKER_HEIGHT - command_rows)
	var box := Rect2(FIELD_SIZE * 0.5 - PORTRAIT_BOX * 0.5, PORTRAIT_BOX) if narrow else FORMATION_RECT
	var fit := minf(minf(room.size.x / box.size.x, room.size.y / box.size.y), FIELD_SCALE_MAX)
	var center := room.get_center() - (box.get_center() - FIELD_SIZE * 0.5) * fit
	var shift := center - view * 0.5
	_field.pivot_offset = FIELD_SIZE * 0.5
	_field.scale = Vector2(fit, fit)
	_place(_field, Rect2(0.5, 0.5, 0, 0), shift.x - FIELD_SIZE.x * 0.5, shift.y - FIELD_SIZE.y * 0.5,
		shift.x + FIELD_SIZE.x * 0.5, shift.y + FIELD_SIZE.y * 0.5)


## Where a boss stands in the current formation.
func _boss_position() -> Vector2:
	if Layout.upright():
		return FIELD_SIZE * 0.5 - PORTRAIT_BOX * 0.5 + PORTRAIT_BOSS
	return BOSS_SLOT_POSITION


## Puts every slot where the current formation wants it (a boss stays on its spot).
func _place_slots(narrow: bool) -> void:
	var origin := FIELD_SIZE * 0.5 - PORTRAIT_BOX * 0.5
	var five := Game.state != null and Game.state.party.size() > Data.balance.party_size and not Game.in_season
	_five_placed = five
	for i: int in _party_slots.size():
		if five:
			_party_slots[i].position = origin + PORTRAIT_FIVE[i] if narrow else FIVE_HOME[i]
		else:
			# With four fighting, the empty fifth slot lies on the fourth's mark, under it.
			var mark := mini(i, Data.balance.party_size - 1)
			_party_slots[i].position = origin + PORTRAIT_PARTY[mark] if narrow else _party_home[mark]
		_slot_home[_party_slots[i]] = _party_slots[i].position
	if _party_slots.size() > Data.balance.party_size:
		var extra := _party_slots[Data.balance.party_size]
		# Last in the tree when it is used, first when it is not: an empty slot never takes the pointer.
		extra.get_parent().move_child(extra, -1 if five else 0)
	for i: int in _enemy_slots.size():
		var home := origin + PORTRAIT_ENEMIES[i] if narrow and i < PORTRAIT_ENEMIES.size() else _enemy_home[i]
		_slot_home[_enemy_slots[i]] = home
		_enemy_slots[i].position = home
	if _boss_slot != null:
		_boss_slot.position = _boss_position()


## The BOSS and REGROUP chips sit under the stage number (mobile) or right after it (desktop),
## clear of its text however long that text runs (STAGE/GAUNTLET/RIFT all differ in width).
func _place_chips() -> void:
	if _desktop_place.is_empty():
		return
	if Layout.mobile:
		var left := Layout.insets.x + Layout.margin()
		var top := Layout.insets.y + 38.0
		for chip: Label in [_boss_label, _regroup_label]:
			var chip_size := chip.get_combined_minimum_size()
			_place(chip, Rect2(0, 0, 0, 0), left, top, left + chip_size.x, top + chip_size.y)
	else:
		var font := _stage_label.get_theme_font(&"font")
		var font_size := _stage_label.get_theme_font_size(&"font_size")
		var text_width := font.get_string_size(_stage_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var left := _stage_label.position.x + text_width + CHIP_GAP
		for chip: Label in [_boss_label, _regroup_label]:
			var p: PackedFloat32Array = _desktop_place[chip]
			var chip_size := chip.get_combined_minimum_size()
			_place(chip, Rect2(0, 0, 0, 0), left, p[5], left + chip_size.x, p[5] + (p[7] - p[5]))


## Mobile layout: the coin sits just before the gold readout's box.
func _place_gold() -> void:
	if not Layout.mobile or _desktop_place.is_empty():
		return
	var text_left := _gold_label.offset_left
	var middle := (_gold_label.offset_top + _gold_label.offset_bottom) * 0.5
	_place(_coin, Rect2(0, 0, 0, 0), text_left - COIN_PX - 8.0, middle - COIN_PX * 0.5, text_left - 8.0, middle + COIN_PX * 0.5)
