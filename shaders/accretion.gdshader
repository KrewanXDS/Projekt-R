shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Leuchtende Gasscheibe um ein Schwarzes Loch. Die Fläche reicht von -1 bis 1, das Loch hat den Radius hole.

uniform float hole = 0.30;
uniform float strength = 1.0;
varying vec2 pos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { pos = VERTEX.xz; }

void fragment() {
	float r = length(pos);
	if (r > 1.0 || r < hole * 1.12) { discard; }
	float k = (r - hole * 1.12) / (1.0 - hole * 1.12);
	float ang = atan(pos.y, pos.x) + 2.6 / (r + 0.12) - TIME * 0.12 / (r + 0.1);
	vec2 c = vec2(cos(ang), sin(ang));
	float swirl = noise(c * 2.5 + r * 9.0) * 0.6 + noise(c * 6.0 + r * 26.0) * 0.4;
	float a = pow(1.0 - k, 1.7) * smoothstep(0.0, 0.05, k) * (0.35 + swirl);
	vec3 col = mix(vec3(1.0, 0.86, 0.66), vec3(1.0, 0.33, 0.06), smoothstep(0.0, 0.55, k));
	ALBEDO = col * 2.4 * strength;
	ALPHA = clamp(a, 0.0, 1.0);
}
