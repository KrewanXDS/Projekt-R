shader_type spatial;
render_mode unshaded, blend_add, cull_front, shadows_disabled, depth_draw_never;

uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 air = vec3(0.25, 0.52, 1.0);
varying vec3 wn;

void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 n = normalize(wn);
	float rim = clamp(-dot(n, v), 0.0, 1.0);
	float a = pow(smoothstep(0.0, 0.32, rim), 2.6);
	float sun = smoothstep(-0.25, 0.45, dot(n, sun_dir));
	ALBEDO = mix(vec3(0.9, 0.35, 0.15), air, smoothstep(0.0, 0.5, sun));
	ALPHA = a * sun * 0.75;
}
