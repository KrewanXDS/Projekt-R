shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ring = 0.0;
	for (int i = 1; i <= 4; i++) {
		ring += smoothstep(0.008, 0.0, abs(r - float(i) * 0.245));
	}
	vec2 g = abs(fract(p * 6.0) - 0.5);
	float grid = smoothstep(0.485, 0.5, max(g.x, g.y)) * 0.35;
	float ping = exp(-pow((r - fract(TIME * 0.35)) * 24.0, 2.0)) * 0.35;
	ALBEDO = vec3(0.15, 0.55, 1.0);
	ALPHA = clamp(ring * 0.6 + grid + ping + 0.05, 0.0, 1.0) * smoothstep(1.0, 0.94, r) * 0.55;
}
