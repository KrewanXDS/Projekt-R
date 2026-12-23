class_name ShipBuilder
extends RefCounted
## Baut die Schiffsrümpfe zur Laufzeit: gestreckte Rumpfkörper, Panzerplatten und
## viele Aufbauten. Die Oberfläche selbst kommt aus shaders/hull.gdshader.

static var cache := {}

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var rng := RandomNumberGenerator.new()
var length := 100.0
var main_secs: Array = []
var engines: Array = []          # [Position, Radius]


static func get_model(cls: String, faction: String) -> Dictionary:
	var key := cls + faction
	if not cache.has(key):
		var b := ShipBuilder.new()
		cache[key] = b._build(cls, faction)
	return cache[key]


func _build(cls: String, faction: String) -> Dictionary:
	length = ShipDB.CLASSES[cls].length
	rng.seed = hash(cls + faction)
	if ShipDB.FACTIONS[faction].form == "union":
		_union(cls)
	else:
		_dominion(cls)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var box := mesh.get_aabb()
	var half := Vector3(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.y), absf(box.end.y)), length * 0.5)
	return {"mesh": mesh, "half": half, "engines": engines, "secs": main_secs}


# --- Schiffsformen. Alle Maße als Anteil der Schiffslänge. Vorn ist -Z. -----

func _union(cls: String) -> void:
	match cls:
		"schlachtschiff":
			main_secs = [[-0.50, 0.012, 0.008, -0.010], [-0.47, 0.030, 0.016, -0.018], [-0.30, 0.055, 0.028, -0.030],
				[-0.10, 0.075, 0.036, -0.040], [0.12, 0.085, 0.040, -0.046], [0.36, 0.088, 0.042, -0.048], [0.46, 0.070, 0.036, -0.040]]
			_loft(main_secs, 0.0, 1.5)
			_loft([[-0.16, 0.022, 0.044, 0.02], [-0.10, 0.040, 0.056, 0.02], [0.14, 0.048, 0.062, 0.02], [0.38, 0.050, 0.060, 0.02], [0.43, 0.036, 0.048, 0.02]], 0.0, 1.6)
			_loft([[0.135, 0.016, 0.086, 0.05], [0.16, 0.026, 0.092, 0.05], [0.29, 0.026, 0.092, 0.05], [0.31, 0.016, 0.080, 0.05]], 0.0, 1.2)
			for s: float in [-1.0, 1.0]:
				_loft([[-0.02, 0.008, 0.006, -0.010], [0.03, 0.020, 0.018, -0.022], [0.38, 0.022, 0.020, -0.026], [0.47, 0.016, 0.014, -0.018]], s * 0.108, 1.3)
				_loft([[0.255, 0.003, 0.112, 0.08], [0.27, 0.004, 0.128, 0.08], [0.285, 0.003, 0.112, 0.08]], s * 0.018, 0.0)
				_engine(Vector3(s * 0.108, -0.004, 0.47), 0.015)
				_engine(Vector3(s * 0.036, 0.012, 0.46), 0.020)
				_engine(Vector3(s * 0.036, -0.022, 0.46), 0.016)
			_loft([[-0.22, 0.010, -0.03, -0.045], [-0.15, 0.024, -0.03, -0.062], [0.26, 0.026, -0.03, -0.066], [0.36, 0.012, -0.03, -0.050]], 0.0, 1.2)
		"traeger":
			main_secs = [[-0.50, 0.060, 0.016, -0.020], [-0.46, 0.088, 0.024, -0.034], [-0.10, 0.100, 0.028, -0.048],
				[0.30, 0.105, 0.028, -0.052], [0.44, 0.095, 0.026, -0.044], [0.48, 0.070, 0.020, -0.034]]
			_loft(main_secs, 0.0, 1.3)
			# Flugdeck, seitliche Hangars und Turm
			_loft([[-0.49, 0.042, 0.034, 0.01], [0.42, 0.050, 0.038, 0.01]], 0.0, 0.5)
			_loft([[0.04, 0.010, 0.080, 0.02], [0.08, 0.020, 0.092, 0.02], [0.18, 0.020, 0.092, 0.02], [0.22, 0.012, 0.070, 0.02]], 0.078, 1.2)
			for s: float in [-1.0, 1.0]:
				_loft([[-0.34, 0.010, 0.004, -0.020], [-0.30, 0.026, 0.012, -0.030], [0.30, 0.028, 0.012, -0.034], [0.36, 0.012, 0.004, -0.024]], s * 0.125, 1.4)
				_engine(Vector3(s * 0.050, -0.010, 0.48), 0.020)
				_engine(Vector3(s * 0.016, -0.012, 0.48), 0.014)
		"torpedoschiff":
			main_secs = [[-0.44, 0.018, 0.012, -0.014], [-0.36, 0.036, 0.024, -0.026], [0.0, 0.040, 0.030, -0.032],
				[0.30, 0.056, 0.038, -0.040], [0.46, 0.042, 0.030, -0.032]]
			_loft(main_secs, 0.0, 1.4)
			_loft([[0.12, 0.014, 0.060, 0.02], [0.18, 0.026, 0.070, 0.02], [0.30, 0.024, 0.066, 0.02], [0.36, 0.012, 0.046, 0.02]], 0.0, 1.2)
			# Große Torpedorohre an beiden Seiten
			for s: float in [-1.0, 1.0]:
				_loft([[-0.50, 0.026, 0.026, -0.026], [-0.46, 0.032, 0.034, -0.034], [0.16, 0.032, 0.034, -0.034], [0.22, 0.018, 0.018, -0.018]], s * 0.074, 1.6)
				_engine(Vector3(s * 0.024, 0, 0.46), 0.022)
		"reparaturschiff":
			main_secs = [[-0.30, 0.034, 0.024, -0.024], [-0.24, 0.056, 0.038, -0.038], [0.10, 0.060, 0.042, -0.044],
				[0.36, 0.058, 0.040, -0.042], [0.46, 0.042, 0.030, -0.030]]
			_loft(main_secs, 0.0, 1.7)
			_loft([[-0.12, 0.018, 0.064, 0.02], [-0.06, 0.032, 0.074, 0.02], [0.14, 0.032, 0.074, 0.02], [0.24, 0.016, 0.052, 0.02]], 0.0, 1.5)
			# Greifarme nach vorn und Werkstattmodule
			for s: float in [-1.0, 1.0]:
				_loft([[-0.50, 0.005, 0.006, -0.006], [-0.44, 0.012, 0.012, -0.012], [-0.18, 0.012, 0.012, -0.012], [-0.12, 0.006, 0.006, -0.006]], s * 0.052, 1.2)
				_loft([[-0.02, 0.018, 0.018, -0.024], [0.02, 0.030, 0.030, -0.036], [0.22, 0.030, 0.030, -0.036], [0.26, 0.018, 0.018, -0.024]], s * 0.105, 1.8)
				_engine(Vector3(s * 0.026, 0, 0.46), 0.022)
		"kreuzer":
			main_secs = [[-0.50, 0.014, 0.010, -0.012], [-0.44, 0.040, 0.022, -0.024], [-0.28, 0.050, 0.030, -0.030],
				[-0.24, 0.042, 0.026, -0.026], [0.02, 0.046, 0.030, -0.032], [0.10, 0.078, 0.042, -0.044], [0.40, 0.080, 0.044, -0.046], [0.47, 0.060, 0.034, -0.036]]
			_loft(main_secs, 0.0, 1.5)
			_loft([[0.02, 0.018, 0.050, 0.02], [0.08, 0.034, 0.066, 0.02], [0.32, 0.036, 0.068, 0.02], [0.40, 0.022, 0.050, 0.02]], 0.0, 1.5)
			_loft([[0.14, 0.014, 0.094, 0.05], [0.17, 0.020, 0.10, 0.05], [0.25, 0.018, 0.096, 0.05]], 0.0, 1.0)
			for s: float in [-1.0, 1.0]:
				_loft([[-0.34, 0.006, 0.008, -0.010], [-0.28, 0.014, 0.014, -0.016], [-0.08, 0.014, 0.014, -0.016], [-0.02, 0.006, 0.008, -0.010]], s * 0.062, 1.2)
				_engine(Vector3(s * 0.034, 0.004, 0.47), 0.024)
			_engine(Vector3(0, -0.012, 0.47), 0.016)
		_:
			main_secs = [[-0.50, 0.010, 0.008, -0.010], [-0.42, 0.034, 0.022, -0.024], [-0.18, 0.046, 0.032, -0.032],
				[0.10, 0.052, 0.038, -0.040], [0.36, 0.060, 0.044, -0.044], [0.46, 0.046, 0.034, -0.034]]
			_loft(main_secs, 0.0, 1.5)
			_loft([[-0.06, 0.014, 0.046, 0.02], [0.0, 0.026, 0.066, 0.02], [0.18, 0.028, 0.072, 0.02], [0.30, 0.014, 0.050, 0.02]], 0.0, 1.2)
			for s: float in [-1.0, 1.0]:
				_loft([[0.08, 0.008, 0.006, -0.012], [0.14, 0.022, 0.020, -0.026], [0.40, 0.024, 0.022, -0.028], [0.48, 0.016, 0.014, -0.020]], s * 0.105, 1.2)
				_loft([[0.18, 0.030, 0.004, -0.008], [0.34, 0.030, 0.004, -0.008]], s * 0.07, 0.6)
				_engine(Vector3(s * 0.105, -0.003, 0.48), 0.018)
			_engine(Vector3(0, 0, 0.46), 0.026)


func _dominion(cls: String) -> void:
	var w := {"schlachtschiff": 1.0, "kreuzer": 1.08, "fregatte": 1.25, "traeger": 1.45, "torpedoschiff": 0.9, "reparaturschiff": 1.1}[cls] as float
	main_secs = [[-0.24, 0.030 * w, 0.014, -0.016], [-0.12, 0.070 * w, 0.030, -0.030], [0.10, 0.115 * w, 0.038, -0.036],
		[0.30, 0.135 * w, 0.034, -0.034], [0.42, 0.100 * w, 0.030, -0.030], [0.47, 0.070 * w, 0.024, -0.024]]
	_loft(main_secs, 0.0, 1.4)
	for s: float in [-1.0, 1.0]:
		# Zangenbug
		_loft([[-0.50, 0.004, 0.004, -0.012], [-0.40, 0.014, 0.012, -0.018], [-0.20, 0.026, 0.022, -0.024], [0.02, 0.032, 0.028, -0.028]], s * 0.052 * w, 1.5)
		# Seitliche Klingen
		_loft([[0.02, 0.004, 0.002, -0.006], [0.20, 0.022, 0.010, -0.012], [0.40, 0.020, 0.009, -0.011], [0.50, 0.004, 0.003, -0.005]], s * 0.150 * w, 0.8)
		_engine(Vector3(s * 0.045 * w, 0.002, 0.47), 0.021)
		if cls != "fregatte":
			_loft([[0.10, 0.004, 0.09, 0.03], [0.24, 0.007, 0.115, 0.03], [0.38, 0.004, 0.135, 0.03]], s * 0.065 * w, 0.2)
			_loft([[0.12, 0.004, -0.03, -0.075], [0.26, 0.006, -0.03, -0.10], [0.36, 0.003, -0.03, -0.105]], s * 0.040 * w, 0.2)
	_loft([[-0.14, 0.012, 0.034, 0.01], [-0.02, 0.036, 0.056, 0.01], [0.22, 0.044, 0.066, 0.01], [0.40, 0.020, 0.044, 0.01]], 0.0, 1.5)
	_loft([[0.10, 0.008, 0.080, 0.05], [0.16, 0.018, 0.094, 0.05], [0.26, 0.016, 0.090, 0.05], [0.33, 0.006, 0.070, 0.05]], 0.0, 0.8)
	if cls == "torpedoschiff":
		for s: float in [-1.0, 1.0]:
			_loft([[-0.40, 0.022, 0.020, -0.034], [-0.36, 0.030, 0.028, -0.040], [0.20, 0.030, 0.028, -0.040], [0.28, 0.012, 0.010, -0.020]], s * 0.115, 1.5)
	elif cls == "reparaturschiff":
		for s: float in [-1.0, 1.0]:
			_loft([[-0.10, 0.016, 0.050, -0.020], [-0.04, 0.034, 0.062, -0.030], [0.20, 0.034, 0.062, -0.030], [0.28, 0.014, 0.040, -0.020]], s * 0.135, 1.7)
	elif cls == "traeger":
		_loft([[-0.22, 0.060, 0.044, 0.01], [-0.18, 0.074, 0.050, 0.01], [0.32, 0.080, 0.052, 0.01], [0.38, 0.050, 0.040, 0.01]], 0.0, 0.7)
	if cls == "schlachtschiff":
		_engine(Vector3(0.0, 0.012, 0.47), 0.026)


func _engine(p: Vector3, r: float) -> void:
	var c := p * length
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
	var unit := clampf(length / 640.0, 0.45, 1.0)
	var along := ((d - a) + (c - b)).normalized()
	var across := n.cross(along).normalized()
	var wide := ((b - a) + (c - d)).length() * 0.5
	# Aufgesetzte Panzerplatten
	var plates := int(area * density / (900.0 * unit * unit)) + (1 if rng.randf() < 0.4 else 0)
	for i in plates:
		var p := _pick(a, b, c, d)
		var sx := minf(rng.randf_range(5.0, 15.0) * unit, wide * 0.38)
		_box(p, along, across, n, Vector3(rng.randf_range(12.0, 34.0) * unit, rng.randf_range(0.5, 1.3) * unit, sx * 2.0), 0.93)
	# Kleine Aufbauten
	var bits := int(area * density / (230.0 * unit * unit))
	for i in bits:
		var p := _pick(a, b, c, d)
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
