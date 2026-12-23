shader_type spatial;
// Feiner Staub um die Kamera, damit man die eigene Fahrt sieht.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

uniform float box = 700.0;
varying float fade;

void vertex() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 w = MODEL_MATRIX[3].xyz;
	w = cam + mod(w - cam, vec3(box)) - box * 0.5;
	float dist = distance(w, cam);
	fade = smoothstep(box * 0.5, box * 0.25, dist) * smoothstep(40.0, 90.0, dist);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(w, 1.0));
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.7, 0.8, 1.0);
	ALPHA = pow(max(0.0, 1.0 - r), 2.0) * fade * 0.35;
}
