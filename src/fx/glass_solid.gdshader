// Solid holo glass (ARCHITECTURE.md section 12): the glass look without reading the screen,
// for always-visible bars (top bar, battle log). A translucent INK tint instead of a blur keeps
// battles free of per-frame screen copies; menus use the frosted glass.gdshader.
shader_type canvas_item;

uniform vec4 accent : source_color = vec4(0.0, 0.941, 1.0, 1.0);
uniform vec4 tint : source_color = vec4(0.043, 0.059, 0.118, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.6;
uniform float border_alpha : hint_range(0.0, 1.0) = 0.28;
uniform float bracket_px = 22.0;
uniform float bracket_width_px = 2.0;
uniform float scan_alpha : hint_range(0.0, 0.2) = 0.035;
uniform float sheen_alpha : hint_range(0.0, 0.3) = 0.07;
uniform float sweep : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 px = max(fwidth(UV), vec2(1e-5));
	vec2 dist = min(UV, 1.0 - UV) / px;
	vec3 col = tint.rgb;
	// Soft light from the top edge, like light caught in the glass.
	col += vec3(1.0) * sheen_alpha * pow(1.0 - UV.y, 3.0);
	// Hairline scanlines, fixed to the screen so they never swim.
	col += accent.rgb * scan_alpha * step(0.5, fract(FRAGCOORD.y / 3.0));
	// Slow diagonal sweep of light.
	float band = fract(UV.x * 0.6 + UV.y * 0.4 - TIME * 0.05);
	col += accent.rgb * sweep * 0.05 * smoothstep(0.0, 0.03, band) * (1.0 - smoothstep(0.03, 0.09, band));
	// Hairline border, brighter along the top.
	float edge = 1.0 - step(1.0, min(dist.x, dist.y));
	col = mix(col, accent.rgb, edge * border_alpha * mix(0.6, 1.4, 1.0 - UV.y));
	// Corner brackets.
	bool corner = dist.x < bracket_px && dist.y < bracket_px;
	bool stroke = dist.x < bracket_width_px || dist.y < bracket_width_px;
	if (corner && stroke) {
		col = mix(col, accent.rgb, 0.95);
	}
	float alpha = mix(0.55, 0.95, density);
	alpha = max(alpha, edge);
	if (corner && stroke) {
		alpha = 1.0;
	}
	COLOR = vec4(col, alpha * COLOR.a);
}
