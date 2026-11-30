class_name OfflineRules
extends RefCounted
## How much time away counts (ARCHITECTURE.md section 14, "Offline"). The time is what the
## device's clock says passed since the save was stamped, held to the cap (offline_cap_s plus
## the Long Watch perk). A clock that went backward, or a stamp that is not a time at all,
## counts as no time away: nothing is played, and the caller stamps the save again so the next
## load measures from now. Pure: the caller supplies both times and the cap.


class Away:
	var away: int = 0 ## Seconds the clock says passed (0 when it cannot be known).
	var played: int = 0 ## Seconds of play that time earns: 0..cap.
	var capped: bool = false ## More time passed than the cap allows; only the cap is played.
	var backward: bool = false ## The clock is earlier than the save's stamp.
	var backward_by: int = 0 ## By how many seconds.
	var invalid: bool = false ## The stamp was missing or not a usable time.

	## True when the save should be stamped again at once (the old stamp cannot be trusted).
	func needs_restamp() -> bool:
		return backward or invalid


## The longest time away worth reporting (a century); longer reads as this.
const MAX_AWAY_S: int = 3153600000


## Measures the time between a save's stamp and now. `last_seen` is whatever the save holds.
static func away(now_unix: float, last_seen: Variant, cap_seconds: int) -> Away:
	var out := Away.new()
	var cap := maxi(0, cap_seconds)
	if not (last_seen is float or last_seen is int):
		out.invalid = true
		return out
	var stamp := float(last_seen)
	if is_nan(stamp) or is_inf(stamp) or stamp < 0.0 or is_nan(now_unix) or is_inf(now_unix):
		out.invalid = true
		return out
	var raw := now_unix - stamp
	if raw < 0.0:
		out.backward = true
		out.backward_by = int(minf(-raw, float(MAX_AWAY_S)))
		return out
	out.away = int(minf(raw, float(MAX_AWAY_S)))
	out.capped = out.away > cap
	out.played = mini(out.away, cap)
	return out


## What a stretch of `seconds` (a frame gap, a dev preview) earns under the cap.
static func stretch(seconds: float, cap_seconds: int) -> Away:
	var out := Away.new()
	if is_nan(seconds) or is_inf(seconds) or seconds <= 0.0:
		return out
	out.away = int(minf(seconds, float(MAX_AWAY_S)))
	out.capped = out.away > maxi(0, cap_seconds)
	out.played = mini(out.away, maxi(0, cap_seconds))
	return out
