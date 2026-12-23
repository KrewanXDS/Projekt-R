shader_type spatial;
// Fels: grobe Form kommt aus dem Netz, Körnung, Staub und Risse von hier.

varying vec3 op;
varying float big;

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
float height(vec3 p, float fine) {
	return noise(p * 7.0) * 0.5 + noise(p * 17.0) * 0.28 + (noise(p * 41.0) * 0.16 + noise(p * 97.0) * 0.08) * fine;
}

void vertex() {
	op = VERTEX;
	big = length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec3 p = op + 7.3;
	float px = max(length(dFdx(op)), length(dFdy(op)));
	float fine = 1.0 - smoothstep(0.004, 0.03, px);
	float h = height(p, fine);
	// Bildraumableitung der Höhe ergibt die feine Körnung im Licht
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * big * 0.11;
	vec3 bent = abs(det) * NORMAL - g;
	if (dot(bent, bent) > 1e-16) {      // winzige Steine in der Ferne haben keine brauchbare Ableitung
		NORMAL = normalize(bent);
	}
	float dust = smoothstep(0.35, 0.65, noise(p * 2.3));
	vec3 col = mix(vec3(0.085, 0.075, 0.068), vec3(0.21, 0.185, 0.16), dust);
	col *= 0.55 + 0.9 * h;
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	AO = 0.5 + 0.5 * smoothstep(0.25, 0.55, h);
}
