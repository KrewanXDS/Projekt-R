class_name Bridge
extends Node3D
## Die Brücke des Flaggschiffs in Ego-Perspektive. 1 Einheit entspricht 1 Meter.

const EYE := 1.72
const HOLO_R := 1.55
const PODIUM := 0.9                # das Kommandopodest überblickt die Konsolen
const SEAT := Vector3(0, PODIUM + 1.42, 4.62)      # Augen im Kommandosessel
const LAMP := 3.0                  # Helligkeit der Deckenleuchten
const FOV := 64.0
const FOV_MIN := 12.0
const PROJECTOR := Vector3(-1.95, 0.0, 0.75)       # hier erscheinen Gesprächspartner, neben der Sicht nach vorn
## Innenraum je Fraktion: Wand, Rahmen, Boden, Zierteile, Lichtstreifen, Deckenlicht, Anzeigen.
const STYLES := {
	"republik": {"wall": Color(0.37, 0.41, 0.47), "frame": Color(0.13, 0.15, 0.19), "floor": Color(0.15, 0.165, 0.19), "trim": Color(0.55, 0.57, 0.60),
		"accent": Color(0.20, 0.58, 1.0), "lamp": Color(0.92, 0.96, 1.0), "screen": Vector3(0.28, 0.72, 1.0), "screen2": Vector3(0.95, 0.60, 0.24), "robots": false},
	"konfoederation": {"wall": Color(0.32, 0.29, 0.27), "frame": Color(0.09, 0.08, 0.078), "floor": Color(0.15, 0.138, 0.132), "trim": Color(0.46, 0.36, 0.27),
		"accent": Color(1.0, 0.42, 0.10), "lamp": Color(1.0, 0.80, 0.62), "screen": Vector3(1.0, 0.56, 0.18), "screen2": Vector3(0.85, 0.30, 0.10), "robots": true},
}

var battle: Battle
var ship: Ship
var cam: Camera3D
var yaw := 0.0
var pitch := -0.03
var walker := Vector3(0, PODIUM, 3.4)
var seated := true              # im Kommandosessel, sonst frei begehbar
var _glide := 0.0                # Übergang beim Hinsetzen und Aufstehen
var _from := Vector3.ZERO
var speaker_holo: MeshInstance3D   # Gesprächspartner über dem Holotisch
var _speaker := ""
var shake := 0.0
var alert_lights: Array[OmniLight3D] = []
var screens: Array[ShaderMaterial] = []
var room_lights: Array[OmniLight3D] = []
var strips: StandardMaterial3D
var holo_root: Node3D
var holo := {}
var style: Dictionary = STYLES.republik
var accent: StandardMaterial3D     # farbige Lichtstreifen, bei Alarm rot
var crew: Array[Dictionary] = []
var dim := 1.0                     # Deckenlicht, am Kartentisch dunkler
var _fov := FOV                    # Ziel der Vergrößerung
var _turn := Vector2.ZERO          # restliche Drehung zur Stelle unter der Maus
var ground: Array[Array] = []     # Gelände: [Netz, Ort, Radius]
var mats := {}


## Ohne Schlacht (b = null) ist die Brücke der Hub der Kampagne, der Holotisch bleibt dann leer.
func setup(b: Battle, own: Ship = null) -> void:
	battle = b
	ship = b.flagship if b else own
	position = ShipBuilder.get_model(ship.cls, ship.faction).bridge
	ship.visual.bridge_node.visible = false
	_materials()
	_dress()
	_room()
	_consoles()
	_holotable()
	_lights()
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 0.06
	cam.far = 150000.0
	add_child(cam)
	_own_layer(self)
	if battle:
		battle.flagship_hit.connect(func(a: float) -> void:
			shake = minf(1.0, shake + a / 260.0)
			if a > 25.0:
				battle.sound.ui("hit", -9.0))
	_place()


## Ebene 2: Der Widerschein des Planeten wirft keine Schatten und soll nicht in den Raum fallen.
func _own_layer(n: Node) -> void:
	for c in n.get_children():
		if c is VisualInstance3D and not c is Light3D:
			c.layers = 2
		_own_layer(c)


func _materials() -> void:
	var n := NoiseTexture2D.new()
	n.seamless = true
	n.width = 512
	n.height = 512
	var fn := FastNoiseLite.new()
	fn.frequency = 0.02
	fn.fractal_octaves = 5
	n.noise = fn
	# Nur leichte Schwankung im Glanz, sonst wirkt lackiertes Metall fleckig.
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.72, 0.72, 0.72))
	ramp.set_color(1, Color(1.0, 1.0, 1.0))
	n.color_ramp = ramp
	n.generate_mipmaps = true
	for d: Array in [["wall", Color(0.26, 0.28, 0.31), 0.15, 0.55], ["frame", Color(0.11, 0.12, 0.135), 0.35, 0.42],
			["floor", Color(0.06, 0.064, 0.072), 0.0, 0.78], ["trim", Color(0.32, 0.33, 0.35), 0.5, 0.32], ["seat", Color(0.028, 0.028, 0.032), 0.0, 0.72]]:
		var m := StandardMaterial3D.new()
		m.albedo_color = d[1]
		m.metallic = d[2]
		m.roughness = d[3]
		m.roughness_texture = n
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness = minf(1.0, float(d[3]) * 1.25)
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.7
		mats[d[0]] = m
	strips = StandardMaterial3D.new()
	strips.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	strips.albedo_color = Color(1.35, 1.28, 1.15)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.5, 0.7, 0.85, 0.035)
	glass.roughness = 0.03
	glass.metallic = 0.2
	mats["glass"] = glass


## Farben und Platten der Fraktion. Geschützkabine und Cockpit behalten die schlichten Materialien.
func _dress() -> void:
	style = STYLES.get(ship.faction, STYLES.republik)
	for d: Array in [["wall", 0.1, 0.55, Vector2(1.55, 1.1), 1.0], ["frame", 0.35, 0.45, Vector2(1.2, 1.2), 0.0], ["floor", 0.25, 0.36, Vector2(0.98, 0.98), 0.7], ["trim", 0.6, 0.32, Vector2.ONE, 0.0]]:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/panel.gdshader")
		m.set_shader_parameter("base", style[d[0]])
		m.set_shader_parameter("metal", d[1])
		m.set_shader_parameter("rough", d[2])
		m.set_shader_parameter("cell", d[3])
		m.set_shader_parameter("seam", d[4])
		mats[d[0]] = m
	accent = StandardMaterial3D.new()
	accent.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	accent.albedo_color = style.accent * 1.5


## Quader mit gebrochenen Kanten.
static func chamfer_box(size: Vector3, c: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size * 0.5
	c = minf(c, minf(h.x, minf(h.y, h.z)) * 0.8)
	var emit := func(pts: Array, n: Vector3) -> void:
		for i in range(1, pts.size() - 1):
			var a: Vector3 = pts[0]
			var b: Vector3 = pts[i]
			var d: Vector3 = pts[i + 1]
			if (b - a).cross(d - a).dot(n) > 0.0:
				var t := b
				b = d
				d = t
			for p: Vector3 in [a, b, d]:
				st.set_normal(n)
				st.add_vertex(p)
	for ax in 3:
		var u := (ax + 1) % 3
		var v := (ax + 2) % 3
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = s
			var face := []
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[ax] = s * h[ax]
				p[u] = k.x * (h[u] - c)
				p[v] = k.y * (h[v] - c)
				face.append(p)
			emit.call(face, n)
			for s2: float in [-1.0, 1.0]:      # Kante zwischen Achse ax und u
				var p1 := Vector3.ZERO
				p1[ax] = s * h[ax]
				p1[u] = s2 * (h[u] - c)
				var p2 := Vector3.ZERO
				p2[ax] = s * (h[ax] - c)
				p2[u] = s2 * h[u]
				var e := Vector3.ZERO
				e[v] = h[v] - c
				var en := Vector3.ZERO
				en[ax] = s
				en[u] = s2
				emit.call([p1 - e, p1 + e, p2 + e, p2 - e], en.normalized())
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var s := Vector3(sx, sy, sz)
				var q := h - Vector3.ONE * c
				emit.call([s * Vector3(h.x, q.y, q.z), s * Vector3(q.x, h.y, q.z), s * Vector3(q.x, q.y, h.z)], s.normalized())
	return st.commit()


func _box(mat: String, pos: Vector3, size: Vector3, rot := Vector3.ZERO, c := 0.03) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = chamfer_box(size, c)
	m.material_override = mats[mat]
	m.position = pos
	m.rotation = rot
	add_child(m)
	return m


func _beam(mat: String, a: Vector3, b: Vector3, w: float, d: float) -> void:
	var m := _box(mat, (a + b) * 0.5, Vector3(w, d, a.distance_to(b)), Vector3.ZERO, 0.04)
	var up := Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.BACK
	m.basis = Basis.looking_at((b - a).normalized(), up)


func _strip(pos: Vector3, size: Vector3, mat: Material = strips) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


func _room() -> void:
	# Boden mit abgesetzten Platten
	for x in range(-4, 5):
		for z in range(-3, 4):
			_box("floor", Vector3(x * 2.0, -0.1, z * 2.0), Vector3(1.97, 0.2, 1.97), Vector3.ZERO, 0.02)
	_box("frame", Vector3(0, -0.4, 0), Vector3(18.6, 0.4, 14.6))
	# Kommandopodest mit Stufen und Lichtkante
	_box("floor", Vector3(0, PODIUM * 0.5, 4.6), Vector3(7.0, PODIUM, 4.8), Vector3.ZERO, 0.05)
	for k in 2:
		var h := PODIUM * (k + 1) / 3.0
		_box("floor", Vector3(0, h * 0.5, 1.75 + k * 0.3), Vector3(2.6, h, 0.62), Vector3.ZERO, 0.03)
		_strip(Vector3(0, h - 0.05, 1.435 + k * 0.3), Vector3(2.4, 0.025, 0.02), accent)
	_strip(Vector3(0, PODIUM - 0.09, 2.19), Vector3(6.8, 0.03, 0.03), accent)
	for s: float in [-1.0, 1.0]:                 # Leitlinien zum Kartentisch und an den Seiten
		_strip(Vector3(s * 3.75, 0.003, 0.2), Vector3(0.05, 0.012, 8.6), accent)
	# Decke bis an die geneigte Fensterfront
	var lo: Array[Vector3] = [Vector3(-9.1, 0.4, 2.0), Vector3(-9.1, 0.4, -3.4), Vector3(-4.6, 0.4, -7.0), Vector3(4.6, 0.4, -7.0), Vector3(9.1, 0.4, -3.4), Vector3(9.1, 0.4, 2.0)]
	var hi: Array[Vector3] = [Vector3(-9.1, 5.4, 2.0), Vector3(-9.1, 5.4, -1.4), Vector3(-4.2, 5.4, -3.8), Vector3(4.2, 5.4, -3.8), Vector3(9.1, 5.4, -1.4), Vector3(9.1, 5.4, 2.0)]
	# Vorn ein Glasdach, über dem Podest geschlossen
	_ceiling([Vector2(-9.1, 1.7), Vector2(-9.1, -1.4), Vector2(-4.2, -3.8), Vector2(4.2, -3.8), Vector2(9.1, -1.4), Vector2(9.1, 1.7)], 5.5, "glass")
	_ceiling([Vector2(-9.4, 7.2), Vector2(-9.4, 1.7), Vector2(9.4, 1.7), Vector2(9.4, 7.2)], 5.55, "wall")
	for z: float in [-0.9, 1.7, 4.4]:
		_box("frame", Vector3(0, 5.42, z), Vector3(18.0, 0.34, 0.34), Vector3.ZERO, 0.08)
	for x: float in [-5.4, 5.4]:
		_box("frame", Vector3(x, 5.38, 2.2), Vector3(0.8, 0.3, 9.0), Vector3.ZERO, 0.08)
		_strip(Vector3(x, 5.22, 2.2), Vector3(0.14, 0.02, 8.6))
	for x: float in [-2.2, 2.2]:
		for k in 3:
			_box("trim", Vector3(x + k * 0.16 - 0.16, 5.44, 1.8), Vector3(0.09, 0.09, 10.4), Vector3.ZERO, 0.04)
	# Rückwand mit Tür und Anzeigen
	_box("wall", Vector3(0, 2.75, 7.1), Vector3(18.6, 5.8, 0.3))
	_box("frame", Vector3(0, PODIUM + 1.5, 6.9), Vector3(2.6, 3.0, 0.3), Vector3.ZERO, 0.12)
	_box("trim", Vector3(-0.52, PODIUM + 1.4, 6.76), Vector3(0.98, 2.7, 0.12), Vector3.ZERO, 0.05)
	_box("trim", Vector3(0.52, PODIUM + 1.4, 6.76), Vector3(0.98, 2.7, 0.12), Vector3.ZERO, 0.05)
	for s: float in [-1.0, 1.0]:
		_strip(Vector3(s * 1.5, PODIUM + 1.5, 6.9), Vector3(0.05, 2.7, 0.05), accent)
		_screen(Vector3(s * 3.4, 2.9, 6.9), Vector2(2.8, 1.6), Vector3(0, PI, 0), 0 if s < 0.0 else 3)
		_screen(Vector3(s * 6.6, 2.9, 6.9), Vector2(2.6, 1.6), Vector3(0, PI, 0), 1 if s < 0.0 else 2)
		for x: float in [3.4, 6.6]:
			_box("frame", Vector3(s * x, 2.9, 6.95), Vector3(3.0, 1.8, 0.06), Vector3.ZERO, 0.03)
		# Seitenwände hinten, davor Fensterbrüstung
		_box("wall", Vector3(s * 9.2, 2.75, 4.6), Vector3(0.3, 5.8, 5.2))
		_box("wall", Vector3(s * 9.2, 0.12, -0.7), Vector3(0.3, 0.6, 5.6))
		_strip(Vector3(s * 9.0, 0.32, -0.7), Vector3(0.03, 0.03, 5.2), accent)
		for z: float in [2.4, 5.0]:
			_box("frame", Vector3(s * 8.95, 2.75, z), Vector3(0.4, 5.6, 0.36), Vector3.ZERO, 0.1)
	# Fensterfront: breite Mitte ohne Streben, zwei schräge Flügel, zwei Seitenfenster
	for i in 5:
		_beam("frame", lo[i], lo[i + 1], 0.34, 0.22)
		_beam("frame", hi[i], hi[i + 1], 0.40, 0.30)
		_glass(lo[i], lo[i + 1], hi[i + 1], hi[i])
		if i in [1, 2, 3]:
			var c := (lo[i] + lo[i + 1]) * 0.5
			var half := lo[i].distance_to(lo[i + 1])
			var dir := (lo[i + 1] - lo[i]).normalized()
			var w := _box("wall", c + Vector3(0, -0.32, 0), Vector3(half + 0.2, 0.6, 0.25))
			w.rotation.y = atan2(-dir.z, dir.x)
	for i in range(1, 5):
		_beam("frame", lo[i], hi[i], 0.17, 0.30)
	# Haltestange und Kommandosessel
	for s: float in [-1.0, 1.0]:
		_beam("trim", Vector3(s * 3.4, PODIUM + 0.96, 2.4), Vector3(s * 3.4, PODIUM + 0.96, 6.8), 0.06, 0.06)
		_beam("trim", Vector3(s * 3.4, PODIUM + 0.96, 2.4), Vector3(s * 1.5, PODIUM + 0.96, 2.4), 0.06, 0.06)
		for p: Vector2 in [Vector2(3.4, 2.4), Vector2(1.5, 2.4), Vector2(3.4, 4.5), Vector2(3.4, 6.7)]:
			_beam("trim", Vector3(s * p.x, PODIUM, p.y), Vector3(s * p.x, PODIUM + 0.96, p.y), 0.05, 0.05)
	_box("frame", Vector3(0, PODIUM + 0.17, 4.9), Vector3(0.5, 0.4, 0.5), Vector3.ZERO, 0.1)
	_box("seat", Vector3(0, PODIUM + 0.50, 4.85), Vector3(0.84, 0.2, 0.8), Vector3.ZERO, 0.09)
	_box("seat", Vector3(0, PODIUM + 1.10, 5.28), Vector3(0.8, 1.15, 0.2), Vector3(0.16, 0, 0), 0.09)
	_box("seat", Vector3(0, PODIUM + 1.74, 5.40), Vector3(0.44, 0.26, 0.18), Vector3(0.16, 0, 0), 0.08)
	for s: float in [-1.0, 1.0]:
		_box("frame", Vector3(s * 0.54, PODIUM + 0.78, 4.86), Vector3(0.2, 0.12, 0.74), Vector3.ZERO, 0.05)
		_screen(Vector3(s * 0.54, PODIUM + 0.855, 4.68), Vector2(0.15, 0.24), Vector3(-PI * 0.5, 0, 0), 1)


## Decke als Vieleck, damit sie nirgends über die Fenster hinausragt.
func _ceiling(points: Array, y: float, mat: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, points.size() - 1):
		for p: Vector2 in [points[0], points[i + 1], points[i]]:
			st.set_normal(Vector3.DOWN)
			st.add_vertex(Vector3(p.x, y, p.y))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = mats[mat]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mat == "glass" else GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(m)


func _glass(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := (b - a).cross(d - a).normalized()
	for p: Vector3 in [a, b, c, a, c, d]:
		st.set_normal(n)
		st.add_vertex(p)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var g: StandardMaterial3D = mats.glass
	g.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = g
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


func _screen(pos: Vector3, size: Vector2, rot: Vector3, kind: int, parent: Node3D = self) -> void:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	m.mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/screen.gdshader")
	mat.set_shader_parameter("kind", kind)
	mat.set_shader_parameter("seed", randf() * 10.0)
	mat.set_shader_parameter("tint", style.screen if kind != 1 else style.screen2)
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	screens.append(mat)


func _console(pos: Vector3, yaw_deg: float, w: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = deg_to_rad(yaw_deg)
	add_child(root)
	var parts := [["frame", Vector3(0, 0.38, 0), Vector3(w, 0.76, 0.7), Vector3.ZERO],
		["wall", Vector3(0, 0.84, 0.12), Vector3(w + 0.06, 0.10, 0.95), Vector3(0.18, 0, 0)],
		["frame", Vector3(0, 1.10, -0.32), Vector3(w, 0.50, 0.12), Vector3(-0.35, 0, 0)],
		["seat", Vector3(0, 0.55, 1.15), Vector3(0.55, 0.12, 0.55), Vector3.ZERO],
		["seat", Vector3(0, 0.88, 1.44), Vector3(0.50, 0.56, 0.10), Vector3(0.12, 0, 0)],
		["trim", Vector3(0, 0.25, 1.15), Vector3(0.12, 0.5, 0.12), Vector3.ZERO]]
	for p: Array in parts:
		var m := _box(p[0], p[1], p[2], p[3], 0.05)
		remove_child(m)
		root.add_child(m)
	var line := MeshInstance3D.new()             # Lichtkante unter der Tischplatte
	var bm := BoxMesh.new()
	bm.size = Vector3(w - 0.1, 0.025, 0.02)
	line.mesh = bm
	line.material_override = accent
	line.position = Vector3(0, 0.70, 0.36)
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(line)
	var c := CrewLook.seated(style.robots, style.accent, crew.size())
	root.add_child(c.root)
	c.phase = crew.size() * 2.7
	crew.append(c)
	var n := maxi(1, int(w / 0.95))
	for i in n:
		var x := (i - (n - 1) * 0.5) * (w / n)
		_screen(Vector3(x, 1.12, -0.245), Vector2(w / n - 0.12, 0.40), Vector3(-0.35, 0, 0), randi() % 4, root)
		_screen(Vector3(x, 0.905, 0.17), Vector2(w / n - 0.2, 0.42), Vector3(-PI * 0.5 + 0.18, 0, 0), [1, 3][randi() % 2], root)


func _consoles() -> void:
	_console(Vector3(-3.3, 0, -5.0), 0, 1.9)
	_console(Vector3(3.3, 0, -5.0), 0, 1.9)
	_console(Vector3(-6.7, 0, -3.2), 42, 1.9)
	_console(Vector3(6.7, 0, -3.2), -42, 1.9)
	for z: float in [0.2, 3.6]:
		_console(Vector3(-8.1, 0, z), 90, 2.5)
		_console(Vector3(8.1, 0, z), -90, 2.5)


func _holotable() -> void:
	var base := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = HOLO_R + 0.12
	cm.bottom_radius = HOLO_R - 0.35
	cm.height = 0.8
	cm.radial_segments = 64
	base.mesh = cm
	base.material_override = mats.seat
	base.position = Vector3(0, 0.4, -1.3)
	add_child(base)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = HOLO_R
	tm.outer_radius = HOLO_R + 0.16
	tm.rings = 72
	ring.mesh = tm
	ring.material_override = mats.trim
	ring.position = Vector3(0, 0.82, -1.3)
	add_child(ring)
	_glow_ring(Vector3(0, 0.05, -1.3), HOLO_R - 0.28)
	# Projektor für Gesprächspartner
	if battle:
		var pm2 := CylinderMesh.new()
		pm2.top_radius = 0.34
		pm2.bottom_radius = 0.26
		pm2.height = 0.7
		pm2.radial_segments = 48
		var foot := MeshInstance3D.new()
		foot.mesh = pm2
		foot.material_override = mats.frame
		foot.position = PROJECTOR + Vector3(0, 0.35, 0)
		add_child(foot)
		_glow_ring(PROJECTOR + Vector3(0, 0.71, 0), 0.27)
	holo_root = Node3D.new()
	holo_root.position = Vector3(0, 0.88, -1.3)
	add_child(holo_root)
	if battle == null:
		return
	var disc := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * HOLO_R * 2.0
	disc.mesh = pm
	var dm := ShaderMaterial.new()
	dm.shader = preload("res://shaders/holo_disc.gdshader")
	disc.material_override = dm
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holo_root.add_child(disc)
	for o in battle.terrain.rocks:
		_holo_ball(o.pos, o.r, Color(0.62, 0.5, 0.36), 0.16)
	for z in battle.terrain.zones:
		_holo_ball(z.pos, z.r, Color(0.55, 0.45, 0.9) if z.kind == "nebel" else Color(0.6, 0.5, 0.35), 0.05)
	if not battle.terrain.hole.is_empty():
		_holo_ball(battle.terrain.hole.pos, battle.terrain.hole.r, Color(1.0, 0.5, 0.2), 0.5)
	for s in battle.ships:
		add_holo(s)


func _glow_ring(pos: Vector3, r: float) -> void:
	var m := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = r
	t.outer_radius = r + 0.05
	t.rings = 64
	t.ring_segments = 8
	m.mesh = t
	m.material_override = accent
	m.position = pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


## Schiff als Hologramm auf dem Tisch, auch für später eintreffende.
func add_holo(s: Ship) -> void:
	var m := MeshInstance3D.new()
	m.mesh = (StationBuilder.get_station(s.cls, s.faction) if s.fixed else ShipBuilder.get_model(s.cls, s.faction)).mesh
	var hm := ShaderMaterial.new()
	hm.shader = preload("res://shaders/holo.gdshader")
	var c: Color = s.tint()
	if s.is_flagship:
		c = Color(0.7, 1.0, 0.75)
	hm.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
	m.material_override = hm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers = 2
	holo_root.add_child(m)
	holo[s] = m


## Gelände auf dem Holotisch
func _holo_ball(pos: Vector3, r: float, c: Color, strength: float) -> void:
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	m.mesh = sm
	var hm := ShaderMaterial.new()
	hm.shader = preload("res://shaders/holo.gdshader")
	hm.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
	hm.set_shader_parameter("strength", strength)
	m.material_override = hm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holo_root.add_child(m)
	ground.append([m, pos, r])


## Zeigt den Sprecher als Hologramm über dem Projektor. id "" blendet aus.
func show_speaker(id: String, color: Color, talking: float) -> void:
	if speaker_holo == null:
		speaker_holo = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 1.0
		speaker_holo.mesh = q
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/portrait_3d.gdshader")
		speaker_holo.material_override = m
		speaker_holo.position = PROJECTOR + Vector3(0, 1.34, 0)
		speaker_holo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		speaker_holo.layers = 2
		add_child(speaker_holo)
	speaker_holo.visible = id != ""
	if id == "":
		return
	var to := cam.position - speaker_holo.position
	speaker_holo.rotation.y = atan2(to.x, to.z)
	if id != _speaker:
		_speaker = id
		Portrait.apply(speaker_holo.material_override, id, color)
	(speaker_holo.material_override as ShaderMaterial).set_shader_parameter("talk", talking)


func _lights() -> void:
	for d: Array in [[Vector3(-5.4, 4.3, -0.4), LAMP, 13.0], [Vector3(5.4, 4.3, -0.4), LAMP, 13.0], [Vector3(-4.6, 4.3, 4.4), LAMP, 14.0], [Vector3(4.6, 4.3, 4.4), LAMP, 14.0]]:
		var l := OmniLight3D.new()
		l.position = d[0]
		l.light_energy = d[1]
		l.omni_range = d[2]
		l.light_color = style.lamp
		l.omni_attenuation = 0.8
		l.light_specular = 0.6
		add_child(l)
		room_lights.append(l)
	var h := OmniLight3D.new()
	h.position = Vector3(0, 1.5, -1.3)
	h.light_color = style.accent.lerp(Color(0.25, 0.6, 1.0), 0.5)
	h.light_specular = 0.0
	h.light_energy = 1.6
	h.omni_range = 4.0
	add_child(h)
	for s: float in [-1.0, 1.0]:
		var a := OmniLight3D.new()
		a.position = Vector3(s * 7.0, 3.6, 1.0)
		a.light_color = Color(1.0, 0.10, 0.05)
		a.light_energy = 0.0
		a.omni_range = 11.0
		add_child(a)
		alert_lights.append(a)


func look(rel: Vector2) -> void:
	var k := 0.0022 * float(Settings.value("spiel/maus")) * tan(deg_to_rad(cam.fov * 0.5)) / tan(deg_to_rad(FOV * 0.5)) if cam.fov < FOV else 0.0022 * float(Settings.value("spiel/maus"))
	yaw -= rel.x * k
	pitch = clampf(pitch - rel.y * k, -1.35, 1.35)
	if seated:
		yaw = clampf(yaw, -2.1, 2.1)
		pitch = clampf(pitch, -0.7, 0.8)


## Vergrößert die Sicht wie ein Fernglas. Die Stelle unter der Maus bleibt, wo sie ist.
func wheel(dir: float, at: Vector2) -> void:
	var old := tan(deg_to_rad(_fov * 0.5))
	_fov = clampf(_fov * (1.22 if dir > 0.0 else 1.0 / 1.22), FOV_MIN, FOV)
	var now := tan(deg_to_rad(_fov * 0.5))
	var size := cam.get_viewport().get_visible_rect().size
	var p := (at - size * 0.5) / (size.y * 0.5)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		p = Vector2.ZERO
	_turn += Vector2(atan(p.x * now) - atan(p.x * old), atan(p.y * now) - atan(p.y * old))


## Gleitet zur gewünschten Vergrößerung, auch in der Pause.
func _step_zoom(dt: float) -> void:
	var k := minf(1.0, maxf(dt, 0.016) * 12.0)
	cam.fov = lerpf(cam.fov, _fov, k)
	yaw += _turn.x * k
	pitch += _turn.y * k
	_turn -= _turn * k
	if seated:
		yaw = clampf(yaw, -2.1, 2.1)
		pitch = clampf(pitch, -0.7, 0.8)


## Von außen gesehen steht statt des Innenraums der normale Aufbau auf dem Rumpf.
func outside(on: bool) -> void:
	visible = not on


## Setzt sich von jeder Stelle der Brücke aus in den Kommandosessel.
func sit() -> void:
	if not seated:
		_from = cam.position
		_glide = 1.0
		seated = true
		yaw = clampf(wrapf(yaw, -PI, PI), -2.1, 2.1)


## Steht auf, man landet neben dem Sessel.
func stand() -> void:
	if seated:
		_from = cam.position
		_glide = 1.0
		seated = false
		walker = Vector3(1.15, PODIUM, 4.3)


func near_chair() -> bool:
	return Vector2(walker.x, walker.z - 4.9).length() < 2.2


func walk(dt: float) -> void:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W): v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S): v.y += 1.0
	if Input.is_physical_key_pressed(KEY_A): v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D): v.x += 1.0
	if v == Vector2.ZERO:
		return
	var run := 5.5 if Input.is_key_pressed(KEY_SHIFT) else 3.0
	var d := (Basis(Vector3.UP, yaw) * Vector3(v.x, 0, v.y)).normalized() * run * dt
	for step_v: Vector3 in [Vector3(d.x, 0, 0), Vector3(0, 0, d.z)]:
		if _free(walker + step_v):
			walker += step_v


func _free(p: Vector3) -> bool:
	if absf(p.x) > 6.4 or p.z > 6.3 or p.z < -3.2:
		return false
	if Vector2(p.x, p.z + 1.3).length() < HOLO_R + 0.4:
		return false
	if battle and Vector2(p.x - PROJECTOR.x, p.z - PROJECTOR.z).length() < 0.6:
		return false
	if absf(p.x) > 4.6 and p.z < -1.1 or absf(p.x) > 2.0 and p.z < -2.6:
		return false
	if absf(p.x) < 0.8 and p.z > 4.2 and p.z < 5.8:
		return false
	# Aufs Podest geht es nur über die Stufen, an den Seiten ist ein Geländer.
	if absf(p.x) < 3.75 and p.z > 1.95:
		return absf(p.x) < (1.2 if p.z < 2.75 else 3.1)
	return true


## Höhe des Bodens: Podest, Stufen davor, sonst 0.
func _ground(p: Vector3) -> float:
	if absf(p.x) > 3.5:
		return 0.0
	return PODIUM * clampf((p.z - 1.3) / 0.9, 0.0, 1.0) if absf(p.x) < 1.3 or p.z > 2.2 else 0.0


func _place() -> void:
	_place_cam()
	if _glide > 0.0:
		cam.position = cam.position.lerp(_from, smoothstep(0.0, 1.0, _glide))


func _place_cam() -> void:
	if seated:
		var q := shake * shake * 0.10
		cam.position = SEAT + Vector3(randf_range(-q, q), randf_range(-q, q), 0)
		cam.rotation = Vector3(pitch, yaw, randf_range(-q, q) * 0.3)
		return
	walker.y = lerpf(walker.y, _ground(walker), 0.2)
	var s := shake * shake * 0.12
	cam.position = walker + Vector3(randf_range(-s, s), EYE + randf_range(-s, s), randf_range(-s, s))
	cam.rotation = Vector3(pitch, yaw, randf_range(-s, s) * 0.3)


func step(dt: float) -> void:
	shake = maxf(0.0, shake - dt * 1.3)
	_glide = maxf(0.0, _glide - dt * 1.8)
	_step_zoom(dt)
	_place()
	ship.visual.bridge_node.visible = not visible and _bridge_intact()
	if not visible:
		return
	var danger := ship.hull < ship.max_hull * 0.45 or ship.shield_down.has(true)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
	for a in alert_lights:
		a.light_energy = move_toward(a.light_energy, 1.9 * pulse if danger else 0.0, dt * 6.0)
	var alarm: Color = Color(1.0, 0.10, 0.05) * (0.7 + 0.9 * pulse) if danger else style.accent * 1.5
	accent.albedo_color = accent.albedo_color.lerp(alarm, minf(1.0, dt * 4.0))
	# Bei schweren Treffern flackert das Deckenlicht.
	var flick := dim * (1.0 - clampf(shake - 0.25, 0.0, 0.6) * randf()) * (0.6 if danger else 1.0)
	for l in room_lights:
		l.light_energy = LAMP * flick
	strips.albedo_color = style.lamp * 1.35 * (0.4 + 0.6 * flick)
	_step_crew()
	for s in screens:
		s.set_shader_parameter("alert", 1.0 if ship.hull < ship.max_hull * 0.35 else 0.0)
	if holo.is_empty() and ground.is_empty():
		return
	var inv := ship.global_transform.affine_inverse()
	for g in ground:
		var p: Vector3 = inv * (g[1] as Vector3) / 4200.0 * HOLO_R
		var k: float = g[2] / 4200.0 * HOLO_R
		g[0].visible = Vector2(p.x, p.z).length() < HOLO_R - k
		g[0].transform = Transform3D(Basis().scaled(Vector3(k, k * 0.6, k)), Vector3(p.x, 0.30, p.z))
	for s: Ship in holo:
		var m: MeshInstance3D = holo[s]
		var p := inv * s.position / 4200.0 * HOLO_R
		m.visible = s.alive() and s.visible and Vector2(p.x, p.z).length() < HOLO_R * 0.97
		if not m.visible:
			continue
		var k := (0.17 + s.length / 900.0 * 0.30) / s.length
		var hover := 0.30 + p.y * 1.5
		m.transform = Transform3D((inv.basis * s.basis.orthonormalized()).scaled(Vector3.ONE * k), Vector3(p.x, hover, p.z))
		var on := 0.35 if s == ship else 0.55
		if s == ship.target:
			on = 0.7 + 0.6 * pulse
		(m.material_override as ShaderMaterial).set_shader_parameter("strength", on)


func _bridge_intact() -> bool:
	for id: String in ship.parts:
		if ship.parts[id].kind == "bruecke":
			return ship.parts[id].hp > 0.0
	return true


## Die Besatzung sieht sich um und tippt. Bei Treffern werden alle durchgeschüttelt.
func _step_crew() -> void:
	var t := Time.get_ticks_msec() * 0.001
	for c in crew:
		var p: float = c.phase
		var glance := smoothstep(0.55, 0.85, sin(t * 0.23 + p)) * sin(p * 3.0)        # ab und zu ein Blick zur Seite
		c.head.rotation = Vector3(-0.10 + 0.04 * sin(t * 0.7 + p), glance * 0.8 + 0.08 * sin(t * 0.4 + p * 2.0), 0.03 * sin(t * 0.5 + p))
		c.arms.rotation = Vector3(0.012 * sin(t * 7.0 + p) * maxf(0.0, sin(t * 0.8 + p)), 0.03 * sin(t * 0.6 + p), 0)
		c.root.rotation = Vector3(0, 0, 0.05 * shake * sin(t * 21.0 + p))
