class_name Fighters
extends Node3D
## Zeichnet alle Jäger und Bomber. Je Seite, Fraktion und Typ ein MultiMesh.

const MAX := 140
const SIZE := 1.0

var battle: Battle
var sets := {}


func _set_of(side: int, faction: String, kind: String) -> MultiMesh:
	var key := str(side) + faction + kind
	if not sets.has(key):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _mesh(side, faction, kind)
		mm.instance_count = MAX
		mm.visible_instance_count = 0
		mm.custom_aabb = AABB(Vector3.ONE * -40000, Vector3.ONE * 80000)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)
		sets[key] = mm
	return sets[key]


func render() -> void:
	var used := {}
	for s in battle.squadrons:
		var key: String = str(s.side) + s.home.faction + s.kind
		var mm := _set_of(s.side, s.home.faction, s.kind)
		var n: int = used.get(key, 0)
		for c in s.crafts:
			if n >= MAX or c.delay > 0.0:
				continue
			var dir := c.vel.normalized() if c.vel.length_squared() > 0.01 else s.home.forward()
			var up := Vector3.UP
			if c.breaking > 0.0:
				up = (Vector3.UP + c.away).normalized()       # legt sich in die Kurve
			if absf(dir.dot(up)) > 0.98:
				up = Vector3.BACK
			mm.set_instance_transform(n, Transform3D(Basis.looking_at(dir, up).scaled(Vector3.ONE * SIZE), c.pos))
			n += 1
		used[key] = n
	for key: String in sets:
		(sets[key] as MultiMesh).visible_instance_count = used.get(key, 0)


## Kleiner Rumpf mit Flügeln, Kanzel und Triebwerksglut. Vorn ist -Z.
func _mesh(side: int, faction: String, kind: String) -> ArrayMesh:
	var f: Dictionary = ShipDB.FACTIONS[faction]
	if kind == "drohnen":
		return _drone(side, f)
	var union: bool = f.form == "republik"
	var big := kind == "bomber"
	var hull := SurfaceTool.new()
	hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := CapsuleMesh.new()
	body.radius = 1.5 if big else 1.1
	body.height = 14.0 if big else 13.0
	body.radial_segments = 14
	hull.append_from(body, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5).scaled_local(Vector3(1.2, 1, 0.8)), Vector3.ZERO))
	var span := 11.0 if big else 8.0
	for s: float in [-1.0, 1.0]:
		var wing := PrismMesh.new()
		wing.size = Vector3(7.5 if big else 6.0, span * 0.7, 0.35)
		wing.left_to_right = 0.95 if union else 0.05
		# Prisma flach legen: Grundlinie am Rumpf, Spitze nach außen
		var b := Basis(Vector3(0, 0, 1), Vector3(s, 0.12 if union else -0.22, 0).normalized(), Vector3(0, 1, 0))
		if b.determinant() < 0.0:
			b.x = -b.x
			wing.left_to_right = 1.0 - wing.left_to_right
		hull.append_from(wing, 0, Transform3D(b, Vector3(s * (span * 0.35 + 0.8), 0, 1.5)))
		var pod := CapsuleMesh.new()
		pod.radius = 0.75 if big else 0.5
		pod.height = 6.5
		hull.append_from(pod, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * (3.0 if big else 2.2), -0.3, 2.8)))
	var mesh := hull.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = (f.hull as Color).lerp(ShipDB.SIDES[side].ui, 0.4)
	m.metallic = 0.55
	m.roughness = 0.42
	mesh.surface_set_material(0, m)
	var glow := SurfaceTool.new()
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:
		var flame := CapsuleMesh.new()
		flame.radius = 0.55
		flame.height = 11.0
		glow.append_from(flame, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * (3.0 if big else 2.2), -0.3, 10.0)))
	glow.commit(mesh)
	var g := StandardMaterial3D.new()
	g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	g.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var c: Color = ShipDB.SIDES[side].paint.engine
	g.albedo_color = Color(c.r * 2.2, c.g * 2.2, c.b * 2.2)
	mesh.surface_set_material(1, g)
	return mesh


## Unbemannte Drohne: kleiner Kern mit vier schrägen Klingen und einer Düse.
func _drone(side: int, f: Dictionary) -> ArrayMesh:
	var hull := SurfaceTool.new()
	hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	var core := SphereMesh.new()
	core.radius = 1.3
	core.height = 2.6
	core.radial_segments = 14
	core.rings = 8
	hull.append_from(core, 0, Transform3D(Basis().scaled(Vector3(1, 0.8, 2.0)), Vector3.ZERO))
	for i in 4:
		var blade := PrismMesh.new()
		blade.size = Vector3(4.2, 4.6, 0.25)
		blade.left_to_right = 0.05
		var out := Vector3(1 if i % 2 == 0 else -1, 0.7 if i < 2 else -0.7, 0).normalized()
		hull.append_from(blade, 0, Transform3D(Basis(Vector3(0, 0, 1), out, Vector3(0, 0, 1).cross(out)), out * 2.6 + Vector3(0, 0, 0.8)))
	var mesh := hull.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = (f.hull as Color).lerp(ShipDB.SIDES[side].ui, 0.4)
	m.metallic = 0.6
	m.roughness = 0.4
	mesh.surface_set_material(0, m)
	var glow := SurfaceTool.new()
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flame := CapsuleMesh.new()
	flame.radius = 0.6
	flame.height = 8.0
	glow.append_from(flame, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 6.0)))
	glow.commit(mesh)
	var g := StandardMaterial3D.new()
	g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	g.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var c: Color = ShipDB.SIDES[side].paint.engine
	g.albedo_color = Color(c.r * 2.2, c.g * 2.2, c.b * 2.2)
	mesh.surface_set_material(1, g)
	return mesh
