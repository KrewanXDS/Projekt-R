shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_never;
// Hyperraumtunnel um das Schiff. Flugrichtung ist -Z.

uniform float amount = 0.0;             // 0 normaler Raum, 1 Hyperraum
uniform float flash = 0.0;
varying vec3 dir;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p, float wrap) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec2 a = vec2(mod(i.x, wrap), i.y);
	vec2 b = vec2(mod(i.x + 1.0, wrap), i.y);
	return mix(mix(hash(a), hash(b), f.x), mix(hash(a + vec2(0, 1)), hash(b + vec2(0, 1)), f.x), f.y);
}

void vertex() { dir = VERTEX; }

void fragment() {
	vec3 d = normalize(dir);
	float r = length(d.xy);
	float ang = atan(d.y, d.x) / TAU + 0.5;
	float depth = d.z / max(r, 0.02);           // Lage längs des Tunnels
	float t = TIME;
	float body = noise(vec2(ang * 12.0 + depth * 0.12, depth * 0.7 + t * 2.6), 12.0) * 0.6
		+ noise(vec2(ang * 30.0, depth * 1.3 + t * 5.0), 30.0) * 0.4;
	float s1 = pow(noise(vec2(ang * 150.0, depth * 0.35 + t * 5.5), 150.0), 7.0);
	float s2 = pow(noise(vec2(ang * 340.0, depth * 0.55 + t * 9.0), 340.0), 11.0);
	vec3 col = mix(vec3(0.002, 0.006, 0.030), vec3(0.012, 0.075, 0.30), body * body * 1.5);
	col += vec3(0.35, 0.65, 1.0) * s1 * 0.55 + vec3(0.8, 0.92, 1.0) * s2 * 1.5;
	float ahead = smoothstep(0.75, 0.0, r) * step(d.z, 0.0);
	col = mix(col, vec3(0.22, 0.48, 1.0) * 0.8, ahead * ahead * ahead * 0.7);
	ALBEDO = col + vec3(0.6, 0.8, 1.0) * flash * 2.5;
	ALPHA = clamp(amount + flash * 0.8, 0.0, 1.0);
}
