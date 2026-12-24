shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Ring unter jedem Schiff in der Vogelperspektive, blau für eigene, rot für Feinde.

uniform vec3 tint : source_color = vec3(1.0);

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float w = fwidth(d);
	float wide = clamp(w * 2.4, 0.012, 0.09);      // im Bild immer etwa gleich dünn
	float line = smoothstep(0.985 - wide - w, 0.985 - wide, d) * (1.0 - smoothstep(0.985 - w, 0.985, d));
	float fill = 0.07 * smoothstep(0.35, 1.0, d) * step(d, 0.98);
	ALBEDO = tint;
	ALPHA = max(line * 0.8, fill);
}
