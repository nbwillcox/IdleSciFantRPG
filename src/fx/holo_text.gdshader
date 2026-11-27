// Holographic text (title logo): white at the top fading into the accent, a faint chromatic
// split, hairline scanlines, and a slow sweep of light. Works on any Label.
shader_type canvas_item;

uniform vec4 accent : source_color = vec4(0.0, 0.941, 1.0, 1.0);
uniform float height_px = 110.0;
uniform float width_px = 900.0;
uniform float split_px = 1.5;
uniform float sweep : hint_range(0.0, 1.0) = 1.0;

varying vec2 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 texel = TEXTURE_PIXEL_SIZE;
	float a = texture(TEXTURE, UV).a;
	float a_left = texture(TEXTURE, UV - vec2(texel.x * split_px, 0.0)).a;
	float a_right = texture(TEXTURE, UV + vec2(texel.x * split_px, 0.0)).a;
	float t = clamp(local.y / height_px, 0.0, 1.0);
	vec3 col = mix(vec3(1.0), accent.rgb, smoothstep(0.25, 1.0, t));
	// Chromatic fringes: accent on one side, a cool magenta-free white on the other.
	vec3 fringe = accent.rgb * max(a_left - a, 0.0) * 0.8 + vec3(0.85, 0.9, 1.0) * max(a_right - a, 0.0) * 0.5;
	float scan = 0.88 + 0.12 * step(0.5, fract(FRAGCOORD.y / 3.0));
	float band = fract(local.x / width_px * 0.5 - TIME * 0.08);
	float shine = sweep * smoothstep(0.0, 0.04, band) * (1.0 - smoothstep(0.04, 0.12, band));
	col = col * scan + vec3(shine * 0.6);
	float alpha = max(a, max(a_left, a_right) * 0.6) * COLOR.a;
	COLOR = vec4(col * a / max(alpha, 1e-4) + fringe, alpha);
}
