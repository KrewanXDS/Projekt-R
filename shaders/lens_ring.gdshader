shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Lichtring um das Schwarze Loch, immer zur Kamera gedreht: Licht der Scheibe dahinter, um das Loch gebogen.

uniform float hole = 0.30;
uniform float strength = 1.0;

void vertex() {
	mat4 m = VIEW_MATRIX * MODEL_MATRIX;
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = mat4(vec4(s, 0, 0, 0), vec4(0, s, 0, 0), vec4(0, 0, s, 0), m[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ring = exp(-pow((r - hole * 1.10) / 0.022, 2.0)) + 0.35 * exp(-max(r - hole * 1.1, 0.0) * 11.0) * step(hole * 1.06, r);
	ALBEDO = vec3(1.0, 0.72, 0.42) * 1.8 * strength;
	ALPHA = clamp(ring * smoothstep(1.0, 0.7, r), 0.0, 1.0);
}
