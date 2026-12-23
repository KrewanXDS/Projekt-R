class_name DockLook
extends Node3D
## Werftgerüst um ein Schiff: Ringe aus Trägern, Längsholme und Arbeitslichter.


func _init(s: Ship) -> void:
	position = s.position
	rotation = s.rotation
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.30, 0.29, 0.27)
	steel.metallic = 0.6
	steel.roughness = 0.55
	var lamp := StandardMaterial3D.new()
	lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp.albedo_color = Color(3.0, 2.2, 1.2)
	var w := s.half_size.x + 55.0
	var h := s.half_size.y + 50.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lights := SurfaceTool.new()
	lights.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 6
	for i in n:
		var z := lerpf(-0.44, 0.44, i / float(n - 1)) * s.length
		var pts := [Vector3(-w, -h * 0.55, z), Vector3(-w, h * 0.55, z), Vector3(-w * 0.55, h, z), Vector3(w * 0.55, h, z), Vector3(w, h * 0.55, z), Vector3(w, -h * 0.55, z)]
		for k in pts.size() - 1:
			for off: float in [-5.0, 5.0]:
				_beam(st, pts[k] + Vector3(0, 0, off), pts[k + 1] + Vector3(0, 0, off), 3.2)
			var steps := int((pts[k] as Vector3).distance_to(pts[k + 1]) / 16.0) + 1
			for q in steps:                     # Verstrebung zwischen den Doppelträgern
				var a: Vector3 = (pts[k] as Vector3).lerp(pts[k + 1], q / float(steps))
				var b: Vector3 = (pts[k] as Vector3).lerp(pts[k + 1], (q + 1) / float(steps))
				var flip := 5.0 if q % 2 == 0 else -5.0
				_beam(st, a + Vector3(0, 0, -flip), b + Vector3(0, 0, flip), 1.2)
		for x: float in [-0.55, 0.0, 0.55]:
			var box := BoxMesh.new()
			box.size = Vector3(9, 1.2, 2.5)
			lights.append_from(box, 0, Transform3D(Basis(), Vector3(w * x, h - 3.0, z)))
	for p: Vector2 in [Vector2(-1, -0.55), Vector2(-1, 0.55), Vector2(1, 0.55), Vector2(1, -0.55), Vector2(-0.55, 1), Vector2(0.55, 1)]:
		_beam(st, Vector3(p.x * w, p.y * h, -0.46 * s.length), Vector3(p.x * w, p.y * h, 0.46 * s.length), 4.0)
	for part: Array in [[st, steel], [lights, lamp]]:
		var m := MeshInstance3D.new()
		m.mesh = (part[0] as SurfaceTool).commit()
		m.material_override = part[1]
		add_child(m)


static func _beam(st: SurfaceTool, a: Vector3, b: Vector3, w: float) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(w, w, a.distance_to(b))
	var d := (b - a).normalized()
	st.append_from(box, 0, Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT), (a + b) * 0.5))
