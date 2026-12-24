shader_type spatial;
// Verkleidung der Brücke: Platten mit Fugen, leichte Unterschiede je Platte, matter Lack.

uniform vec3 base : source_color = vec3(0.3);
uniform float metal = 0.2;
uniform float rough = 0.5;
uniform vec2 cell = vec2(1.6, 0.9);      // Größe einer Platte in Metern
uniform float seam = 1.0;                // 0 ohne Fugen
varying vec3 at;
varying vec3 side;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	at = VERTEX;
	side = NORMAL;
}

void fragment() {
	vec3 a = abs(side);
	vec2 p = a.x > a.y && a.x > a.z ? at.zy : (a.y > a.z ? at.xz : at.xy);
	vec2 g = p / cell + 0.5;
	vec2 id = floor(g);
	vec2 d = (0.5 - abs(fract(g) - 0.5)) * cell;     // Abstand zur nächsten Fuge
	float w = max(fwidth(p.x) + fwidth(p.y), 0.004);
	float near = min(d.x, d.y);
	float fade = clamp(0.05 / w, 0.0, 1.0);          // aus der Ferne keine flimmernden Linien
	float gap = (1.0 - smoothstep(0.008, 0.008 + w, near)) * fade;
	float rim = (1.0 - smoothstep(0.012, 0.05 + w, near)) * fade * (1.0 - gap);
	vec2 bolt = abs(d - vec2(0.07));
	float dot_ = (1.0 - smoothstep(0.012, 0.014 + w, length(bolt))) * fade;
	float tone = mix(1.0, 0.90 + 0.16 * hash(id), seam);
	ALBEDO = base * tone * (1.0 - seam * (0.75 * gap + 0.35 * dot_) + seam * 0.22 * rim);
	METALLIC = metal;
	ROUGHNESS = clamp(rough + seam * (0.3 * gap + 0.08 * (hash(id + 7.0) - 0.5)), 0.05, 1.0);
	SPECULAR = 0.45;
}
