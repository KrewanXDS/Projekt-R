class_name BodyLook
## Alles, was kein Planet ist: Asteroidenfeld, Nebel, Trümmerfeld und Schwarzes Loch.
## make() baut das Modell mit Radius 1 für Karte und Auswahl, wide() die große Fassung vor dem Fenster und in der Schlacht.

const STONE := {"asteroiden": [Vector3(0.10, 0.085, 0.07), Vector3(0.30, 0.26, 0.215), 0.0], "truemmer": [Vector3(0.05, 0.055, 0.06), Vector3(0.20, 0.21, 0.22), 1.0]}
const NEBULA := [[Vector3(0.65, 0.16, 0.42), Vector3(0.12, 0.38, 0.75)], [Vector3(0.16, 0.60, 0.42), Vector3(0.10, 0.25, 0.60)], [Vector3(0.80, 0.36, 0.12), Vector3(0.45, 0.10, 0.30)]]

static var _rocks := {}


static func make(kind: String, seed_value: float, sun: Vector3, ambient: float) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed_value * 1000.0)
	match kind:
		"asteroiden", "truemmer":
			var list: Array[Transform3D] = []
			for i in 46:
				var a := rng.randf() * TAU
				var r := sqrt(rng.randf()) * 1.25
				var size := 0.05 + 0.24 * pow(rng.randf(), 3.5)
				list.append(_place(rng, Vector3(cos(a) * r, rng.randf_range(-0.22, 0.22), sin(a) * r), size, kind))
			root.add_child(_field(list, 24, _stone(kind, sun, ambient)))
			if kind == "truemmer":
				_wrecks(root, rng, sun, ambient, 3, 0.55, 1.5)
		"nebel":
			root.add_child(_nebula(seed_value))
			root.get_child(0).scale = Vector3.ONE * 1.6
			var mat: ShaderMaterial = root.get_child(0).material_override
			mat.set_shader_parameter("dense", 3.0)
			mat.set_shader_parameter("strength", 1.6)
		"schwarzesloch":
			_black_hole(root)
			root.scale = Vector3.ONE * 1.5
	return root


## In Metern, um den Ort des Planeten. near streut Brocken unter das Schlachtfeld.
static func wide(kind: String, seed_value: float, center: Vector3, sun: Vector3) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed_value * 1000.0)
	match kind:
		"asteroiden", "truemmer":
			var few := kind == "truemmer"
			var tilt := Basis.from_euler(Vector3(0.42, 0.0, -0.22))
			var far: Array[Transform3D] = []
			for i in (320 if few else 750):
				var a := rng.randf() * TAU
				var r := sqrt(rng.randf()) * 27000.0
				far.append(_place(rng, center + tilt * Vector3(cos(a) * r, rng.randfn(0.0, 1500.0), sin(a) * r), 70.0 + 700.0 * pow(rng.randf(), 5.0), kind))
			root.add_child(_field(far, 32, _stone(kind, sun, 0.03)))
			var big: Array[Transform3D] = []
			for i in (3 if few else 9):
				var a := rng.randf() * TAU
				big.append(_place(rng, center + tilt * Vector3(cos(a) * rng.randf_range(3000, 16000), rng.randfn(0.0, 1500.0), sin(a) * rng.randf_range(3000, 16000)), rng.randf_range(900, 2600), kind))
			for i in (40 if few else 90):
				var a := rng.randf() * TAU
				var r := rng.randf_range(2500.0, 13000.0)
				big.append(_place(rng, Vector3(cos(a) * r, rng.randf_range(-4200.0, -1300.0), sin(a) * r), 40.0 + 240.0 * pow(rng.randf(), 3.0), kind))
			root.add_child(_field(big, 72, _stone(kind, sun, 0.03)))
			if few:
				var w := Node3D.new()
				_wrecks(w, rng, sun, 0.03, 9, 2600.0, 15000.0)
				w.position = center * 0.55
				root.add_child(w)
		"nebel":
			var n := _nebula(seed_value)
			n.scale = Vector3.ONE * 30000.0
			n.position = center
			root.add_child(n)
		"schwarzesloch":
			var h := Node3D.new()
			_black_hole(h)
			h.scale = Vector3.ONE * 22000.0
			h.position = center + Vector3(0, 2500, 0)
			h.rotation = Vector3(0.30, 0, 0.22)
			root.add_child(h)
	return root


static func _place(rng: RandomNumberGenerator, at: Vector3, size: float, kind: String) -> Transform3D:
	var stretch := Vector3(rng.randf_range(0.7, 1.3), rng.randf_range(0.6, 1.0), rng.randf_range(0.7, 1.3))
	if kind == "truemmer":                        # Platten und Träger statt runder Brocken
		stretch = Vector3(rng.randf_range(0.3, 1.6), rng.randf_range(0.08, 0.3), rng.randf_range(0.3, 1.0))
	var b := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)
	return Transform3D(b.scaled_local(stretch * size), at)


static func _stone(kind: String, sun: Vector3, ambient: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/rock.gdshader")
	m.set_shader_parameter("stone_a", STONE[kind][0])
	m.set_shader_parameter("stone_b", STONE[kind][1])
	m.set_shader_parameter("metal", STONE[kind][2])
	m.set_shader_parameter("sun_dir", sun)
	m.set_shader_parameter("ambient", ambient)
	return m


static func _field(list: Array[Transform3D], detail: int, mat: ShaderMaterial) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _rock(detail)
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Unregelmäßiger Brocken: eine Kugel, mit Rauschen verbeult.
static func _rock(detail: int) -> Mesh:
	if _rocks.has(detail):
		return _rocks[detail]
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = detail
	s.rings = detail / 2
	var arrays := s.get_mesh_arrays()
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.75
	n.fractal_octaves = 4
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i] *= 1.0 + 0.55 * n.get_noise_3dv(v[i])
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TANGENT] = null
	arrays[Mesh.ARRAY_TEX_UV] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var st := SurfaceTool.new()
	st.create_from(m, 0)
	st.set_smooth_group(0)
	st.index()
	st.generate_normals()
	_rocks[detail] = st.commit()
	return _rocks[detail]


static func _wrecks(root: Node3D, rng: RandomNumberGenerator, sun: Vector3, ambient: float, count: int, size: float, spread: float) -> void:
	for i in count:
		var faction: String = GalaxyDB.EMPIRES.keys()[i % 2]
		var cls: String = ShipDB.class_of(faction, ["fregatte", "kreuzer", "schlachtschiff"][i % 3])
		var m := MeshInstance3D.new()
		m.mesh = ShipBuilder.get_model(cls, faction).mesh
		var length: float = ShipDB.CLASSES[cls].length
		var a := (float(i) + rng.randf() * 0.6) / count * TAU
		m.position = Vector3(cos(a), rng.randf_range(-0.15, 0.15), sin(a)) * spread * rng.randf_range(0.25, 0.7)
		m.rotation = Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU
		m.scale = Vector3.ONE * size * rng.randf_range(0.8, 1.6) / length
		var mat := _stone("truemmer", sun, ambient)
		mat.set_shader_parameter("grain", 9.0 / length)
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m)


static func _nebula(seed_value: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.02
	s.height = 2.04
	m.mesh = s
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/nebula.gdshader")
	mat.render_priority = -9
	var look: Array = NEBULA[int(seed_value * 10.0) % NEBULA.size()]
	mat.set_shader_parameter("tint_a", look[0])
	mat.set_shader_parameter("tint_b", look[1])
	mat.set_shader_parameter("seed", seed_value)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


static func _black_hole(root: Node3D) -> void:
	var hole := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.30
	s.height = 0.60
	s.radial_segments = 96
	s.rings = 48
	hole.mesh = s
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	hole.material_override = black
	root.add_child(hole)
	var disc := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2.ONE * 2.0
	disc.mesh = p
	var dm := ShaderMaterial.new()
	dm.shader = preload("res://shaders/accretion.gdshader")
	disc.material_override = dm
	root.add_child(disc)
	var ring := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 2.0
	ring.mesh = q
	var rm := ShaderMaterial.new()
	rm.shader = preload("res://shaders/lens_ring.gdshader")
	ring.material_override = rm
	root.add_child(ring)
	for m: MeshInstance3D in root.get_children():
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
