class_name GlassPanel
extends Control
## A holo glass background (src/fx/glass.gdshader) filling this control. Add it as the first
## child of a panel; it ignores the mouse. All panels share UiTheme's material, so a scheme or
## density change reaches every one of them at once.

## Extra pixels drawn past each edge (for hosts whose content margins inset this control).
@export var bleed: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	material = UiTheme.glass_material
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_texture_rect(UiTheme.white_texture, Rect2(Vector2(-bleed, -bleed), size + Vector2(bleed, bleed) * 2.0), false)


## Adds a GlassPanel filling `host` (anchored full rect) as its first child.
static func attach(host: Control) -> GlassPanel:
	var glass := GlassPanel.new()
	glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(glass)
	host.move_child(glass, 0)
	return glass
