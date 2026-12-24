class_name StationBuilder
extends ShipBuilder
## Baut die Verteidigungsanlagen: Raumstationen und Plattformen, rund um die Hochachse.
## Alle Maße als Anteil des Durchmessers (length), nur die Größe der kleinen Türme in Metern.

var guns: Array[Dictionary] = []      # {kind, pos, dir, arc, size}
## Große, einzeln angreifbare Teile wie an den Schiffen
var batteries: Array = []             # [Position, Größe]
var dome: Array = []                  # [Position, Größe]
var deck := 0.0                       # Größe der Kommandobrücke, 0 ohne
var deck_at := Vector3.ZERO
var tubes: Array = []                 # [Position, Breite, Winkel]
var hangar: Array = []                # ebenso, leer ohne Staffeln


static func get_station(cls: String, faction: String) -> Dictionary:
	var key := cls + faction
	if not cache.has(key):
		var b := StationBuilder.new()
		cache[key] = b._build_station(cls)
	return cache[key]


func _build_station(cls: String) -> Dictionary:
	var spec: Dictionary = ShipDB.CLASSES[cls]
	length = spec.length
	rng.seed = hash(cls)
	bridge_z = 9.0                       # die glatte Zone unter der Schiffsbrücke gibt es hier nicht
	var rep: bool = spec.faction == "republik"
	if DefenseDB.is_station(cls):
		if rep:
			_station_republik(spec, cls.ends_with("_festung"))
		else:
			_station_konfoederation(spec, cls.ends_with("_festung"))
	elif rep:
		_platform_republik(spec)
	else:
		_platform_konfoederation(spec)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var box := mesh.get_aabb()
	var half := Vector3(length * 0.5, maxf(absf(box.position.y), absf(box.end.y)), length * 0.5)
	return {"mesh": mesh, "half": half, "engines": [], "guns": guns, "batteries": batteries, "dome": dome, "deck": deck, "bridge": deck_at, "tubes": tubes, "hangar": hangar}


# --- Formen -------------------------------------------------------------------

## Breiter Wohnring um eine gestufte Spindel, vier Dockarme und ein hoher Kommandoturm.
func _station_republik(spec: Dictionary, big: bool) -> void:
	_turn([[-0.26, 0.012], [-0.24, 0.030], [-0.15, 0.040], [-0.13, 0.085], [-0.09, 0.100], [-0.07, 0.150], [0.035, 0.165], [0.055, 0.130],
		[0.075, 0.125], [0.09, 0.080], [0.15, 0.066], [0.165, 0.036], [0.225, 0.030]], 16, 1.3)
	# Kommandokopf
	_turn([[0.222, 0.030], [0.236, 0.062], [0.256, 0.066], [0.268, 0.044], [0.274, 0.020]], 16, 1.0)
	_turn([[0.27, 0.005], [0.34, 0.002]], 6, 0.0)
	_ring_y(0.0, 0.395, 0.455, 0.030, 32, 1.4)
	_ring_y(0.036, 0.405, 0.445, 0.010, 32, 1.0)
	if big:
		_ring_y(-0.115, 0.255, 0.300, 0.018, 28, 1.2)
		_ring_y(0.105, 0.215, 0.250, 0.013, 28, 1.0)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		_beam(a, 0.13, 0.40, 0.030, -0.022, 0.024, 1.2)
		_beam(a, 0.15, 0.36, 0.012, 0.024, 0.040, 0.8)
		# Dockköpfe außen am Ring
		_beam(a, 0.45, 0.50, 0.046, -0.034, 0.036, 1.0)
		_beam(a, 0.40, 0.45, 0.022, -0.090, -0.030, 1.0)
		if big:
			_beam(a + PI * 0.25, 0.09, 0.262, 0.016, -0.126, -0.104, 1.0)
			_beam(a + PI * 0.25, 0.06, 0.222, 0.012, 0.098, 0.112, 1.0)
	_guns("kanone", spec.kanone, 0.425, 0.047, 7.5 if big else 6.5, 0.0)
	_guns("laser", spec.laser, 0.150, 0.047, 3.8, 0.5)
	_tubes(spec.torpedo, 0.16, -0.02)
	# Vorn und seitlich die Batterien, auf den Dockköpfen Schild, Hangar und Rohre
	for a: float in [0.0, PI * 0.5, -PI * 0.5]:
		batteries.append([_at(a, 0.425, 0.047), length * 0.027])
	dome = [_at(PI * 0.75, 0.465, 0.040), length * 0.032]
	hangar = [_at(-PI * 0.75, 0.465, 0.036), length * 0.085, -PI * 0.75]
	tubes = [_at(PI * 0.25, 0.465, 0.036), length * 0.065, PI * 0.25]
	deck = length * 0.045
	deck_at = Vector3(0, 0.262, -0.036) * length


## Senkrechte Nadel mit drei Klingen, offenen Ringen und Gestellen voller Drohnen.
func _station_konfoederation(spec: Dictionary, big: bool) -> void:
	_turn([[-0.40, 0.002], [-0.30, 0.014], [-0.17, 0.026], [-0.14, 0.060], [-0.05, 0.080], [0.04, 0.074], [0.07, 0.050], [0.17, 0.034],
		[0.20, 0.044], [0.235, 0.036], [0.30, 0.012], [0.42, 0.002]], 10, 1.6)
	var arms := 3
	for i in arms:
		var a := TAU * i / arms + PI / 2.0
		_blade(a, 0.05, 0.50, [[-0.050, 0.046, 0.022], [-0.040, 0.030, 0.026], [-0.030, 0.050, 0.018], [-0.120, 0.150, 0.007]], 1.4)
		# Drohnengestelle an den Armen
		for k in 5:
			var r := 0.13 + k * 0.055
			for s: float in [-1.0, 1.0]:
				_beam_at(a, r, r + 0.012, s * 0.036, 0.030, -0.006, 0.006, 0.3)
				_beam_at(a, r + 0.016, r + 0.044, s * 0.052, 0.011, -0.022, -0.004, 0.4)
		var b := a + PI / arms
		_blade(b, 0.05, 0.30 if not big else 0.40, [[-0.016, 0.016, 0.012], [-0.012, 0.014, 0.012], [-0.004, 0.006, 0.005]], 1.0)
	_ring_y(0.0, 0.262, 0.280, 0.010, 36, 0.8)
	if big:
		_ring_y(0.12, 0.170, 0.186, 0.008, 30, 0.8)
		_ring_y(-0.14, 0.205, 0.221, 0.008, 30, 0.8)
		for i in arms:
			var a := TAU * i / arms + PI / 2.0
			_beam(a, 0.03, 0.172, 0.006, 0.115, 0.126, 0.4)
			_beam(a, 0.04, 0.207, 0.006, -0.146, -0.134, 0.4)
	# Türme sitzen auf dem Ring und oben auf den Klingen
	_guns("kanone", spec.kanone, 0.271, 0.011, 6.5 if big else 5.5, 0.25)
	_guns("laser", spec.laser, 0.271, 0.011, 3.4, 0.75)
	_tubes(spec.torpedo, 0.10, -0.03)
	for i in arms:
		batteries.append([_at(TAU * i / arms + PI / 2.0, 0.33, 0.044), length * 0.025])
	var b := PI / 2.0 + PI / arms
	dome = [_at(b, 0.20, 0.012), length * 0.030]
	hangar = [_at(b + TAU / arms, 0.20, 0.010), length * 0.075, b + TAU / arms]
	tubes = [_at(b + 2.0 * TAU / arms, 0.20, 0.010), length * 0.06, b + 2.0 * TAU / arms]
	deck = length * 0.034
	deck_at = Vector3(0, 0.198, -0.046) * length


## Gepanzerte Scheibe mit vier Auslegern.
func _platform_republik(spec: Dictionary) -> void:
	_turn([[-0.26, 0.02], [-0.24, 0.05], [-0.16, 0.06], [-0.13, 0.14], [-0.07, 0.24], [0.03, 0.27], [0.07, 0.22], [0.08, 0.10], [0.11, 0.09]], 12, 1.4)
	_ring_y(-0.01, 0.30, 0.345, 0.022, 24, 1.0)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		_beam(a, 0.20, 0.44, 0.045, -0.045, 0.045, 1.2)
		_beam(a, 0.40, 0.50, 0.075, -0.055, 0.055, 1.0)
	if spec.torpedo > 0:
		_guns("laser", spec.laser, 0.45, 0.055, 4.2, 0.5, true)
	else:
		_guns("kanone", spec.kanone, 0.45, 0.055, 8.5, 0.5, true)
		_guns("laser", spec.laser, 0.16, 0.074, 4.2, 0.0, true)
	_tubes(spec.torpedo, 0.2, 0.12)
	tubes = [Vector3(0, 0.105, 0) * length, length * 0.36, 0.0]
	batteries.append([Vector3(0, 0.11, 0) * length, length * 0.085] if spec.torpedo == 0 else [_at(PI * 0.25, 0.45, 0.055), length * 0.05])
	dome = [_at(PI, 0.31, 0.016), length * 0.055]


## Drei Klingen um einen Kern.
func _platform_konfoederation(spec: Dictionary) -> void:
	_turn([[-0.34, 0.004], [-0.22, 0.035], [-0.12, 0.05], [-0.09, 0.12], [0.04, 0.13], [0.075, 0.09], [0.12, 0.06], [0.15, 0.04]], 8, 1.6)
	for i in 3:
		var a := TAU * i / 3.0 + PI / 2.0
		_blade(a, 0.08, 0.50, [[-0.05, 0.045, 0.045], [-0.05, 0.05, 0.055], [-0.16, 0.05, 0.012]], 1.4)
		_beam(a + PI / 3.0, 0.08, 0.25, 0.018, -0.03, 0.01, 0.8)
		if spec.torpedo > 0:
			for s: float in [-1.0, 1.0]:
				_beam_at(a, 0.16, 0.44, s * 0.095, 0.034, -0.03, 0.045, 1.0)
	if spec.torpedo > 0:
		_guns("laser", spec.laser, 0.25, 0.012, 3.4, 0.5, true)
	else:
		_guns("kanone", spec.kanone, 0.31, 0.050, 7.0, 0.75, true)
		_guns("laser", spec.laser, 0.23, 0.012, 3.2, 0.25, true)
	_tubes(spec.torpedo, 0.3, 0.0)
	tubes = [Vector3(0, 0.145, 0) * length, length * 0.26, 0.0]
	batteries.append([Vector3(0, 0.15, 0) * length, length * 0.075] if spec.torpedo == 0 else [_at(PI * 0.5, 0.33, 0.050), length * 0.05])
	dome = [_at(PI * 0.5 + PI / 3.0, 0.22, 0.012), length * 0.055]


# --- Türme --------------------------------------------------------------------

func _at(a: float, r: float, y: float) -> Vector3:
	return Vector3(sin(a) * r, y, -cos(a) * r) * length


## Verteilt Türme gleichmäßig im Kreis. turn verschiebt sie um einen Anteil des Abstands, free: der Turm dreht sich ganz herum.
func _guns(kind: String, count: int, r: float, y: float, size: float, turn: float, free := false) -> void:
	for i in count:
		var a := TAU * (i + turn) / count
		var out := Vector3(sin(a), 0.0, -cos(a))
		guns.append({"kind": kind, "pos": _at(a, r, y), "dir": (out + Vector3(0, 0.1, 0)).normalized(),
			"arc": -1.0 if free else cos(deg_to_rad(100)), "size": size})


func _tubes(count: int, r: float, y: float) -> void:
	for i in count:
		var a := TAU * i / count
		guns.append({"kind": "torpedo", "pos": _at(a, r, y), "dir": Vector3(sin(a), 0, -cos(a)), "arc": -1.0, "size": 0.0})


# --- Geometrie ----------------------------------------------------------------

## Drehkörper um die Hochachse. prof: [[Höhe, Radius], ...] von unten nach oben.
func _turn(prof: Array, sides: int, greeble: float) -> void:
	for i in prof.size() - 1:
		var lo: Array = prof[i]
		var hi: Array = prof[i + 1]
		for k in sides:
			var a0 := TAU * k / sides
			var a1 := TAU * (k + 1) / sides
			var c := Vector3(0, (float(lo[0]) + float(hi[0])) * 0.5, 0) * length
			var q := [_at(a0, lo[1], lo[0]), _at(a1, lo[1], lo[0]), _at(a1, hi[1], hi[0]), _at(a0, hi[1], hi[0])]
			var n := _quad(q[0], q[1], q[2], q[3], c)
			if greeble > 0.0 and (q[2] - q[0]).length() > length * 0.012:
				_greebles(q[0], q[3], q[2], q[1], n, greeble)
	for e in 2:
		var p: Array = prof[0] if e == 0 else prof[prof.size() - 1]
		for k in sides:
			_tri(Vector3(0, p[0], 0) * length, _at(TAU * k / sides, p[1], p[0]), _at(TAU * (k + 1) / sides, p[1], p[0]), Vector3.DOWN if e == 0 else Vector3.UP)


## Liegender Ring mit abgeschrägten Kanten.
func _ring_y(y: float, r0: float, r1: float, h: float, sides: int, greeble: float) -> void:
	var w := r1 - r0
	var cut := minf(w, h) * 0.35
	var sec := [[r0, -h + cut], [r0 + cut, -h], [r1 - cut, -h], [r1, -h + cut], [r1, h - cut], [r1 - cut, h], [r0 + cut, h], [r0, h - cut]]
	for k in sides:
		var a0 := TAU * k / sides
		var a1 := TAU * (k + 1) / sides
		var c := (_at(a0, (r0 + r1) * 0.5, y) + _at(a1, (r0 + r1) * 0.5, y)) * 0.5
		for i in sec.size():
			var p: Array = sec[i]
			var q: Array = sec[(i + 1) % sec.size()]
			var v := [_at(a0, p[0], y + p[1]), _at(a0, q[0], y + q[1]), _at(a1, q[0], y + q[1]), _at(a1, p[0], y + p[1])]
			var n := _quad(v[0], v[1], v[2], v[3], c)
			if i % 2 == 1:
				_greebles(v[0], v[1], v[2], v[3], n, greeble)


## Kasten vom Radius r0 bis r1 in Richtung a, half: halbe Breite.
func _beam(a: float, r0: float, r1: float, half: float, y0: float, y1: float, greeble: float) -> void:
	_beam_at(a, r0, r1, 0.0, half, y0, y1, greeble)


## Wie _beam, aber um off zur Seite versetzt.
func _beam_at(a: float, r0: float, r1: float, off: float, half: float, y0: float, y1: float, greeble: float) -> void:
	var cut := minf(half, (y1 - y0) * 0.5) * 0.3
	var sec := [[-half, y0 + cut], [-half + cut, y0], [half - cut, y0], [half, y0 + cut], [half, y1 - cut], [half - cut, y1], [-half + cut, y1], [-half, y1 - cut]]
	_prism(a, [r0, r1], [sec, sec], off, greeble)


## Klinge nach außen: Querschnitte [unten, oben, halbe Breite] in gleichen Abständen von r0 bis r1.
func _blade(a: float, r0: float, r1: float, cuts: Array, greeble: float) -> void:
	var rs := []
	var secs := []
	for i in cuts.size():
		var c: Array = cuts[i]
		var m := (float(c[0]) + float(c[1])) * 0.5
		var w: float = c[2]
		rs.append(lerpf(r0, r1, float(i) / (cuts.size() - 1)))
		secs.append([[-w * 0.35, c[0]], [w * 0.35, c[0]], [w, lerpf(c[0], m, 0.7)], [w, lerpf(c[1], m, 0.7)], [w * 0.35, c[1]], [-w * 0.35, c[1]], [-w, lerpf(c[1], m, 0.7)], [-w, lerpf(c[0], m, 0.7)]])
	_prism(a, rs, secs, 0.0, greeble)


func _prism(a: float, rs: Array, secs: Array, off: float, greeble: float) -> void:
	var out := Vector3(sin(a), 0, -cos(a)) * length
	var side := Vector3(cos(a), 0, sin(a)) * length
	var rings := []
	for i in rs.size():
		var r := PackedVector3Array()
		for p: Array in secs[i]:
			r.append(out * float(rs[i]) + side * (float(p[0]) + off) + Vector3(0, float(p[1]) * length, 0))
		rings.append(r)
	for i in rings.size() - 1:
		var r0: PackedVector3Array = rings[i]
		var r1: PackedVector3Array = rings[i + 1]
		var c := (_center(r0) + _center(r1)) * 0.5
		for k in r0.size():
			var j := (k + 1) % r0.size()
			var n := _quad(r0[k], r0[j], r1[j], r1[k], c)
			if greeble > 0.0:
				_greebles(r0[k], r0[j], r1[j], r1[k], n, greeble)
	for e in 2:
		var r: PackedVector3Array = rings[0] if e == 0 else rings[rings.size() - 1]
		for k in range(1, r.size() - 1):
			_tri(r[0], r[k], r[k + 1], -out.normalized() if e == 0 else out.normalized())
