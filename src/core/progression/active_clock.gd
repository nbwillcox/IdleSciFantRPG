class_name ActiveClock
extends RefCounted
## Whether the player is here (the away rule, ARCHITECTURE.md section 21, change 68). Active
## means the game window is focused, the page is visible, and the player gave input within the
## grace time. Everything the endgame adds (rifts, the gauntlet, seasons, expeditions, mastery)
## moves only on this clock; the squad's ordinary fighting never reads it.
##
## Pure: time comes in through advance(), focus and input through the setters. The ActivePlay
## autoload feeds it from the engine.

var focused: bool = true
var visible: bool = true
## Seconds since the last input.
var idle_s: float = 0.0
## Input older than this no longer counts as being here.
var grace_s: float = 0.0

var _carry: float = 0.0 ## Active time not yet handed out as a whole second.


func _init(grace_seconds: float) -> void:
	grace_s = grace_seconds


## A key, a button, a touch, or a click. Mouse movement alone is not input.
func note_input() -> void:
	idle_s = 0.0


func is_active() -> bool:
	return focused and visible and idle_s <= grace_s


## Moves real time on by `delta` seconds. While the player is here and the game is `playing`
## (a run is on, not paused, not catching up), the active clock runs: returns the whole seconds
## it gained, to be added to the save's active_seconds.
func advance(delta: float, playing: bool) -> int:
	idle_s += delta
	if not playing or not is_active():
		return 0
	_carry += delta
	var whole := int(_carry)
	_carry -= whole
	return whole
