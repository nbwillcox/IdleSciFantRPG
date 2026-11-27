shader_type canvas_item;
// The boss's final blast bends the picture (ARCHITECTURE.md section 12): a ring around `center`
// (local pixels of this full-rect control) pushes the screen behind it outward at its front and
// pulls it in behind, splitting red and blue slightly. Drawn only while the shockwave runs.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec2 center = vec2(0.0);
uniform float radius = 0.0;
uniform float thickness = 80.0;
uniform float strength = 0.0; // Local pixels at the ring's front.

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	// Screen UV per local pixel, from derivatives (works under any stretch or flip).
	vec2 uv_per_px = vec2(dFdx(SCREEN_UV.x) / max(abs(dFdx(local_pos.x)), 1e-5) * sign(dFdx(local_pos.x)),
		dFdy(SCREEN_UV.y) / max(abs(dFdy(local_pos.y)), 1e-5) * sign(dFdy(local_pos.y)));
	vec2 d = local_pos - center;
	float dist = length(d);
	float x = (dist - radius) / thickness;
	float band = exp(-x * x * 2.5);
	vec2 dir = d / max(dist, 0.001);
	vec2 shift = dir * (strength * x * band) * uv_per_px;
	vec3 c;
	c.r = texture(screen_tex, SCREEN_UV - shift * 1.3).r;
	c.g = texture(screen_tex, SCREEN_UV - shift).g;
	c.b = texture(screen_tex, SCREEN_UV - shift * 0.7).b;
	COLOR = vec4(c, band * step(0.001, strength));
}
