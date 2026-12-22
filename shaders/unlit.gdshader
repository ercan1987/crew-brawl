shader_type spatial;
// Ungeschattet: Vertexfarbe direkt (Himmel, Leuchtflächen, Fenster)
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform vec4 tint : source_color = vec4(1.0);
uniform float dim = 0.0;

void fragment() {
	ALBEDO = COLOR.rgb * tint.rgb * (1.0 - dim * 0.62);
}
