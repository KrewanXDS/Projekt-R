class_name Portrait
## Aussehen der Sprecher für die Hologramm-Porträts. Unbekannte Namen bekommen ein
## zufälliges, aber immer gleiches Gesicht.

const FACES := {
	"brandt": {"hair": 2, "hair_tone": 0.72, "jaw": 0.94, "face_len": 1.05, "nose": 0.8, "brow": 0.25, "skin": 0.80, "turn": 0.30},
	"lindqvist": {"hair": 3, "hair_tone": 0.85, "jaw": 0.80, "face_len": 0.96, "nose": 0.5, "brow": 0.15, "skin": 0.86, "turn": -0.30},
	"reyes": {"hair": 1, "hair_tone": 0.10, "jaw": 1.04, "face_len": 1.06, "nose": 1.0, "brow": 0.7, "beard": 0.28, "skin": 0.62, "turn": 0.18},
	"steuer": {"hair": 5, "hair_tone": 0.40, "jaw": 1.0, "nose": 0.9, "brow": 0.4, "skin": 0.78, "turn": 0.32},
	"waffen": {"hair": 3, "hair_tone": 0.12, "jaw": 0.90, "nose": 0.8, "brow": 0.4, "skin": 0.68, "turn": -0.36},
	"technik": {"hair": 0, "hair_tone": 0.10, "jaw": 1.14, "nose": 0.9, "brow": 0.8, "beard": 0.55, "skin": 0.42, "turn": 0.24},
	"sensorik": {"hair": 1, "hair_tone": 0.06, "jaw": 0.88, "face_len": 0.96, "nose": 0.4, "brow": 0.3, "skin": 0.80, "headset": 1.0, "turn": -0.20},
	"funk": {"hair": 6, "hair_tone": 0.55, "jaw": 0.94, "nose": 0.7, "brow": 0.3, "skin": 0.82, "headset": 1.0, "turn": -0.32},
}
## Aliens, Roboter und die Herrscher beider Seiten. species: 0 Mensch, 1 Selkaner, 2 Thurr, 3 Roboter.
## robot: Bauart der Roboter, 0 Androide, 1 Kampfmaschine, 2 Zyklop, 3 altes Gerippe.
const MORE := {
	"thalor": {"species": 1, "hair": 0, "jaw": 0.80, "face_len": 1.10, "nose": 0.3, "brow": 0.0, "skin": 0.74, "turn": -0.26},
	"varosh": {"species": 2, "hair": 0, "jaw": 1.18, "face_len": 1.02, "nose": 0.9, "brow": 0.0, "skin": 0.50, "turn": 0.32},
	"republik_technik": {"species": 2, "hair": 0, "jaw": 1.10, "nose": 0.8, "brow": 0.0, "skin": 0.62, "turn": 0.26},
	"republik_sensorik": {"species": 1, "hair": 0, "jaw": 0.84, "face_len": 1.06, "nose": 0.3, "brow": 0.0, "skin": 0.82, "headset": 1.0, "turn": -0.22},
	"okafor": {"species": 3, "robot": 0, "jaw": 0.92, "skin": 0.86, "turn": -0.24},
	"varga": {"species": 3, "robot": 1, "jaw": 1.10, "skin": 0.62, "turn": 0.36},
	"quinn": {"species": 3, "robot": 2, "jaw": 0.86, "skin": 0.40, "turn": -0.30},
	"dorn": {"species": 3, "robot": 3, "jaw": 1.05, "skin": 0.52, "turn": 0.28},
	"kest": {"species": 3, "robot": 0, "jaw": 1.08, "skin": 0.48, "headset": 1.0, "turn": 0.36},
	"Großkapitän Drask": {"species": 3, "robot": 1, "jaw": 1.0, "skin": 0.90, "turn": -0.28},
	"konfoederation_steuer": {"species": 3, "robot": 0, "jaw": 0.98, "skin": 0.66, "turn": 0.30},
	"konfoederation_waffen": {"species": 3, "robot": 1, "jaw": 1.0, "skin": 0.44, "turn": -0.34},
	"konfoederation_technik": {"species": 3, "robot": 3, "jaw": 1.0, "skin": 0.74, "turn": 0.24},
	"konfoederation_sensorik": {"species": 3, "robot": 2, "jaw": 1.0, "skin": 0.78, "turn": -0.22},
	"konfoederation_funk": {"species": 3, "robot": 0, "jaw": 0.86, "skin": 0.76, "turn": -0.32},
	"herrscher_konfoederation": {"hair": 6, "hair_tone": 0.70, "jaw": 1.04, "face_len": 1.05, "nose": 1.2, "brow": 0.8, "beard": 0.75, "skin": 0.74, "turn": 0.26},
	"Gründer Magnus Kharon": {"hair": 6, "hair_tone": 0.70, "jaw": 1.04, "face_len": 1.05, "nose": 1.2, "brow": 0.8, "beard": 0.75, "skin": 0.74, "turn": 0.26},
	"herrscher_republik": {"species": 1, "hair": 0, "jaw": 0.86, "face_len": 1.08, "nose": 0.3, "brow": 0.0, "skin": 0.88, "turn": -0.24},
	"Kanzlerin Ilvane": {"species": 1, "hair": 0, "jaw": 0.86, "face_len": 1.08, "nose": 0.3, "brow": 0.0, "skin": 0.88, "turn": -0.24},
	# Oberhäupter der kleineren Mächte
	"herrscher_liga": {"hair": 3, "hair_tone": 0.08, "jaw": 0.84, "face_len": 1.0, "nose": 0.7, "brow": 0.3, "skin": 0.52, "turn": 0.28},
	"herrscher_konklave": {"species": 1, "hair": 0, "jaw": 0.80, "face_len": 1.14, "nose": 0.3, "brow": 0.0, "skin": 0.66, "turn": 0.22},
	"herrscher_clans": {"species": 2, "hair": 0, "jaw": 1.20, "face_len": 1.0, "nose": 1.0, "brow": 0.0, "skin": 0.46, "turn": -0.30},
	"herrscher_gilde": {"hair": 0, "hair_tone": 0.80, "jaw": 1.06, "face_len": 1.02, "nose": 1.3, "brow": 0.9, "beard": 0.9, "skin": 0.78, "glasses": 1.0, "turn": -0.26},
	"herrscher_nomaden": {"hair": 2, "hair_tone": 0.20, "jaw": 0.96, "face_len": 1.05, "nose": 1.1, "brow": 0.6, "beard": 0.45, "skin": 0.58, "turn": 0.32},
}
const DEFAULTS := {"species": 0, "robot": 0, "visor": 0.0, "hair": 1, "hair_tone": 0.3, "jaw": 1.0, "face_len": 1.0, "nose": 1.0, "brow": 0.5, "beard": 0.0,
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
	elif crew_faction == "konfoederation":        # dort sind alle an Bord Roboter
		f.merge({"species": 3, "robot": r.randi_range(0, 3), "beard": 0.0}, true)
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
