shader_type spatial;
// Explosionen, Einschläge, Blitze und Rauch als Billboards. Rauch verdeckt, alles andere leuchtet nur.
// INSTANCE_CUSTOM: Alter, Typ, Zufall
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never;

varying flat vec4 data;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec3 p) {
	return noise(p) * 0.5 + noise(p * 2.1) * 0.27 + noise(p * 4.3) * 0.15 + noise(p * 8.7) * 0.08;
}

void vertex() {
	data = INSTANCE_CUSTOM;
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float age = clamp(data.x, 0.0, 1.0);
	float a = 0.0;
	vec3 col = COLOR.rgb;
	if (data.y < 0.5) {            // Funkenblitz
		float glow = pow(max(0.0, 1.0 - r), 3.0);
		a = glow * (1.0 - age) * (1.0 - age);
		col = mix(col, vec3(1.0), glow) * 5.0;
	} else if (data.y < 1.5) {     // Feuerball
		float grow = 0.35 + 0.6 * sqrt(age);
		float n = fbm(vec3(p * 2.6 / grow, age * 2.0 + data.z * 40.0));
		float body = smoothstep(grow, grow * 0.35, r + (n - 0.5) * 0.75);
		float heat = clamp(body * 1.5 - age * 1.35 + (n - 0.45) * 0.9, 0.0, 1.0);
		col = mix(vec3(0.5, 0.06, 0.01), vec3(1.0, 0.45, 0.10), smoothstep(0.05, 0.45, heat));
		col = mix(col, vec3(1.0, 0.92, 0.75), smoothstep(0.5, 1.0, heat)) * (0.4 + heat * 7.0);
		a = body * heat * (1.0 - age);
	} else if (data.y < 2.5) {     // Druckwelle
		float ring = 0.95 * sqrt(age);
		a = exp(-pow((r - ring) * 34.0, 2.0)) * (1.0 - age) * (1.0 - age) * 0.45;
		col = col * 1.1;
	} else if (data.y < 3.5) {     // Hyperraumblitz
		float streak = exp(-abs(p.y) * 38.0) * max(0.0, 1.0 - abs(p.x));
		float glow = pow(max(0.0, 1.0 - r), 4.0);
		a = (streak + glow) * pow(1.0 - age, 2.0);
		col = mix(vec3(0.35, 0.6, 1.0), vec3(1.0), glow) * 9.0;
	} else {                       // Rauch, anfangs von innen glühend
		float grow = 0.40 + 0.55 * sqrt(age);
		float n = fbm(vec3(p * 2.2 / grow, age * 0.8 + data.z * 40.0));
		float body = smoothstep(grow, grow * 0.25, r + (n - 0.5) * 0.9);
		float light = 0.5 + 0.5 * dot(normalize(vec3(p, 0.6)), normalize(vec3(0.6, 0.6, 0.5)));
		col = vec3(0.21, 0.185, 0.165) * (0.35 + 1.3 * light * n);
		col += vec3(1.0, 0.28, 0.05) * pow(1.0 - age, 9.0) * smoothstep(0.45, 0.75, n) * 2.2;
		a = body * smoothstep(0.0, 0.06, age) * pow(1.0 - age, 1.1) * 0.7;
	}
	a = clamp(a, 0.0, 1.0) * step(r, 1.0);
	ALBEDO = col * a;
	ALPHA = data.y < 3.5 ? 0.0 : a;
}
