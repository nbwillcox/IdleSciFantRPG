class_name CommandMenu
extends PanelContainer
## The manual-command window (ARCHITECTURE.md section 21, change 70). While Game.manual is on
## it shows who acts next; when a unit is ready (a `ready` event, as it is shown) it lists that
## unit's commands, and Attack or a targeted skill then moves a cursor over the targets. Every
## choice goes to Game.command: this window decides nothing about the fight.
##
## Keys and controller: the menu's buttons take focus like any menu (a UiNav scope); while
## targeting, Left/Up and Right/Down move the cursor, Confirm strikes, Back returns to the
## menu. Touch: the same buttons, PREV / NEXT / CONFIRM / BACK while targeting, or tap a unit
## (a second tap on the same unit confirms).

signal narrated(line: String)

enum Mode { IDLE, MENU, TARGET, ITEMS }
enum Aim { NONE, ENEMY, ALLY }
## How the commands are laid out: a column beside the field (desktop), rows that wrap (an
## upright phone), or one row (a phone on its side).
enum Shape { COLUMN, FLOW, ROW }

const ORDER_COUNT: int = 5
const TEXT_PX: int = 18
const WAITING_TEXT: String = "MANUAL: the squad waits for its turn."
const CHOOSE_TEXT: String = "%s: choose a command"
const TARGET_TEXT: String = "%s: %s  -  target %s"
const TARGET_HINT: String = "Left / Right to change, Confirm to act, Back to return."
const ORDER_TEXT: String = "NEXT  %s"
const HP_TEXT: String = "HP %s / %s"
const EXPECT_TEXT: String = "about %s to %s"
const REFUSALS: Dictionary[int, String] = {
	Battle.Refusal.NOT_READY: "That unit is not ready.", Battle.Refusal.BAD_TARGET: "That target cannot be chosen.",
	Battle.Refusal.NO_SKILL: "No such skill.", Battle.Refusal.COOLDOWN: "That skill is not ready yet.",
	Battle.Refusal.NO_EFFECT: "That would do nothing right now.", Battle.Refusal.NO_FLEE: "There is no fleeing this fight.",
	Battle.Refusal.NO_ITEM: "You hold none of those.",
}
const FLEE_TIP: String = "Fall back one stage. Normal waves only."
const NO_FLEE_TIP: String = "There is no fleeing a boss."
const SWAP_TIP: String = "Send this unit to the reserve and bring another in. It takes the turn."
const SWAP_TEXT: String = "%s: swap with whom?"
const ITEM_TIP: String = "Use a supply. It takes this unit's turn."
const NO_ITEMS_TIP: String = "You hold no supplies. Bosses leave some, and the Gear screen's SUPPLIES sells them."
const ITEMS_TEXT: String = "%s: use which supply?"
const AUTO_TIP: String = "Let this unit act on its own this turn."
const DEFEND_TIP: String = "Take half damage until this unit's next turn, and start its next turn sooner."

## The battle view's slots by combatant id, and its name lookup.
var slots: Dictionary[int, UnitSlotView] = {}
var name_of: Callable

var mode: Mode = Mode.IDLE
var unit_id: int = BattleEvent.NONE

var _queue: PackedInt32Array = PackedInt32Array() ## Units shown as ready, in order.
var _pending: Battle.Command = Battle.Command.ATTACK
var _pending_skill: int = 0
var _pending_item: StringName = &""
var _item: Button
var _swap: Button
var _items: HFlowContainer ## The supplies held, one button each, and BACK.
var _targets: PackedInt32Array = PackedInt32Array()
var _target_at: int = 0
var _verb: String = "" ## What the cursor is choosing a target for.
var _order: Label
var _title: Label
var _info: Label
var _commands: Container ## The commands' container in use: _column or _flow.
var _column: BoxContainer
var _flow: HFlowContainer
var _aiming: BoxContainer
var _attack: Button
var _skill_buttons: Array[Button] = []
var _defend: Button
var _flee: Button
var _auto: Button
var _marked: Array[UnitSlotView] = []


func _ready() -> void:
	add_theme_stylebox_override(&"panel", RiftStyle.box(RiftStyle.color(Palette.RIFT_BG, 0.92), RiftStyle.color(Palette.RIFT_TEAL, 0.7)))
	mouse_filter = Control.MOUSE_FILTER_STOP
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	add_child(column)
	_order = RiftStyle.text("", RiftStyle.CAPS, 15, RiftStyle.color(Palette.RIFT_TEXT_2))
	_order.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_order)
	_title = RiftStyle.text(WAITING_TEXT, RiftStyle.NAME, TEXT_PX, RiftStyle.color(Palette.RIFT_TEXT))
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_title)
	_info = RiftStyle.text("", RiftStyle.BODY, 16, RiftStyle.color(Palette.RIFT_TEXT_2))
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_info)
	_column = BoxContainer.new()
	_column.add_theme_constant_override(&"separation", 6)
	column.add_child(_column)
	_flow = HFlowContainer.new()
	_flow.add_theme_constant_override(&"h_separation", 6)
	_flow.add_theme_constant_override(&"v_separation", 6)
	column.add_child(_flow)
	_commands = _column
	_attack = _button("ATTACK", "A basic hit on the enemy you choose.", _on_attack)
	_item = _button("ITEM", ITEM_TIP, _open_items)
	_swap = _button("SWAP", SWAP_TIP, _open_reserves)
	_defend = _button("DEFEND", DEFEND_TIP, _send.bind(Battle.Command.DEFEND, BattleEvent.NONE))
	_flee = _button("FLEE", FLEE_TIP, _send.bind(Battle.Command.FLEE, BattleEvent.NONE))
	_auto = _button("AUTO", AUTO_TIP, _send.bind(Battle.Command.AUTO, BattleEvent.NONE))
	_items = HFlowContainer.new()
	_items.add_theme_constant_override(&"h_separation", 6)
	_items.add_theme_constant_override(&"v_separation", 6)
	column.add_child(_items)
	_aiming = BoxContainer.new()
	_aiming.add_theme_constant_override(&"separation", 6)
	column.add_child(_aiming)
	for entry: Array in [["PREV", _step_target.bind(-1)], ["CONFIRM", _confirm_target], ["NEXT", _step_target.bind(1)], ["BACK", _cancel_target]]:
		var b := Button.new()
		b.text = entry[0]
		b.focus_mode = Control.FOCUS_NONE # Keys move the cursor itself while targeting.
		RiftStyle.style_button(b, Palette.RIFT_TEAL, TEXT_PX)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(entry[1])
		_aiming.add_child(b)
	Events.show_event.connect(_on_event)
	Events.state_changed.connect(_on_state_changed)
	set_shape(Shape.COLUMN)
	_show_mode()


func set_shape(shape: Shape) -> void:
	var target: Container = _flow if shape == Shape.FLOW else _column
	if target != _commands:
		for child: Node in _commands.get_children():
			_commands.remove_child(child)
			target.add_child(child)
		_commands = target
	_column.vertical = shape == Shape.COLUMN
	_aiming.vertical = shape == Shape.COLUMN
	# The column has room to wrap the order; an upright phone keeps it to one line; a phone on
	# its side has no row to spare for it.
	_order.visible = shape != Shape.ROW
	_order.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if shape == Shape.COLUMN else TextServer.AUTOWRAP_OFF
	_order.clip_text = shape != Shape.COLUMN
	_info.max_lines_visible = [-1, 2, 1][shape]
	_show_mode()


func _button(text: String, tip: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	RiftStyle.style_button(b, Palette.RIFT_TEAL, TEXT_PX)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(action)
	_commands.add_child(b)
	return b


func _battle() -> Battle:
	return Game.loop.battle if Game.loop != null else null


func _on_state_changed() -> void:
	if not Game.manual and (visible or mode != Mode.IDLE):
		_close()
	visible = Game.manual
	if visible:
		_refresh_order()


func _on_event(ev: Dictionary) -> void:
	if not Game.manual:
		return
	var kind: StringName = ev[BattleEvent.KEY_KIND]
	if kind == BattleEvent.READY:
		_queue.append(int(ev[BattleEvent.KEY_SRC]))
		if mode == Mode.IDLE:
			_open_next()
	elif kind == BattleEvent.KO and mode == Mode.TARGET:
		_retarget()
	elif kind in [BattleEvent.VICTORY, BattleEvent.WIPE, BattleEvent.FLED]:
		_queue.clear()
		_close()
	_refresh_order()


## Opens the menu for the next unit that was shown as ready and still waits in the sim.
func _open_next() -> void:
	var battle := _battle()
	while not _queue.is_empty():
		var id := _queue[0]
		_queue.remove_at(0)
		if battle != null and battle._ready_unit(id) != null:
			_open_for(id)
			return
	_close()


func _open_for(id: int) -> void:
	unit_id = id
	mode = Mode.MENU
	_title.text = CHOOSE_TEXT % _name(id)
	_info.text = ""
	_build_skills()
	var battle := _battle()
	_flee.disabled = battle == null or not battle.can_flee()
	_flee.tooltip_text = NO_FLEE_TIP if _flee.disabled else FLEE_TIP
	_swap.visible = Game.state != null and _reserves_at_home() > 0
	_item.disabled = not _holds_any()
	_item.tooltip_text = NO_ITEMS_TIP if _item.disabled else ITEM_TIP
	_show_mode()
	_mark(id, SlotMark.Kind.ACTIVE)
	Audio.play_sfx(&"menu_open")
	UiNav.enter(self)


## One button per skill the unit could use: its active skill, then its relic powers. A skill
## still cooling down stays in the list, greyed, with the turns left in its name and tooltip.
func _build_skills() -> void:
	for b: Button in _skill_buttons:
		_commands.remove_child(b)
		b.queue_free()
	_skill_buttons.clear()
	var battle := _battle()
	var unit := battle._ready_unit(unit_id) if battle != null else null
	if unit == null:
		return
	var skills := battle.skills_of(unit)
	for index: int in skills.size():
		var skill := skills[index]
		var wait := battle.skill_cooldown(unit, index)
		var label := skill.display_name.to_upper()
		var tip := skill_text(skill)
		if wait > 0:
			label = "%s (%d)" % [label, wait]
			tip = "%s\nReady in %d turn%s." % [tip, wait, "" if wait == 1 else "s"]
		var b := Button.new()
		b.text = label
		b.tooltip_text = tip
		b.disabled = wait > 0
		RiftStyle.style_button(b, Palette.RIFT_VIOLET, TEXT_PX)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_skill.bind(index))
		_commands.add_child(b)
		_commands.move_child(b, 1 + index) # After ATTACK.
		_skill_buttons.append(b)


## Reserve units that could be swapped in: outside the squad and not out on an expedition.
func _reserves_at_home() -> int:
	var count: int = 0
	for index: int in Game.state.roster.size():
		if not Game.state.party.has(index) and not ExpeditionRules.is_out(Game.state, Game.state.roster[index].def_id):
			count += 1
	return count


func _holds_any() -> bool:
	if Game.state == null:
		return false
	for def: ConsumableDef in Data.catalog.consumables:
		if Supplies.count(Game.state, def.id) > 0:
			return true
	return false


## The supplies held, one button each (name and count), then BACK.
func _open_items() -> void:
	if mode != Mode.MENU:
		return
	for child: Node in _items.get_children():
		_items.remove_child(child)
		child.queue_free()
	for def: ConsumableDef in Data.catalog.consumables:
		var held := Supplies.count(Game.state, def.id)
		if held <= 0:
			continue
		var b := Button.new()
		b.text = "%s x%d" % [def.display_name.to_upper(), held]
		b.tooltip_text = def.text()
		RiftStyle.style_button(b, Palette.RIFT_AMBER, TEXT_PX)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_item.bind(def.id))
		_items.add_child(b)
	var back := Button.new()
	back.text = "BACK"
	RiftStyle.style_button(back, Palette.RIFT_TEAL, TEXT_PX)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(_close_items)
	_items.add_child(back)
	mode = Mode.ITEMS
	_title.text = ITEMS_TEXT % _name(unit_id)
	_info.text = ""
	_show_mode()
	if UiNav.keyboard:
		(_items.get_child(0) as Button).grab_focus()


## The reserve, one button each (name and level), then BACK. The list shares the items' row.
func _open_reserves() -> void:
	if mode != Mode.MENU or Game.state == null:
		return
	for child: Node in _items.get_children():
		_items.remove_child(child)
		child.queue_free()
	for index: int in Game.state.roster.size():
		if Game.state.party.has(index) or ExpeditionRules.is_out(Game.state, Game.state.roster[index].def_id):
			continue # In the squad already, or out on an expedition.
		var unit := Game.state.roster[index]
		var b := Button.new()
		b.text = "%s LV %d" % [Data.catalog.find_unit(unit.def_id).display_name.to_upper(), unit.level]
		RiftStyle.style_button(b, Palette.RIFT_VIOLET, TEXT_PX)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_send.bind(Battle.Command.SWAP, index))
		_items.add_child(b)
	var back := Button.new()
	back.text = "BACK"
	RiftStyle.style_button(back, Palette.RIFT_TEAL, TEXT_PX)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(_close_items)
	_items.add_child(back)
	mode = Mode.ITEMS
	_title.text = SWAP_TEXT % _name(unit_id)
	_info.text = ""
	_show_mode()
	if UiNav.keyboard:
		(_items.get_child(0) as Button).grab_focus()


func _close_items() -> void:
	if mode != Mode.ITEMS:
		return
	mode = Mode.MENU
	_title.text = CHOOSE_TEXT % _name(unit_id)
	_info.text = ""
	_show_mode()
	if UiNav.keyboard:
		_item.grab_focus()


func _on_item(id: StringName) -> void:
	var def := Data.catalog.find_consumable(id)
	if def == null:
		return
	_pending = Battle.Command.ITEM
	_pending_item = id
	if def.aim() == ConsumableDef.Aim.NONE:
		_send(Battle.Command.ITEM, BattleEvent.NONE)
		return
	var battle := _battle()
	var unit := battle._ready_unit(unit_id) if battle != null else null
	if unit == null:
		return
	_targets = PackedInt32Array()
	for c: Combatant in battle.combatants:
		if c.side == unit.side and battle.item_refusal(unit, def, c) == Battle.Refusal.OK:
			_targets.append(c.id)
	if _targets.is_empty():
		_info.text = REFUSALS[Battle.Refusal.NO_EFFECT]
		_show_mode()
		return
	mode = Mode.TARGET
	_target_at = 0
	_verb = def.display_name
	_show_mode()
	_show_target()


func _on_attack() -> void:
	_pending = Battle.Command.ATTACK
	_pending_skill = 0
	_begin_target(Aim.ENEMY, "Attack")


func _on_skill(index: int) -> void:
	var battle := _battle()
	var unit := battle._ready_unit(unit_id) if battle != null else null
	if unit == null:
		return
	var skill := battle.skills_of(unit)[index]
	_pending = Battle.Command.SKILL
	_pending_skill = index
	var aim := aim_of(skill)
	if aim == Aim.NONE:
		_send(Battle.Command.SKILL, BattleEvent.NONE)
	else:
		_begin_target(aim, skill.display_name)


## A skill's effects in a sentence each, for its button's tooltip.
static func skill_text(skill: SkillDef) -> String:
	var lines := PackedStringArray([skill.display_name])
	for effect: SkillEffect in skill.effects:
		match effect.kind:
			SkillEffect.Kind.DAMAGE_ALL:
				lines.append("Hits every enemy for %d%%." % effect.pct)
			SkillEffect.Kind.MULTI_HIT:
				lines.append("%d hit%s at %d%%." % [effect.hits, "" if effect.hits == 1 else "s", effect.pct])
			SkillEffect.Kind.HEAL_LOWEST:
				lines.append("Heals an ally for %d%% of this unit's attack." % effect.pct)
			SkillEffect.Kind.SHIELD:
				lines.append("A shield worth %d%% of max HP." % effect.pct)
			SkillEffect.Kind.ATB_DRAIN:
				lines.append("Empties %d%% of every enemy's turn gauge." % effect.pct)
			SkillEffect.Kind.SHRED:
				lines.append("Cuts every enemy's defense by %d%%." % effect.pct)
			SkillEffect.Kind.SELF_DAMAGE_PCT:
				lines.append("+%d%% damage for the rest of the fight." % effect.pct)
			SkillEffect.Kind.HEAL_ALL:
				lines.append("Heals every ally for %d%% of this unit's attack." % effect.pct)
			SkillEffect.Kind.ATB_GAIN:
				lines.append("Fills %d%% of every other ally's turn gauge." % effect.pct)
	return "\n".join(lines)


## What a skill needs chosen: an enemy for blows aimed at one, an ally for a heal, nothing for
## a skill that reaches everyone or only its user.
static func aim_of(skill: SkillDef) -> Aim:
	if skill.heals():
		return Aim.ALLY
	for effect: SkillEffect in skill.effects:
		if effect.kind == SkillEffect.Kind.MULTI_HIT:
			return Aim.ENEMY
	return Aim.NONE


func _begin_target(aim: Aim, verb: String) -> void:
	var battle := _battle()
	if battle == null:
		return
	_targets = PackedInt32Array()
	for c: Combatant in battle.combatants:
		var foe := c.side == DefEnums.Side.ENEMY
		if c.is_alive() and foe == (aim == Aim.ENEMY) and (foe or c.hp < c.max_hp):
			_targets.append(c.id)
	if _targets.is_empty():
		_info.text = REFUSALS[Battle.Refusal.NO_EFFECT if aim == Aim.ALLY else Battle.Refusal.BAD_TARGET]
		return
	mode = Mode.TARGET
	_target_at = 0
	_verb = verb
	_show_mode()
	_show_target()


func _step_target(by: int) -> void:
	if mode != Mode.TARGET or _targets.is_empty():
		return
	_target_at = posmod(_target_at + by, _targets.size())
	Audio.play_sfx(&"click")
	_show_target()


## The cursor's target fell while it was being chosen: move to one that still stands.
func _retarget() -> void:
	var battle := _battle()
	var kept := PackedInt32Array()
	for id: int in _targets:
		var c := battle._by_id(id) if battle != null else null
		if c != null and c.is_alive():
			kept.append(id)
	_targets = kept
	if _targets.is_empty():
		_cancel_target()
		return
	_target_at = mini(_target_at, _targets.size() - 1)
	_show_target()


func _show_target() -> void:
	var id := _targets[_target_at]
	_clear_marks(SlotMark.Kind.TARGET)
	_mark(id, SlotMark.Kind.TARGET)
	_title.text = TARGET_TEXT % [_name(unit_id), _verb, _name(id)]
	_info.text = "%s\n%s" % [target_line(id), TARGET_HINT]


## What the cursor's target is, in words: health as it is shown on the field, shield, Bleed,
## and what the pending blow should deal.
func target_line(id: int) -> String:
	var parts := PackedStringArray()
	var slot: UnitSlotView = slots.get(id)
	if slot != null:
		parts.append(HP_TEXT % [UiFormat.short_text(slot.hp), UiFormat.short_text(slot.max_hp)])
		if slot.shield > 0:
			parts.append("SHIELD %s" % UiFormat.short_text(slot.shield))
		if slot.bleed > 0:
			parts.append("BLEED %d" % slot.bleed)
	var battle := _battle()
	var unit := battle._ready_unit(unit_id) if battle != null else null
	var target := battle._by_id(id) if battle != null else null
	if unit != null and target != null and target.side != unit.side:
		var pct := IntMath.PERCENT
		if _pending == Battle.Command.SKILL:
			for effect: SkillEffect in battle.skills_of(unit)[_pending_skill].effects:
				if effect.kind == SkillEffect.Kind.MULTI_HIT:
					pct = effect.pct
		var span := battle.damage_range(unit, target, pct)
		parts.append(EXPECT_TEXT % [UiFormat.short_text(span.x), UiFormat.short_text(span.y)])
	return "  ".join(parts)


func _confirm_target() -> void:
	if mode == Mode.TARGET and not _targets.is_empty():
		_send(_pending, _targets[_target_at])


func _cancel_target() -> void:
	if mode != Mode.TARGET:
		return
	Audio.play_sfx(&"menu_cancel")
	mode = Mode.MENU
	_clear_marks(SlotMark.Kind.TARGET)
	_title.text = CHOOSE_TEXT % _name(unit_id)
	_info.text = ""
	_show_mode()
	if UiNav.keyboard:
		_attack.grab_focus()


## A tap on a unit while targeting: the cursor goes there; a tap on the unit it is already on
## confirms.
func tap_unit(id: int) -> void:
	if mode != Mode.TARGET:
		return
	var at := _targets.find(id)
	if at < 0:
		return
	if at == _target_at:
		_confirm_target()
	else:
		_target_at = at
		_show_target()


func _send(kind: Battle.Command, target_id: int) -> void:
	if mode == Mode.IDLE:
		return
	var who := _name(unit_id)
	var result := Game.command(unit_id, kind, target_id, _pending_skill if kind == Battle.Command.SKILL else 0,
		_pending_item if kind == Battle.Command.ITEM else &"")
	if result != Battle.Refusal.OK:
		_info.text = REFUSALS.get(result, "")
		return
	match kind:
		Battle.Command.DEFEND:
			narrated.emit("%s defends." % who)
		Battle.Command.FLEE:
			narrated.emit("%s calls the retreat." % who)
		Battle.Command.SWAP:
			narrated.emit("%s falls back to the reserve." % who)
	Audio.play_sfx(&"menu_confirm")
	_leave_menu()
	_open_next()


func _leave_menu() -> void:
	_clear_marks(SlotMark.Kind.NONE)
	if mode != Mode.IDLE:
		UiNav.leave(self)
	mode = Mode.IDLE
	unit_id = BattleEvent.NONE
	_title.text = WAITING_TEXT
	_info.text = ""
	_show_mode()


func _close() -> void:
	_queue.clear()
	_leave_menu()


func _show_mode() -> void:
	_column.visible = mode == Mode.MENU and _commands == _column
	_flow.visible = mode == Mode.MENU and _commands == _flow
	_aiming.visible = mode == Mode.TARGET
	_items.visible = mode == Mode.ITEMS
	_info.visible = not _info.text.is_empty() or mode == Mode.TARGET


func _refresh_order() -> void:
	var battle := _battle()
	if battle == null or battle.is_over():
		_order.text = ""
		return
	var names := PackedStringArray()
	for id: int in battle.turn_order(ORDER_COUNT):
		names.append(_name(id))
	_order.text = ORDER_TEXT % "  >  ".join(names)


func _name(id: int) -> String:
	return String(name_of.call(id)) if name_of.is_valid() else str(id)


func _mark(id: int, kind: SlotMark.Kind) -> void:
	var slot: UnitSlotView = slots.get(id)
	if slot == null:
		return
	slot.set_mark(kind)
	if not _marked.has(slot):
		_marked.append(slot)


## Clears the marks of one kind (NONE: every mark).
func _clear_marks(kind: SlotMark.Kind) -> void:
	for slot: UnitSlotView in _marked.duplicate():
		if not is_instance_valid(slot):
			_marked.erase(slot)
		elif kind == SlotMark.Kind.NONE or slot.mark_kind() == kind:
			slot.set_mark(SlotMark.Kind.NONE)
			_marked.erase(slot)


func _input(event: InputEvent) -> void:
	if mode != Mode.TARGET or not visible or UiNav.top_scope() != self:
		return
	if event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_up"):
		_step_target(-1)
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_down"):
		_step_target(1)
	elif event.is_action_pressed(&"ui_accept"):
		_confirm_target()
	elif event.is_action_pressed(&"ui_cancel"):
		_cancel_target()
	else:
		return
	get_viewport().set_input_as_handled()
