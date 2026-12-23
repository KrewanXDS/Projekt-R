shader_type spatial;
// Weiche Wolkenscheiben, zur Kamera gedreht. Nah an der Kamera werden sie durchsichtig.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec3 tint = vec3(0.5, 0.6, 1.0);
varying flat vec4 data;
varying float dist;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 3.1) * 0.27 + noise(p * 4.4 + 7.7) * 0.15 + noise(p * 9.0) * 0.08;
}

void vertex() {
	data = INSTANCE_CUSTOM;
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = data.x * 6.28 + TIME * (data.y - 0.5) * 0.03;
	p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
	float r = length(p);
	vec2 w = vec2(fbm(p * 1.7 + data.y * 30.0), fbm(p * 1.7 + data.z * 30.0 + 9.0));
	float n = fbm(p * 1.9 + w * 1.6 + data.x * 50.0);
	float body = smoothstep(1.0, 0.15, r + (n - 0.5) * 0.9);
	float dense = smoothstep(0.28, 0.72, n) * body;
	vec3 dark = tint * vec3(0.05, 0.06, 0.09);
	vec3 col = mix(dark, tint * 0.42, smoothstep(0.35, 0.8, n));
	col += tint * vec3(1.0, 0.8, 0.9) * pow(smoothstep(0.55, 0.85, n), 2.0) * 0.35;
	ALBEDO = col;
	ALPHA = dense * 0.42 * smoothstep(150.0, 700.0, dist) * step(r, 1.0);
}
