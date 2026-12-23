shader_type spatial;
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never;

uniform vec3 tint = vec3(0.3, 0.7, 1.0);
uniform float strength = 1.0;

void fragment() {
	float rim = pow(clamp(1.0 - abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 1.5);
	ALBEDO = tint * (0.5 + rim * 2.0) * strength;
	ALPHA = (0.35 + 0.6 * rim) * min(strength, 1.0);
}
