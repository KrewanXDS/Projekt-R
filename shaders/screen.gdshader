shader_type spatial;
// Anzeigen auf den Konsolen der Brücke.
render_mode unshaded, shadows_disabled;

uniform int kind = 0;
uniform float seed = 0.0;
uniform vec3 tint = vec3(0.3, 0.75, 1.0);
uniform float alert = 0.0;

float h1(float n) { return fract(sin(n * 91.17) * 4375.54); }

void fragment() {
	vec2 uv = UV;
	vec3 c = tint;
	if (alert > 0.5) c = mix(c, vec3(1.0, 0.25, 0.12), 0.7);
	float v = 0.0;
	if (kind == 0) {
		vec2 p = (uv - 0.5) * vec2(1.6, 1.0) * 2.0;
		float r = length(p);
		float a = atan(p.y, p.x);
		float sweep = fract((a + TIME * 1.3 + seed) / 6.28318);
		v += smoothstep(0.02, 0.0, abs(r - 0.9)) + 0.4 * smoothstep(0.012, 0.0, abs(r - 0.6)) + 0.4 * smoothstep(0.012, 0.0, abs(r - 0.3));
		v += step(r, 0.9) * pow(sweep, 7.0) * 0.6;
		for (int i = 0; i < 5; i++) {
			vec2 q = vec2(h1(float(i) + seed) - 0.5, h1(float(i) * 3.1 + seed) - 0.5) * 1.3;
			v += smoothstep(0.05, 0.0, length(p - q)) * (0.5 + 0.5 * sin(TIME * 2.0 + float(i)));
		}
	} else if (kind == 1) {
		float col = floor(uv.x * 14.0);
		float hgt = 0.25 + 0.6 * abs(sin(TIME * (0.3 + h1(col + seed)) + col * 1.7));
		float inside = step(0.18, fract(uv.x * 14.0)) * step(0.25, fract(uv.y * 22.0));
		v = inside * (step(1.0 - uv.y, hgt) * 0.9 + 0.08);
	} else if (kind == 2) {
		for (int i = 0; i < 3; i++) {
			float y = 0.2 + 0.3 * float(i) + 0.09 * sin(uv.x * (14.0 + 9.0 * float(i)) + TIME * (2.0 + float(i))) * sin(uv.x * 5.0 + TIME + seed);
			v += smoothstep(0.012, 0.0, abs(uv.y - y)) * (1.0 - 0.25 * float(i));
		}
		v += 0.10 * step(0.96, fract(uv.x * 10.0)) + 0.10 * step(0.94, fract(uv.y * 6.0));
	} else {
		float row = floor(uv.y * 13.0);
		float scroll = floor(TIME * 1.5 + seed * 7.0);
		float len = 0.25 + 0.65 * h1(row + scroll);
		float ch = step(0.35, fract(uv.x * 34.0)) * step(0.22, h1(floor(uv.x * 34.0) + (row + scroll) * 17.0));
		v = step(0.3, fract(uv.y * 13.0)) * step(uv.x, len) * step(0.04, uv.x) * ch * 0.75;
	}
	float edge = smoothstep(0.0, 0.02, uv.x) * smoothstep(1.0, 0.98, uv.x) * smoothstep(0.0, 0.03, uv.y) * smoothstep(1.0, 0.97, uv.y);
	float scan = 0.88 + 0.12 * sin(uv.y * 400.0);
	ALBEDO = (c * 0.035 + c * v * 1.35 * scan) * edge + vec3(0.004);
}
