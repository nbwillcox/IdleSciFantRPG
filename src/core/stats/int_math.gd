class_name IntMath
extends RefCounted
## Integer helpers. The sim never uses floats.

## Percent unit: 100 percent = x1. A unit, not a tunable.
const PERCENT: int = 100


## Floor division: rounds toward negative infinity. GDScript's `/` truncates toward zero.
static func floor_div(a: int, b: int) -> int:
	var q: int = a / b
	if a % b != 0 and (a < 0) != (b < 0):
		q -= 1
	return q


## value x pct / 100, floored.
static func apply_pct(value: int, pct: int) -> int:
	return floor_div(value * pct, PERCENT)


## base + per_step_x100 x steps / 100, floored. Linear growth with fractional slope.
static func linear_x100(base: int, per_step_x100: int, steps: int) -> int:
	return base + floor_div(per_step_x100 * steps, PERCENT)
