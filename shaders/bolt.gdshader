shader_type spatial;
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never;

void fragment() {
	float core = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(COLOR.rgb * 2.2, COLOR.rgb * 2.0 + vec3(1.1), pow(core, 3.0));
	ALPHA = 0.35 + 0.65 * core;
}
