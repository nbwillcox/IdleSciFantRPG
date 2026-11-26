extends OverlayPanel
## First-run explainer: a few lines on how the idle loop works, shown once per new run.
## Numbers come from BalanceConfig so the text never drifts from the rules.

const FRAME: Vector2 = Vector2(1100, 620)
const SECONDS_PER_HOUR: int = 3600
const START_TEXT: String = "START"
const PARAGRAPH_GAP: int = 22


func title() -> String:
	return "WELCOME, COMMANDER"


func frame_size() -> Vector2:
	return FRAME


func build() -> void:
	var b := Data.balance
	body.add_theme_constant_override(&"separation", PARAGRAPH_GAP)
	for line: String in [
		"Your squad fights on its own. Each win moves one stage deeper; a wipe sends it back %d stages, and it regroups for %d wins before pushing again." % [b.wipe_knockback, b.regroup_victories],
		"Kills pay gold. Spend it in UPGRADES: hire up to %d units (%d fight at once) and buy permanent upgrades." % [b.roster_max, b.party_size],
		"Gear drops after victories and equips itself when it is better. Open GEAR to swap pieces by hand.",
		"From level %d you can ASCEND: back to stage 1 with a permanent bonus to every stat." % b.ascension_min_level,
		"The fight goes on while you are away, for up to %d hours." % (b.offline_cap_s / SECONDS_PER_HOUR),
	]:
		var label := Label.new()
		label.text = line
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(FRAME.x - 80.0, 0)
		body.add_child(label)
	var start := Button.new()
	start.text = START_TEXT
	start.focus_mode = Control.FOCUS_NONE
	start.size_flags_horizontal = Control.SIZE_SHRINK_END
	start.pressed.connect(close)
	body.add_child(start)
	closed.connect(_on_closed)


func _on_closed() -> void:
	Game.intro_seen = true
