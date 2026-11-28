class_name BattleLog
extends RichTextLabel
## The last few battle lines, newest at the bottom. Lines may use BBCode colors.

var max_lines: int = 1
## How many of the newest lines show (0 = all of them). The mobile layout's one-line ticker
## shows 1 until the player taps it open.
var tail: int = 0:
	set(value):
		tail = value
		_render()

var _lines: PackedStringArray = PackedStringArray()


func push_line(line: String) -> void:
	_lines.append(line)
	while _lines.size() > max_lines:
		_lines.remove_at(0)
	_render()


func clear_lines() -> void:
	_lines.clear()
	text = ""


func _render() -> void:
	var from := maxi(0, _lines.size() - tail) if tail > 0 else 0
	text = "\n".join(_lines.slice(from))


func line_count() -> int:
	return _lines.size()
