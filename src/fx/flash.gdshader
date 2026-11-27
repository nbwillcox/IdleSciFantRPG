shader_type canvas_item;
// Unit sprite effects. Hit flash: blends a sprite toward white without touching its alpha.
// Boss defeat (ARCHITECTURE.md section 12): `burn` tints it toward red, then `dissolve` erases
// it from the top down, with a hot scanline band at the cut. The cut runs in the control's
// local pixels from cut_top (above the art) to cut_bottom (below the ground ring).

uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float burn : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float cut_top = 0.0;
uniform float cut_bottom = 1.0;
uniform vec4 burn_color : source_color = vec4(1.0, 0.14, 0.1, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.78, 0.45, 1.0);

const float BAND_PX = 36.0;
const float LINE_PX = 3.0;

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 rgb = mix(c.rgb, burn_color.rgb * (0.3 + 0.95 * lum), burn * 0.85);
	rgb = mix(rgb, vec3(1.0), flash);
	float a = c.a;
	if (dissolve > 0.0) {
		float cut = mix(cut_top - BAND_PX, cut_bottom, dissolve);
		float y = local_pos.y;
		if (y < cut) {
			a = 0.0;
		} else if (y < cut + BAND_PX) {
			a *= mod(floor(y / LINE_PX), 2.0);
			rgb = mix(rgb, edge_color.rgb, 0.65);
		}
	}
	COLOR = vec4(rgb, a);
}
