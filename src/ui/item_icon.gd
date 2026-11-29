class_name ItemIcon
extends Control
## The one picture of a gear piece (ARCHITECTURE.md section 18, "Gear art"): bag rows, worn-slot
## cards and gear tooltips all show a piece through this. A fixed square: nothing it shows
## changes its size, and everything it draws stays inside it.
##
## Layers, back to front:
##  1. the frame, a bevelled chip in the piece's rarity colour;
##  2. artifacts only: a soft dark-red radial glow behind the art, about 22% strong at the centre
##     and gone before the frame;
##  3. the art: the gear base's painted PNG in its own colours (GearArt), or, for a base with no
##     painted art yet, its line icon tinted by rarity;
##  4. artifacts only: a thin #FF445F outline and the artifact emblem in the top-right corner;
##  5. debug builds only: a magenta corner on a piece drawn without painted art.
## Artifact status comes from GearItem.is_artifact() alone (never the art, a colour or a name),
## and the same art serves ordinary and artifact pieces: layers 2 and 4 are UI, not baked in.
## Nothing animates, so reduced motion needs nothing here.

const ARTIFACT_RED: Color = Color("#FF445F")
const GLOW_CORE: Color = Color(0.58, 0.03, 0.10)
const GLOW_ALPHA: float = 0.22
const DIAGNOSTIC: Color = Color(1.0, 0.0, 1.0)
## A line icon fills this share of the square (42 of 64 px, as before the painted art).
const LINE_ICON_SHARE: float = 0.66
const ARTIFACT_WORD: String = "ARTIFACT"

static var _glow: GradientTexture2D

var _px: float = 64.0
var _art: TextureRect
var _overlay: Control
var _tint: Color = Color.WHITE
var _def_id: StringName = &""
var _slot: int = 0
var _artifact: bool = false
var _painted: bool = false
var _empty: bool = true


func _init(px: float = 64.0) -> void:
	name = "ItemIcon"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_art = TextureRect.new()
	_art.name = "Art"
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# The art is 256 px; mipmaps keep it clean at 42-80 px.
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_art)
	_overlay = Control.new()
	_overlay.name = "Overlay"
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_px(px)


## The square's side in px.
func set_px(px: float) -> void:
	_px = px
	custom_minimum_size = Vector2(px, px)
	_apply()


func px() -> float:
	return _px


## Shows `item` (its base's art, its rarity frame, and the artifact layers if it is one).
func show_item(item: GearItem, catalog: Catalog) -> void:
	if item == null:
		show_empty(_slot)
		return
	_empty = false
	_def_id = item.def_id
	_slot = item.slot
	_tint = GearText.rarity_color(item.tier, catalog)
	_artifact = item.is_artifact()
	_apply()


## An empty slot: a quiet frame and the slot's line icon.
func show_empty(slot: int) -> void:
	_empty = true
	_def_id = &""
	_slot = slot
	_tint = RiftStyle.color(Palette.RIFT_BORDER)
	_artifact = false
	_apply()


func is_painted() -> bool:
	return _painted


func artifact_shown() -> bool:
	return _artifact


func diagnostic_shown() -> bool:
	return _diagnostic()


func art_texture() -> Texture2D:
	return _art.texture


func art_modulate() -> Color:
	return _art.self_modulate


## The ARTIFACT badge: the word in a thin red outline, with `extra` after it ("+15% DAMAGE").
## Recognition never rests on colour alone.
static func badge(extra: String, px: int) -> PanelContainer:
	var box := PanelContainer.new()
	box.name = "ArtifactBadge"
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := RiftStyle.box(Color(ARTIFACT_RED, 0.12), Color(ARTIFACT_RED, 0.9), 1, RiftStyle.BEVEL_CHIP)
	style.content_margin_left = 7.0
	style.content_margin_right = 7.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	box.add_theme_stylebox_override(&"panel", style)
	var words := ARTIFACT_WORD if extra.is_empty() else "%s%s%s" % [ARTIFACT_WORD, GearText.SEPARATOR, extra]
	var label := RiftStyle.text(words, RiftStyle.CAPS, px, RiftStyle.color(Palette.RIFT_TEXT))
	label.name = "Words"
	box.add_child(label)
	return box


func _apply() -> void:
	var tex: Texture2D = null if _empty else GearArt.texture(_def_id)
	_painted = tex != null
	var inset := 1.0
	if _painted:
		_art.texture = tex
		_art.self_modulate = Color.WHITE
	else:
		var line_px := _px * LINE_ICON_SHARE
		# Drawn at twice the shown size (the mobile canvas scales it again), as RiftStyle.icon.
		_art.texture = IconSources.texture(GearSort.icon_file(_def_id, _slot), maxf(1.0, snappedf(line_px / 16.0, 0.5)))
		_art.self_modulate = RiftStyle.color(Palette.RIFT_TEXT_2, 0.5) if _empty else _tint
		inset = floorf((_px - line_px) * 0.5)
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.offset_left = inset
	_art.offset_top = inset
	_art.offset_right = -inset
	_art.offset_bottom = -inset
	queue_redraw()
	_overlay.queue_redraw()


func _diagnostic() -> bool:
	return GearArt.diagnostics and not _empty and not _painted


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var border := 0.35 if _empty else 0.45
	draw_style_box(RiftStyle.box(Color(_tint, 0.08), Color(_tint, border), 1, RiftStyle.BEVEL_CHIP), rect)
	if _artifact:
		draw_texture_rect(_glow_texture(), rect.grow(-maxf(2.0, size.x * 0.04)), false, Color(1, 1, 1, GLOW_ALPHA))


func _draw_overlay() -> void:
	var rect := Rect2(Vector2.ZERO, _overlay.size)
	if _artifact:
		var line := 1 if rect.size.x < 72.0 else 2
		_overlay.draw_style_box(RiftStyle.box(Color(0, 0, 0, 0), ARTIFACT_RED, line, RiftStyle.BEVEL_CHIP), rect)
		_draw_emblem(rect)
	if _diagnostic():
		var s := clampf(rect.size.x * 0.22, 8.0, 16.0)
		var bottom := rect.size.y - 1.0
		_overlay.draw_colored_polygon(PackedVector2Array([Vector2(1, bottom - s), Vector2(1 + s, bottom), Vector2(1, bottom)]), DIAGNOSTIC)


## A small rift-shard diamond in the top-right corner: dark inside, red outline, red core.
func _draw_emblem(rect: Rect2) -> void:
	var e := clampf(rect.size.x * 0.2, 9.0, 16.0)
	var c := Vector2(rect.size.x - e * 0.5 - 3.0, e * 0.5 + 3.0)
	var outer := _diamond(c, e * 0.36, e * 0.5)
	_overlay.draw_colored_polygon(outer, Color(0.09, 0.01, 0.03, 0.92))
	var ring := outer.duplicate()
	ring.append(outer[0])
	_overlay.draw_polyline(ring, ARTIFACT_RED, 1.0, true)
	_overlay.draw_colored_polygon(_diamond(c, e * 0.15, e * 0.22), ARTIFACT_RED)


static func _diamond(c: Vector2, half_w: float, half_h: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -half_h), c + Vector2(half_w, 0), c + Vector2(0, half_h), c + Vector2(-half_w, 0)])


## Dark red at the centre, clear at the inscribed circle, so the glow never reaches the frame.
static func _glow_texture() -> GradientTexture2D:
	if _glow == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		gradient.colors = PackedColorArray([Color(GLOW_CORE, 1.0), Color(GLOW_CORE, 0.5), Color(GLOW_CORE, 0.0)])
		_glow = GradientTexture2D.new()
		_glow.gradient = gradient
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(0.5, 0.0)
		_glow.width = 128
		_glow.height = 128
	return _glow
