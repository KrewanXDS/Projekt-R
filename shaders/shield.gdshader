shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 hits[6];       // xyz: Richtung auf der Einheitskugel, w: Stärke
uniform vec3 tint = vec3(0.3, 0.6, 1.0);
uniform vec3 radii = vec3(100.0);   // Halbachsen des Schilds, damit Treffer auf jedem Schiff gleich groß sind
varying vec3 dir;

void vertex() {
	dir = normalize(VERTEX);
}

float hex(vec2 p) {
	p = abs(fract(p) - 0.5);
	return smoothstep(0.40, 0.5, max(p.x * 0.866 + p.y * 0.5, p.y));
}

void fragment() {
	vec3 d = normalize(dir);
	float a = 0.0;
	float reach = clamp(radii.z * 0.9, 70.0, 270.0);
	for (int i = 0; i < 6; i++) {
		if (hits[i].w <= 0.0) continue;
		float ang = length((d - hits[i].xyz) * radii) / reach;
		float age = 1.0 - hits[i].w;
		a += hits[i].w * (exp(-ang * ang * 26.0) * 0.9 + exp(-pow((ang - age * 0.75) * 11.0, 2.0)) * 0.35 * hits[i].w);
	}
	a *= mix(0.12, 1.0, smoothstep(40.0, 320.0, length(VERTEX)));   // dicht davor nimmt der Schild nicht die Sicht
	if (a < 0.004) discard;
	vec3 p = d * radii / clamp(radii.z * 0.05, 5.0, 14.0);
	vec3 n = abs(d / radii);          // Richtung der Schildfläche
	vec2 uv = n.y > max(n.x, n.z) ? p.xz : (n.x > n.z ? p.zy : p.xy);
	a *= 0.45 + hex(uv) * 1.1;
	ALBEDO = tint * 3.0;
	ALPHA = clamp(a, 0.0, 0.9);
}
