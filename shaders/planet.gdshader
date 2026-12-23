shader_type spatial;
render_mode shadows_disabled;

uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
varying vec3 op;
varying vec3 wn;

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
float fbm(vec3 p, int oct) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < oct; i++) { s += a * noise(p); p = p * 2.07 + 3.1; a *= 0.5; }
	return s;
}

void vertex() {
	op = normalize(VERTEX);
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = normalize(op) + 20.0;
	float cont = fbm(p * 2.4, 8);
	float land = smoothstep(0.485, 0.50, cont);
	float relief = fbm(p * 22.0, 6);
	float lat = abs(normalize(op).y);
	vec3 sea = mix(vec3(0.008, 0.03, 0.075), vec3(0.015, 0.085, 0.13), smoothstep(0.40, 0.49, cont));
	vec3 ground = mix(vec3(0.055, 0.085, 0.03), vec3(0.24, 0.17, 0.095), smoothstep(0.35, 0.62, relief + (cont - 0.5) * 1.2));
	ground = mix(ground, vec3(0.17, 0.15, 0.13), smoothstep(0.56, 0.66, cont));
	vec3 col = mix(sea, ground * (0.6 + relief * 0.8), land);
	col = mix(col, vec3(0.75, 0.8, 0.85), smoothstep(0.88, 0.95, lat + (relief - 0.5) * 0.22));
	vec3 cp = p * 3.4;
	float swirl = fbm(cp * 1.4 + 9.0, 4);
	float cl = fbm(cp * vec3(1.0, 1.9, 1.0) + swirl * 1.9, 8);
	float cloud = smoothstep(0.47, 0.72, cl);
	col = mix(col, vec3(0.80, 0.83, 0.87), cloud * 0.95);

	vec3 n = normalize(wn);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float ndl = dot(n, sun_dir);
	float day = smoothstep(-0.10, 0.28, ndl) * max(ndl + 0.10, 0.0);
	float fres = pow(1.0 - max(dot(n, v), 0.0), 2.6);
	vec3 lit = col * day * 1.05;
	lit += vec3(1.0, 0.35, 0.12) * exp(-pow((ndl - 0.03) * 11.0, 2.0)) * 0.035 * (0.4 + cloud);
	lit += vec3(0.22, 0.48, 1.0) * fres * smoothstep(-0.15, 0.35, ndl) * 0.5;
	vec3 h = normalize(sun_dir + v);
	lit += vec3(1.0, 0.9, 0.7) * pow(max(dot(n, h), 0.0), 160.0) * (1.0 - land) * (1.0 - cloud) * day * 1.4;
	float city = smoothstep(0.66, 0.80, noise(p * 260.0)) * smoothstep(0.50, 0.68, fbm(p * 11.0, 5)) * (0.4 + noise(p * 90.0));
	lit += vec3(1.0, 0.62, 0.26) * city * land * (1.0 - cloud) * smoothstep(0.06, -0.12, ndl) * 0.9;
	ALBEDO = vec3(0.0);
	SPECULAR = 0.0;
	ROUGHNESS = 1.0;
	EMISSION = lit;
}
