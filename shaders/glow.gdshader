shader_type spatial;
// Additives Licht (Scheinwerferkegel, Lichthöfe). Alpha der Vertexfarbe = Stärke.
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

uniform float amt = 1.0;
uniform float dim = 0.0;

void fragment() {
	ALBEDO = COLOR.rgb * COLOR.a * amt * (1.0 - dim * 0.8);
}
