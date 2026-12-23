// Hologramm-Porträt: ein Kopf aus weichen Grundformen, per Raymarching gezeichnet.
// Gemeinsam genutzt von portrait.gdshader (Anzeige) und portrait_3d.gdshader (Brücke).

uniform vec3 tint = vec3(0.4, 0.8, 1.0);
uniform int hair = 1;            // 0 kahl, 1 kurz, 2 Dutt, 3 lang, 4 Locken, 5 Mütze, 6 Seitenscheitel
uniform float beard = 0.0;       // 0 bis 1
uniform float jaw = 1.0;         // Kieferbreite
uniform float face_len = 1.0;    // Gesichtslänge
uniform float nose = 1.0;
uniform float brow = 0.5;        // Brauenstärke
uniform float glasses = 0.0;
uniform float headset = 0.0;
uniform float skin = 0.75;       // Helligkeit der Haut
uniform float hair_tone = 0.3;
uniform float turn = 0.25;
uniform int species = 0;          // 0 Mensch, 1 Selkaner (hoher Schädel, große Augen), 2 Thurr (Hörner, Schuppen), 3 Roboter
uniform int robot = 0;            // Bauart: 0 Androide, 1 Kampfmaschine mit Sehschlitz, 2 Zyklop, 3 altes Gerippe
uniform float visor = 0.0;       // Helm mit leuchtendem Sichtband
uniform float phase = 0.0;
uniform float talk = 0.0;        // 1, solange gesprochen wird

float smin(float a, float b, float k) {
	float h = max(k - abs(a - b), 0.0) / k;
	return min(a, b) - h * h * k * 0.25;
}
float smax(float a, float b, float k) { return -smin(-a, -b, k); }
float ell(vec3 p, vec3 r) {
	float k0 = length(p / r);
	return k0 * (k0 - 1.0) / max(length(p / (r * r)), 0.0001);
}
float cap(vec3 p, vec3 a, vec3 b, float r) {
	vec3 pa = p - a;
	vec3 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)) - r;
}
float ph(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}
float pnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(ph(i), ph(i + vec3(1, 0, 0)), f.x), mix(ph(i + vec3(0, 1, 0)), ph(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(ph(i + vec3(0, 0, 1)), ph(i + vec3(1, 0, 1)), f.x), mix(ph(i + vec3(0, 1, 1)), ph(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float mouth_open(float time) {
	return talk * (0.5 + 0.5 * sin(time * 17.0 + phase)) * (0.6 + 0.4 * sin(time * 7.3)) * 0.05;
}

float rbox(vec3 p, vec3 b, float r) {
	vec3 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
}
vec2 pick(vec2 a, float d, float m) { return d < a.x ? vec2(d, m) : a; }
// Scheibe mit Achse nach vorn
float disc(vec3 p, float r, float h) { return max(length(p.xy) - r, abs(p.z) - h); }

// Roboterkopf. Material 8 Panzerplatte, 9 leuchtend, 10 dunkles Gelenk, 5 blankes Metall
vec2 robot_head(vec3 p, float time) {
	vec3 s = vec3(abs(p.x), p.yz);
	float open = mouth_open(time) * 1.6;
	vec2 res;
	// Hals: Säule mit Ringen und zwei Kolben
	float neck = cap(p, vec3(0, -0.55, -0.16), vec3(0, -1.5, -0.22), 0.21 + 0.022 * sin(p.y * 58.0));
	res = vec2(neck * 0.8, 10.0);
	res = pick(res, cap(s, vec3(0.30, -0.42, -0.10), vec3(0.36, -1.5, -0.10), 0.050), 5.0);
	if (robot == 0) {
		// Glatter Schädel, abgesetzte Gesichtsplatte, runde Linsen
		float skull = ell(p - vec3(0, 0.24, -0.10), vec3(0.68, 0.72, 0.80));
		skull = max(skull, -(abs(p.z - 0.30 + p.y * 0.20) - 0.014));
		float plate = smin(ell(p - vec3(0, 0.06, 0.12), vec3(0.55, 0.66, 0.66)), ell(p - vec3(0, -0.34, 0.24), vec3(0.40 * jaw, 0.40, 0.44)), 0.14);
		plate = smin(plate, cap(p, vec3(0, 0.14, 0.72), vec3(0, -0.18, 0.80), 0.030), 0.10);
		plate = smax(plate, -(length(s - vec3(0.235, 0.05, 0.80)) - 0.150), 0.03);
		plate = max(plate, -(abs(p.y + 0.36) - 0.010));
		res = pick(res, skull * 0.9, 8.0);
		res = pick(res, plate * 0.9, 8.0);
		res = pick(res, smin(ell(p - vec3(0, -0.60 - open, 0.30), vec3(0.30 * jaw, 0.17, 0.32)), length(s - vec3(0.38, -0.44, 0.06)) - 0.10, 0.12), 8.0);
		res = pick(res, length(vec2(length(s.xy - vec2(0.235, 0.05)) - 0.115, s.z - 0.69)) - 0.024, 5.0);
		res = pick(res, length(s - vec3(0.235, 0.05, 0.63)) - 0.092, 9.0);
		res = pick(res, max(abs(s.x - 0.70) - 0.06, length(s.yz - vec2(0.02, -0.06)) - 0.20), 5.0);
	} else if (robot == 1) {
		// Kantiger Kampfhelm, durchgehender Sehschlitz, Kamm und Kühlrippen
		vec3 w = p - vec3(0, 0.16, -0.08);
		float box = rbox(w, vec3(0.62 - 0.12 * smoothstep(0.1, 0.8, w.y), 0.66, 0.74 - 0.18 * smoothstep(0.1, 0.8, w.y)), 0.16);
		box = smax(box, dot(s, normalize(vec3(0.75, 0.0, 0.66))) - 0.80, 0.05);
		box = max(box, -rbox(p - vec3(0, 0.07, 0.72), vec3(0.56, 0.085, 0.24), 0.02));
		res = pick(res, box * 0.8, 8.0);
		res = pick(res, max(rbox(p - vec3(0, 0.07, 0.30), vec3(0.47, 0.055, 0.24), 0.02), -(p.z - 0.05)), 9.0);
		res = pick(res, rbox(p - vec3(0, 0.80, -0.10), vec3(0.045, 0.20, 0.52), 0.03), 5.0);
		vec3 j = p - vec3(0, -0.52 - open, 0.26);
		float chin = smax(rbox(j, vec3(0.42 * jaw, 0.22, 0.42), 0.07), dot(vec3(s.x, j.y, j.z), normalize(vec3(0.7, -0.35, 0.6))) - 0.42, 0.04);
		chin = max(chin, -max(abs(fract(p.x * 9.0) - 0.5) / 9.0 - 0.022, max(abs(j.y) - 0.10, 0.30 - j.z)));
		res = pick(res, chin * 0.8, 8.0);
		res = pick(res, rbox(s - vec3(0.68, 0.10, -0.10), vec3(0.09, 0.24, 0.24), 0.04), 5.0);
		res = pick(res, cap(s, vec3(0.74, 0.30, -0.16), vec3(0.78, 1.02, -0.26), 0.018), 5.0);
	} else if (robot == 2) {
		// Zyklop: eine große Linse, seitliche Klappen
		float skull = smin(ell(p - vec3(0, 0.16, -0.10), vec3(0.72, 0.62, 0.74)), rbox(p - vec3(0, -0.28, 0.0), vec3(0.40 * jaw, 0.36, 0.46), 0.12), 0.16);
		skull = max(skull, -(length(p - vec3(0, 0.12, 0.86)) - 0.34));
		skull = max(skull, -(abs(p.y - 0.56) - 0.010));
		res = pick(res, skull * 0.9, 8.0);
		res = pick(res, length(vec2(length(p.xy - vec2(0, 0.12)) - 0.30, p.z - 0.62)) - 0.050, 5.0);
		res = pick(res, length(vec2(length(p.xy - vec2(0, 0.12)) - 0.17, p.z - 0.64)) - 0.026, 10.0);
		res = pick(res, length(p - vec3(0, 0.12, 0.48)) - 0.155, 9.0);
		res = pick(res, disc(s - vec3(0.36, -0.20, 0.50), 0.055, 0.08), 9.0);
		for (int i = 0; i < 3; i++) res = pick(res, rbox(p - vec3(0, -0.40 - float(i) * 0.085 - open * float(i) * 0.4, 0.47), vec3(0.22, 0.022, 0.04), 0.015), 10.0);
		res = pick(res, rbox(s - vec3(0.76, 0.14, -0.10), vec3(0.05, 0.34, 0.30), 0.04), 8.0);
		res = pick(res, cap(p, vec3(-0.42, 0.60, -0.20), vec3(-0.50, 1.10, -0.26), 0.022), 5.0);
		res = pick(res, length(p - vec3(-0.50, 1.10, -0.26)) - 0.045, 9.0);
	} else {
		// Gerippe: schmaler Schädel, offene Kolben, Zahnleiste
		float skull = ell(p - vec3(0, 0.28, -0.10), vec3(0.60, 0.62, 0.74));
		skull = smin(skull, cap(s, vec3(0.06, 0.20, 0.58), vec3(0.42, 0.24, 0.40), 0.085), 0.08);
		skull = smin(skull, cap(s, vec3(0.44, -0.10, 0.34), vec3(0.16, -0.24, 0.58), 0.055), 0.06);
		skull = smin(skull, rbox(p - vec3(0, -0.22, 0.42), vec3(0.17, 0.13, 0.20), 0.05), 0.08);
		skull = smax(skull, -(length(s - vec3(0.235, 0.05, 0.66)) - 0.155), 0.03);
		skull += 0.010 * smoothstep(0.60, 0.75, pnoise(p * 7.0));
		res = pick(res, skull * 0.85, 8.0);
		res = pick(res, length(s - vec3(0.235, 0.05, 0.47)) - 0.080, 9.0);
		float teeth = rbox(p - vec3(0, -0.385, 0.42), vec3(0.17, 0.045, 0.19), 0.02);
		teeth = max(teeth, -(abs(fract(p.x * 15.0) - 0.5) / 15.0 - 0.006));
		res = pick(res, teeth * 0.8, 5.0);
		float jawb = smin(rbox(p - vec3(0, -0.56 - open, 0.38), vec3(0.24 * jaw, 0.075, 0.22), 0.05), cap(s, vec3(0.24 * jaw, -0.56 - open, 0.30), vec3(0.46, -0.24, -0.02), 0.050), 0.06);
		res = pick(res, jawb, 8.0);
		res = pick(res, cap(s, vec3(0.45, -0.04, 0.10), vec3(0.33, -0.52 - open, 0.24), 0.026), 5.0);
		res = pick(res, max(abs(s.x - 0.60) - 0.05, length(s.yz - vec2(0.04, -0.06)) - 0.17), 5.0);
		if (p.x > 0.0) res = pick(res, max(ell(p - vec3(0, 0.28, -0.10), vec3(0.625, 0.645, 0.765)), rbox(p - vec3(0.32, 0.62, 0.30), vec3(0.17, 0.20, 0.30), 0.02)), 5.0);   // geflickte Platte
	}
	return res;
}

// x: Abstand, y: Material (0 Haut, 1 Haar, 2 Uniform, 3 Auge, 4 Lippe, 5 Metall, 6 Braue, 7 Glas)
vec2 head(vec3 q, float time) {
	if (species == 3) return robot_head(q, time);
	vec3 p = q;
	p.y = p.y > 0.0 ? p.y : p.y / face_len;
	vec3 s = vec3(abs(p.x), p.y, p.z);
	float open = mouth_open(time);
	// Schädel, Gesicht, Kiefer
	float d = ell(p - vec3(0, 0.22, -0.10), vec3(0.70, 0.74, 0.84));
	d = smin(d, ell(p - vec3(0, -0.22, 0.14), vec3(0.54 * jaw, 0.62, 0.56)), 0.28);
	d = smin(d, ell(p - vec3(0, -0.66 - open, 0.36), vec3(0.25 * jaw, 0.17, 0.24)), 0.24);
	d = smin(d, length(s - vec3(0.40 * jaw, -0.46, 0.06)) - 0.12, 0.22);
	// Wangenknochen und Brauenbogen
	d = smin(d, ell(s - vec3(0.36, -0.10, 0.48), vec3(0.17, 0.10, 0.14)), 0.16);
	d = smin(d, cap(s, vec3(0.08, 0.17, 0.70), vec3(0.42, 0.18, 0.52), 0.055), 0.13);
	if (species == 1) {
		// Langer Hinterkopf mit drei Kämmen
		d = smin(d, ell(p - vec3(0, 0.62, -0.34), vec3(0.50, 0.62, 0.72)), 0.30);
		float ridge = min(cap(p, vec3(0, 0.62, 0.50), vec3(0, 1.22, -0.45), 0.045), cap(s, vec3(0.24, 0.52, 0.48), vec3(0.26, 1.08, -0.45), 0.040));
		d = smin(d, ridge, 0.10);
	} else if (species == 2) {
		// Schwerer Brauenwulst, Hörner und Knochenplatten am Kiefer
		d = smin(d, cap(s, vec3(0.0, 0.24, 0.72), vec3(0.50, 0.28, 0.46), 0.10), 0.10);
		d = smin(d, cap(s, vec3(0.42, 0.52, 0.34), vec3(0.72, 0.92, -0.10), 0.13 - 0.09 * clamp((p.y - 0.5) * 2.2, 0.0, 1.0)), 0.08);
		d = smin(d, cap(s, vec3(0.72, 0.92, -0.10), vec3(0.62, 1.16, -0.46), 0.045), 0.05);
		d = smin(d, cap(p, vec3(0, 0.40, 0.62), vec3(0, 0.98, -0.20), 0.055), 0.12);
		d = smin(d, cap(s, vec3(0.42, -0.50, 0.34), vec3(0.62, -0.62, 0.10), 0.055), 0.08);
		d -= 0.012 * smoothstep(0.45, 0.75, pnoise(p * vec3(13, 17, 13))) * smoothstep(0.05, 0.30, abs(p.x) + max(p.y - 0.3, 0.0));
	}
	// Augenhöhlen
	d = smax(d, -ell(s - vec3(0.245, 0.045, 0.80), vec3(0.175, 0.10, 0.17)), 0.12);
	// Nase
	float n = cap(p, vec3(0, 0.10, 0.68), vec3(0, -0.20, 0.86 + 0.06 * nose), 0.052);
	n = smin(n, length(p - vec3(0, -0.215, 0.85 + 0.05 * nose)) - 0.075, 0.07);
	n = smin(n, length(s - vec3(0.078, -0.235, 0.775)) - 0.052, 0.05);
	if (species == 1) {              // nur zwei Nüstern
		d = smax(d, -(length(s - vec3(0.045, -0.20, 0.74)) - 0.026), 0.02);
	} else {
		d = smin(d, n, 0.08);
	}
	// Lippen
	float smile = s.x * s.x * 0.35;
	float up = ell(p - vec3(0, -0.425 + smile, 0.685), vec3(0.185, 0.036, 0.10));
	float low = ell(p - vec3(0, -0.485 + smile - open, 0.672), vec3(0.155, 0.045, 0.10));
	float lips = smin(up, low, 0.012);
	d = smin(d, ell(p - vec3(0, -0.44, 0.52), vec3(0.24, 0.17, 0.20)), 0.12);
	d = smax(d, -ell(p - vec3(0, -0.452 + smile - open * 0.5, 0.74), vec3(0.15, 0.007 + open * 0.8, 0.09)), 0.015);
	// Ohren
	float ear = ell(s - vec3(0.70, -0.02, -0.06), vec3(0.06, 0.17, 0.11));
	ear = smax(ear, -ell(s - vec3(0.75, 0.0, -0.02), vec3(0.03, 0.10, 0.06)), 0.03);
	if (species == 0) d = smin(d, ear, 0.05);
	// Hals
	d = smin(d, cap(p, vec3(0, -0.55, -0.14), vec3(0, -1.5, -0.22), 0.36 * mix(1.0, jaw, 0.6)), 0.14);
	vec2 res = vec2(d, 0.0);
	if (lips < res.x + 0.004) res = vec2(min(lips, res.x), 4.0);
	// Augen und Lider
	vec3 ec = vec3(0.245, 0.035, 0.575);
	float eye = species == 1 ? ell(s - ec - vec3(0.02, 0.01, 0.0), vec3(0.165, 0.125, 0.125)) : length(s - ec) - 0.108;
	if (eye < res.x) res = vec2(eye, 3.0);
	float blink = smoothstep(0.985, 1.0, sin(time * 0.9 + phase * 3.0));
	vec3 lp = s - ec;
	float lid = max(length(lp) - 0.122, -(lp.y - mix(0.030, -0.09, blink) + lp.x * 0.10));
	lid = min(lid, max(length(lp) - 0.119, lp.y + 0.048));
	if (species == 1 && blink < 0.5) lid = 10.0;
	if (lid < res.x) res = vec2(smin(lid, res.x, 0.02), 0.0);
	// Augenbrauen
	float bw = cap(s, vec3(0.115, 0.175, 0.745), vec3(0.385, 0.20, 0.585), 0.012 + 0.020 * brow);
	if (species == 0 && bw < res.x) res = vec2(bw, 6.0);
	// Bart
	if (beard > 0.3) {
		float b = d - (0.018 + 0.05 * beard) - (pnoise(p * vec3(26, 10, 26)) - 0.5) * 0.035;
		float area = smax(p.y + 0.345 - smoothstep(0.28, 0.64, s.x) * 0.42, -(p.z + 0.02), 0.08);
		float hole = ell(p - vec3(0, -0.455, 0.75), vec3(0.17, 0.055, 0.25));
		b = smax(smax(b, area, 0.05), -hole, 0.03);
		b = max(b, -(p.y + 0.98));
		if (b < res.x) res = vec2(b, 1.0);
	}
	// Haare
	float strands = (pnoise(vec3(p.x * 16.0, p.y * 3.0, p.z * 6.0)) - 0.5) * 0.05;
	float shell = ell(p - vec3(0, 0.26, -0.13), vec3(0.76, 0.78, 0.90));
	float front = 0.0;
	float h = 10.0;
	if (hair == 1) {
		front = p.z - 0.60 + (0.62 - p.y) * 1.15 ;
		h = smax(shell + strands * 0.8 + 0.01, front, 0.06);
		h = max(h, -(p.y + 0.12));
	} else if (hair == 2) {
		front = p.z - 0.53 + (0.70 - p.y) * 1.0;
		h = smax(shell + strands * 0.5 + 0.012, front, 0.05);
		h = max(h, -(p.y + 0.34 + p.z * 0.3));
		h = smin(h, ell(p - vec3(0, 0.98, -0.52), vec3(0.30, 0.27, 0.30)) + strands, 0.05);
	} else if (hair == 3) {
		front = p.z - 0.56 + (0.66 - p.y) * 0.85 - smoothstep(0.35, 0.72, s.x) * 0.12;
		h = smax(shell - 0.02 + strands, front, 0.06);
		float side = ell(s - vec3(0.60, -0.42, -0.10), vec3(0.20, 0.86, 0.32)) + strands * 1.3;
		h = smin(h, side, 0.14);
		h = smin(h, ell(p - vec3(0, -0.35, -0.50), vec3(0.60, 0.88, 0.32)) + strands, 0.12);
	} else if (hair == 4) {
		front = p.z - 0.60 + (0.60 - p.y) * 1.2;
		h = smax(shell - 0.02 + (pnoise(p * 11.0) - 0.5) * 0.13, front, 0.06);
		h = max(h, -(p.y + 0.10));
	} else if (hair == 5) {
		front = p.z - 0.40 + (0.55 - p.y) * 1.2;
		h = smax(shell + 0.012 + strands * 0.5, front, 0.05);
		h = max(h, -(p.y + 0.16));
	} else if (hair == 6) {
		front = p.z - 0.64 + (0.60 - p.y) * 1.05 + p.x * 0.10;
		vec3 w = p - vec3(0.12, 0.80, 0.22);
		h = smax(shell + strands * 0.8, front, 0.05);
		h = smin(h, ell(w, vec3(0.50, 0.17, 0.42)) + strands, 0.12);
		h = max(h, -(p.y + 0.14));
	}
	if (h < res.x) res = vec2(h, 1.0);
	if (hair == 5) {              // Schirmmütze
		float c = ell(p - vec3(0, 0.66, -0.08), vec3(0.86, 0.32, 0.92));
		c = max(c, -(p.y - 0.50));
		c = min(c, max(ell(p - vec3(0, 0.50, -0.08), vec3(0.755, 0.80, 0.885)), abs(p.y - 0.46) - 0.08));
		c = min(c, max(ell(p - vec3(0, 0.44 - (p.z - 0.6) * 0.22, 0.62), vec3(0.56, 0.035, 0.44)), -(p.z - 0.55)));
		if (c < res.x) res = vec2(c, 2.0);
		float badge = length(p - vec3(0, 0.63, 0.82)) - 0.075;
		if (badge < res.x) res = vec2(badge, 5.0);
	}
	if (visor > 0.5) {
		// Pilotenhelm: Schale, Wangenschutz und Sichtband
		float shell2 = ell(p - vec3(0, 0.26, -0.12), vec3(0.86, 0.86, 0.98));
		float open2 = ell(p - vec3(0, -0.18, 0.86), vec3(0.52, 0.52, 0.50));
		float helm = smax(max(shell2, -(p.y + 0.42)), -open2, 0.03);
		helm = min(helm, cap(p, vec3(0, 0.98, 0.46), vec3(0, 1.10, -0.60), 0.07));
		helm = min(helm, length((s - vec3(0.84, 0.06, -0.06)) * vec3(1.5, 1, 1)) - 0.17);
		if (helm < res.x) res = vec2(helm, 5.0);
		float band = max(ell(p - vec3(0, 0.10, -0.02), vec3(0.82, 0.74, 0.93)), abs(p.y - 0.055) - 0.135);
		band = max(band, -(p.z - 0.10));
		if (band < res.x) res = vec2(band, 7.0);
	}
	if (glasses > 0.5) {
		vec3 g = s - vec3(0.25, 0.035, 0.755 - s.x * 0.22);
		float ring = length(vec2(length(g.xy * vec2(1.0, 1.25)) - 0.165, g.z)) - 0.014;
		ring = min(ring, cap(s, vec3(0.0, 0.07, 0.80), vec3(0.10, 0.06, 0.77), 0.013));
		ring = min(ring, cap(s, vec3(0.41, 0.05, 0.66), vec3(0.72, 0.05, 0.0), 0.014));
		if (ring < res.x) res = vec2(ring, 5.0);
	}
	if (headset > 0.5) {
		float c = length((p - vec3(0.76, 0.0, -0.05)) * vec3(1.6, 1, 1)) - 0.17;
		c = min(c, cap(p, vec3(0.76, -0.08, 0.05), vec3(0.42, -0.50, 0.68), 0.020));
		c = min(c, length(p - vec3(0.38, -0.51, 0.70)) - 0.045);
		c = min(c, max(abs(length(p - vec3(0, 0.12, -0.08)) - 0.90) - 0.028, max(abs(p.z + 0.08) - 0.05, -(p.y - 0.05))));
		
		if (c < res.x) res = vec2(c, 5.0);
	}
	return res;
}

vec2 scene(vec3 p, float time) {
	float a = turn + sin(time * 0.55 + phase) * 0.07;
	float nod = sin(time * 0.8 + phase * 2.0) * 0.02 + talk * sin(time * 5.0) * 0.012;
	vec3 q = p;
	float w = smoothstep(-1.15, -0.65, p.y);
	a *= w;
	nod *= w;
	q.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q.xz;
	q.yz = mat2(vec2(cos(nod), sin(nod)), vec2(-sin(nod), cos(nod))) * q.yz;
	vec2 r = head(q, time);
	// Uniform mit Stehkragen
	vec3 s = vec3(abs(p.x), p.yz);
	float u = cap(s, vec3(0.0, -1.62, -0.24), vec3(0.92, -1.72, -0.26), 0.36);
	u = smin(u, ell(p - vec3(0, -2.05, -0.16), vec3(1.12, 0.85, 0.56)), 0.25);
	float collar = max(abs(length((p.xz - vec2(0, -0.21)) * vec2(1.0, 0.95)) - 0.42 + (p.y + 1.2) * 0.12) - 0.035, abs(p.y + 1.20) - 0.17);
	collar = max(collar, 0.09 - length(p.xz - vec2(0, 0.24)) );
	u = min(u, collar);
	float seam = max(abs(p.x) - 0.012, -(p.z));
	if (u < r.x) r = vec2(u + (seam < 0.0 ? 0.01 : 0.0), 2.0);
	float rank = max(max(abs(s.x - 0.78) - 0.16, abs(p.z + 0.12) - 0.10), abs(p.y + 1.33 + s.x * 0.06) - 0.03);
	rank = max(rank, u - 0.035);
	if (rank < r.x) r = vec2(rank, 5.0);
	return r;
}

// uv: 0 bis 1, y nach unten. Ergebnis: Farbe und Deckkraft.
vec4 portrait(vec2 uv, float time) {
	// Bildstörungen einer Funkübertragung
	float line = floor(uv.y * 90.0);
	float jit = step(0.985, ph(vec3(line, floor(time * 9.0), phase))) * (ph(vec3(line, floor(time * 14.0), 3.0)) - 0.5) * 0.10;
	uv.x += jit;
	vec2 p = (uv - 0.5) * vec2(2.0, -2.0);
	vec3 ro = vec3(p.x * 1.20, p.y * 1.20 - 0.17, 3.0);
	vec3 rd = normalize(vec3(p.x * 0.06, p.y * 0.06, -1.0));
	float t = 1.6;
	vec2 h = vec2(1.0, 0.0);
	bool hit = false;
	for (int i = 0; i < 56; i++) {
		h = scene(ro + rd * t, time);
		if (h.x < 0.003) { hit = true; break; }
		t += h.x * 0.82;
		if (t > 5.0) break;
	}
	float scan = 0.80 + 0.20 * sin(uv.y * 340.0 - time * 5.0);
	float sweep = exp(-pow((fract(time * 0.16 + phase) * 1.4 - 0.2 - uv.y) * 11.0, 2.0));
	float beam = 0.10 + 0.10 * uv.y + sweep * 0.12;
	vec3 col = tint * beam * scan;
	float alpha = 0.55 * beam * 2.0;
	if (hit) {
		vec3 q = ro + rd * t;
		vec2 e = vec2(0.006, 0.0);
		vec3 n = normalize(vec3(scene(q + e.xyy, time).x - scene(q - e.xyy, time).x,
			scene(q + e.yxy, time).x - scene(q - e.yxy, time).x,
			scene(q + e.yyx, time).x - scene(q - e.yyx, time).x));
		float ao = clamp(scene(q + n * 0.10, time).x / 0.10, 0.0, 1.0) * 0.5 + clamp(scene(q + n * 0.28, time).x / 0.28, 0.0, 1.0) * 0.5;
		float key = max(dot(n, normalize(vec3(-0.55, 0.60, 0.65))), 0.0);
		float fill = max(dot(n, normalize(vec3(0.8, 0.05, 0.45))), 0.0);
		float rim = pow(1.0 - max(n.z, 0.0), 2.6);
		float spec = pow(max(dot(n, normalize(vec3(-0.30, 0.42, 1.0))), 0.0), 34.0);
		float alb = skin;
		float gloss = 0.16;
		int m = int(h.y + 0.5);
		if (m == 1) {
			alb = hair_tone * (0.65 + 0.7 * pnoise(vec3(q.x * 42.0, q.y * 6.0, q.z * 12.0)));
			gloss = 0.22;
		} else if (m == 2) {
			alb = 0.20 + 0.03 * sin(q.x * 160.0);
			gloss = 0.05;
		} else if (m == 3) {
			float a = turn + sin(time * 0.55 + phase) * 0.07;
			vec3 v = q;
			v.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * v.xz;
			vec2 iris = vec2(abs(v.x) - 0.245 + sign(v.x) * sin(a) * 0.05, v.y - 0.035);
			float ir = length(iris);
			if (species == 1) {          // große dunkle Augen
				alb = 0.05;
				ir = 1.0;
			} else {
			alb = mix(species == 2 ? 0.62 : 0.88, 0.30, smoothstep(0.052, 0.046, ir));
			}
			if (species == 2) ir = length(iris * vec2(2.4, 0.5));   // Schlitzpupille
			alb = mix(alb, 0.02, smoothstep(0.024, 0.019, ir));
			gloss = 1.2;
		} else if (m == 4) {
			alb = skin * 0.70;
			gloss = 0.35;
		} else if (m == 5) {
			alb = 0.85;
			gloss = 0.8;
		} else if (m == 7) {
			alb = 0.75 + 0.45 * smoothstep(0.03, 0.0, abs(fract(q.y * 14.0) - 0.5) - 0.42);
			gloss = 1.0;
		} else if (m == 8) {
			alb = skin * (0.62 + 0.10 * pnoise(q * vec3(40.0, 8.0, 40.0)));
			alb *= 1.0 - 0.35 * smoothstep(0.62, 0.80, pnoise(q * 6.0 + phase));   // Abrieb
			gloss = 0.75;
		} else if (m == 9) {
			alb = 1.0;
		} else if (m == 10) {
			alb = 0.10;
			gloss = 0.4;
		} else if (m == 6) {
			alb = hair_tone * 0.7;
		} else {
			alb *= 0.93 + 0.10 * pnoise(q * 30.0);
			// Bartschatten
			float low = smoothstep(-0.30, -0.42, q.y) * smoothstep(-1.0, -0.8, q.y);
			alb *= 1.0 - low * min(beard, 0.3) * (1.2 + 0.8 * pnoise(q * 70.0));
		}
		float lum = alb * (key * 1.15 + fill * 0.32 + 0.16) * (0.35 + 0.65 * ao) + spec * gloss * ao + rim * 0.42;
		vec3 holo = mix(tint * 0.95, vec3(1.0), smoothstep(0.45, 1.25, lum) * 0.65);
		col = holo * lum * 1.25 * (0.72 + 0.28 * scan) + tint * (0.05 + sweep * 0.22);
		alpha = clamp(0.55 + lum, 0.0, 1.0);
		if (m == 9) {             // Augen und Lampen, flackern beim Sprechen leicht mit
			col = mix(vec3(1.0, 0.36, 0.10), vec3(1.0, 0.92, 0.75), pow(max(n.z, 0.0), 3.0)) * (1.25 + 0.35 * talk * sin(time * 17.0 + phase));
			alpha = 1.0;
		}
	}
	float flick = 0.94 + 0.06 * sin(time * 31.0 + phase) * sin(time * 13.0);
	vec2 v = abs(uv - 0.5) * 2.0;
	float edge = smoothstep(1.0, 0.86, v.x) * smoothstep(1.0, 0.86, v.y);
	return vec4(col * flick * edge, alpha * edge);
}
