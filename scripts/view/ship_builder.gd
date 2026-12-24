class_name ShipBuilder
extends RefCounted
## Baut die Schiffsrümpfe zur Laufzeit: gestreckte Rumpfkörper, Panzerplatten und
## viele Aufbauten. Die Oberfläche selbst kommt aus shaders/hull.gdshader.

const BRIDGE_CLEAR := 26.0        # unter der Brücke bleibt das Deck glatt, sonst ragen Aufbauten durch den Boden
const WIDE := {"r_schlacht": 1.45, "r_traeger": 1.3, "r_kreuzer": 1.4, "r_rakete": 1.3, "r_fregatte": 1.2, "k_lanze": 1.15}

static var cache := {}

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var rng := RandomNumberGenerator.new()
var length := 100.0
var main_secs: Array = []
var engines: Array = []          # [Position, Radius]
var spine: Array = []            # alle Rumpfteile auf der Mittellinie
var girth := 1.0                 # verbreitert alle Rumpfteile, große Schiffe der Republik sind Keile statt Balken
var bridge_z := 0.18             # hier sitzt die Brücke, als Anteil der Länge


static func get_model(cls: String, faction: String) -> Dictionary:
	var key := cls + faction
	if not cache.has(key):
		var b := ShipBuilder.new()
		cache[key] = b._build(cls, faction)
	return cache[key]


func _build(cls: String, faction: String) -> Dictionary:
	length = ShipDB.CLASSES[cls].length
	rng.seed = hash(cls + faction)
	girth = WIDE.get(cls, 1.0)
	if ShipDB.CLASSES[cls].faction == "republik":
		_republik(ShipDB.CLASSES[cls].role)
	else:
		_konfoederation(ShipDB.CLASSES[cls].role)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var box := mesh.get_aabb()
	var half := Vector3(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.y), absf(box.end.y)), length * 0.5)
	return {"mesh": mesh, "half": half, "engines": engines, "secs": main_secs, "bridge": _bridge_spot(), "spine": spine}


# --- Schiffsformen. Alle Maße als Anteil der Schiffslänge. Vorn ist -Z. -----

## Republik: breite, gestufte Rümpfe mit Panzergürteln, Türmen und den Ringen der Alientechnik.
func _republik(role: String) -> void:
	match role:
		"schlachtschiff":
			bridge_z = 0.19
			main_secs = [[-0.50, 0.030, 0.014, -0.020], [-0.46, 0.058, 0.026, -0.034], [-0.28, 0.082, 0.036, -0.044],
				[-0.24, 0.074, 0.032, -0.040], [-0.06, 0.088, 0.040, -0.048], [0.12, 0.102, 0.044, -0.052], [0.38, 0.104, 0.045, -0.054], [0.46, 0.084, 0.038, -0.044]]
			_loft(main_secs, 0.0, 1.5)
			# Gestufte Zitadelle mit Brückenturm
			_loft([[-0.20, 0.024, 0.048, 0.02], [-0.14, 0.046, 0.058, 0.02], [0.30, 0.056, 0.062, 0.02], [0.40, 0.040, 0.050, 0.02]], 0.0, 1.6)
			_loft([[0.02, 0.018, 0.076, 0.05], [0.06, 0.034, 0.084, 0.05], [0.28, 0.034, 0.084, 0.05], [0.33, 0.018, 0.070, 0.05]], 0.0, 1.4)
			# Hoher Brückenturm: schlanker Schaft, breiter Kopf
			_loft([[0.140, 0.013, 0.138, 0.07], [0.165, 0.017, 0.142, 0.07], [0.25, 0.015, 0.142, 0.07], [0.29, 0.010, 0.120, 0.07]], 0.0, 1.0)
			_loft([[0.130, 0.022, 0.150, 0.136], [0.145, 0.030, 0.158, 0.132], [0.225, 0.030, 0.158, 0.132], [0.25, 0.020, 0.150, 0.136]], 0.0, 1.2)
			# Schwere Panzergürtel an den Flanken
			for s: float in [-1.0, 1.0]:
				_loft([[-0.40, 0.006, 0.008, -0.012], [-0.35, 0.018, 0.020, -0.026], [-0.12, 0.022, 0.022, -0.030], [-0.08, 0.010, 0.010, -0.018]], s * 0.090, 1.2)
				_loft([[-0.03, 0.010, 0.010, -0.014], [0.02, 0.026, 0.026, -0.034], [0.38, 0.028, 0.028, -0.036], [0.47, 0.018, 0.018, -0.024]], s * 0.124, 1.4)
				_engine(Vector3(s * 0.124, -0.004, 0.47), 0.018)
				_engine(Vector3(s * 0.050, 0.010, 0.46), 0.022)
				_engine(Vector3(s * 0.050, -0.026, 0.46), 0.014)
			_engine(Vector3(0, -0.004, 0.46), 0.024)
			_hoop(0.33, 0.118, 0.008, 0.030)
			_loft([[-0.24, 0.012, -0.03, -0.052], [-0.16, 0.030, -0.03, -0.072], [0.26, 0.032, -0.03, -0.076], [0.36, 0.014, -0.03, -0.058]], 0.0, 1.2)
		"traeger":
			bridge_z = 0.27
			main_secs = [[-0.50, 0.074, 0.018, -0.026], [-0.47, 0.098, 0.026, -0.040], [-0.12, 0.108, 0.030, -0.054],
				[0.30, 0.112, 0.030, -0.058], [0.44, 0.100, 0.028, -0.048], [0.48, 0.074, 0.022, -0.036]]
			_loft(main_secs, 0.0, 1.3)
			# Zwei Flugdecks, dazwischen die Rinne, hinten die Insel
			for s: float in [-1.0, 1.0]:
				_loft([[-0.49, 0.030, 0.038, 0.01], [0.40, 0.034, 0.042, 0.01]], s * 0.062, 0.5)
				_loft([[-0.38, 0.012, 0.004, -0.024], [-0.33, 0.034, 0.014, -0.038], [0.02, 0.036, 0.014, -0.042], [0.06, 0.012, 0.004, -0.028]], s * 0.140, 1.4)
				_loft([[0.10, 0.012, 0.004, -0.024], [0.14, 0.034, 0.014, -0.038], [0.36, 0.034, 0.014, -0.040], [0.42, 0.012, 0.004, -0.028]], s * 0.140, 1.4)
				_engine(Vector3(s * 0.070, -0.012, 0.48), 0.022)
				_engine(Vector3(s * 0.024, -0.012, 0.48), 0.018)
			_loft([[0.18, 0.012, 0.074, 0.02], [0.22, 0.026, 0.090, 0.02], [0.33, 0.026, 0.090, 0.02], [0.38, 0.014, 0.066, 0.02]], 0.0, 1.2)
			_loft([[0.235, 0.010, 0.128, 0.07], [0.255, 0.013, 0.134, 0.07], [0.32, 0.011, 0.128, 0.07]], 0.0, 1.0)
			_loft([[0.222, 0.018, 0.140, 0.128], [0.235, 0.024, 0.146, 0.124], [0.305, 0.024, 0.146, 0.124], [0.32, 0.016, 0.140, 0.128]], 0.0, 1.1)
		"torpedo":
			bridge_z = 0.20
			main_secs = [[-0.40, 0.022, 0.016, -0.018], [-0.34, 0.042, 0.030, -0.032], [0.0, 0.048, 0.036, -0.038],
				[0.28, 0.066, 0.044, -0.046], [0.46, 0.052, 0.036, -0.038]]
			_loft(main_secs, 0.0, 1.4)
			_loft([[0.10, 0.016, 0.066, 0.02], [0.16, 0.032, 0.078, 0.02], [0.30, 0.030, 0.074, 0.02], [0.38, 0.014, 0.052, 0.02]], 0.0, 1.2)
			_loft([[0.16, 0.010, 0.094, 0.06], [0.18, 0.016, 0.098, 0.06], [0.25, 0.014, 0.094, 0.06]], 0.0, 1.0)
			# Vier Raketenschächte als Bündel um den Bug
			for s: float in [-1.0, 1.0]:
				_loft([[-0.50, 0.030, 0.034, -0.002], [-0.47, 0.036, 0.040, -0.004], [0.10, 0.036, 0.040, -0.004], [0.16, 0.018, 0.026, 0.006]], s * 0.086, 1.6)
				_loft([[-0.46, 0.026, -0.008, -0.040], [-0.43, 0.032, -0.006, -0.046], [0.14, 0.032, -0.006, -0.046], [0.20, 0.016, -0.014, -0.034]], s * 0.080, 1.6)
				_engine(Vector3(s * 0.030, 0, 0.46), 0.026)
		"hilfe":
			bridge_z = 0.12
			main_secs = [[-0.36, 0.036, 0.026, -0.026], [-0.30, 0.060, 0.042, -0.042], [0.10, 0.064, 0.046, -0.048],
				[0.36, 0.062, 0.044, -0.046], [0.46, 0.044, 0.032, -0.034]]
			_loft(main_secs, 0.0, 1.7)
			_loft([[-0.02, 0.018, 0.070, 0.02], [0.04, 0.034, 0.082, 0.02], [0.22, 0.034, 0.082, 0.02], [0.30, 0.016, 0.058, 0.02]], 0.0, 1.5)
			# Der große Reparaturring liegt um das Vorschiff
			_hoop(-0.17, 0.165, 0.014, 0.050)
			for s: float in [-1.0, 1.0]:
				_loft([[-0.186, 0.058, 0.007, -0.007], [-0.154, 0.058, 0.007, -0.007]], s * 0.105, 0.6)
				_loft([[-0.50, 0.006, 0.007, -0.007], [-0.44, 0.014, 0.014, -0.014], [-0.22, 0.014, 0.014, -0.014], [-0.16, 0.007, 0.007, -0.007]], s * 0.040, 1.2)
				_loft([[0.04, 0.018, 0.020, -0.026], [0.08, 0.032, 0.034, -0.040], [0.28, 0.032, 0.034, -0.040], [0.32, 0.018, 0.020, -0.026]], s * 0.108, 1.8)
				_engine(Vector3(s * 0.028, 0, 0.46), 0.024)
		"kreuzer":
			bridge_z = 0.19
			main_secs = [[-0.50, 0.034, 0.016, -0.022], [-0.45, 0.062, 0.030, -0.036], [-0.26, 0.070, 0.036, -0.042],
				[-0.22, 0.056, 0.030, -0.034], [0.0, 0.062, 0.036, -0.040], [0.08, 0.094, 0.048, -0.052], [0.38, 0.098, 0.050, -0.054], [0.47, 0.074, 0.040, -0.042]]
			_loft(main_secs, 0.0, 1.5)
			_loft([[0.02, 0.022, 0.058, 0.02], [0.08, 0.044, 0.074, 0.02], [0.32, 0.046, 0.076, 0.02], [0.40, 0.028, 0.058, 0.02]], 0.0, 1.5)
			_loft([[0.14, 0.013, 0.120, 0.06], [0.17, 0.018, 0.124, 0.06], [0.26, 0.016, 0.120, 0.06], [0.30, 0.010, 0.095, 0.06]], 0.0, 1.0)
			_loft([[0.13, 0.020, 0.130, 0.118], [0.145, 0.028, 0.136, 0.114], [0.23, 0.028, 0.136, 0.114], [0.25, 0.018, 0.130, 0.118]], 0.0, 1.1)
			# Schildplatten vorn, sie geben dem Schiff sein Gesicht
			for s: float in [-1.0, 1.0]:
				_loft([[-0.47, 0.008, 0.026, -0.034], [-0.42, 0.016, 0.044, -0.054], [-0.26, 0.018, 0.048, -0.058], [-0.20, 0.008, 0.030, -0.038]], s * 0.088, 1.0)
				_loft([[0.12, 0.008, 0.014, -0.020], [0.17, 0.020, 0.028, -0.036], [0.36, 0.020, 0.028, -0.036], [0.42, 0.010, 0.014, -0.020]], s * 0.116, 1.2)
				_engine(Vector3(s * 0.044, 0.006, 0.47), 0.028)
			_engine(Vector3(0, -0.014, 0.47), 0.020)
		_:
			bridge_z = 0.12
			main_secs = [[-0.50, 0.020, 0.014, -0.018], [-0.44, 0.046, 0.030, -0.034], [-0.16, 0.056, 0.040, -0.042],
				[0.12, 0.064, 0.046, -0.048], [0.36, 0.070, 0.050, -0.052], [0.46, 0.054, 0.038, -0.040]]
			_loft(main_secs, 0.0, 1.5)
			_loft([[-0.04, 0.016, 0.056, 0.02], [0.02, 0.032, 0.076, 0.02], [0.18, 0.034, 0.082, 0.02], [0.30, 0.016, 0.058, 0.02]], 0.0, 1.2)
			for s: float in [-1.0, 1.0]:
				_loft([[0.00, 0.010, 0.010, -0.016], [0.06, 0.028, 0.028, -0.034], [0.38, 0.030, 0.030, -0.036], [0.48, 0.020, 0.020, -0.026]], s * 0.116, 1.2)
				_loft([[0.12, 0.036, 0.006, -0.010], [0.32, 0.036, 0.006, -0.010]], s * 0.08, 0.6)
				_engine(Vector3(s * 0.116, -0.003, 0.48), 0.022)
			_engine(Vector3(0, 0, 0.46), 0.030)


## Konföderation: schmale, offene Gerüste mit Klingen und freiliegenden Triebwerken.
func _konfoederation(role: String) -> void:
	match role:
		"schlachtschiff":
			bridge_z = 0.15
			# Das Geschütz ist das Schiff: ein Lauf über die halbe Länge
			main_secs = [[-0.12, 0.022, 0.020, -0.024], [-0.04, 0.046, 0.034, -0.038], [0.12, 0.062, 0.040, -0.044],
				[0.32, 0.066, 0.040, -0.044], [0.44, 0.044, 0.030, -0.034]]
			_loft(main_secs, 0.0, 1.8)
			_loft([[-0.50, 0.017, 0.018, -0.018], [-0.47, 0.022, 0.023, -0.023], [-0.45, 0.015, 0.016, -0.016], [0.0, 0.017, 0.018, -0.018]], 0.0, 1.0)
			for z: float in [-0.38, -0.29, -0.20]:
				_hoop(z, 0.036, 0.006, 0.014)
			for s: float in [-1.0, 1.0]:
				_loft([[-0.42, 0.003, 0.004, -0.010], [-0.30, 0.007, 0.007, -0.012], [-0.02, 0.010, 0.010, -0.014]], s * 0.040, 0.8)
				_loft([[0.02, 0.004, 0.003, -0.006], [0.16, 0.014, 0.010, -0.014], [0.36, 0.018, 0.012, -0.016], [0.50, 0.005, 0.003, -0.006]], s * 0.120, 1.0)
				_loft([[0.18, 0.030, 0.004, -0.008], [0.34, 0.030, 0.004, -0.008]], s * 0.088, 0.5)
				_loft([[0.20, 0.003, 0.030, 0.0], [0.34, 0.006, 0.096, 0.0], [0.44, 0.003, 0.120, 0.05]], s * 0.120, 0.2)
				_engine(Vector3(s * 0.030, 0.012, 0.45), 0.022)
				_engine(Vector3(s * 0.030, -0.022, 0.45), 0.018)
			_loft([[0.02, 0.012, 0.050, 0.02], [0.08, 0.024, 0.066, 0.02], [0.26, 0.024, 0.066, 0.02], [0.34, 0.010, 0.046, 0.02]], 0.0, 1.2)
		"traeger":
			bridge_z = 0.23
			# Zwei Kufen und ein Rückgrat, dazwischen hängen die Drohnen
			main_secs = [[-0.34, 0.012, 0.014, -0.010], [-0.26, 0.026, 0.024, -0.016], [0.10, 0.032, 0.030, -0.020],
				[0.32, 0.046, 0.034, -0.030], [0.46, 0.034, 0.026, -0.024]]
			_loft(main_secs, 0.0, 1.6)
			for s: float in [-1.0, 1.0]:
				_loft([[-0.50, 0.005, 0.004, -0.010], [-0.40, 0.018, 0.014, -0.026], [0.26, 0.022, 0.016, -0.032], [0.42, 0.012, 0.008, -0.018]], s * 0.150, 1.5)
				for i in 6:
					var z := -0.30 + i * 0.105
					_loft([[z, 0.062, 0.010, 0.002], [z + 0.022, 0.062, 0.010, 0.002]], s * 0.080, 0.4)
					_loft([[z + 0.036, 0.013, -0.002, -0.022], [z + 0.082, 0.013, -0.002, -0.022]], s * 0.062, 0.5)
					_loft([[z + 0.036, 0.013, -0.002, -0.022], [z + 0.082, 0.013, -0.002, -0.022]], s * 0.108, 0.5)
				_loft([[0.20, 0.003, 0.02, 0.0], [0.30, 0.006, 0.070, 0.0], [0.42, 0.003, 0.090, 0.04]], s * 0.150, 0.2)
				_engine(Vector3(s * 0.150, -0.008, 0.42), 0.016)
				_engine(Vector3(s * 0.020, 0.0, 0.46), 0.018)
			_loft([[0.14, 0.008, 0.046, 0.02], [0.19, 0.018, 0.060, 0.02], [0.30, 0.018, 0.060, 0.02], [0.36, 0.008, 0.044, 0.02]], 0.0, 1.0)
		"torpedo":
			bridge_z = 0.02
			# Zwei riesige Rohre tragen einen winzigen Rumpf
			main_secs = [[-0.22, 0.012, 0.016, -0.010], [-0.12, 0.030, 0.034, -0.020], [0.16, 0.036, 0.040, -0.024], [0.40, 0.026, 0.028, -0.020]]
			_loft(main_secs, 0.0, 1.5)
			for s: float in [-1.0, 1.0]:
				_loft([[-0.50, 0.036, 0.034, -0.040], [-0.46, 0.044, 0.042, -0.048], [-0.42, 0.036, 0.034, -0.040], [0.10, 0.036, 0.034, -0.040], [0.20, 0.018, 0.014, -0.020]], s * 0.086, 1.3)
				_loft([[-0.02, 0.030, 0.006, -0.006], [0.12, 0.030, 0.006, -0.006]], s * 0.046, 0.5)
				_loft([[0.10, 0.003, 0.0, -0.02], [0.28, 0.006, 0.0, -0.085], [0.44, 0.003, -0.03, -0.110]], s * 0.040, 0.2)
				_engine(Vector3(s * 0.086, -0.003, 0.20), 0.014)
			_loft([[0.12, 0.003, 0.05, 0.02], [0.30, 0.007, 0.110, 0.02], [0.42, 0.003, 0.130, 0.05]], 0.0, 0.2)
			_engine(Vector3(0, 0.003, 0.40), 0.034)
		"hilfe":
			bridge_z = 0.13
			# Störschiff: eine Nadel mit Antennenringen und Stacheln
			main_secs = [[-0.50, 0.004, 0.004, -0.004], [-0.30, 0.014, 0.014, -0.014], [-0.05, 0.036, 0.032, -0.032], [0.22, 0.044, 0.036, -0.036], [0.42, 0.028, 0.024, -0.024]]
			_loft(main_secs, 0.0, 1.4)
			_hoop(-0.24, 0.085, 0.006, 0.010)
			_hoop(-0.04, 0.140, 0.007, 0.012)
			_hoop(0.16, 0.110, 0.006, 0.010)
			for s: float in [-1.0, 1.0]:
				_loft([[-0.055, 0.056, 0.003, -0.003], [-0.030, 0.056, 0.003, -0.003]], s * 0.085, 0.0)
				_loft([[-0.255, 0.036, 0.003, -0.003], [-0.232, 0.036, 0.003, -0.003]], s * 0.048, 0.0)
				_loft([[0.148, 0.034, 0.003, -0.003], [0.172, 0.034, 0.003, -0.003]], s * 0.076, 0.0)
				_loft([[-0.12, 0.002, 0.002, -0.004], [0.06, 0.006, 0.005, -0.007], [0.46, 0.002, 0.002, -0.004]], s * 0.145, 0.4)
				_engine(Vector3(s * 0.018, 0, 0.42), 0.020)
			_loft([[0.02, 0.008, 0.046, 0.02], [0.08, 0.018, 0.056, 0.02], [0.20, 0.016, 0.054, 0.02], [0.28, 0.006, 0.038, 0.02]], 0.0, 1.0)
		"kreuzer":
			bridge_z = 0.10
			# Zerstörer: gespaltener Bug, breite Triebwerksbank
			main_secs = [[-0.20, 0.030, 0.018, -0.022], [-0.10, 0.052, 0.030, -0.034], [0.14, 0.060, 0.036, -0.038],
				[0.34, 0.078, 0.034, -0.036], [0.46, 0.060, 0.026, -0.028]]
			_loft(main_secs, 0.0, 1.6)
			for s: float in [-1.0, 1.0]:
				_loft([[-0.50, 0.003, 0.004, -0.014], [-0.42, 0.012, 0.014, -0.022], [-0.22, 0.020, 0.022, -0.028], [-0.02, 0.022, 0.026, -0.030]], s * 0.044, 1.6)
				_loft([[0.00, 0.004, 0.003, -0.006], [0.20, 0.018, 0.010, -0.014], [0.38, 0.018, 0.010, -0.014], [0.50, 0.004, 0.003, -0.006]], s * 0.112, 0.8)
				_loft([[0.10, 0.004, 0.02, -0.02], [0.26, 0.006, 0.080, -0.060], [0.40, 0.003, 0.100, -0.080]], s * 0.112, 0.2)
				_engine(Vector3(s * 0.050, 0.0, 0.46), 0.018)
				_engine(Vector3(s * 0.112, -0.002, 0.44), 0.012)
			_engine(Vector3(0, 0, 0.46), 0.022)
			_loft([[-0.08, 0.010, 0.038, 0.01], [0.0, 0.026, 0.056, 0.01], [0.20, 0.028, 0.060, 0.01], [0.34, 0.012, 0.044, 0.01]], 0.0, 1.4)
		_:
			bridge_z = 0.06
			# Jagdkorvette: Pfeil mit vorgestreckten Klingen
			main_secs = [[-0.42, 0.006, 0.006, -0.008], [-0.26, 0.028, 0.022, -0.022], [0.06, 0.040, 0.032, -0.030], [0.30, 0.046, 0.032, -0.030], [0.44, 0.030, 0.024, -0.024]]
			_loft(main_secs, 0.0, 1.4)
			for s: float in [-1.0, 1.0]:
				_loft([[-0.50, 0.002, 0.000, -0.006], [-0.24, 0.010, 0.006, -0.012], [0.16, 0.018, 0.008, -0.014], [0.30, 0.006, 0.002, -0.008]], s * 0.130, 0.7)
				_loft([[0.02, 0.048, 0.003, -0.007], [0.18, 0.048, 0.003, -0.007]], s * 0.085, 0.3)
				_loft([[0.14, 0.003, 0.02, 0.0], [0.30, 0.006, 0.080, 0.0], [0.44, 0.003, 0.105, 0.04]], s * 0.040, 0.2)
				_engine(Vector3(s * 0.024, 0, 0.44), 0.030)
			_loft([[-0.10, 0.008, 0.034, 0.01], [-0.02, 0.020, 0.050, 0.01], [0.14, 0.018, 0.048, 0.01], [0.24, 0.006, 0.036, 0.01]], 0.0, 1.0)


## Die Brücke steht auf einem Turm, damit der eigene Rumpf den Blick nach vorn frei lässt.
func _bridge_spot() -> Vector3:
	var top := 0.0
	for k in 30:
		top = maxf(top, crest(spine, lerpf(-0.5, bridge_z + 0.02, k / 29.0)))
	top += 0.017
	if length >= 300.0:              # auch über die großen Geschützbatterien hinweg
		top = maxf(top, profile(main_secs, lerpf(maxf(main_secs[0][0], -0.4), bridge_z, 0.72)).y + 0.060)
	return Vector3(0, top * length + 0.6, bridge_z * length)


## Höchster Punkt der Mittellinie an einer Stelle z, Schwanzflossen zählen nicht.
static func crest(parts: Array, z: float) -> float:
	var top := 0.0
	for secs: Array in parts:
		if z >= secs[0][0] and z <= secs[secs.size() - 1][0] and secs[1][1] > 0.009:
			top = maxf(top, profile(secs, z).y)
	return top


## Ring um den Rumpf: Radius, halbe Dicke und Breite als Anteil der Länge.
func _hoop(z: float, r: float, thick: float, wide: float) -> void:
	var n := 40
	var L := length
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var d0 := Vector3(cos(a0) * girth, sin(a0), 0)
		var d1 := Vector3(cos(a1) * girth, sin(a1), 0)
		var c := (d0 + d1) * 0.5 * r * L + Vector3(0, 0, z * L)
		var ro := (r + thick) * L
		var ri := (r - thick) * L
		var f := Vector3(0, 0, (z - wide * 0.5) * L)
		var g := Vector3(0, 0, (z + wide * 0.5) * L)
		var k := wide * 0.18 * L
		var cut := Vector3(0, 0, k)
		_quad(d0 * ro + f + cut, d1 * ro + f + cut, d1 * ro + g - cut, d0 * ro + g - cut, c)
		_greebles(d0 * ro + f + cut, d1 * ro + f + cut, d1 * ro + g - cut, d0 * ro + g - cut, ((d0 + d1) * 0.5).normalized(), 0.8)
		_quad(d0 * ri + f, d1 * ri + f, d1 * ri + g, d0 * ri + g, c)
		_quad(d0 * ro + f + cut, d1 * ro + f + cut, d1 * ri + f, d0 * ri + f, c)
		_quad(d0 * ro + g - cut, d1 * ro + g - cut, d1 * ri + g, d0 * ri + g, c)


func _engine(p: Vector3, r: float) -> void:
	var c := Vector3(p.x * girth, p.y, p.z) * length
	var rad := r * length
	engines.append([c, rad])
	# Düsenring
	var n := 20
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var d0 := Vector3(cos(a0), sin(a0), 0)
		var d1 := Vector3(cos(a1), sin(a1), 0)
		var z0 := Vector3(0, 0, -rad * 0.8)
		var z1 := Vector3(0, 0, rad * 0.9)
		_quad(c + d0 * rad * 1.05 + z0, c + d1 * rad * 1.05 + z0, c + d1 * rad * 1.25 + z1, c + d0 * rad * 1.25 + z1, c)
		_quad(c + d0 * rad * 1.25 + z1, c + d1 * rad * 1.25 + z1, c + d1 * rad * 1.02 + z1, c + d0 * rad * 1.02 + z1, c)
		_quad(c + d0 * rad * 1.02 + z1, c + d1 * rad * 1.02 + z1, c + d1 * rad * 0.9, c + d0 * rad * 0.9, c + d0 * rad * 3.0 + d1 * rad * 3.0)


# --- Geometrie ----------------------------------------------------------------

func _tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		verts.append_array([a, c, b])
	else:
		verts.append_array([a, b, c])
	norms.append_array([n, n, n])


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3) -> Vector3:
	var n := (c - a).cross(d - b)
	if n.length_squared() < 1e-8:
		return Vector3.UP
	n = n.normalized()
	if n.dot((a + b + c + d) * 0.25 - inside) < 0.0:
		n = -n
	_tri(a, b, c, n)
	_tri(a, c, d, n)
	return n


## Zwölfeckiger Querschnitt mit Schultern und seitlicher Rinne.
func _ring(sec: Array, x: float) -> PackedVector3Array:
	var L := length
	var w: float = sec[1] * L
	var t: float = sec[2] * L
	var b: float = sec[3] * L
	var z: float = sec[0] * L
	var c := Vector3(x * L, 0, z)
	var hi := lerpf(b, t, 0.66)
	var m1 := lerpf(b, t, 0.54)
	var m2 := lerpf(b, t, 0.44)
	var lo := lerpf(b, t, 0.32)
	var r := PackedVector3Array()
	for p: Vector2 in [Vector2(0.58, t), Vector2(1.0, hi), Vector2(0.93, m1), Vector2(0.93, m2), Vector2(1.0, lo), Vector2(0.55, b)]:
		r.append(c + Vector3(p.x * w, p.y, 0))
	for i in range(5, -1, -1):
		var q := r[i]
		r.append(Vector3(2.0 * c.x - q.x, q.y, q.z))
	return r


func _loft(secs: Array, x: float, greeble: float) -> void:
	x *= girth
	for s: Array in secs:
		s[1] *= girth
	if x == 0.0:
		spine.append(secs)
	var rings := []
	for s: Array in secs:
		rings.append(_ring(s, x))
	for i in secs.size() - 1:
		var r0: PackedVector3Array = rings[i]
		var r1: PackedVector3Array = rings[i + 1]
		var inside := (_center(r0) + _center(r1)) * 0.5
		for k in 12:
			var k2 := (k + 1) % 12
			var n := _quad(r0[k], r0[k2], r1[k2], r1[k], inside)
			if greeble > 0.0:
				_greebles(r0[k], r0[k2], r1[k2], r1[k], n, greeble)
	for e in 2:
		var r: PackedVector3Array = rings[0] if e == 0 else rings[rings.size() - 1]
		var n := Vector3(0, 0, -1.0 if e == 0 else 1.0)
		for k in range(1, 11):
			_tri(r[0], r[k], r[k + 1], n)


func _center(r: PackedVector3Array) -> Vector3:
	var c := Vector3.ZERO
	for p in r:
		c += p
	return c / r.size()


func _greebles(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, density: float) -> void:
	var area := (c - a).cross(d - b).length() * 0.5
	var unit := clampf(length / 640.0, 0.30, 1.3)
	var along := ((d - a) + (c - b)).normalized()
	var across := n.cross(along).normalized()
	var wide := ((b - a) + (c - d)).length() * 0.5
	# Aufgesetzte Panzerplatten
	var plates := int(area * density / (900.0 * unit * unit)) + (1 if rng.randf() < 0.4 else 0)
	for i in plates:
		var p := _pick(a, b, c, d)
		if n.y > 0.3 and absf(p.x) < BRIDGE_CLEAR and absf(p.z - bridge_z * length) < BRIDGE_CLEAR:
			continue
		var sx := minf(rng.randf_range(5.0, 15.0) * unit, wide * 0.38)
		_box(p, along, across, n, Vector3(rng.randf_range(12.0, 34.0) * unit, rng.randf_range(0.5, 1.3) * unit, sx * 2.0), 0.93)
	# Kleine Aufbauten
	var bits := int(area * density / (230.0 * unit * unit))
	for i in bits:
		var p := _pick(a, b, c, d)
		if n.y > 0.3 and absf(p.x) < BRIDGE_CLEAR and absf(p.z - bridge_z * length) < BRIDGE_CLEAR:
			continue
		var s := pow(rng.randf(), 2.2)
		var size := Vector3(lerpf(1.8, 13.0, s), lerpf(0.7, 4.2, s * rng.randf()), lerpf(1.2, 6.5, s)) * unit
		if rng.randf() < 0.18:
			size = Vector3(rng.randf_range(14.0, 40.0), 0.7, 0.9) * unit      # Leitungen
		size.z = minf(size.z, wide * 0.5)
		_box(p, along, across, n, size, rng.randf_range(0.72, 0.96))


func _pick(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> Vector3:
	var u := rng.randf_range(0.12, 0.88)
	var v := rng.randf_range(0.04, 0.96)
	return a.lerp(b, u).lerp(d.lerp(c, u), v)


func _box(p: Vector3, x: Vector3, z: Vector3, y: Vector3, size: Vector3, taper: float) -> void:
	var hx := x * size.x * 0.5
	var hz := z * size.z * 0.5
	var lo := p - y * 0.4
	var hi := p + y * size.y
	var l := [lo - hx - hz, lo + hx - hz, lo + hx + hz, lo - hx + hz]
	var t := [hi + (-hx - hz) * taper, hi + (hx - hz) * taper, hi + (hx + hz) * taper, hi + (-hx + hz) * taper]
	_quad(t[0], t[1], t[2], t[3], lo)
	for i in 4:
		var j := (i + 1) % 4
		_quad(l[i], l[j], t[j], t[i], p)


## Halbe Breite und Oberkante des Hauptrumpfs an einer Stelle z (Anteil der Länge).
static func profile(secs: Array, z: float) -> Vector3:
	for i in secs.size() - 1:
		var a: Array = secs[i]
		var b: Array = secs[i + 1]
		if z >= a[0] and z <= b[0]:
			var k: float = (z - a[0]) / (b[0] - a[0])
			return Vector3(lerpf(a[1], b[1], k), lerpf(a[2], b[2], k), lerpf(a[3], b[3], k))
	var e: Array = secs[0] if z < secs[0][0] else secs[secs.size() - 1]
	return Vector3(e[1], e[2], e[3])
