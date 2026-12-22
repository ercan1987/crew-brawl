shader_type spatial;
// Comic-Umriss: aufgeblasene Rückseiten in Tinte
render_mode unshaded, cull_front, depth_draw_always, blend_mix;

uniform vec4 ink : source_color = vec4(0.07, 0.05, 0.1, 1.0);
uniform float width = 2.4;
uniform vec4 tint : source_color = vec4(1.0);
uniform float dim = 0.0;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = ink.rgb * tint.rgb * (1.0 - dim * 0.62);
	ALPHA = tint.a;
}
