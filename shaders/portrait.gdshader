shader_type canvas_item;
#include "res://shaders/portrait.gdshaderinc"

uniform float fade = 1.0;

void fragment() {
	vec4 c = portrait(UV, TIME);
	COLOR = vec4(c.rgb + tint * 0.03, max(c.a, 0.5) * fade);
}
