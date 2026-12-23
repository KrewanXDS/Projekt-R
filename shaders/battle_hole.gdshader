shader_type spatial;
// Schwarzes Loch als Scheibe zur Kamera: Schatten, Lichtring und eine schräge Akkretionsscheibe.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;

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

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

// Leuchtdichte der Scheibe bei Radius d und Winkel a
vec3 disk(float d, float a) {
	float band = smoothstep(0.36, 0.42, d) * (1.0 - smoothstep(0.55, 0.98, d));
	float swirl = a * 3.0 + 9.0 * d - TIME * 0.35;
	float n = noise(vec2(d * 26.0, 4.0 + 2.0 * sin(swirl))) * 0.6 + noise(vec2(d * 60.0, 9.0 + 3.0 * cos(swirl))) * 0.4;
	float side = 0.75 + 0.55 * cos(a);
	return mix(vec3(1.0, 0.30, 0.06), vec3(1.0, 0.86, 0.62), smoothstep(0.75, 0.38, d)) * band * (0.35 + n) * side * 2.4;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	// Neigung der Scheibe folgt dem Blickwinkel: von oben rund, von der Seite schmal
	float tilt = clamp(abs(normalize(INV_VIEW_MATRIX[2].xyz).y), 0.13, 1.0);
	vec2 q = vec2(p.x, p.y / tilt);
	float d = length(q);
	float a = atan(q.y, q.x);
	vec3 col = disk(d, a);
	// Über dem Schatten sieht man das umgelenkte Licht der Rückseite
	float arc = 0.40 + (r - 0.29) * 1.6;
	col += disk(arc, atan(p.y, p.x)) * smoothstep(0.275, 0.30, r) * 0.45 * (1.0 - tilt * 0.6);
	float hole = 1.0 - smoothstep(0.265, 0.28, r);
	bool front = p.y < 0.0 ? false : true;
	float keep = front ? 1.0 - tilt * step(d, 0.34) : 0.0;
	col *= mix(1.0, keep, hole);
	col += vec3(1.0, 0.85, 0.65) * exp(-pow((r - 0.287) * 90.0, 2.0)) * 2.0;
	float glow = exp(-r * 4.0) * 0.5 * (1.0 - smoothstep(0.7, 1.0, r));
	col += vec3(1.0, 0.5, 0.2) * glow * (1.0 - hole) * 0.35;
	ALBEDO = col;
	ALPHA = clamp(max(hole, max(col.r, col.b)), 0.0, 1.0) * (1.0 - smoothstep(0.92, 1.0, r));
}
