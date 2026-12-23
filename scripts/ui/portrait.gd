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
## Aliens der Republik und die behelmten Leute der Konföderation. species: 0 Mensch, 1 Selkaner, 2 Thurr.
const MORE := {
	"thalor": {"species": 1, "hair": 0, "jaw": 0.80, "face_len": 1.10, "nose": 0.3, "brow": 0.0, "skin": 0.74, "turn": -0.26},
	"varosh": {"species": 2, "hair": 0, "jaw": 1.18, "face_len": 1.02, "nose": 0.9, "brow": 0.0, "skin": 0.50, "turn": 0.32},
	"republik_technik": {"species": 2, "hair": 0, "jaw": 1.10, "nose": 0.8, "brow": 0.0, "skin": 0.62, "turn": 0.26},
	"republik_sensorik": {"species": 1, "hair": 0, "jaw": 0.84, "face_len": 1.06, "nose": 0.3, "brow": 0.0, "skin": 0.82, "headset": 1.0, "turn": -0.22},
	"quinn": {"visor": 1.0, "hair": 3, "hair_tone": 0.86, "jaw": 0.84, "nose": 0.6, "brow": 0.3, "skin": 0.80, "turn": -0.30},
	"dorn": {"visor": 1.0, "hair": 0, "jaw": 1.08, "nose": 1.1, "brow": 0.6, "beard": 0.7, "hair_tone": 0.5, "skin": 0.66, "turn": 0.28},
	"kest": {"hair": 4, "hair_tone": 0.3, "jaw": 0.88, "nose": 0.7, "brow": 0.45, "skin": 0.58, "turn": 0.34},
	"konfoederation_steuer": {"visor": 1.0, "hair": 1, "hair_tone": 0.15, "jaw": 0.88, "nose": 0.6, "brow": 0.4, "skin": 0.72, "turn": 0.30},
	"konfoederation_waffen": {"hair": 0, "jaw": 1.12, "nose": 1.2, "brow": 0.8, "beard": 0.4, "skin": 0.55, "turn": -0.34},
	"konfoederation_technik": {"hair": 5, "hair_tone": 0.4, "jaw": 1.0, "nose": 1.0, "brow": 0.6, "beard": 0.8, "skin": 0.70, "turn": 0.24},
}
const DEFAULTS := {"species": 0, "visor": 0.0, "hair": 1, "hair_tone": 0.3, "jaw": 1.0, "face_len": 1.0, "nose": 1.0, "brow": 0.5, "beard": 0.0,
	"skin": 0.7, "glasses": 0.0, "headset": 0.0, "turn": 0.25}


static var crew_faction := "republik"      # wessen Brückencrew zu sehen ist


static func face(id: String) -> Dictionary:
	var f := DEFAULTS.duplicate()
	var known: Dictionary = MORE.get(crew_faction + "_" + id, MORE.get(id, {}))
	if not known.is_empty():
		f.merge(known, true)
		return f
	if FACES.has(id):
		f.merge(FACES[id], true)
		return f
	var r := RandomNumberGenerator.new()
	r.seed = hash(id)
	f.merge({"hair": r.randi_range(0, 6), "hair_tone": r.randf_range(0.06, 0.85), "jaw": r.randf_range(0.84, 1.14), "face_len": r.randf_range(0.96, 1.07),
		"nose": r.randf_range(0.4, 1.4), "brow": r.randf_range(0.2, 0.9), "beard": maxf(0.0, r.randf_range(-1.2, 0.9)),
		"skin": r.randf_range(0.3, 0.86), "turn": r.randf_range(0.18, 0.36) * (1.0 if r.randf() > 0.5 else -1.0)}, true)
	if crew_faction == "republik":        # die Hälfte der Offiziere sind keine Menschen
		f.species = maxi(0, r.randi_range(-1, 2))
		if f.species > 0:
			f.merge({"hair": 0, "beard": 0.0, "brow": 0.0}, true)
	else:
		f.visor = 1.0 if r.randf() < 0.4 else 0.0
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
