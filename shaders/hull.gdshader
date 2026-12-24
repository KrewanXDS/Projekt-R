shader_type spatial;
// Prozedurale Panzerung: Platten in drei Größen, Fugen, Schmutz, Fenster, Schäden.

uniform vec3 base_color : source_color = vec3(0.5);
uniform vec3 stripe_color : source_color = vec3(0.1, 0.2, 0.4);
uniform int pattern = 0;         // siehe OutfitDB.PATTERNS
uniform vec3 window_color : source_color = vec3(1.0, 0.8, 0.5);
uniform float ship_length = 600.0;
uniform float detail = 0.7;       // Größe der Platten und Fenster
uniform float damage = 0.0;      // 0 heil, 1 Wrack
uniform float powered = 1.0;
uniform vec3 team_color : source_color = vec3(1.0);
uniform float team_glow = 0.0;    // Lichtsaum in der Farbe der Seite, nur in der Schlacht
uniform sampler2D grime : repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 op;
varying vec3 on;

float hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	op = VERTEX;
	on = NORMAL;
}

// Abstand zur Plattenfuge und Zufallswert der Platte.
vec3 plates(vec2 uv, vec2 cell, float seed) {
	vec2 g = uv / cell;
	g.x += hash2(vec2(floor(g.y), seed)) * 0.8;
	vec2 id = floor(g);
	vec2 f = fract(g);
	float h = hash2(id + seed);
	if (h > 0.55) {                // manche Platten sind noch einmal geteilt
		f.x = fract(f.x * 2.0);
		id.x += 0.37 * floor(fract(g.x) * 2.0);
		cell.x *= 0.5;
	}
	vec2 e = min(f, 1.0 - f) * cell;
	return vec3(min(e.x, e.y), hash2(id * 1.7 + seed), 0.0);
}

void fragment() {
	vec3 an = abs(on);
	vec2 uv;
	float side_face = 0.0;
	vec3 tu;
	vec3 tv;
	if (an.y > an.x && an.y > an.z) { uv = op.zx; tu = vec3(0, 0, 1); tv = vec3(1, 0, 0); }
	else if (an.x > an.z) { uv = op.zy; side_face = 1.0; tu = vec3(0, 0, 1); tv = vec3(0, 1, 0); }
	else { uv = op.xy; side_face = 0.7; tu = vec3(1, 0, 0); tv = vec3(0, 1, 0); }

	// Feinere Teilung lässt die Schiffe so groß wirken, wie sie sind.
	vec2 wuv = uv;
	uv /= detail;
	float px = max(length(dFdx(op)), length(dFdy(op))) / detail;
	vec3 big = plates(uv, vec2(34.0, 17.0), 3.0);
	vec3 mid = plates(uv + 5.3, vec2(11.0, 6.0), 11.0);
	vec3 small = plates(uv + 1.7, vec2(3.4, 2.1), 23.0);
	float near_mid = 1.0 - smoothstep(0.8, 3.0, px);
	float near_small = 1.0 - smoothstep(0.15, 0.8, px);
	float lb = 1.0 - smoothstep(0.14, 0.30 + px, big.x);
	float lm = (1.0 - smoothstep(0.10, 0.22 + px, mid.x)) * near_mid;
	float ls = (1.0 - smoothstep(0.03, 0.09 + px, small.x)) * near_small * step(0.55, mid.y);
	float seam = max(lb, max(lm * 0.8, ls * 0.6));

	float g1 = texture(grime, wuv * 0.0042).r;
	float g2 = texture(grime, wuv * vec2(0.012, 0.045)).r;
	float g3 = texture(grime, uv * 0.11).r;

	vec3 col = base_color;
	col *= 0.80 + 0.30 * big.y;
	col *= mix(1.0, 0.84 + 0.30 * mid.y, near_mid);
	col *= mix(1.0, 0.92 + 0.16 * small.y, near_small);
	col *= mix(0.62, 1.12, smoothstep(0.25, 0.75, g1));
	col *= mix(1.0, 0.72, smoothstep(0.52, 0.8, g2) * 0.8);

	// Bemalung, an den Rändern abgeplatzt
	vec3 rel = op / ship_length;
	float z = rel.z;
	float band = 0.0;
	if (pattern == 0) {
		band = step(abs(z + 0.30), 0.022) + step(abs(z + 0.245), 0.008) + step(abs(z - 0.31), 0.03);
	} else if (pattern == 1) {
		float x = abs(rel.x);
		band = step(x, 0.011) + step(abs(x - 0.022), 0.004) + step(abs(x - 0.075), 0.006);
	} else if (pattern == 2) {
		float edge = z + abs(rel.x) * 0.9;
		band = step(edge, -0.24) + step(abs(edge + 0.215), 0.008) + step(0.42, z);
	} else if (pattern == 3) {
		vec2 q = vec2(rel.z + rel.x * 0.6 + rel.y * 1.7, rel.z * 0.7 - rel.x + rel.y) * 15.0;
		q.x += hash2(vec2(floor(q.y), 5.0)) * 0.9;
		vec2 id = floor(q);
		id.x += 0.5 * step(fract(q.x), fract(q.y));      // schräg geteilt, das ergibt Splitter
		band = step(0.52, hash2(id * 2.0 + 13.0));
	} else if (pattern == 4) {
		band = step(rel.y, -0.004 + 0.02 * step(0.12, z)) + step(abs(z - 0.38), 0.012);
	}
	float chip = smoothstep(0.38, 0.46, g3 * 0.6 + g2 * 0.4);
	col = mix(col, stripe_color * (0.8 + 0.4 * mid.y), clamp(band, 0.0, 1.0) * chip);
	col *= 1.0 - seam * 0.5;

	float rough = clamp(0.42 + 0.28 * big.y - 0.12 * mid.y + 0.25 * (g2 - 0.5), 0.2, 0.9);
	float metal = 0.65;

	// Fensterreihen auf den Seitenflächen
	vec3 emit = vec3(0.0);
	vec2 wc = uv / vec2(2.6, 6.8);
	vec2 wid = floor(wc);
	vec2 wf = fract(wc);
	float row = step(0.60, hash2(vec2(wid.y, 7.0))) * step(0.42, hash2(vec2(floor(wid.x / 14.0), wid.y + 3.0)));
	float lit = step(0.42, hash2(wid + 91.0));
	float win = step(0.22, wf.x) * step(wf.x, 0.78) * step(0.42, wf.y) * step(wf.y, 0.60);
	float wfar = smoothstep(0.5, 2.6, px);
	win = mix(win, 0.035, wfar);
	float w = win * row * lit * step(0.5, side_face);
	emit += window_color * w * (0.7 + hash2(wid)) * 2.6 * powered;
	col = mix(col, vec3(0.02), win * row * step(0.5, side_face) * (1.0 - wfar));

	// Schäden: verkohlte Stellen mit glühenden Rändern
	float dn = g1 * 0.55 + g3 * 0.2 + g2 * 0.25;
	float th = 0.86 - damage * 0.42;
	float burnt = smoothstep(th - 0.06, th, dn) * step(0.01, damage);
	float glow = smoothstep(th - 0.012, th, dn) * (1.0 - smoothstep(th, th + 0.028, dn)) * step(0.01, damage);
	col = mix(col, vec3(0.018, 0.016, 0.015), burnt * 0.93);
	rough = mix(rough, 0.95, burnt);
	metal = mix(metal, 0.1, burnt);
	emit = mix(emit, vec3(0.0), burnt);
	emit += vec3(1.0, 0.25, 0.04) * glow * (2.2 + 1.2 * sin(TIME * 2.0 + g1 * 40.0));

	// Fugen als leichte Kante in der Normalen
	vec2 slope = vec2(big.y - 0.5, mid.y - 0.5) * 0.05 + vec2(g3 - 0.5, g2 - 0.5) * 0.10 * near_mid;
	vec3 n = normalize(on + tu * slope.x + tv * slope.y);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION = emit + team_color * (rim + 0.05) * team_glow * powered * smoothstep(200.0, 900.0, -VERTEX.z);
	AO = 1.0 - seam * 0.5;
}
