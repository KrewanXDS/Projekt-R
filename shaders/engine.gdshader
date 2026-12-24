shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec3 tint = vec3(0.3, 0.6, 1.0);
uniform float power = 1.0;

void fragment() {
	// UV.y läuft von der Düse (0) zur Flammenspitze (1).
	float t = clamp(UV.y, 0.0, 1.0);
	float flick = 0.92 + 0.08 * sin(TIME * 41.0 + UV.x * 12.0);
	float rim = pow(abs(dot(normalize(NORMAL), VIEW)), 1.6);
	float a = pow(1.0 - t, 2.2) * rim * power * flick;
	ALBEDO = mix(tint * 2.2, vec3(3.0), pow(1.0 - t, 6.0) * 0.6);
	ALPHA = clamp(a, 0.0, 1.0);
}
