shader_type spatial;
// Foto-Kopf: ungeschattet, weiche Kanten, schreibt keine Tiefe (der vordere Arm darf darüber)
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float flash = 0.0;
uniform float dim = 0.0;

void fragment() {
	vec4 t = texture(tex, UV);
	vec3 col = mix(t.rgb * tint.rgb, vec3(1.0, 0.95, 0.95), flash * 0.5);
	ALBEDO = col * (1.0 - dim * 0.62);
	ALPHA = t.a * tint.a;
}
