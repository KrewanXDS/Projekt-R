shader_type sky;

uniform vec3 nebula_a : source_color = vec3(0.10, 0.22, 0.42);
uniform vec3 nebula_b : source_color = vec3(0.45, 0.14, 0.10);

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
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) { s += a * noise(p); p = p * 2.03 + 7.1; a *= 0.5; }
	return s;
}
vec3 stars(vec3 d, float scale, float density) {
	vec3 p = d * scale;
	vec3 id = floor(p);
	float h = hash(id + 100.0);
	if (h > density) return vec3(0.0);
	vec3 c = id + 0.5 + (vec3(hash(id + 201.0), hash(id + 302.0), hash(id + 403.0)) - 0.5) * 0.6;
	float r = length(cross(d, normalize(c))) * scale;
	float m = pow(hash(id + 504.0), 5.0);
	vec3 tint = mix(vec3(1.0, 0.72, 0.5), vec3(0.65, 0.8, 1.0), hash(id + 605.0));
	return tint * exp(-r * r * 190.0) * (0.25 + 5.0 * m);
}

void sky() {
	vec3 d = EYEDIR;
	vec3 q = d * 2.1 + vec3(3.7, 1.2, 8.0);
	float warp = fbm(q + 4.0);
	float n = fbm(q + warp * 1.6);
	float band = exp(-pow((d.y * 0.85 + d.x * 0.32 - 0.10) * 2.4, 2.0));
	float dust = fbm(q * 2.6 + 11.0);
	vec3 col = vec3(0.0025, 0.0035, 0.007);
	col += nebula_a * pow(smoothstep(0.33, 0.78, n), 1.5) * band * 1.5;
	col += nebula_b * pow(smoothstep(0.42, 0.8, warp), 2.0) * band * 1.3;
	col *= mix(1.0, 0.35, smoothstep(0.45, 0.7, dust) * band);
	if (!AT_CUBEMAP_PASS) {
		vec3 st = stars(d, 90.0, 0.022) + stars(d, 230.0, 0.03 + 0.16 * band) * 0.45;
		col += st * (1.0 - 0.6 * smoothstep(0.5, 0.75, dust) * band);
	}
	if (LIGHT0_ENABLED) {
		float c = clamp(dot(d, LIGHT0_DIRECTION), 0.0, 1.0);
		if (!AT_CUBEMAP_PASS) {
			col += LIGHT0_COLOR * smoothstep(0.99988, 0.99994, c) * 40.0;
		}
		col += LIGHT0_COLOR * (pow(c, 2500.0) * 1.6 + pow(c, 180.0) * 0.10 + pow(c, 14.0) * 0.012);
	}
	COLOR = col;
}
