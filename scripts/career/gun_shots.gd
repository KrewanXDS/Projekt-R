class_name GunShots
extends Node3D
## Schüsse aus der Hand des Spielers. Sie treffen, was wirklich im Weg ist: das sichtbare Rumpfnetz,
## einzelne Teile, Schilde, Jäger, Minen und Felsen.

const MAX := 300

class Shot:
	var pos: Vector3
	var vel: Vector3
	var life: float
	var dmg: float
	var size: float
	var splash := 0.0
	var pierce := false          # geht durch Schilde
	var goal: Ship               # Lenkwaffe
	var part := ""
	var color: Color

signal struck(kind: String)              # schild, rumpf, teil, jaeger, mine: für die Trefferanzeige

static var _meshes := {}

var battle: CareerBattle
var list: Array[Shot] = []
var mm: MultiMesh


func _ready() -> void:
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.5
	mesh.height = 4.0
	mesh.radial_segments = 12
	mesh.rings = 4
	mm.mesh = mesh
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3.ONE * -40000, Vector3.ONE * 80000)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/bolt.gdshader")
	mi.material_override = mat
	add_child(mi)


func fire(from: Vector3, vel: Vector3, dmg: float, size: float, splash := 0.0, pierce := false) -> Shot:
	var s := Shot.new()
	s.pos = from
	s.vel = vel
	s.life = 4200.0 / vel.length()
	s.dmg = dmg * randf_range(0.92, 1.08)
	s.size = size
	s.splash = splash
	s.pierce = pierce
	s.color = ShipDB.FACTIONS[battle.factions[0]].bolt
	if list.size() < MAX:
		list.append(s)
	return s


func rocket(from: Vector3, dir: Vector3, dmg: float, goal: Ship, part: String) -> void:
	var s := fire(from, dir * 420.0, dmg, 2.0, 30.0)
	s.goal = goal
	s.part = part
	s.life = 11.0
	s.color = Color(1.0, 0.8, 0.45)
	battle.sound.shot("torpedo", from, true)


func step(dt: float) -> void:
	var i := 0
	while i < list.size():
		var s := list[i]
		s.life -= dt
		if s.goal and s.goal.alive():
			var at := s.goal.global_transform * s.goal.sub_pos(s.part)
			var speed := minf(760.0, s.vel.length() + 260.0 * dt)
			s.vel = s.vel.normalized().slerp((at - s.pos).normalized(), minf(1.0, dt * 2.6)) * speed
		var next := s.pos + s.vel * dt
		if _test(s, next) or s.life <= 0.0:
			list[i] = list[list.size() - 1]
			list.pop_back()
		else:
			s.pos = next
			i += 1
	_render()


func _render() -> void:
	mm.visible_instance_count = list.size()
	for i in list.size():
		var s := list[i]
		var d := s.vel.normalized()
		var x := d.cross(Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT).normalized()
		var th := s.size * 1.5
		mm.set_instance_transform(i, Transform3D(x * th, d * (s.size * 11.0 if s.goal == null else 4.0), x.cross(d) * th, s.pos))
		mm.set_instance_color(i, s.color)


## Prüft einen Schritt. true, wenn der Schuss dabei endet.
func _test(s: Shot, next: Vector3) -> bool:
	var a := s.pos
	var mine := battle.mines.hit(a, next)
	if mine >= 0:
		battle.mines.blow(mine)
		battle.merit("Mine geräumt", 4)
		struck.emit("mine")
		return true
	var reach := 9.0 + s.size * 2.0 + s.splash * 0.4
	for q in battle.squadrons:
		if q.side == 0 or q.center.distance_to(a) > 1500.0:
			continue
		for c in q.crafts:
			if c.delay <= 0.0 and Geometry3D.get_closest_point_to_segment(c.pos, a, next).distance_to(c.pos) < reach:
				var alive := c.hp > 0.0
				c.hp -= s.dmg
				battle.fx.impact(c.pos, s.color, s.size)
				struck.emit("jaeger")
				if alive and c.hp <= 0.0:
					battle.own_craft_kill(q.kind)
				return true
	var best := {}
	var target: Ship = null
	var near := INF
	for e in battle.ships:
		if e.side == 0 or not e.alive() or e.state == Ship.St.JUMP_IN:
			continue
		var close := Geometry3D.get_closest_point_to_segment(e.position, a, next)
		if close.distance_to(e.position) > e.length * 0.75:
			continue
		var h := trace(e, a, next, s.pierce)
		if not h.is_empty() and a.distance_to(h.pos) < near:
			near = a.distance_to(h.pos)
			best = h
			target = e
	var wall := battle.terrain.block_dist(a, next)
	if wall < near and wall < INF:
		battle.fx.hull_hit(a + (next - a).normalized() * wall, s.dmg)
		return true
	if target == null:
		return false
	_strike(s, target, best)
	return true


## Trifft die Strecke dieses Schiff? {pos, sub, shield} oder leer. Unter dem Schild zählt nur der Rumpf.
static func trace(e: Ship, a: Vector3, b: Vector3, pierce := false) -> Dictionary:
	var inv := e.global_transform.affine_inverse()
	var la := inv * a
	var lb := inv * b
	var inside := (la / e.radii).length() <= 1.0
	var f := e.facing_of(a)
	if not inside and not pierce and e.shields[f] > 0.0 and not e.shield_down[f]:
		var hit := Geometry3D.segment_intersects_sphere(la / e.radii, lb / e.radii, Vector3.ZERO, 1.0)
		return {} if hit.is_empty() else {"pos": e.global_transform * (hit[0] * e.radii), "sub": "", "shield": true}
	var out := {}
	var near := INF
	for id: String in e.parts:
		var p: Dictionary = e.parts[id]
		if p.hp <= 0.0:
			continue
		var hit := Geometry3D.segment_intersects_sphere(la, lb, p.pos, part_size(e, p.kind))
		if not hit.is_empty() and la.distance_to(hit[0]) < near:
			near = la.distance_to(hit[0])
			out = {"pos": e.global_transform * hit[0], "sub": id, "shield": false}
	var skin := mesh_of(e).intersect_segment(la, lb)
	if not skin.is_empty() and la.distance_to(skin.position) < near:
		var sub := ""
		var gap := INF
		for id: String in e.parts:           # knapp daneben beschädigt das Teil trotzdem
			var d: float = (e.parts[id].pos as Vector3).distance_to(skin.position)
			if e.parts[id].hp > 0.0 and d < part_size(e, e.parts[id].kind) * 1.9 and d < gap:
				gap = d
				sub = id
		out = {"pos": e.global_transform * (skin.position as Vector3), "sub": sub, "shield": false}
	return out


static func part_size(e: Ship, kind: String) -> float:
	return maxf(5.0, e.length * ({"triebwerk": 0.028, "bruecke": 0.028, "schild": 0.024, "hangar": 0.045, "torpedo": 0.03, "reaktor": 0.03}.get(kind, 0.014) as float))


## Rumpfnetz für genaue Treffer, je Klasse einmal gebaut.
static func mesh_of(e: Ship) -> TriangleMesh:
	var key := e.cls + e.faction
	if not _meshes.has(key):
		_meshes[key] = (ShipBuilder.get_model(e.cls, e.faction).mesh as Mesh).generate_triangle_mesh()
	return _meshes[key]


func _strike(s: Shot, e: Ship, h: Dictionary) -> void:
	var sub: String = h.sub
	var was_up := e.part_up(sub)
	var f := e.facing_of(h.pos)
	var down := e.shield_down[f]
	if not h.shield:
		e.shield_down[f] = true               # unter dem Schild oder panzerbrechend
	# Ohne Schützen, damit der Aufprallwinkel des Mutterschiffs nicht mitzählt.
	e.take_hit(s.dmg, h.pos, sub, "kanone", null)
	if not h.shield and not down:
		e.shield_down[f] = false
	battle.flagship.damage_dealt += s.dmg
	battle.fx.impact(h.pos, s.color, s.size)
	if s.splash > 0.0:
		battle.fx.explosion(h.pos, s.splash, false)
	var killed := e.state == Ship.St.DEAD
	var broken := was_up and not e.part_up(sub)
	battle.own_hit(e, sub if broken else "", killed)
	struck.emit("teil" if broken else ("schild" if h.shield else "rumpf"))
