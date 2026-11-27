class_name FxDraw
extends RefCounted
## Drawing kit for the battle effects (ARCHITECTURE.md section 12). Everything is drawn from a
## few soft white textures, tinted and blended additively by the calling control, so light
## builds up where effects overlap: a glow (a hot core with a long, soft falloff), a spark (a
## solid core with a short falloff, so thin streaks stay visible), and a wide and a thin ring
## (a soft band near the edge, for shockwaves). They are built once from gradients on first use,
## so no image ships, and the quad buffers are reused, so drawing allocates nothing.

const GLOW_SIZE: int = 128
const RING_SIZE: int = 256
## Where the ring texture is brightest, as a share of its half size.
const RING_PEAK: float = 0.86
const MIN_ALPHA: float = 0.004
## Texture coordinates: the whole glow (a soft ellipse), its cross-section only (a soft strip,
## brightest along the middle), and its right half (a beam fading away from its origin).
const UV_FULL: PackedVector2Array = [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)]
const UV_STRIP: PackedVector2Array = [Vector2(0.5, 0.0), Vector2(0.5, 0.0), Vector2(0.5, 1.0), Vector2(0.5, 1.0)]
const UV_BEAM: PackedVector2Array = [Vector2(0.5, 0.0), Vector2(0.98, 0.0), Vector2(0.98, 1.0), Vector2(0.5, 1.0)]

static var _glow_texture: GradientTexture2D
static var _spark_texture: GradientTexture2D
static var _ring_texture: GradientTexture2D
static var _thin_ring_texture: GradientTexture2D
static var _pts := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
static var _cols := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])


static func glow_texture() -> Texture2D:
	if _glow_texture == null:
		_glow_texture = _radial(GLOW_SIZE, [0.0, 0.07, 0.2, 0.42, 0.7, 1.0], [1.0, 0.86, 0.48, 0.17, 0.04, 0.0])
	return _glow_texture


static func spark_texture() -> Texture2D:
	if _spark_texture == null:
		_spark_texture = _radial(GLOW_SIZE, [0.0, 0.3, 0.55, 0.8, 1.0], [1.0, 0.95, 0.6, 0.15, 0.0])
	return _spark_texture


static func ring_texture() -> Texture2D:
	if _ring_texture == null:
		_ring_texture = _radial(RING_SIZE, [0.0, 0.62, 0.78, RING_PEAK, 0.94, 1.0], [0.0, 0.0, 0.55, 1.0, 0.22, 0.0])
	return _ring_texture


## A ring with a narrow band, for wide shockwaves (the same RING_PEAK).
static func thin_ring_texture() -> Texture2D:
	if _thin_ring_texture == null:
		_thin_ring_texture = _radial(RING_SIZE, [0.0, 0.76, 0.83, RING_PEAK, 0.9, 1.0], [0.0, 0.0, 0.45, 1.0, 0.12, 0.0])
	return _thin_ring_texture


## A soft round glow reaching `radius` px (`flat` scales its height: < 1 lays it on the ground).
static func glow(ci: CanvasItem, at: Vector2, radius: float, color: Color, flat: float = 1.0) -> void:
	if radius <= 0.0 or color.a <= MIN_ALPHA:
		return
	var half := Vector2(radius, radius * flat)
	ci.draw_texture_rect(glow_texture(), Rect2(at - half, half * 2.0), false, color)


## A soft ring brightest at `radius` px (`flat` scales its height: < 1 lays it on the ground).
static func ring(ci: CanvasItem, at: Vector2, radius: float, color: Color, flat: float = 1.0, thin: bool = false) -> void:
	if radius <= 0.0 or color.a <= MIN_ALPHA:
		return
	var half := Vector2(radius, radius * flat) / RING_PEAK
	ci.draw_texture_rect(thin_ring_texture() if thin else ring_texture(), Rect2(at - half, half * 2.0), false, color)


## A streak from `from` to `to`, `width` px across: a solid spark core with soft ends and edges
## (`soft` uses the glow instead: brightest at its middle, fading along its length).
static func streak(ci: CanvasItem, from: Vector2, to: Vector2, width: float, color: Color, soft: bool = false) -> void:
	var along := to - from
	if along.length_squared() < 0.25 or color.a <= MIN_ALPHA or width <= 0.0:
		return
	var n := along.orthogonal().normalized() * (width * 0.5)
	_pts[0] = from + n
	_pts[1] = to + n
	_pts[2] = to - n
	_pts[3] = from - n
	_cols.fill(color)
	ci.draw_primitive(_pts, _cols, UV_FULL, glow_texture() if soft else spark_texture())


## A soft flare centered on `at`, `length` px long, along `angle`: brightest at its middle.
static func flare(ci: CanvasItem, at: Vector2, angle: float, length: float, width: float, color: Color) -> void:
	var half := Vector2.from_angle(angle) * (length * 0.5)
	streak(ci, at - half, at + half, width, color, true)


## A four-point glint: a long and a short flare crossing at `at`.
static func glint(ci: CanvasItem, at: Vector2, length: float, width: float, angle: float, color: Color) -> void:
	flare(ci, at, angle, length, width, color)
	flare(ci, at, angle + PI * 0.5, length * 0.55, width, color)


## A light beam from `origin` along unit `dir`: `near` px wide at the origin and `far` px wide at
## the end, fading along its length and toward its edges.
static func beam(ci: CanvasItem, origin: Vector2, dir: Vector2, length: float, near: float, far: float, color: Color) -> void:
	if length <= 0.0 or color.a <= MIN_ALPHA:
		return
	var n := dir.orthogonal()
	var end := origin + dir * length
	_pts[0] = origin + n * (near * 0.5)
	_pts[1] = end + n * (far * 0.5)
	_pts[2] = end - n * (far * 0.5)
	_pts[3] = origin - n * (near * 0.5)
	_cols.fill(color)
	ci.draw_primitive(_pts, _cols, UV_BEAM, glow_texture())


## One segment of a soft strip: `a_out`/`a_in` and `b_out`/`b_in` are its edges at each end. It is
## brightest along its middle (`solid` keeps a solid core) and colored `ca` to `cb` along its length.
static func strip(ci: CanvasItem, a_out: Vector2, a_in: Vector2, b_out: Vector2, b_in: Vector2, ca: Color, cb: Color, solid: bool = false) -> void:
	if ca.a <= MIN_ALPHA and cb.a <= MIN_ALPHA:
		return
	_pts[0] = a_out
	_pts[1] = b_out
	_pts[2] = b_in
	_pts[3] = a_in
	_cols[0] = ca
	_cols[1] = cb
	_cols[2] = cb
	_cols[3] = ca
	ci.draw_primitive(_pts, _cols, UV_STRIP, spark_texture() if solid else glow_texture())


## The outline of a regular `sides`-gon of `radius` px turned by `angle` (`flat` scales its height).
static func polygon(ci: CanvasItem, at: Vector2, sides: int, radius: float, angle: float, width: float, color: Color, flat: float = 1.0) -> void:
	if color.a <= MIN_ALPHA or radius <= 0.0:
		return
	var prev := _corner(at, radius, angle, flat)
	for s: int in sides:
		var next := _corner(at, radius, angle + TAU * (s + 1) / sides, flat)
		ci.draw_line(prev, next, color, width, true)
		prev = next


static func _corner(at: Vector2, radius: float, angle: float, flat: float) -> Vector2:
	var p := Vector2.from_angle(angle) * radius
	return at + Vector2(p.x, p.y * flat)


## `color` with its alpha scaled by `alpha` (clamped to 0..1).
static func fade(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, color.a * clampf(alpha, 0.0, 1.0))


## Ease out: fast start, gentle stop (u clamped to 0..1).
static func ease_out(u: float) -> float:
	var v := 1.0 - clampf(u, 0.0, 1.0)
	return 1.0 - v * v * v


static func _radial(size: int, offsets: Array[float], alphas: Array[float]) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(offsets)
	var colors := PackedColorArray()
	for a: float in alphas:
		colors.append(Color(1.0, 1.0, 1.0, a))
	gradient.colors = colors
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = size
	texture.height = size
	return texture
