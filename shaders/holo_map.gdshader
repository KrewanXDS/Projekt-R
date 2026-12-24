shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// Tischplatte der Galaxiekarte: dunkles Glas, Raster, Spiralarme und die Gebiete der Reiche.

uniform sampler2D territory : filter_linear, repeat_disable, hint_default_black;   // aus territory.gdshader
uniform vec3 colors[8];
uniform float reach = 0.2;              // Maßstab der Abstände in territory
uniform float front = 1.0;               // Reiche im Krieg
uniform float radius = 1.55;
varying vec2 pos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) { s += a * noise(p); p = p * 2.1 + 3.7; a *= 0.5; }
	return s;
}

void vertex() { pos = VERTEX.xz; }

void fragment() {
	float r = length(pos);
	if (r > radius) { discard; }
	float px = fwidth(r) + 0.0004;
	vec3 col = vec3(0.004, 0.011, 0.024);
	// Spiralarme
	float ang = atan(pos.y, pos.x);
	float arm = pow(0.5 + 0.5 * cos(2.0 * ang - log(r + 0.12) * 5.0), 2.0);
	float haze = fbm(pos * 3.2 + 5.0);
	col += vec3(0.05, 0.10, 0.20) * arm * haze * smoothstep(1.6, 0.2, r) * 0.9;
	col += vec3(0.20, 0.15, 0.10) * exp(-r * r * 14.0) * 0.6;
	vec2 cell = floor(pos * 110.0);
	vec2 off = fract(pos * 110.0) - 0.3 - 0.4 * vec2(hash(cell + 1.0), hash(cell + 2.0));
	float star = step(0.975, hash(cell)) * exp(-dot(off, off) * 260.0) * (0.3 + hash(cell + 3.0));
	col += vec3(0.5, 0.6, 0.8) * star * 1.4 * (0.3 + arm);
	// Raster und Ringe
	vec2 g = abs(fract(pos * 4.0) - 0.5);
	float line = smoothstep(0.5 - px * 5.0, 0.5, max(g.x, g.y));
	float ring = smoothstep(px * 1.5, 0.0, abs(fract(r * 2.0 + 0.5) - 0.5) * 0.5);
	col += vec3(0.05, 0.16, 0.30) * (line * 0.16 + ring * 0.30);
	// Gebiete
	vec4 t = texture(territory, pos / radius * 0.5 + 0.5);
	vec3 c = colors[int(t.r * 8.0 + 0.5)];
	float edge = t.g * reach;
	float inside = smoothstep(-px, px, edge);
	float grain = 0.75 + 0.5 * haze;
	float hatch = t.a > 0.5 ? 0.45 + 0.9 * step(0.5, fract((pos.x + pos.y) * 26.0 - TIME * 0.6)) : 1.0;
	col = mix(col, col * 0.55, inside);
	col += c * inside * (0.075 * grain + 0.24 * exp(-max(edge, 0.0) * 24.0)) * hatch;
	col += c * (1.0 - inside) * 0.16 * exp(min(edge, 0.0) * 45.0) * step(-0.99, t.g);
	// Grenzlinie, zwischen verfeindeten Reichen pulsiert sie
	float w = max(px * 1.4, 0.0022);
	float border = smoothstep(w + px, w, abs(edge - w));
	col = mix(col, c * 1.25 + 0.05, border * 0.95);
	float inner = smoothstep(px * 1.2, 0.0, abs(edge - 0.014)) * step(0.0, edge);
	col += c * inner * 0.25;
	float wave = 0.55 + 0.45 * sin(TIME * 2.4 + (pos.x - pos.y) * 16.0);
	col += (c * 0.55 + vec3(0.16, 0.09, 0.05)) * t.b * exp(-abs(edge) * 70.0) * wave * front;
	col *= smoothstep(radius, radius - 0.02, r);
	ALBEDO = col;
}
