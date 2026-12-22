shader_type spatial;
// Blinkende LEDs: UV.x = Zufallswert je LED, UV.y = Tempo
render_mode unshaded, cull_back, depth_draw_opaque;

uniform float dim = 0.0;

void fragment() {
	float on = step(0.45, fract(TIME * (0.6 + UV.y * 2.2) + UV.x * 7.31));
	vec3 col = COLOR.rgb * mix(0.18, 1.3, on);
	ALBEDO = col * (1.0 - dim * 0.5);
}
