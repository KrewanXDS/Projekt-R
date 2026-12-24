class_name CrewLook
## Besatzung an den Konsolen: Menschen und Aliens der Republik, Roboter der Konföderation.
## Blickrichtung ist -Z, die Figur sitzt bei z = 1.15 auf einem Konsolenstuhl.

const HEAD := Vector3(0, 1.36, 1.12)
const SKINS: Array[Color] = [Color(0.72, 0.50, 0.38), Color(0.42, 0.27, 0.19), Color(0.80, 0.60, 0.48), Color(0.28, 0.46, 0.55), Color(0.56, 0.38, 0.27), Color(0.45, 0.52, 0.34)]
const HAIR: Array[Color] = [Color(0.05, 0.04, 0.035), Color(0.20, 0.11, 0.05), Color(0.42, 0.30, 0.15), Color(0.10, 0.10, 0.11)]
const SEG := 20


## Liefert {root, head, arms}, Kopf und Arme bewegt die Brücke.
static func seated(robot: bool, accent: Color, index: int) -> Dictionary:
	var root := Node3D.new()
	var skin := Color(0.30, 0.29, 0.28) if robot else SKINS[index % SKINS.size()]
	var cloth := Color(0.20, 0.185, 0.17) if robot else Color(0.055, 0.075, 0.12)
	var dark := Color(0.03, 0.03, 0.035)
	var slim := 0.86 if robot else 1.0
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.metallic = 0.7 if robot else 0.0
	mat.roughness = 0.38 if robot else 0.78
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(accent.r * 1.7, accent.g * 1.7, accent.b * 1.7)

	# Rumpf mit Schultern und Kragen, dazu die Beine
	var st := _begin()
	_tube(st, [[Vector3(0, 0.60, 1.16), 0.15, 0.12], [Vector3(0, 0.68, 1.17), 0.175 * slim, 0.135], [Vector3(0, 0.82, 1.18), 0.150 * slim, 0.115],
		[Vector3(0, 0.98, 1.17), 0.185 * slim, 0.130], [Vector3(0, 1.10, 1.16), 0.205 * slim, 0.125], [Vector3(0, 1.17, 1.15), 0.165, 0.10], [Vector3(0, 1.215, 1.145), 0.085, 0.075]], cloth)
	_tube(st, [[Vector3(0, 1.19, 1.145), 0.078, 0.074], [Vector3(0, 1.245, 1.14), 0.070, 0.068]], dark)
	_tube(st, [[Vector3(0, 0.715, 1.17), 0.178 * slim, 0.138], [Vector3(0, 0.755, 1.172), 0.170 * slim, 0.132]], dark)
	_tube(st, [[Vector3(0, 1.22, 1.14), 0.048, 0.050], [Vector3(0, 1.31, 1.13), 0.046, 0.050]], dark if robot else skin)
	for s: float in [-1.0, 1.0]:
		_tube(st, [[Vector3(s * 0.09, 0.67, 1.12), 0.085, 0.080], [Vector3(s * 0.12, 0.68, 0.88), 0.075, 0.070], [Vector3(s * 0.13, 0.655, 0.70), 0.062, 0.062],
			[Vector3(s * 0.13, 0.50, 0.66), 0.058, 0.060], [Vector3(s * 0.13, 0.22, 0.70), 0.042, 0.044]], cloth)
		_tube(st, [[Vector3(s * 0.13, 0.26, 0.70), 0.052, 0.055], [Vector3(s * 0.13, 0.10, 0.70), 0.050, 0.055], [Vector3(s * 0.13, 0.055, 0.62), 0.045, 0.040], [Vector3(s * 0.13, 0.045, 0.50), 0.035, 0.030]], dark)
		# Schulterstück
		_tube(st, [[Vector3(s * 0.135, 1.178, 1.15), 0.030, 0.050], [Vector3(s * 0.19, 1.150, 1.15), 0.076, 0.086], [Vector3(s * 0.265, 1.110, 1.15), 0.080, 0.086], [Vector3(s * 0.310, 1.080, 1.15), 0.066, 0.074], [Vector3(s * 0.328, 1.068, 1.15), 0.040, 0.046]], accent.darkened(0.45) if robot else accent.darkened(0.25))
	root.add_child(_mesh(st, mat))

	var arms := Node3D.new()
	arms.position = Vector3(0, 1.10, 1.15)
	st = _begin()
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * 0.215, 0.0, 0.0)
		var b := Vector3(s * 0.275, -0.215, -0.13)
		var c := Vector3(s * 0.205, -0.135, -0.42)
		_tube(st, [[a + Vector3(-s * 0.03, 0.045, 0), 0.03, 0.03], [a, 0.062 * slim, 0.062], [a.lerp(b, 0.55), 0.052 * slim, 0.054], [b, 0.046 * slim, 0.046], [b.lerp(c, 0.4), 0.044 * slim, 0.042], [c, 0.033, 0.030]], cloth)
		_tube(st, [[c.lerp(b, 0.12), 0.037, 0.034], [c, 0.036, 0.032]], dark)
		_tube(st, [[c, 0.028, 0.022], [c + Vector3(-s * 0.012, -0.008, -0.06), 0.042, 0.017], [c + Vector3(-s * 0.02, -0.022, -0.12), 0.036, 0.012], [c + Vector3(-s * 0.024, -0.036, -0.165), 0.022, 0.008]], skin)
	arms.add_child(_mesh(st, mat))
	root.add_child(arms)

	var head := Node3D.new()
	head.position = HEAD
	st = _begin()
	var lit := _begin()
	if robot:
		# Schmaler Schädel aus zwei Schalen, Sehschlitz, Antenne
		_tube(st, [[Vector3(0, -0.06, -0.01), 0.045, 0.055], [Vector3(0, 0.0, -0.02), 0.066, 0.085], [Vector3(0, 0.09, -0.01), 0.078, 0.100], [Vector3(0, 0.17, 0.0), 0.070, 0.092], [Vector3(0, 0.215, 0.01), 0.035, 0.050]], skin)
		_tube(st, [[Vector3(0, 0.12, 0.09), 0.040, 0.050], [Vector3(0, -0.02, 0.085), 0.034, 0.030]], dark)
		for s: float in [-1.0, 1.0]:
			_tube(st, [[Vector3(s * 0.068, 0.08, 0.0), 0.030, 0.030], [Vector3(s * 0.096, 0.08, 0.0), 0.026, 0.026]], dark)
			_tube(lit, [[Vector3(s * 0.032, 0.085, -0.100), 0.014, 0.014], [Vector3(s * 0.032, 0.085, -0.114), 0.012, 0.012]], Color.WHITE)
		_tube(st, [[Vector3(0.095, 0.08, 0.01), 0.005, 0.005], [Vector3(0.10, 0.27, 0.03), 0.003, 0.003]], dark)
		_tube(lit, [[Vector3(-0.02, 0.06, 0.137), 0.006, 0.006], [Vector3(0.02, 0.06, 0.137), 0.006, 0.006]], Color.WHITE)
	else:
		var hair := HAIR[(index * 7 + 1) % HAIR.size()]
		_tube(st, [[Vector3(0, -0.075, -0.045), 0.034, 0.036], [Vector3(0, -0.035, -0.025), 0.058, 0.074], [Vector3(0, 0.03, -0.005), 0.073, 0.092], [Vector3(0, 0.10, 0.0), 0.078, 0.098], [Vector3(0, 0.16, 0.005), 0.064, 0.082], [Vector3(0, 0.195, 0.01), 0.028, 0.040]], skin)
		_tube(st, [[Vector3(0, 0.045, -0.094), 0.008, 0.008], [Vector3(0, 0.005, -0.112), 0.013, 0.012], [Vector3(0, -0.008, -0.095), 0.010, 0.008]], skin)
		if index % 3 == 1:                       # Schirmmütze
			_tube(st, [[Vector3(0, 0.095, 0.002), 0.083, 0.103], [Vector3(0, 0.135, 0.002), 0.085, 0.105], [Vector3(0, 0.19, 0.0), 0.098, 0.115], [Vector3(0, 0.215, 0.0), 0.070, 0.085]], cloth.lightened(0.04))
			_tube(st, [[Vector3(0, 0.125, -0.085), 0.070, 0.010], [Vector3(0, 0.105, -0.155), 0.045, 0.006]], dark)
			_tube(st, [[Vector3(0, 0.0, 0.035), 0.066, 0.066], [Vector3(0, 0.10, 0.02), 0.081, 0.090]], hair)
		else:
			_tube(st, [[Vector3(0, -0.03, 0.050), 0.058, 0.052], [Vector3(0, 0.04, 0.036), 0.084, 0.080], [Vector3(0, 0.105, 0.020), 0.092, 0.104], [Vector3(0, 0.165, 0.010), 0.084, 0.104], [Vector3(0, 0.205, 0.010), 0.056, 0.074], [Vector3(0, 0.222, 0.012), 0.020, 0.030]], hair)
			if index % 3 == 2:                   # Haarknoten
				_tube(st, [[Vector3(0, 0.12, 0.10), 0.030, 0.030], [Vector3(0, 0.125, 0.135), 0.044, 0.044], [Vector3(0, 0.13, 0.17), 0.026, 0.026]], hair)
		for s: float in [-1.0, 1.0]:              # Kopfhörer
			_tube(st, [[Vector3(s * 0.074, 0.03, 0.0), 0.034, 0.034], [Vector3(s * 0.100, 0.03, 0.0), 0.030, 0.030]], dark)
			_tube(lit, [[Vector3(s * 0.100, 0.03, 0.0), 0.010, 0.010], [Vector3(s * 0.104, 0.03, 0.0), 0.009, 0.009]], Color.WHITE)
		_tube(st, [[Vector3(0.098, 0.02, -0.01), 0.005, 0.005], [Vector3(0.080, -0.035, -0.085), 0.005, 0.005], [Vector3(0.035, -0.045, -0.115), 0.008, 0.008]], dark)
		# Sichtband mit Daten vor den Augen
		var band := []
		for k in 9:
			var w := lerpf(-1.25, 1.25, k / 8.0)
			band.append([Vector3(sin(w) * 0.086, 0.062, -cos(w) * 0.106), 0.006, 0.017])
		_tube(lit, band, Color.WHITE)
	var skull := _mesh(st, mat)
	skull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF       # sonst flimmert der Eigenschatten im Gesicht
	head.add_child(skull)
	head.add_child(_mesh(lit, glow))
	root.add_child(head)
	return {"root": root, "head": head, "arms": arms}


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _mesh(st: SurfaceTool, mat: Material) -> MeshInstance3D:
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = mat
	return m


## Glatter Schlauch durch die Ringe [Mitte, Radius quer, Radius längs], an beiden Enden geschlossen.
static func _tube(st: SurfaceTool, rings: Array, c: Color) -> void:
	c = c.srgb_to_linear()
	var pts: Array[PackedVector3Array] = []
	# Eine Bezugsachse für den ganzen Schlauch, sonst verdrehen sich die Ringe gegeneinander.
	var side := Vector3.RIGHT if absf((rings[-1][0] - rings[0][0]).normalized().x) < 0.7 else Vector3.UP
	for i in rings.size():
		var t: Vector3 = (rings[mini(i + 1, rings.size() - 1)][0] - rings[maxi(i - 1, 0)][0]).normalized()
		var x := side
		var z := x.cross(t).normalized()
		x = t.cross(z).normalized()
		var ring := PackedVector3Array()
		for k in SEG:
			var a := TAU * k / SEG
			ring.append(rings[i][0] + x * cos(a) * float(rings[i][1]) + z * sin(a) * float(rings[i][2]))
		pts.append(ring)
	st.set_color(c)
	st.set_smooth_group(0)
	for i in pts.size() - 1:
		for k in SEG:
			var n := (k + 1) % SEG
			for p: Vector3 in [pts[i][k], pts[i + 1][n], pts[i + 1][k], pts[i][k], pts[i][n], pts[i + 1][n]]:
				st.add_vertex(p)
	for k in SEG:
		var n := (k + 1) % SEG
		for p: Vector3 in [rings[0][0], pts[0][n], pts[0][k], rings[-1][0], pts[-1][k], pts[-1][n]]:
			st.add_vertex(p)
