class_name Portrait
## Aussehen der Sprecher für die Hologramm-Porträts. Unbekannte Namen bekommen ein
## zufälliges, aber immer gleiches Gesicht.

const FACES := {
	"brandt": {"hair": 2, "hair_tone": 0.72, "jaw": 0.94, "face_len": 1.05, "nose": 0.8, "brow": 0.25, "skin": 0.80, "turn": 0.30},
	"okafor": {"hair": 4, "hair_tone": 0.07, "jaw": 1.02, "face_len": 1.04, "nose": 0.6, "brow": 0.5, "skin": 0.46, "glasses": 1.0, "turn": -0.22},
	"varga": {"hair": 6, "hair_tone": 0.22, "jaw": 1.12, "face_len": 1.02, "nose": 1.4, "brow": 0.95, "beard": 0.8, "skin": 0.72, "turn": 0.38},
	"lindqvist": {"hair": 3, "hair_tone": 0.85, "jaw": 0.80, "face_len": 0.96, "nose": 0.5, "brow": 0.15, "skin": 0.86, "turn": -0.30},
	"reyes": {"hair": 1, "hair_tone": 0.10, "jaw": 1.04, "face_len": 1.06, "nose": 1.0, "brow": 0.7, "beard": 0.28, "skin": 0.62, "turn": 0.18},
	"steuer": {"hair": 5, "hair_tone": 0.40, "jaw": 1.0, "nose": 0.9, "brow": 0.4, "skin": 0.78, "turn": 0.32},
	"waffen": {"hair": 3, "hair_tone": 0.12, "jaw": 0.90, "nose": 0.8, "brow": 0.4, "skin": 0.68, "turn": -0.36},
	"technik": {"hair": 0, "hair_tone": 0.10, "jaw": 1.14, "nose": 0.9, "brow": 0.8, "beard": 0.55, "skin": 0.42, "turn": 0.24},
	"sensorik": {"hair": 1, "hair_tone": 0.06, "jaw": 0.88, "face_len": 0.96, "nose": 0.4, "brow": 0.3, "skin": 0.80, "headset": 1.0, "turn": -0.20},
	"funk": {"hair": 6, "hair_tone": 0.55, "jaw": 0.94, "nose": 0.7, "brow": 0.3, "skin": 0.82, "headset": 1.0, "turn": -0.32},
}
const DEFAULTS := {"hair": 1, "hair_tone": 0.3, "jaw": 1.0, "face_len": 1.0, "nose": 1.0, "brow": 0.5, "beard": 0.0,
	"skin": 0.7, "glasses": 0.0, "headset": 0.0, "turn": 0.25}


static func face(id: String) -> Dictionary:
	var f := DEFAULTS.duplicate()
	if FACES.has(id):
		f.merge(FACES[id], true)
		return f
	var r := RandomNumberGenerator.new()
	r.seed = hash(id)
	f.merge({"hair": r.randi_range(0, 6), "hair_tone": r.randf_range(0.06, 0.85), "jaw": r.randf_range(0.84, 1.14), "face_len": r.randf_range(0.96, 1.07),
		"nose": r.randf_range(0.4, 1.4), "brow": r.randf_range(0.2, 0.9), "beard": maxf(0.0, r.randf_range(-1.2, 0.9)),
		"skin": r.randf_range(0.3, 0.86), "turn": r.randf_range(0.18, 0.36) * (1.0 if r.randf() > 0.5 else -1.0)}, true)
	return f


## Stellt ein Material auf eine Person ein. Funktioniert mit beiden Porträt-Shadern.
static func apply(m: ShaderMaterial, id: String, color: Color) -> void:
	var f := face(id)
	for key: String in f:
		m.set_shader_parameter(key, f[key])
	# Jede Übertragung ist bläulich und etwa gleich hell, mit einem Hauch der eigenen Farbe.
	m.set_shader_parameter("skin", 0.5 + 0.4 * float(f.skin))
	var t := Vector3(color.r, color.g, color.b).lerp(Vector3(0.35, 0.75, 1.0), 0.7)
	m.set_shader_parameter("tint", t / t[t.max_axis_index()])
	m.set_shader_parameter("phase", float(hash(id) % 628) * 0.01)
