shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, blend_mix;
// Gaswolke in einer Einheitskugel, in wenigen Schritten durchleuchtet.

uniform vec3 tint_a = vec3(0.65, 0.16, 0.42);
uniform vec3 tint_b = vec3(0.12, 0.38, 0.75);
uniform float seed = 0.0;
uniform float strength = 1.0;
uniform float dense = 1.0;        // kleine Fassung auf der Karte: dichter und heller
varying vec3 op;
varying vec3 eye;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec3 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 3.1) * 0.27 + noise(p * 4.3 + 7.7) * 0.15 + noise(p * 8.9 + 1.3) * 0.08;
}

void vertex() {
	op = VERTEX;
	eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

void fragment() {
	vec3 rd = normalize(op - eye);
	float b = dot(eye, rd);
	float disc = b * b - dot(eye, eye) + 1.0;
	if (disc <= 0.0) { discard; }
	float t0 = max(-b - sqrt(disc), 0.0);
	float t1 = -b + sqrt(disc);
	const int STEPS = 14;
	float dt = (t1 - t0) / float(STEPS);
	float jitter = fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584))));
	vec3 col = vec3(0.0);
	float left = 1.0;
	for (int i = 0; i < STEPS; i++) {
		vec3 p = eye + rd * (t0 + (float(i) + jitter) * dt);
		float r = length(p * vec3(1.0, 1.5, 1.0));
		vec3 q = p * 2.2 + seed;
		float warp = noise(q * 0.8 + 11.0);
		float d = smoothstep(0.48, 0.78, fbm(q + warp * 1.6) + 0.04 * dense) * smoothstep(1.0, 0.25, r);
		float a = 1.0 - exp(-d * dt * 2.3 * dense);
		vec3 c = mix(tint_b, tint_a, smoothstep(0.25, 0.75, noise(q * 0.9 + 4.0)));
		c += vec3(1.0, 0.75, 0.6) * exp(-r * r * 22.0) * 0.35;
		col += left * a * c * c * 1.1;
		left *= 1.0 - a;
	}
	float alpha = 1.0 - left;
	ALBEDO = col / max(alpha, 0.001) * strength;
	ALPHA = alpha * 0.92;
}
