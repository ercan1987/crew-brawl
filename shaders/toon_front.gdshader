shader_type spatial;
// Cel-Shading ohne Lichtquellen: Licht wird hier berechnet (schnell im Browser, gleicher Look überall)
render_mode unshaded, cull_back, depth_draw_always, blend_mix;

uniform vec3 key_dir = vec3(-0.45, 0.8, 0.55);
uniform vec4 key_col : source_color = vec4(1.0, 0.95, 0.88, 1.0);
uniform vec4 amb_top : source_color = vec4(0.62, 0.64, 0.82, 1.0);
uniform vec4 amb_bot : source_color = vec4(0.36, 0.3, 0.42, 1.0);
uniform vec4 rim_col : source_color = vec4(1.0, 0.72, 0.35, 1.0);
uniform float rim_amt = 0.55;
uniform float key_amt = 0.62;
uniform vec4 tint : source_color = vec4(1.0);
uniform float flash = 0.0;
uniform float dim = 0.0;

varying vec3 wn;
varying vec3 wp;

void vertex() {
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 nn = normalize(wn);
	vec3 L = normalize(key_dir);
	float ndl = dot(nn, L);
	float lit = smoothstep(-0.04, 0.04, ndl);
	float hi = smoothstep(0.86, 0.9, ndl);
	vec3 amb = mix(amb_bot.rgb, amb_top.rgb, nn.y * 0.5 + 0.5);
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	float rim = 1.0 - max(dot(nn, V), 0.0);
	rim = smoothstep(0.58, 0.66, rim) * clamp(0.3 - nn.y * 0.2 + max(-dot(nn.xz, L.xz), 0.0), 0.0, 1.0);
	vec3 base = COLOR.rgb * tint.rgb;
	vec3 col = base * (amb + key_col.rgb * lit * key_amt) + key_col.rgb * hi * 0.08 * lit + rim_col.rgb * rim * rim_amt;
	col = mix(col, vec3(1.0, 0.95, 0.95), flash);
	col *= 1.0 - dim * 0.62;
	ALBEDO = col;
	ALPHA = tint.a;
}
