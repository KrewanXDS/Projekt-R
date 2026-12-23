shader_type spatial;
render_mode unshaded, shadows_disabled;
// Gestein und Wrackteile in Asteroiden- und Trümmerfeldern. Beleuchtet wie die Planeten, unabhängig von Szenenlichtern.

uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float ambient = 0.05;
uniform vec3 stone_a = vec3(0.10, 0.085, 0.07);
uniform vec3 stone_b = vec3(0.30, 0.26, 0.215);
uniform float metal = 0.0;
uniform float grain = 3.0;           // Muster je Modelleinheit
varying vec3 op;
varying vec3 wn;
varying flat float id;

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
	for (int i = 0; i < 5; i++) { s += a * noise(p); p = p * 2.13 + 3.1; a *= 0.5; }
	return s;
}

void vertex() {
	id = float(INSTANCE_ID % 97);
	op = VERTEX;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = op * grain + id * 1.7;
	float n = fbm(p);
	// Relief aus dem Rauschen, damit die Kanten nicht glatt wirken
	vec3 g = vec3(fbm(p * 2.0 + vec3(0.06, 0, 0)), fbm(p * 2.0 + vec3(0, 0.06, 0)), fbm(p * 2.0 + vec3(0, 0, 0.06))) - fbm(p * 2.0);
	vec3 nn = normalize(normalize(wn) - g * 4.5);
	float day = max(dot(nn, sun_dir), 0.0);
	float crater = smoothstep(0.30, 0.42, noise(p * 1.6 + 7.0));
	vec3 col = mix(stone_a, stone_b, smoothstep(0.3, 0.7, n)) * (0.55 + 0.45 * crater);
	col = mix(col, vec3(0.22, 0.10, 0.05), metal * smoothstep(0.5, 0.65, fbm(p * 1.3 + 20.0)));
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float spec = pow(max(dot(nn, normalize(sun_dir + v)), 0.0), 30.0) * metal * 0.5;
	ALBEDO = col * (ambient + day * 1.25) + spec * day;
}
