class_name Mines
extends Node3D
## Treibende Minen. Sie zünden, sobald irgendein Schiff zu nah kommt, und lassen sich abschießen.

const TRIGGER := 85.0
const DAMAGE := 620.0
const RADIUS := 15.0

var battle: Battle
var list: Array[Vector3] = []
var mm: MultiMesh
var lamp: MultiMesh
var _tick := 0.0


func lay(n: int, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var tries := 0
	while list.size() < n and tries < n * 20:
		tries += 1
		var p := Vector3(rng.randf_range(-2300, 2300), rng.randf_range(-60, 70), rng.randf_range(-1500, 1500))
		if battle.terrain.clear_of(p, 60.0) != p or list.any(func(o: Vector3) -> bool: return o.distance_to(p) < 190.0):
			continue
		list.append(p)
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ball := SphereMesh.new()
	ball.radius = RADIUS * 0.62
	ball.height = RADIUS * 1.24
	ball.radial_segments = 28
	ball.rings = 14
	shell.append_from(ball, 0, Transform3D())
	var belt := TorusMesh.new()
	belt.inner_radius = RADIUS * 0.58
	belt.outer_radius = RADIUS * 0.72
	shell.append_from(belt, 0, Transform3D())
	var horn := CylinderMesh.new()
	horn.top_radius = RADIUS * 0.05
	horn.bottom_radius = RADIUS * 0.11
	horn.height = RADIUS * 0.45
	horn.radial_segments = 10
	for i in 14:                             # Zünder rundum, gleichmäßig verteilt
		var y := 1.0 - 2.0 * (i + 0.5) / 14.0
		var a := i * 2.39996
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var x := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized()
		shell.append_from(horn, 0, Transform3D(Basis(x, d, x.cross(d)), d * RADIUS * 0.78))
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.13, 0.12, 0.115)
	metal.metallic = 0.75
	metal.roughness = 0.45
	mm = _batch(shell.commit(), metal)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(3.2, 0.35, 0.15)
	var ring := TorusMesh.new()
	ring.inner_radius = RADIUS * 0.70
	ring.outer_radius = RADIUS * 0.75
	lamp = _batch(ring, glow)
	_render()


func _batch(mesh: Mesh, mat: Material) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = mesh
	m.instance_count = list.size()
	m.custom_aabb = AABB(Vector3.ONE * -9000, Vector3.ONE * 18000)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = m
	mi.material_override = mat
	add_child(mi)
	return m


func _render() -> void:
	mm.visible_instance_count = list.size()
	lamp.visible_instance_count = list.size()
	for i in list.size():
		var t := Transform3D(Basis.from_euler(Vector3(i * 0.7, i * 1.9, 0)), list[i])
		mm.set_instance_transform(i, t)
		lamp.set_instance_transform(i, t)


func step(dt: float) -> void:
	_tick -= dt
	if _tick > 0.0 or list.is_empty():
		return
	_tick = 0.12
	for i in range(list.size() - 1, -1, -1):
		var p := list[i]
		for s in battle.ships:
			if s.state != Ship.St.ACTIVE or s.position.distance_to(p) > s.length * 0.5 + TRIGGER:
				continue
			var l := s.global_transform.affine_inverse() * p
			var gap := (l - l.clamp(-s.half_size, s.half_size)).length()
			if gap < TRIGGER:
				blow(i)
				break
			# Die Flugabwehr holt nahe Minen langsam herunter, damit niemand festsitzt.
			if gap < 420.0 and randf() < 0.004 * float(spec_pd(s)):
				battle.projectiles.tracer(s.position, p, s.faction, 0.6)
				blow(i)
				break


static func spec_pd(s: Ship) -> float:
	return clampf(float(s.spec.pd) / 12.0, 0.5, 2.5)


## Zündet die Mine und verletzt alles in der Nähe.
func blow(i: int) -> void:
	var p := list[i]
	list.remove_at(i)
	_render()
	battle.fx.explosion(p, 85.0)
	battle.sound.play_at("boom", p, 2.0)
	for s in battle.ships:
		if s.state != Ship.St.ACTIVE or s.position.distance_to(p) > s.length * 0.5 + 150.0:
			continue
		var l := s.global_transform.affine_inverse() * p
		var at := l.clamp(-s.half_size, s.half_size)
		if (l - at).length() < 150.0:
			s.take_hit(DAMAGE, s.global_transform * at, "", "torpedo", null)


## Erste Mine auf der Strecke, -1 wenn keine getroffen wird.
func hit(a: Vector3, b: Vector3) -> int:
	for i in list.size():
		if Geometry3D.get_closest_point_to_segment(list[i], a, b).distance_to(list[i]) < RADIUS + 4.0:
			return i
	return -1
