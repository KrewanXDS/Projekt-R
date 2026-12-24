class_name HoloMap
extends Node3D
## Die Galaxie als Hologramm auf dem Kartentisch der Brücke. 1 Einheit entspricht 1 Meter.

const RADIUS := Bridge.HOLO_R
const HOVER := 0.055

var galaxy: Galaxy
var scale_k := 0.003                 # Karteneinheiten -> Meter
var disc_mat: ShaderMaterial
var nodes: Array[Dictionary] = []    # je System: {planet, ring}
var ships := {}                      # Flotten-ID -> MeshInstance3D
var seen := {}
var trips := {}                      # Flotten-ID -> Array[[von, nach]], noch nicht gezeigte Flüge
var pace := 0.45                     # Sekunden je Sprung
var _trip_t := {}
var _content: Node3D
var _lane_mesh: MeshInstance3D
var _area: SubViewport               # zeichnet die Gebiete in eine Textur
var _area_mat: ShaderMaterial
var _fill: Array[PackedInt32Array] = []   # Dreiecke zwischen benachbarten Systemen
var name_spots := {}                 # Reich -> Ort seines Namens auf dem Tisch
var _drawn := ""                     # Besitz, für den die Textur gilt

const AREA_SIZE := 1024
const FILL_REACH := 1.7              # größter Umkreis eines gefüllten Dreiecks in GalaxyGen.SPACING


func _ready() -> void:
	var disc := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * RADIUS * 2.0
	disc.mesh = pm
	disc_mat = ShaderMaterial.new()
	disc_mat.shader = preload("res://shaders/holo_map.gdshader")
	disc_mat.set_shader_parameter("radius", RADIUS)
	disc.material_override = disc_mat
	_plain(disc)
	add_child(disc)
	_area = SubViewport.new()
	_area.size = Vector2i(AREA_SIZE, AREA_SIZE)
	_area.disable_3d = true
	_area.use_hdr_2d = true          # Abstände brauchen mehr als 8 Bit
	_area.transparent_bg = true
	_area.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var rect := ColorRect.new()
	rect.size = Vector2(AREA_SIZE, AREA_SIZE)
	_area_mat = ShaderMaterial.new()
	_area_mat.shader = preload("res://shaders/territory.gdshader")
	_area_mat.set_shader_parameter("radius", RADIUS)
	rect.material = _area_mat
	_area.add_child(rect)
	add_child(_area)
	disc_mat.set_shader_parameter("territory", _area.get_texture())


func _plain(m: GeometryInstance3D) -> void:
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers = 2


func show_galaxy(g: Galaxy) -> void:
	galaxy = g
	if _content:
		_content.queue_free()
	_content = Node3D.new()
	add_child(_content)
	nodes.clear()
	ships.clear()
	trips.clear()
	_trip_t.clear()
	var far := 1.0
	for s: Dictionary in g.systems:
		far = maxf(far, (s.pos as Vector2).length())
	scale_k = RADIUS * 0.90 / far
	for m: ShaderMaterial in [disc_mat, _area_mat]:
		m.set_shader_parameter("reach", GalaxyGen.SPACING * scale_k * 1.05)
	_find_fill()
	_drawn = ""
	_lane_mesh = MeshInstance3D.new()
	var lane_mat := StandardMaterial3D.new()
	lane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lane_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	lane_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	lane_mat.vertex_color_use_as_albedo = true
	_lane_mesh.material_override = lane_mat
	_plain(_lane_mesh)
	_content.add_child(_lane_mesh)
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 40
	sphere.rings = 20
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * 2.0
	for s: Dictionary in g.systems:
		var r := 0.0135 + 0.0022 * int(s.level) + (0.005 if s.planet == "gas" else 0.0)
		var sun := Vector3(0.4, 0.75, 0.5).normalized()
		var m: Node3D
		if GalaxyDB.is_planet(s.planet):
			m = MeshInstance3D.new()
			m.mesh = sphere
			m.scale = Vector3.ONE * r
		else:
			m = BodyLook.make(s.planet, s.seed, sun, 0.35)
			m.scale *= 0.024
		m.position = to_table(s.pos) + Vector3(0, 0.034, 0)
		m.rotation = Vector3(0.4, float(s.seed), 0.3)
		if m is MeshInstance3D:
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://shaders/planet.gdshader")
			PlanetLook.apply(mat, s.planet, s.seed)
			mat.set_shader_parameter("ambient", 0.35)
			mat.set_shader_parameter("sun_dir", sun)
			m.material_override = mat
			_plain(m)
		else:
			m.rotation = Vector3(0.35, float(s.seed), 0.15)
			for c: GeometryInstance3D in m.get_children():
				_plain(c)
		_content.add_child(m)
		var ring := MeshInstance3D.new()
		ring.mesh = quad
		ring.scale = Vector3.ONE * (0.060 if s.hub else 0.046)
		ring.position = to_table(s.pos) + Vector3(0, 0.004, 0)
		var rm := ShaderMaterial.new()
		rm.shader = preload("res://shaders/system_ring.gdshader")
		rm.set_shader_parameter("hub", 1.0 if s.hub else 0.0)
		rm.set_shader_parameter("special", 1.0 if s.special != "" else 0.0)
		ring.material_override = rm
		_plain(ring)
		_content.add_child(ring)
		nodes.append({"planet": m, "ring": rm})
	refresh([], -1)


## Nachbarschaft der Systeme. Dreiecke am Rand der Galaxie mit weit entfernten Ecken fallen weg.
func _find_fill() -> void:
	_fill.clear()
	var points := PackedVector2Array(galaxy.systems.map(func(s: Dictionary) -> Vector2: return s.pos))
	var tri := Geometry2D.triangulate_delaunay(points)
	for i in range(0, tri.size(), 3):
		var a := points[tri[i]]
		var b := points[tri[i + 1]]
		var c := points[tri[i + 2]]
		var area := absf((b - a).cross(c - a)) * 0.5
		if area > 0.0 and a.distance_to(b) * b.distance_to(c) * c.distance_to(a) / (4.0 * area) < GalaxyGen.SPACING * FILL_REACH:
			_fill.append(PackedInt32Array([tri[i], tri[i + 1], tri[i + 2]]))


## Routen in der Farbe des Reichs, dem beide Enden gehören.
func _draw_lanes() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: Dictionary in galaxy.systems:
		for n: int in s.lanes:
			if n < s.id:
				continue
			var o: Dictionary = galaxy.systems[n]
			var a := to_table(s.pos)
			var b := to_table(o.pos)
			var d := (b - a).normalized()
			# Routen an Knotenpunkten sind breiter, dort reist man schneller.
			var fast: bool = s.hub or o.hub
			var w := d.cross(Vector3.UP) * (0.0030 if fast else 0.0014)
			var c := Color(0.42, 0.56, 0.72, 0.30)
			if s.owner != "" and s.owner == o.owner:
				c = Color(GalaxyDB.empire_color(s.owner).lerp(Color.WHITE, 0.25), 0.55)
			st.set_color(c.srgb_to_linear())
			a += d * 0.032 + Vector3(0, 0.003, 0)
			b += -d * 0.032 + Vector3(0, 0.003, 0)
			for p: Vector3 in [a - w, a + w, b + w, a - w, b + w, b - w]:
				st.add_vertex(p)
	_lane_mesh.mesh = st.commit()


## Möglichst mittig im Reich, aber mit Abstand zu den Systemen und ihren Namen.
func _name_spot(id: String) -> Vector3:
	var middle := Vector2.ZERO
	var own := galaxy.systems_of(id)
	for s: Dictionary in own:
		middle += s.pos / own.size()
	var best := middle
	var top := -INF
	for t in _fill:
		if galaxy.systems[t[0]].owner != id or galaxy.systems[t[1]].owner != id or galaxy.systems[t[2]].owner != id:
			continue
		var p: Vector2 = (galaxy.systems[t[0]].pos + galaxy.systems[t[1]].pos + galaxy.systems[t[2]].pos) / 3.0
		var free := INF
		for s: Dictionary in galaxy.systems:
			for below in [0.0, 22.0]:          # auch der Schriftzug unter dem System zählt
				free = minf(free, ((s.pos as Vector2 + Vector2(0, below) - p) * Vector2(0.45, 1.0)).length())
		if free - p.distance_to(middle) * 0.15 > top:
			top = free - p.distance_to(middle) * 0.15
			best = p
	return to_table(best)


## Rechnet die Gebiete neu, wenn sich Besitz oder Belagerungen geändert haben.
func _draw_area() -> void:
	var order := galaxy.empires.keys() + galaxy.powers.keys()
	var key := ""
	for s: Dictionary in galaxy.systems:
		key += "%d%s," % [order.find(s.owner), "" if s.occ.is_empty() else "!"]
	if key == _drawn:
		return
	_drawn = key
	_draw_lanes()
	var data := PackedVector4Array()
	data.resize(48)
	var bands := PackedVector4Array()
	var band_owner := PackedFloat32Array()
	for s: Dictionary in galaxy.systems:
		var p := to_table(s.pos)
		data[s.id] = Vector4(p.x, p.z, order.find(s.owner), 0.0 if s.occ.is_empty() else 1.0)
		for n: int in s.lanes:
			if n > s.id and s.owner != "" and galaxy.systems[n].owner == s.owner:
				var q := to_table(galaxy.systems[n].pos)
				bands.append(Vector4(p.x, p.z, q.x, q.z))
				band_owner.append(order.find(s.owner))
	var tri_ab := PackedVector4Array()
	var tri_c := PackedVector4Array()
	for t in _fill:
		var owner: String = galaxy.systems[t[0]].owner
		if owner != "" and galaxy.systems[t[1]].owner == owner and galaxy.systems[t[2]].owner == owner:
			tri_ab.append(Vector4(data[t[0]].x, data[t[0]].y, data[t[1]].x, data[t[1]].y))
			tri_c.append(Vector4(data[t[2]].x, data[t[2]].y, order.find(owner), 0.0))
	_area_mat.set_shader_parameter("count", galaxy.systems.size())
	_area_mat.set_shader_parameter("band_count", bands.size())
	_area_mat.set_shader_parameter("tri_count", tri_ab.size())
	bands.resize(144)
	band_owner.resize(144)
	tri_ab.resize(96)
	tri_c.resize(96)
	_area_mat.set_shader_parameter("systems", data)
	_area_mat.set_shader_parameter("bands", bands)
	_area_mat.set_shader_parameter("band_owner", band_owner)
	_area_mat.set_shader_parameter("tri_ab", tri_ab)
	_area_mat.set_shader_parameter("tri_c", tri_c)
	_area.render_target_update_mode = SubViewport.UPDATE_ONCE
	name_spots.clear()
	for id: String in order:
		if galaxy.systems_of(id).size() >= 3:
			name_spots[id] = _name_spot(id)


## Shader rechnen linear, ohne Umrechnung wirken die Farben blass.
func _tint(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)


func to_table(p: Vector2) -> Vector3:
	return Vector3(p.x, 0, p.y) * scale_k


## Besitz, Eroberungen, Auswahl und Aufklärung neu einfärben.
func refresh(selected_fleets: Array, selected_system: int) -> void:
	seen = galaxy.seen_systems(galaxy.player)
	var order := galaxy.empires.keys() + galaxy.powers.keys()
	var colors := PackedVector3Array()
	colors.resize(8)
	for i in order.size():
		var c := GalaxyDB.empire_color(order[i])
		colors[i] = _tint(c)
	for s: Dictionary in galaxy.systems:
		var rm: ShaderMaterial = nodes[s.id].ring
		var c := GalaxyDB.empire_color(s.owner)
		rm.set_shader_parameter("tint", _tint(c))
		rm.set_shader_parameter("capital", 1.0 if s.capital else 0.0)
		rm.set_shader_parameter("selected", 1.0 if s.id == selected_system else 0.0)
		rm.set_shader_parameter("occ", s.occ.get("progress", 0.0))
		if not s.occ.is_empty():
			var o := GalaxyDB.empire_color(s.occ.by)
			rm.set_shader_parameter("occ_tint", _tint(o))
	disc_mat.set_shader_parameter("colors", colors)
	disc_mat.set_shader_parameter("front", 1.0 if order.size() > 1 and galaxy.at_war(order[0], order[1]) else 0.0)
	_draw_area()
	for id: int in ships:
		(ships[id].material_override as ShaderMaterial).set_shader_parameter("strength", 1.7 if id in selected_fleets else 0.9)


func is_seen(f: Dictionary) -> bool:
	return f.owner == galaxy.player or seen.has(f.at) or trips.has(f.get("id", -1)) or galaxy.over


## Zeigt einen Flug, mehrere hintereinander werden eingereiht.
func fly(id: int, from: int, to: int) -> void:
	if not trips.has(id):
		trips[id] = []
		_trip_t[id] = 0.0
	trips[id].append([from, to])


func busy() -> bool:
	return not trips.is_empty()


func _step_trips(dt: float) -> void:
	for id: int in trips.keys():
		_trip_t[id] += dt / pace
		if _trip_t[id] >= 1.0:
			_trip_t[id] = 0.0
			trips[id].pop_front()
		if trips[id].is_empty() or galaxy.fleet(id).is_empty():
			trips.erase(id)
			_trip_t.erase(id)


## Bewegt die Schiffsmodelle an ihren Ort.
func step(dt: float) -> void:
	for n in nodes:
		(n.planet as Node3D).rotate_object_local(Vector3.UP, dt * 0.12)
	_step_trips(dt)
	var used := {}
	var slots := {}
	for f: Dictionary in galaxy.fleets:
		if not is_seen(f):
			continue
		used[f.id] = true
		var m: MeshInstance3D = ships.get(f.id)
		var cls := _lead_class(f)
		if m == null or m.get_meta("cls") != cls:
			if m:
				m.queue_free()
			m = _ship_model(f, cls)
		var p := to_table(galaxy.systems[f.at].pos) + Vector3(0, HOVER, 0)
		var yaw := PI * 0.75
		if not trips.has(f.id):
			var slot: int = slots.get(f.at, 0)
			slots[f.at] = slot + 1
			var a := -0.6 + slot * 1.15
			p += Vector3(cos(a), 0, sin(a)) * 0.05
		else:
			var leg: Array = trips[f.id][0]
			var a := to_table(galaxy.systems[leg[0]].pos)
			var b := to_table(galaxy.systems[leg[1]].pos)
			p = a.lerp(b, smoothstep(0.0, 1.0, _trip_t[f.id])) + Vector3(0, HOVER, 0)
			yaw = atan2(a.x - b.x, a.z - b.z)
		m.position = p
		m.rotation.y = yaw
	for id: int in ships.keys():
		if not used.has(id):
			ships[id].queue_free()
			ships.erase(id)


func _lead_class(f: Dictionary) -> String:
	var best := ""
	for s: Dictionary in f.ships:
		if best == "" or ShipDB.CLASSES[s["class"]].length > ShipDB.CLASSES[best].length:
			best = s["class"]
	return best


func _ship_model(f: Dictionary, cls: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = ShipBuilder.get_model(cls, f.owner).mesh
	var length: float = ShipDB.CLASSES[cls].length
	m.scale = Vector3.ONE * (0.034 + length / 900.0 * 0.03) / length
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/holo.gdshader")
	var c := GalaxyDB.empire_color(f.owner)
	mat.set_shader_parameter("tint", _tint(c))
	mat.set_shader_parameter("strength", 0.9)
	m.material_override = mat
	m.set_meta("cls", cls)
	_plain(m)
	_content.add_child(m)
	ships[f.id] = m
	return m


func fleet_point(id: int) -> Vector3:
	return ships[id].global_position if ships.has(id) else Vector3.INF


func system_point(id: int) -> Vector3:
	return global_transform * (to_table(galaxy.systems[id].pos) + Vector3(0, 0.03, 0))
