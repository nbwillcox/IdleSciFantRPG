class_name SpeedRules
extends RefCounted
## Battle speeds unlock by ascending (ARCHITECTURE.md section 6). speed_options lists the tick
## multipliers; speed_unlock_ascensions says how many ascensions each one needs. The first is
## always there, so every run starts at the default speed. Only the tick driver's real-time
## pace follows the chosen speed: offline catch-up and blitz rushes never read it.


## Ascensions speed `index` needs (0 for an index outside the table).
static func unlock_at(index: int, b: BalanceConfig) -> int:
	if index < 0 or index >= b.speed_unlock_ascensions.size():
		return 0
	return b.speed_unlock_ascensions[index]


static func is_unlocked(ascensions: int, index: int, b: BalanceConfig) -> bool:
	return index >= 0 and index < b.speed_options.size() and ascensions >= unlock_at(index, b)


## `index` held to what is unlocked: the nearest unlocked speed at or below it.
static func clamp_index(ascensions: int, index: int, b: BalanceConfig) -> int:
	var i := clampi(index, 0, b.speed_options.size() - 1)
	while i > 0 and not is_unlocked(ascensions, i, b):
		i -= 1
	return i


## The fastest unlocked speed.
static func fastest(ascensions: int, b: BalanceConfig) -> int:
	return clamp_index(ascensions, b.speed_options.size() - 1, b)


## The unlocked speed one step from `index` toward `direction` (+1 faster, -1 slower), or
## `index` itself when there is none.
static func step(ascensions: int, index: int, direction: int, b: BalanceConfig) -> int:
	var i := index + signi(direction)
	while i >= 0 and i < b.speed_options.size():
		if is_unlocked(ascensions, i, b):
			return i
		i += signi(direction)
	return index


## The slowest speed still locked, or -1 when every speed is unlocked.
static func next_locked(ascensions: int, b: BalanceConfig) -> int:
	for i: int in b.speed_options.size():
		if not is_unlocked(ascensions, i, b):
			return i
	return -1
