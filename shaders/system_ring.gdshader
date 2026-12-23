shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Ring unter einem System: Farbe des Besitzers, Fortschritt einer Eroberung, Auswahl.

uniform vec3 tint = vec3(0.5);
uniform vec3 occ_tint = vec3(1.0, 0.3, 0.2);
uniform float occ = 0.0;
uniform float selected = 0.0;
uniform float capital = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float w = fwidth(r);
	float a = smoothstep(0.05 + w, 0.05, abs(r - 0.60)) * 0.8;
	a += capital * smoothstep(0.03 + w, 0.03, abs(r - 0.74)) * 0.7;
	vec3 c = tint;
	float ang = atan(p.x, -p.y) / TAU + 0.5;
	if (occ > 0.0 && ang < occ && abs(r - 0.86) < 0.07) { a = 1.0; c = occ_tint; }
	float pulse = 0.7 + 0.3 * sin(TIME * 5.0);
	float seg = step(0.25, fract(ang * 4.0 + 0.125 + TIME * 0.05));
	float sel = selected * smoothstep(0.03 + w, 0.03, abs(r - 0.94)) * seg * pulse;
	ALBEDO = mix(c, vec3(0.8, 1.0, 0.9), sel);
	ALPHA = clamp(a + sel, 0.0, 1.0) + smoothstep(0.6, 0.0, r) * 0.10;
}
