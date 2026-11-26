class_name BattleLog
extends RichTextLabel
## The last few battle lines, newest at the bottom. Lines may use BBCode colors.

var max_lines: int = 1

var _lines: PackedStringArray = PackedStringArray()


func push_line(line: String) -> void:
	_lines.append(line)
	while _lines.size() > max_lines:
		_lines.remove_at(0)
	text = "\n".join(_lines)


func clear_lines() -> void:
	_lines.clear()
	text = ""


func line_count() -> int:
	return _lines.size()
