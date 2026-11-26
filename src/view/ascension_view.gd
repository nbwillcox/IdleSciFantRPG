extends OverlayPanel
## Ascension screen: requirement, what resets and what stays, the bonus, and a two-step
## confirm. The rules (can_ascend, stat_pct) come from core; this view sends Game.ascend().

const CONFIRM_TEXT: String = "CONFIRM: ASCEND NOW"
const ASCEND_TEXT: String = "ASCEND"
const RESETS_TEXT: String = "Resets: unit levels and XP, all gear, and the stage counter (back to 1)."
const KEEPS_TEXT: String = "Keeps: your roster, unlocked environments, gold, and every ascension bonus."

var _status: Label
var _bonus: Label
var _lore: Label
var _button: Button
var _armed: bool = false


func title() -> String:
	return "ASCENSION"


func build() -> void:
	_status = _label(&"SubHeader")
	_bonus = _label(&"NameLabel")
	body.add_child(_status)
	body.add_child(_bonus)
	var resets := _label(&"Small")
	resets.text = RESETS_TEXT
	body.add_child(resets)
	var keeps := _label(&"Small")
	keeps.text = KEEPS_TEXT
	body.add_child(keeps)
	var card := PanelContainer.new()
	card.theme_type_variation = &"CardPanel"
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(card)
	_lore = _label(&"LogLabel")
	_lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lore.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lore.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(_lore)
	_button = Button.new()
	_button.focus_mode = Control.FOCUS_NONE
	_button.custom_minimum_size = Vector2(0, 72)
	_button.pressed.connect(_on_pressed)
	body.add_child(_button)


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
	_bonus.text = "All stats: +%d%% now, +%d%% after ascending." % [
		AscensionRules.stat_pct(count, b) - IntMath.PERCENT, AscensionRules.stat_pct(count + 1, b) - IntMath.PERCENT]
	_lore.text = Game.ascension_lore(count + 1)
	_button.disabled = not ready
	_button.text = CONFIRM_TEXT if _armed and ready else ASCEND_TEXT


func _on_pressed() -> void:
	if not _armed:
		_armed = true
		refresh()
		return
	_armed = false
	Game.ascend()
	close()


func _label(variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	return label
