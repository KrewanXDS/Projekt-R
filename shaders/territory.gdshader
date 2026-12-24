shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Gebiete der Reiche als Karte, nur nach einem Besitzwechsel neu gerechnet. Ein Reich besteht aus Kreisen um seine
// Systeme, Bändern entlang seiner Routen und gefüllten Dreiecken zwischen Nachbarn. So bleiben innen keine Lücken.
// Ausgabe: r Reich, g Abstand zur Grenze (1 = reach), b Grenze zu einem anderen Reich, a laufende Eroberung.

uniform vec4 systems[48];               // x, y in Tischmetern, z Reich (-1 frei), w Eroberung 0 bis 1
uniform int count = 0;
uniform vec4 bands[144];                // Route von xy nach zw
uniform float band_owner[144];
uniform int band_count = 0;
uniform vec4 tri_ab[96];
uniform vec4 tri_c[96];                 // xy dritte Ecke, z Reich
uniform int tri_count = 0;
uniform float reach = 0.2;
uniform float radius = 1.55;

float smin(float a, float b) {
	float h = max(0.22 - abs(a - b), 0.0) / 0.22;
	return min(a, b) - h * h * 0.055;
}

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

float cross2(vec2 a, vec2 b) { return a.x * b.y - a.y * b.x; }

float triangle(vec2 p, vec2 a, vec2 b, vec2 c) {
	vec3 s = vec3(cross2(b - a, p - a), cross2(c - b, p - b), cross2(a - c, p - c)) * sign(cross2(b - a, c - a));
	if (min(s.x, min(s.y, s.z)) >= 0.0) { return 0.0; }
	return min(segment(p, a, b), min(segment(p, b, c), segment(p, c, a)));
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * radius;
	float field[9];                     // je Reich, zuletzt die freien Systeme. Unter 0 gehört der Punkt dazu
	for (int i = 0; i < 9; i++) { field[i] = 9.0; }
	float near = 99.0;
	float siege = 0.0;
	for (int i = 0; i < count; i++) {
		float d = distance(p, systems[i].xy) / reach;
		if (d < near) { near = d; siege = systems[i].w > 0.0 ? 1.0 : 0.0; }
		int o = systems[i].z < -0.5 ? 8 : int(systems[i].z + 0.5);
		field[o] = o == 8 ? min(field[o], d - 0.72) : smin(field[o], d - 1.0);
	}
	for (int i = 0; i < band_count; i++) {
		int o = int(band_owner[i] + 0.5);
		field[o] = smin(field[o], segment(p, bands[i].xy, bands[i].zw) / reach - 0.6);
	}
	for (int i = 0; i < tri_count; i++) {
		int o = int(tri_c[i].z + 0.5);
		field[o] = smin(field[o], triangle(p, tri_ab[i].xy, tri_ab[i].zw, tri_c[i].xy) / reach - 0.5);
	}
	int own = 0;
	for (int i = 1; i < 9; i++) { if (field[i] < field[own]) { own = i; } }
	int other = own == 0 ? 1 : 0;
	for (int i = 0; i < 9; i++) { if (i != own && field[i] < field[other]) { other = i; } }
	float to_other = (field[other] - field[own]) * 0.5;
	float edge = own == 8 ? -1.0 : min(-field[own], to_other);
	float front = own < 8 && other < 8 && field[other] < 0.35 ? 1.0 - smoothstep(0.0, 0.35, to_other) : 0.0;
	if (own == 8) {                     // außerhalb zählt der Abstand zum nächsten Reich, damit der Schein weich ausläuft
		float best = 9.0;
		for (int i = 0; i < 8; i++) { if (field[i] < best) { best = field[i]; own = i; } }
		edge = -max((best - field[8]) * 0.5, best);
	}
	COLOR = vec4(float(own) / 8.0, edge, front, siege);
}
