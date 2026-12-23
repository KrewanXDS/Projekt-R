shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/portrait.gdshaderinc"

uniform float fade = 1.0;

void fragment() {
	vec4 c = portrait(UV, TIME);
	ALBEDO = c.rgb * (0.25 + 0.75 * tint) * 0.62;
	ALPHA = c.a * fade;
}
