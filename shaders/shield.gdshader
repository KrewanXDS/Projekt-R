shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 hits[6];       // xyz: Richtung auf der Einheitskugel, w: Stärke
uniform vec3 tint = vec3(0.3, 0.6, 1.0);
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
	for (int i = 0; i < 6; i++) {
		if (hits[i].w <= 0.0) continue;
		float ang = distance(d, hits[i].xyz);
		float age = 1.0 - hits[i].w;
		a += hits[i].w * (exp(-ang * ang * 26.0) * 0.9 + exp(-pow((ang - age * 0.75) * 11.0, 2.0)) * 0.35 * hits[i].w);
	}
	if (a < 0.004) discard;
	vec2 uv = vec2(atan(d.x, d.z) * 9.0, d.y * 9.0);
	a *= 0.45 + hex(uv) * 1.1;
	ALBEDO = tint * 3.0;
	ALPHA = clamp(a, 0.0, 0.9);
}
