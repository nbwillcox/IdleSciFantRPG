class_name GlassPanel
extends Control
## A holo glass background (src/fx/glass.gdshader) filling this control. Add it as the first
## child of a panel; it ignores the mouse. All panels share UiTheme's material, so a scheme or
## density change reaches every one of them at once.

## Extra pixels drawn past each edge (for hosts whose content margins inset this control).
@export var bleed: float = 0.0
## Frosted panels blur what is behind them (menus). Solid ones use a translucent tint and never
## read the screen (always-visible bars), which keeps battles cheap and WebGL-safe.
@export var frosted: bool = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pick_material()
	Settings.changed.connect(_on_setting_changed)
	resized.connect(queue_redraw)


## Reduce effects swaps the blur for the plain glass (no screen read).
func _pick_material() -> void:
	var blur := frosted and not Settings.get_bool(Settings.REDUCE_EFFECTS)
	material = UiTheme.glass_material if blur else UiTheme.glass_solid_material


func _on_setting_changed(key: StringName) -> void:
	if key == Settings.REDUCE_EFFECTS:
		_pick_material()


func _draw() -> void:
	draw_texture_rect(UiTheme.white_texture, Rect2(Vector2(-bleed, -bleed), size + Vector2(bleed, bleed) * 2.0), false)


## Adds a GlassPanel filling `host` (anchored full rect) as its first child.
static func attach(host: Control) -> GlassPanel:
	var glass := GlassPanel.new()
	glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(glass)
	host.move_child(glass, 0)
	return glass
