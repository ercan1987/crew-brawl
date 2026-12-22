shader_type spatial;
// Bodenschatten + Ring in der Spielerfarbe (liegt flach auf der Fläche)
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 ring : source_color = vec4(1.0, 0.6, 0.2, 1.0);
uniform float ring_a = 0.6;
uniform float alpha = 1.0;

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float blob = (1.0 - smoothstep(0.25, 0.75, d)) * 0.42;
	float rg = smoothstep(0.8, 0.84, d) * (1.0 - smoothstep(0.92, 0.96, d)) * ring_a;
	vec3 col = mix(vec3(0.0), ring.rgb, rg / max(rg + blob, 0.001));
	ALBEDO = col;
	ALPHA = clamp(blob + rg, 0.0, 1.0) * alpha;
}
