class_name Terrain
extends Node3D
## Gelände des Schlachtfelds. Felsen und Wracks sperren Weg und Schussfeld, Trümmerfelder bremsen
## große Schiffe, Nebel verbirgt Schiffe und stört ihre Schilde, ein Schwarzes Loch zieht an allem.

const LABEL := {"offen": "Offener Raum", "asteroiden": "Asteroidenfeld", "nebel": "Nebel", "truemmer": "Trümmerfeld", "schwarzes_loch": "Schwarzes Loch"}
const FIELD_SLOW_FROM := 320.0        # ab dieser Schiffslänge bremst ein Feld
const NEBULA_SIGHT := 950.0           # auf diese Nähe sieht man auch im Nebel
const HOLE_REACH := 2100.0

const ROCK := 0.7                     # Felsen bleiben kleiner als große Schiffe

var kind := "offen"
var rocks: Array[Dictionary] = []     # {pos, r}: feste Hindernisse
var zones: Array[Dictionary] = []     # {kind: "feld"/"nebel", pos, r}
var hole := {}                        # {pos, r}
var rng := RandomNumberGenerator.new()
var _turning: Array[Array] = []       # [Knoten, Achse, Tempo]


func build(k: String, seed_value: int) -> void:
	kind = k if LABEL.has(k) else "offen"
	rng.seed = seed_value
	match kind:
		"asteroiden":
			# Zwei zerklüftete Riegel lassen eine enge Mitte und zwei weite Außenwege.
			for s: float in [-1.0, 1.0]:
				for i in 5:
					_rock(Vector3(s * rng.randf_range(900, 1350), 0, -1150 + i * 560), rng.randf_range(170, 330))
				_rock(Vector3(s * rng.randf_range(2500, 2900), 0, rng.randf_range(-500, 500)), rng.randf_range(300, 420))
				_zone("feld", Vector3(s * 1900, 0, rng.randf_range(-500, 500)), rng.randf_range(620, 800))
			_rock(Vector3(rng.randf_range(-250, 250), 0, rng.randf_range(-150, 150)), 240)
		"nebel":
			_zone("nebel", Vector3(-1500, 0, rng.randf_range(-300, 500)), 1000)
			_zone("nebel", Vector3(1600, 0, rng.randf_range(-600, 200)), 1100)
			_zone("nebel", Vector3(rng.randf_range(-300, 300), 0, rng.randf_range(-250, 250)), 620)
			for s: float in [-1.0, 1.0]:
				_rock(Vector3(s * rng.randf_range(550, 850), 0, -s * rng.randf_range(500, 900)), rng.randf_range(180, 260))
		"truemmer":
			for i in 4:
				_wreck(Vector3([-1500, 1350, -350, 700][i], 0, [-350, 450, 750, -700][i]) + Vector3(rng.randf_range(-200, 200), 0, rng.randf_range(-150, 150)))
			_zone("feld", Vector3(-600, 0, -300), 700)
			_zone("feld", Vector3(1900, 0, -300), 650)
			_rock(Vector3(2350, 0, 700), 260)
			_rock(Vector3(-2500, 0, 500), 280)
		"schwarzes_loch":
			hole = {"pos": Vector3.ZERO, "r": 330.0}
			for i in 7:
				var a := TAU * i / 7.0 + rng.randf_range(-0.2, 0.2)
				_rock(Vector3(cos(a) * 1.25, 0, sin(a)) * rng.randf_range(1350, 1650), rng.randf_range(130, 260))
		_:
			_zone("nebel", Vector3(-1900, 0, 200), 850)
			_zone("feld", Vector3(1900, 0, -200), 700)
			for i in 3:
				_rock(Vector3([-700, 900, 2300][i], 0, [-500, 350, 500][i]) + Vector3(rng.randf_range(-200, 200), 0, rng.randf_range(-200, 200)), rng.randf_range(170, 290))


func _rock(pos: Vector3, r: float) -> void:
	rocks.append({"pos": pos, "r": r * ROCK, "wreck": false})


## Ein Wrack ist lang und schmal, für die Regeln genügen drei Kugeln hintereinander.
func _wreck(pos: Vector3) -> void:
	var yaw := rng.randf_range(0, PI)
	var dir := Vector3(-sin(yaw), 0, -cos(yaw))
	for i in 3:
		rocks.append({"pos": pos + dir * (i - 1) * 215.0, "r": 135.0, "wreck": true, "yaw": yaw, "main": i == 1})


func _zone(k: String, pos: Vector3, r: float) -> void:
	zones.append({"kind": k, "pos": pos, "r": r})


# --- Regeln -------------------------------------------------------------------

func in_zone(p: Vector3, k: String) -> bool:
	for z in zones:
		if z.kind == k and Vector2(p.x - z.pos.x, p.z - z.pos.z).length_squared() < z.r * z.r:
			return true
	return false


## Strecke bis zum ersten Hindernis zwischen zwei Punkten, INF bei freier Bahn.
func block_dist(from: Vector3, to: Vector3) -> float:
	var d := to - from
	var l := d.length()
	if l < 1.0:
		return INF
	d /= l
	var best := INF
	for o in rocks:
		var v: Vector3 = o.pos - from
		var along := v.dot(d)
		if along <= 0.0 or along >= l:
			continue
		var off := v.length_squared() - along * along
		var r: float = o.r * 0.92
		if off < r * r:
			best = minf(best, along - sqrt(r * r - off))
	if not hole.is_empty():
		var v: Vector3 = hole.pos - from
		var along := v.dot(d)
		if along > 0.0 and along < l and v.length_squared() - along * along < hole.r * hole.r:
			best = minf(best, along)
	return best


func blocked(from: Vector3, to: Vector3) -> bool:
	return block_dist(from, to) < INF


## Lenkt um Hindernisse herum: dreht den Wunschkurs auf die nähere Tangente.
func steer(pos: Vector3, want: Vector3, half: float) -> Vector3:
	var best := {}
	var near := INF
	for o in rocks + ([hole] if not hole.is_empty() else []):
		var v: Vector3 = o.pos - pos
		v.y = 0
		var r: float = o.r + half + 60.0
		if o == hole:
			r += 420.0
		var d := v.length()
		if d - r > 1100.0 or d >= near:
			continue
		var along := v.dot(want)
		if d > r and (along <= 0.0 or (v - want * along).length() > r):
			continue
		near = d
		best = {"v": v, "r": r, "d": d}
	if best.is_empty():
		return want
	var to: Vector3 = best.v / maxf(best.d, 1.0)
	var side_dir := to.cross(Vector3.UP)
	if side_dir.dot(want) < 0.0:
		side_dir = -side_dir
	if best.d <= best.r:
		return (side_dir - to * (0.4 + 2.0 * (1.0 - best.d / best.r))).normalized()
	var a := asin(clampf(best.r / best.d, 0.0, 1.0))
	return (to * cos(a) + side_dir * sin(a)).normalized()


## Schiebt einen Punkt aus Hindernissen heraus, z. B. bei Sprungpunkten und der Aufstellung.
func clear_of(p: Vector3, half: float) -> Vector3:
	for k in 4:
		for o in rocks + ([hole] if not hole.is_empty() else []):
			var v: Vector3 = p - o.pos
			v.y = 0
			var r: float = o.r + half
			if v.length() < r:
				p += (v.normalized() if v.length() > 1.0 else Vector3.RIGHT) * (r - v.length())
	return p


## Deckung: Punkt hinter dem nächsten Hindernis oder im nächsten Nebel, vom Feind aus gesehen.
func cover(pos: Vector3, enemy: Vector3, half: float) -> Vector3:
	var best := Vector3.INF
	var score := INF
	for o in rocks:
		var away: Vector3 = o.pos - enemy
		away.y = 0
		var p: Vector3 = o.pos + away.normalized() * (o.r + half + 70.0)
		var s := p.distance_to(pos)
		if s < score:
			score = s
			best = p
	for z in zones:
		if z.kind == "nebel":
			var to: Vector3 = pos - z.pos
			to.y = 0
			var p: Vector3 = z.pos + to.limit_length(z.r * 0.45)
			if p.distance_to(pos) < score:
				score = p.distance_to(pos)
				best = p
	return best


## Sog des Schwarzen Lochs in Metern je Sekunde.
func pull(p: Vector3) -> Vector3:
	if hole.is_empty():
		return Vector3.ZERO
	var v: Vector3 = hole.pos - p
	v.y = 0
	var d := v.length()
	if d > HOLE_REACH or d < 1.0:
		return Vector3.ZERO
	return v / d * 26.0 * pow(1.0 - d / HOLE_REACH, 1.5)


# --- Bild ---------------------------------------------------------------------

static var _rock_meshes: Array[Mesh] = []
static var _pebble: Mesh


func show_all() -> void:
	var stone := ShaderMaterial.new()
	stone.shader = preload("res://shaders/battle_rock.gdshader")
	if _rock_meshes.is_empty():
		for i in 4:
			_rock_meshes.append(_stone_mesh(i * 17 + 3, 96, 48))
		_pebble = _stone_mesh(99, 20, 10)
	for o in rocks:
		if o.wreck:
			if o.main:
				_show_wreck(o)
			continue
		var m := MeshInstance3D.new()
		m.mesh = _rock_meshes[rng.randi() % 4]
		m.material_override = stone
		m.position = o.pos
		m.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)
		m.scale = Vector3.ONE * o.r
		add_child(m)
		_show_splinters(o, stone)
		_turning.append([m, Vector3(rng.randf_range(-1, 1), 1, rng.randf_range(-1, 1)).normalized(), rng.randf_range(-0.02, 0.02)])
	for z in zones:
		if z.kind == "feld":
			_show_field(z, stone)
		else:
			_show_nebula(z)
	if not hole.is_empty():
		_show_hole()


func step(dt: float) -> void:
	for t in _turning:
		(t[0] as Node3D).rotate(t[1], t[2] * dt)


## Kugel mit Beulen, Kratern und Graten. Feines kommt aus dem Shader.
static func _stone_mesh(s: int, seg: int, rings: int) -> Mesh:
	var n := FastNoiseLite.new()
	n.seed = s
	n.frequency = 0.9
	n.fractal_octaves = 5
	var r := RandomNumberGenerator.new()
	r.seed = s
	var craters: Array[Vector4] = []
	for i in 16:
		var d := Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)).normalized()
		craters.append(Vector4(d.x, d.y, d.z, r.randf_range(0.12, 0.42)))
	var stretch := Vector3(r.randf_range(0.85, 1.05), r.randf_range(0.62, 0.85), r.randf_range(0.9, 1.05))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in rings + 1:
		for x in seg + 1:
			var a := TAU * (x % seg) / seg
			var b := PI * y / rings
			var d := Vector3(sin(b) * cos(a), cos(b), sin(b) * sin(a))
			var h := 0.92 + n.get_noise_3dv(d * 1.2) * 0.42
			for c in craters:
				var k := d.distance_to(Vector3(c.x, c.y, c.z)) / c.w
				if k < 1.3:
					h += (smoothstep(0.0, 1.0, k) - 1.0) * c.w * 0.28 if k < 1.0 else (1.3 - k) * c.w * 0.12
			st.set_smooth_group(0)
			st.add_vertex(d * h * stretch)
	for y in rings:
		for x in seg:
			var i := y * (seg + 1) + x
			for k: int in [i, i + 1, i + seg + 1, i + 1, i + seg + 2, i + seg + 1]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()


## Splitter um jeden großen Felsen. Nur Bild, sie halten niemanden auf.
func _show_splinters(o: Dictionary, stone: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _pebble
	mm.instance_count = 26
	for i in 26:
		var a := rng.randf() * TAU
		var d: float = o.r * rng.randf_range(1.05, 2.1)
		var s: float = o.r * (0.02 + 0.16 * pow(rng.randf(), 3.0))
		var b := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU).scaled(Vector3.ONE * s)
		mm.set_instance_transform(i, Transform3D(b, Vector3(cos(a) * d, rng.randf_range(-0.6, 0.6) * o.r, sin(a) * d)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = stone
	mi.position = o.pos
	add_child(mi)
	_turning.append([mi, Vector3.UP, 0.01])


func _show_field(z: Dictionary, stone: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _pebble
	mm.instance_count = 850
	for i in 850:
		var a := rng.randf() * TAU
		var d: float = z.r * sqrt(rng.randf())
		var s := 2.5 + 32.0 * pow(rng.randf(), 5.0)
		var b := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU).scaled(Vector3.ONE * s)
		mm.set_instance_transform(i, Transform3D(b, Vector3(cos(a) * d, rng.randf_range(-280, 280) * (1.1 - d / z.r), sin(a) * d)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = stone
	mi.position = z.pos
	add_child(mi)
	_turning.append([mi, Vector3.UP, 0.004])


func _show_nebula(z: Dictionary) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	mm.mesh = q
	mm.instance_count = 22
	for i in 22:
		var a := rng.randf() * TAU
		var d: float = z.r * 0.72 * sqrt(rng.randf())
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * z.r * rng.randf_range(0.35, 0.62)), Vector3(cos(a) * d, rng.randf_range(-190, 150), sin(a) * d)))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/battle_nebula.gdshader")
	var c := Color.from_hsv(rng.randf_range(0.52, 0.86), 0.55, 1.0)
	mat.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
	mi.material_override = mat
	mi.position = z.pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _show_wreck(o: Dictionary) -> void:
	var f: String = ["republik", "konfoederation"][rng.randi() % 2]
	var m := MeshInstance3D.new()
	m.mesh = ShipBuilder.get_model(ShipDB.class_of(f, "schlachtschiff"), f).mesh
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/hull.gdshader")
	if ShipVisual.grime == null:
		ShipVisual.grime = ShipVisual._make_grime()
	mat.set_shader_parameter("base_color", (ShipDB.FACTIONS[f].hull as Color).darkened(0.35))
	mat.set_shader_parameter("ship_length", 640.0)
	mat.set_shader_parameter("grime", ShipVisual.grime)
	mat.set_shader_parameter("damage", 1.0)
	mat.set_shader_parameter("powered", 0.0)
	m.material_override = mat
	m.position = o.pos
	m.rotation = Vector3(rng.randf_range(-0.12, 0.12), o.yaw, rng.randf_range(0.5, 2.4))
	m.scale = Vector3.ONE * (780.0 / float(ShipDB.CLASSES[ShipDB.class_of(f, "schlachtschiff")].length))
	add_child(m)


func _show_hole() -> void:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * hole.r * 7.0
	m.mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/battle_hole.gdshader")
	m.material_override = mat
	m.position = hole.pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 2000.0
	add_child(m)
