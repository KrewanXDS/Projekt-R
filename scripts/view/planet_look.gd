class_name PlanetLook
## Farben der Planetenarten für shaders/planet.gdshader. Was fehlt, bleibt erdähnlich.

const LOOKS := {
	"terran": {},
	"ozean": {"sea_a": Vector3(0.004, 0.045, 0.10), "sea_b": Vector3(0.02, 0.16, 0.20), "low_a": Vector3(0.06, 0.12, 0.05),
		"low_b": Vector3(0.18, 0.18, 0.10), "sea_level": 0.60, "ice_lat": 0.96, "rim": Vector3(0.15, 0.6, 0.95), "cities": 0.5},
	"wueste": {"sea_a": Vector3(0.20, 0.11, 0.05), "sea_b": Vector3(0.30, 0.17, 0.08), "low_a": Vector3(0.36, 0.21, 0.10),
		"low_b": Vector3(0.52, 0.34, 0.17), "high": Vector3(0.24, 0.12, 0.07), "ice_lat": 1.2, "clouds": 0.25, "cloud_color": Vector3(0.75, 0.6, 0.42),
		"rim": Vector3(0.75, 0.45, 0.22), "cities": 0.6},
	"eis": {"sea_a": Vector3(0.10, 0.20, 0.30), "sea_b": Vector3(0.28, 0.42, 0.52), "low_a": Vector3(0.52, 0.62, 0.70),
		"low_b": Vector3(0.74, 0.80, 0.85), "high": Vector3(0.34, 0.42, 0.50), "ice_lat": 0.55, "clouds": 0.55, "rim": Vector3(0.45, 0.75, 1.0), "cities": 0.3},
	"vulkan": {"sea_a": Vector3(0.03, 0.016, 0.014), "sea_b": Vector3(0.06, 0.03, 0.024), "low_a": Vector3(0.045, 0.035, 0.034),
		"low_b": Vector3(0.12, 0.075, 0.06), "high": Vector3(0.16, 0.10, 0.08), "ice_lat": 1.2, "clouds": 0.3, "cloud_color": Vector3(0.20, 0.15, 0.13),
		"rim": Vector3(1.0, 0.30, 0.10), "cities": 0.0, "lava": 1.0},
	"gas": {"low_a": Vector3(0.40, 0.25, 0.15), "low_b": Vector3(0.70, 0.56, 0.40), "high": Vector3(0.80, 0.72, 0.60),
		"rim": Vector3(0.70, 0.55, 0.35), "cities": 0.0, "gas": 1.0},
}
const AIR := {"terran": Color(0.25, 0.52, 1.0), "ozean": Color(0.18, 0.62, 1.0), "wueste": Color(0.80, 0.50, 0.26),
	"eis": Color(0.45, 0.75, 1.0), "vulkan": Color(0.9, 0.30, 0.12), "gas": Color(0.75, 0.58, 0.36)}


static func apply(mat: ShaderMaterial, kind: String, seed_value: float) -> void:
	for look: Dictionary in LOOKS.values():
		for k: String in look:
			mat.set_shader_parameter(k, null)
	for k: String in LOOKS[kind]:
		mat.set_shader_parameter(k, LOOKS[kind][k])
	mat.set_shader_parameter("seed", 5.0 + seed_value)
	if kind == "gas" and fmod(seed_value, 2.0) > 1.0:      # jeder zweite Gasriese ist blau
		mat.set_shader_parameter("low_a", Vector3(0.08, 0.20, 0.36))
		mat.set_shader_parameter("low_b", Vector3(0.22, 0.44, 0.60))
		mat.set_shader_parameter("high", Vector3(0.50, 0.70, 0.80))
		mat.set_shader_parameter("rim", Vector3(0.3, 0.6, 1.0))


static func air(kind: String) -> Color:
	return AIR[kind]
