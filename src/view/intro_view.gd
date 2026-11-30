extends OverlayPanel
## First-run explainer: a few lines on how the idle loop works, shown once per new run.
## Numbers come from BalanceConfig so the text never drifts from the rules.

const FRAME: Vector2 = Vector2(1100, 620)
const SECONDS_PER_HOUR: int = 3600
const START_TEXT: String = "START"
const PARAGRAPH_GAP: int = 22

var _paragraphs: Array[Label] = []
var _start: Button


func title() -> String:
	return "WELCOME, COMMANDER"


func frame_size() -> Vector2:
	return FRAME


func build() -> void:
	var b := Data.balance
	body.add_theme_constant_override(&"separation", PARAGRAPH_GAP)
	for line: String in [
		"Your squad fights on its own. Each win moves one stage deeper; a wipe sends it back %d stages, where it regroups for %d wins (REGROUP in the top bar) before pushing on." % [b.wipe_knockback, b.regroup_victories],
		"Kills pay gold. Spend it in UPGRADES: hire up to %d units (%d fight at once) and buy permanent upgrades." % [b.roster_max, b.party_size],
		"Gear drops after victories and equips itself when it is better. Open GEAR to swap pieces by hand.",
		"From level %d you can ASCEND: back to stage 1 with a permanent bonus to every stat. %s" % [b.ascension_min_level, _speed_line(b)],
		"The fight goes on while you are away, for up to %d hours." % (b.offline_cap_s / SECONDS_PER_HOUR),
	]:
		var label := Label.new()
		label.text = line
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(FRAME.x - 80.0, 0)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_paragraphs.append(label)
		body.add_child(label)
	var start := Button.new()
	start.text = START_TEXT
	start.size_flags_horizontal = Control.SIZE_SHRINK_END
	start.pressed.connect(close)
	body.add_child(start)
	_start = start
	closed.connect(_on_closed)


## "Ascending also unlocks faster battle speeds: 2x at ascension 1, 4x at ascension 2."
static func _speed_line(b: BalanceConfig) -> String:
	var parts := PackedStringArray()
	for index: int in b.speed_options.size():
		if SpeedRules.unlock_at(index, b) > 0:
			parts.append("%dx at ascension %d" % [b.speed_options[index], SpeedRules.unlock_at(index, b)])
	return "" if parts.is_empty() else "Ascending also unlocks faster battle speeds: %s." % ", ".join(parts)


## The mobile layout wraps to the screen and makes Start a full-width primary button.
func apply_layout() -> void:
	var mobile := Layout.mobile
	for label: Label in _paragraphs:
		label.custom_minimum_size = Vector2(0.0 if mobile else FRAME.x - 80.0, 0)
	_start.size_flags_horizontal = Control.SIZE_FILL if mobile else Control.SIZE_SHRINK_END
	Layout.set_min(_start, Vector2(0, Layout.touch_primary()))


func _on_closed() -> void:
	Game.intro_seen = true
