class_name ShipVisual
extends Node3D
## Sichtbarer Teil eines Schiffs: Rumpf, Geschütztürme, Triebwerke und Schildtreffer.

static var grime: Texture2D
static var _rings := false               # nur in der Vogelperspektive

var ship: Ship
var mounts: Array[Dictionary] = []
var radii := Vector3.ONE
var half_size := Vector3.ONE
var part_spots: Array[Dictionary] = []   # {kind, pos, dir, node, mounts}
var big_guns: Array[Node3D] = []         # drehbare Köpfe der Geschützbatterien
var bridge_node: Node3D                 # auf dem eigenen Flaggschiff ausgeblendet, dort steht die Kamera
var _nozzles: Array[Array] = []
var hull_mat: ShaderMaterial
var shield_mat: ShaderMaterial
var engine_mat: ShaderMaterial
var _core_mat: StandardMaterial3D
var hits: Array[Vector4] = []
var hit_i := 0
var burn_t := 0.0
var smoke_t := 0.0
var wounds: Array[Vector3] = []          # hier brennt das Schiff, sobald der Rumpf schwer beschädigt ist
var wreck_t := 1.0


func setup(s: Ship) -> void:
	ship = s
	var f: Dictionary = ShipDB.FACTIONS[s.faction]
	var fixed: bool = s.spec.role == DefenseDB.ROLE
	var model := StationBuilder.get_station(s.cls, s.faction) if fixed else ShipBuilder.get_model(s.cls, s.faction)
	var L := s.length
	half_size = model.half
	radii = Vector3(half_size.x * 1.45, half_size.y * 1.5, half_size.z * 1.16)
	if fixed:
		radii = half_size * Vector3(1.12, 1.25, 1.12)
	if grime == null:
		grime = _make_grime()
	hull_mat = ShaderMaterial.new()
	hull_mat.shader = preload("res://shaders/hull.gdshader")
	hull_mat.set_shader_parameter("window_color", f.window)
	hull_mat.set_shader_parameter("ship_length", L)
	hull_mat.set_shader_parameter("grime", grime)
	var hull := MeshInstance3D.new()
	hull.mesh = model.mesh
	hull.material_override = hull_mat
	add_child(hull)
	_add_engines(model.engines)
	repaint(s.info.get("paint", {}))
	_add_shield()
	if ship.battle:
		_add_ring()
	if fixed:
		_add_station(model)
	else:
		_add_mounts(model.secs)
		_add_parts(model)


static func _make_grime() -> Texture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.008
	n.fractal_octaves = 6
	n.fractal_gain = 0.58
	var img := n.get_seamless_image(512, 512)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## livery: eigene Farben, siehe OutfitDB.default_paint(). Was fehlt, kommt von der Fraktion.
func repaint(livery: Dictionary) -> void:
	var p := OutfitDB.default_paint(ship.faction)
	var own := livery.duplicate()
	if ship.battle:
		for k: String in livery:
			if livery[k] == p[k]:
				own.erase(k)            # Serienfarbe, da gilt die Farbe der Seite
		p.merge(ShipDB.SIDES[ship.side].paint, true)
	p.merge(own, true)
	hull_mat.set_shader_parameter("base_color", p.hull)
	hull_mat.set_shader_parameter("stripe_color", p.stripe)
	hull_mat.set_shader_parameter("pattern", p.pattern)
	var c: Color = p.engine
	engine_mat.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
	_core_mat.albedo_color = Color(c.r * 2.5 + 1.0, c.g * 2.5 + 1.0, c.b * 2.5 + 1.0)


func _add_engines(list: Array) -> void:
	engine_mat = ShaderMaterial.new()
	engine_mat.shader = preload("res://shaders/engine.gdshader")
	var core := StandardMaterial3D.new()
	core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat = core
	for e: Array in list:
		var r: float = e[1]
		var disc := MeshInstance3D.new()
		var dm := CylinderMesh.new()
		dm.top_radius = r * 0.92
		dm.bottom_radius = r * 0.92
		dm.height = 0.5
		disc.mesh = dm
		disc.material_override = core
		disc.rotation.x = PI * 0.5
		disc.position = e[0] + Vector3(0, 0, r * 0.15)
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(disc)
		disc.add_to_group("engine_core")
		var flame := MeshInstance3D.new()
		var fm := CylinderMesh.new()
		fm.top_radius = r * 0.95
		fm.bottom_radius = r * 0.10
		fm.height = r * 2.6
		fm.cap_top = false
		fm.cap_bottom = false
		fm.radial_segments = 24
		flame.mesh = fm
		flame.material_override = engine_mat
		flame.rotation.x = -PI * 0.5
		flame.position = e[0] + Vector3(0, 0, r * 2.0)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(flame)
		_nozzles.append([disc, flame])


## Bodenring in der Farbe der Seite.
func _add_ring() -> void:
	hull_mat.set_shader_parameter("team_color", ship.tint())
	hull_mat.set_shader_parameter("team_glow", 0.55)
	var m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(maxf(radii.x * 2.3, half_size.z * 1.1), half_size.z * 2.5)
	m.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/team_ring.gdshader")
	mat.set_shader_parameter("tint", ship.tint())
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visible = _rings
	add_child(m)
	m.add_to_group("seitenring")


static func show_rings(on: bool) -> void:
	_rings = on
	(Engine.get_main_loop() as SceneTree).set_group("seitenring", "visible", on)


func _add_shield() -> void:
	for i in 6:
		hits.append(Vector4.ZERO)
	shield_mat = ShaderMaterial.new()
	shield_mat.shader = preload("res://shaders/shield.gdshader")
	var c := ship.tint()
	shield_mat.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
	shield_mat.set_shader_parameter("radii", radii)
	shield_mat.set_shader_parameter("hits", hits)
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 48
	sm.rings = 24
	m.mesh = sm
	m.scale = radii
	m.material_override = shield_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


func _add_mounts(secs: Array) -> void:
	var spec := ship.spec
	_row(secs, "kanone", spec.kanone, 0.62, cos(deg_to_rad(80)))
	_row(secs, "laser", spec.laser, 0.9, cos(deg_to_rad(95)))
	for i: int in spec.torpedo:
		var x := (float(i) - (float(spec.torpedo) - 1.0) * 0.5) * 0.02
		mounts.append({"kind": "torpedo", "pos": Vector3(x, -0.02, -0.40) * ship.length, "dir": Vector3.FORWARD,
			"arc": cos(deg_to_rad(65)), "cd": 0.0, "node": null, "aim": null})


## Verteilt Türme paarweise links und rechts auf dem Rumpf.
func _row(secs: Array, kind: String, count: int, xf: float, arc: float) -> void:
	var L := ship.length
	var pairs := count / 2
	var z0: float = secs[1][0] + 0.03
	var z1: float = secs[secs.size() - 2][0] - 0.02
	for i in pairs:
		var k := (float(i) + 0.5) / pairs
		var z := lerpf(z0, z1, k) + (0.025 if kind == "laser" else 0.0)
		var p := ShipBuilder.profile(secs, z)
		for s: float in [-1.0, 1.0]:
			var y := p.y if xf < 0.7 else lerpf(p.z, p.y, 0.72)
			var pos := Vector3(s * p.x * (0.5 if kind == "kanone" else xf), y, z) * L
			var fwd := 0.75 if i == 0 else 0.25
			var dir := Vector3(s, 0.1, -fwd).normalized()
			var size := (6.5 if kind == "kanone" else 3.0) * clampf(L / 620.0, 0.3, 1.5)
			var node := _turret(kind, size)
			node.position = pos
			node.rotation.y = -s * PI * 0.5
			add_child(node)
			mounts.append({"kind": kind, "pos": pos + Vector3(0, size * 0.7, 0), "dir": dir, "arc": arc, "cd": 0.0, "node": node, "aim": null})


## Wenige, große Teile, die man auch von weitem erkennt: Batterien, Schildkuppel, Triebwerke, dazu je nach Schiff Brücke, Rohre und Hangar.
func _add_parts(model: Dictionary) -> void:
	var L := ship.length
	var secs: Array = model.secs
	var nose: float = secs[0][0]
	var back := minf(float(model.bridge.z) / L + 0.17, 0.42)
	_batteries(model, nose)
	var size := clampf(L * 0.034, 4.2, 48.0)
	var dome := _dome(size)
	_place(dome, "schild", Vector3(0, ShipBuilder.crest(model.spine, back) * L, back * L), size * 0.6)
	var mid := Vector3.ZERO
	for e: Array in model.engines:
		mid += e[0] / model.engines.size()
	part_spots.append({"kind": "triebwerk", "pos": mid, "dir": Vector3(0, 0, 1), "node": null})
	var deck := _bridge_block(clampf(L * 0.03, 3.6, 26.0))
	deck.position = (model.bridge as Vector3) - Vector3(0, 0.4, 0)
	add_child(deck)
	bridge_node = deck
	_tower(model, clampf(L * 0.03, 3.6, 26.0))
	if L >= 300.0:
		part_spots.append({"kind": "bruecke", "pos": model.bridge, "dir": Vector3.ZERO, "node": deck})
	if ship.spec.torpedo > 0:
		var w := clampf(L * 0.045, 7.0, 55.0)
		var z := maxf(nose + 0.07, -0.41)
		_place(_box_part(w, Vector3(1.0, 0.42, 1.25), 4, Color(1.0, 0.42, 0.12)), "torpedo", Vector3(0, ShipBuilder.crest(model.spine, z) * L, z * L), w * 0.3)
	for id: String in ship.spec.abilities:
		if ShipDB.SQUADRONS.has(id):
			var w := clampf(L * 0.075, 14.0, 90.0)
			var z := -0.24
			_place(_box_part(w, Vector3(1.0, 0.34, 1.1), 3, Color(0.30, 0.55, 0.75)), "hangar", Vector3(0, ShipBuilder.crest(model.spine, z) * L, z * L), w * 0.3)
			break


## Verteidigungsanlage: Türme und Teile sitzen rundherum, die Plätze kommen aus StationBuilder.
func _add_station(model: Dictionary) -> void:
	for g: Dictionary in model.guns:
		var node: Node3D = null
		var pos: Vector3 = g.pos
		if g.kind != "torpedo":
			node = _turret(g.kind, g.size)
			node.position = pos
			node.rotation.y = atan2(-g.dir.x, -g.dir.z)
			add_child(node)
			pos.y += g.size * 0.7
		mounts.append({"kind": g.kind, "pos": pos, "dir": g.dir, "arc": g.arc, "cd": 0.0, "node": node, "aim": null})
	# Jede Batterie steht für die Türme in ihrer Nähe.
	var spots: Array = model.batteries
	var groups := spots.map(func(_b: Array) -> Array: return [])
	for i in mounts.size():
		if mounts[i].kind == "torpedo":
			continue
		var best := 0
		for k in spots.size():
			if spots[k][0].distance_to(mounts[i].pos) < spots[best][0].distance_to(mounts[i].pos):
				best = k
		groups[best].append(i)
		if Vector2(mounts[i].pos.x - spots[best][0].x, mounts[i].pos.z - spots[best][0].z).length() < float(spots[best][1]) * 2.2:
			(mounts[i].node as Node3D).get_child(0).visible = false
	for k in spots.size():
		var at: Vector3 = spots[k][0]
		var out := Vector3(at.x, 0, at.z).normalized() if spots.size() > 1 else Vector3.ZERO
		_place(_battery(spots[k][1]), "kanone", at, float(spots[k][1]) * 0.7, out, groups[k])
	_place(_dome(model.dome[1]), "schild", model.dome[0], float(model.dome[1]) * 0.6)
	if model.deck > 0.0:
		var deck := _bridge_block(model.deck)
		deck.position = model.bridge
		add_child(deck)
		part_spots.append({"kind": "bruecke", "pos": model.bridge, "dir": Vector3.ZERO, "node": deck})
	if ship.spec.torpedo > 0:
		var box := _box_part(model.tubes[1], Vector3(1.0, 0.42, 1.25), 4, Color(1.0, 0.42, 0.12))
		box.rotation.y = -float(model.tubes[2])
		_place(box, "torpedo", model.tubes[0], float(model.tubes[1]) * 0.3)
	if not model.hangar.is_empty():
		var box := _box_part(model.hangar[1], Vector3(1.0, 0.34, 1.1), 3, Color(0.30, 0.55, 0.75))
		box.rotation.y = -float(model.hangar[2])
		_place(box, "hangar", model.hangar[0], float(model.hangar[1]) * 0.3)


func _place(node: Node3D, kind: String, at: Vector3, up: float, dir := Vector3.ZERO, guns: Array = []) -> void:
	node.position = at
	add_child(node)
	part_spots.append({"kind": kind, "pos": at + Vector3(0, up, 0), "dir": dir, "node": node, "mounts": guns})


## Ein großes Geschütz steht für alle Türme seiner Seite. Kleine Schiffe haben nur eines, mittig vor der Brücke.
func _batteries(model: Dictionary, nose: float) -> void:
	var L := ship.length
	var size := clampf(L * 0.031, 4.0, 45.0)
	var bridge: float = model.bridge.z / L
	for s: float in ([0.0] if L < 300.0 else [-1.0, 1.0]):
		var z := lerpf(maxf(nose, -0.4), bridge, 0.62 if s == 0.0 else 0.72)
		var p := ShipBuilder.profile(model.secs, z)
		var at := Vector3(s * maxf(p.x * 0.66, 0.036), p.y if s != 0.0 else ShipBuilder.crest(model.spine, z), z) * L
		var node := _battery(size)
		var guns: Array[int] = []
		for i in mounts.size():
			var m := mounts[i]
			if m.kind == "torpedo" or (s != 0.0 and signf(m.pos.x) != s):
				continue
			guns.append(i)
			if Vector2(m.pos.x - at.x, m.pos.z - at.z).length() < size * 2.2:
				(m.node as Node3D).get_child(0).visible = false      # sonst steckt der kleine Turm im großen
		_place(node, "kanone", at, size * 0.7, Vector3(s, 0, 0), guns)


func _battery(size: float) -> Node3D:
	var node := Node3D.new()
	node.add_child(_socket(size * 1.35))
	var head := _turret("kanone", size)
	head.name = "Kopf"
	head.position.y = size * 0.3
	node.add_child(head)
	big_guns.append(head)
	return node


## Sockel mit Leuchtring, der erlischt, wenn das Teil zerstört ist.
func _socket(r: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Sockel"
	var foot := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r * 1.15
	cm.height = r * 0.5
	cm.radial_segments = 40
	foot.mesh = cm
	foot.material_override = hull_mat
	root.add_child(foot)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r * 0.93
	tm.outer_radius = r * 1.05
	tm.rings = 40
	tm.ring_segments = 8
	ring.mesh = tm
	ring.position.y = r * 0.25
	ring.material_override = _light(ship.tint())
	ring.name = "Licht"
	root.add_child(ring)
	return root


func _light(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r * 1.9, c.g * 1.9, c.b * 1.9)
	return m


## Kasten mit leuchtenden Öffnungen vorn und oben: Torpedorohre oder Hangartor.
func _box_part(w: float, form: Vector3, holes: int, c: Color) -> Node3D:
	var root := Node3D.new()
	var box := MeshInstance3D.new()
	box.mesh = Bridge.chamfer_box(form * w, w * 0.06)
	box.position.y = form.y * w * 0.4
	box.material_override = hull_mat
	root.add_child(box)
	var lit := Node3D.new()
	lit.name = "Licht"
	root.add_child(lit)
	var mat := _light(c)
	var step := form.x * w / holes
	for i in holes:
		var x := (i - (holes - 1) * 0.5) * step
		for top in 2:
			var m := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(step * 0.66, form.y * w * 0.4, w * 0.03) if top == 0 else Vector3(step * 0.66, w * 0.03, form.z * w * (0.5 if holes > 1 else 0.6))
			m.mesh = bm
			m.position = Vector3(x, form.y * w * 0.42, -form.z * w * 0.5) if top == 0 else Vector3(x, form.y * w * 0.9, 0)
			m.material_override = mat
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lit.add_child(m)
	return root


## Turm zwischen Rumpf und Brücke, bleibt auch stehen, wenn die Brücke zerstört ist.
func _tower(model: Dictionary, w: float) -> void:
	var top: Vector3 = model.bridge - Vector3(0, 0.75, 0)
	var foot := ShipBuilder.crest(model.spine, top.z / ship.length) * ship.length
	var h := maxf(top.y - foot, 1.0) + w * 0.2
	for d: Array in [[0.60, 1.0, 0.72], [0.92, 0.45, 1.15]]:
		var m := MeshInstance3D.new()
		m.mesh = Bridge.chamfer_box(Vector3(w * d[0], h * d[1], w * d[2]), w * 0.08)
		m.position = Vector3(0, top.y - h + h * d[1] * 0.5, top.z + w * 0.05)
		m.material_override = hull_mat
		add_child(m)


## Kommandobrücke: flacher Aufbau mit Fensterband.
func _bridge_block(w: float) -> Node3D:
	var root := Node3D.new()
	for d: Array in [[Vector3(w, w * 0.34, w * 0.8), Vector3(0, w * 0.17, 0)], [Vector3(w * 0.72, w * 0.16, w * 0.55), Vector3(0, w * 0.42, w * 0.05)]]:
		var m := MeshInstance3D.new()
		m.mesh = Bridge.chamfer_box(d[0], w * 0.07)
		m.position = d[1]
		m.material_override = hull_mat
		root.add_child(m)
	var glass := MeshInstance3D.new()
	glass.mesh = Bridge.chamfer_box(Vector3(w * 0.9, w * 0.07, w * 0.06), w * 0.01)
	glass.position = Vector3(0, w * 0.2, -w * 0.39)
	var g := StandardMaterial3D.new()
	var c: Color = ShipDB.FACTIONS[ship.faction].window
	g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	g.albedo_color = Color(c.r * 2.2, c.g * 2.2, c.b * 2.2)
	glass.material_override = g
	root.add_child(glass)
	return root


func _dome(size: float) -> Node3D:
	var root := Node3D.new()
	root.add_child(_socket(size * 1.15))
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = size * 0.92
	sm.height = size * 1.84
	sm.radial_segments = 40
	sm.rings = 20
	ball.mesh = sm
	ball.position.y = size * 0.3
	var m := StandardMaterial3D.new()
	var c: Color = ship.tint()
	m.albedo_color = c.darkened(0.6)
	m.metallic = 0.7
	m.roughness = 0.22
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.55
	ball.material_override = m
	ball.name = "Kopf"
	root.add_child(ball)
	return root


## Zerstörte Teile verschwinden oder erlöschen, reparierte kommen zurück.
func part_switch(p: Dictionary, on: bool) -> void:
	for i: int in p.mounts:
		(mounts[i].node as Node3D).visible = on
	if p.kind == "triebwerk":
		for n: Array in _nozzles:
			n[0].visible = on
			n[1].visible = on
	elif p.kind == "bruecke":
		(p.node as Node3D).visible = on
	else:
		for n: Node3D in (p.node as Node3D).find_children("Kopf", "", true, false) + (p.node as Node3D).find_children("Licht", "", true, false):
			n.visible = on


func _turret(kind: String, s: float) -> Node3D:
	var root := Node3D.new()
	var b := MeshInstance3D.new()
	b.mesh = _turret_mesh(kind)
	b.scale = Vector3.ONE * s
	b.material_override = hull_mat
	root.add_child(b)
	return root


static var _turret_meshes := {}

static func _turret_mesh(kind: String) -> Mesh:
	if _turret_meshes.has(kind):
		return _turret_meshes[kind]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := CylinderMesh.new()
	base.top_radius = 0.9
	base.bottom_radius = 1.05
	base.height = 0.5
	base.radial_segments = 20
	st.append_from(base, 0, Transform3D(Basis(), Vector3(0, 0.1, 0)))
	var box := BoxMesh.new()
	box.size = Vector3(1.5, 0.6, 1.5)
	st.append_from(box, 0, Transform3D(Basis(), Vector3(0, 0.6, 0.1)))
	box.size = Vector3(1.2, 0.3, 1.0)
	st.append_from(box, 0, Transform3D(Basis(), Vector3(0, 1.0, 0.2)))
	var n := 3 if kind == "kanone" else 2
	var tube := CylinderMesh.new()
	tube.top_radius = 0.10
	tube.bottom_radius = 0.14
	tube.height = 2.2
	tube.radial_segments = 12
	for i in n:
		var x := (i - (n - 1) * 0.5) * 0.46
		st.append_from(tube, 0, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(x, 0.65, -1.7)))
	_turret_meshes[kind] = st.commit()
	return _turret_meshes[kind]


func stretch(k: float) -> void:
	scale = Vector3(1, 1, k)


func shield_hit(world: Vector3, strength: float) -> void:
	var d := ((ship.global_transform.affine_inverse() * world) / radii).normalized()
	hits[hit_i] = Vector4(d.x, d.y, d.z, strength)
	hit_i = (hit_i + 1) % 6


func shield_flash() -> void:
	for i in 6:
		var d := Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)).normalized()
		hits[i] = Vector4(d.x, d.y, d.z, 1.0)


func step(dt: float) -> void:
	for i in 6:
		if hits[i].w > 0.0:
			hits[i].w = maxf(0.0, hits[i].w - dt * 1.9)
	shield_mat.set_shader_parameter("hits", hits)
	if ship.state == Ship.St.DEAD:
		return
	var p := 0.35 + 0.65 * clampf(ship.speed / maxf(1.0, ship.spec.speed), 0.0, 1.5)
	if ship.working("triebwerk") <= 0.0:
		p = 0.12 + 0.1 * randf()
	engine_mat.set_shader_parameter("power", p)
	if ship.effects.has("turbo"):
		p = 2.0
	var h := ship.hull / ship.max_hull
	hull_mat.set_shader_parameter("damage", clampf((1.0 - h) * 0.85, 0.0, 1.0))
	if h < 0.45:
		burn_t -= dt
		if burn_t <= 0.0:
			burn_t = randf_range(0.25, 1.1) * (0.5 + h)
			var q := Vector3(randf_range(-0.6, 0.6), randf_range(-0.2, 0.6), randf_range(-0.7, 0.8)) * half_size
			ship.battle.fx.explosion(ship.global_transform * q, ship.length * randf_range(0.03, 0.08), false)
	smoke_t -= dt
	if h < 0.6 and smoke_t <= 0.0:
		smoke_t = randf_range(0.22, 0.34)
		if wounds.is_empty():
			for i in 3:
				wounds.append(Vector3(randf_range(-0.45, 0.45), 0.7, [-0.1, 0.45, -0.55][i] + randf_range(-0.12, 0.12)) * half_size)
		for i in (1 if h > 0.4 else (2 if h > 0.2 else 3)):
			var at := ship.global_transform * wounds[i]
			ship.battle.fx.smoke(at, clampf(ship.length * 0.13, 20.0, 120.0) * randf_range(0.8, 1.2), randf_range(3.5, 5.5))
			if randf() < 0.4:
				ship.battle.fx.hull_hit(at, clampf(ship.length * 0.3, 30.0, 200.0))
	wreck_t -= dt
	if wreck_t <= 0.0 and not ship.parts.is_empty():
		wreck_t = randf_range(0.5, 1.0)
		var down := ship.parts.values().filter(func(x: Dictionary) -> bool: return x.hp <= 0.0)
		if not down.is_empty():
			var at := ship.global_transform * (down[randi() % down.size()].pos as Vector3)
			ship.battle.fx.hull_hit(at, clampf(ship.length * 0.2, 40.0, 160.0))
			ship.battle.fx.smoke(at, clampf(ship.length * 0.07, 14.0, 70.0), 3.0)
	for m in mounts:
		var node: Node3D = m.node
		if node == null or m.aim == null or not (m.aim as Ship).alive():
			continue
		var l := ship.global_transform.affine_inverse() * (m.aim as Ship).position - node.position
		node.rotation.y = lerp_angle(node.rotation.y, atan2(-l.x, -l.z), minf(1.0, dt * 2.5))
	if ship.target and is_instance_valid(ship.target) and ship.target.alive():
		for n in big_guns:
			var l := ship.global_transform.affine_inverse() * ship.target.position - (n.get_parent() as Node3D).position
			n.rotation.y = lerp_angle(n.rotation.y, atan2(-l.x, -l.z), minf(1.0, dt * 1.2))


func die() -> void:
	hull_mat.set_shader_parameter("damage", 1.0)
	hull_mat.set_shader_parameter("powered", 0.0)
	engine_mat.set_shader_parameter("power", 0.0)
	for c in get_children():
		if c.is_in_group("engine_core"):
			c.visible = false
