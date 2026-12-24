class_name Projectiles
extends Node3D
## Alle Geschosse der Schlacht, gezeichnet mit einem einzigen MultiMesh.

const MAX := 900

class Bolt:
	var pos: Vector3
	var vel: Vector3
	var life: float
	var dmg: float
	var speed: float
	var kind: String
	var target: Ship
	var by: Ship
	var sub: String
	var aim: Vector3       # Zielpunkt im Koordinatensystem des Ziels
	var hits: bool
	var color: Color
	var size: float
	var wall := false      # endet an einem Hindernis

var battle: Battle
var bolts: Array[Bolt] = []
var mm: MultiMesh


func _ready() -> void:
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0 * 4.0
	mesh.radial_segments = 10
	mesh.rings = 3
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


func launch(by: Ship, from: Vector3, t: Ship, sub: String, kind: String) -> void:
	if bolts.size() >= MAX - 100:
		return
	var w: Dictionary = ShipDB.WEAPONS[kind]
	var b := Bolt.new()
	b.pos = from
	b.speed = w.speed
	b.kind = kind
	b.dmg = float(w.dmg) * randf_range(0.85, 1.15) * by.damage_mod * (2.2 if by.effects.has("ueberladung") else 1.0)
	b.target = t
	b.by = by
	b.sub = sub
	b.hits = randf() < float(w.acc) + (0.12 if t.length > 320.0 else 0.0) - (0.35 if by.leaderless > 0.0 else 0.0)
	if kind in ["laser", "kanone"]:
		b.dmg *= float(by.spec.fit.dmg)
		b.hits = b.hits or randf() < float(by.spec.fit.acc)
	b.size = w.size
	b.color = ShipDB.FACTIONS[by.faction].bolt
	var h := t.half_size
	b.aim = Vector3(randf_range(-0.5, 0.5) * h.x, randf_range(-0.4, 0.4) * h.y, randf_range(-0.65, 0.65) * h.z)
	if sub != "":
		b.aim = t.sub_pos(sub) + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * h.x * 0.25
	if not b.hits:
		var s := 1.0 if randf() > 0.5 else -1.0
		b.aim += Vector3(randf_range(-0.6, 0.6) * h.x, s * t.radii.y * randf_range(1.3, 2.4), randf_range(-0.4, 0.4) * h.z)
	var goal := t.global_transform * b.aim
	var time := from.distance_to(goal) / b.speed
	goal += t.forward() * t.speed * time
	b.vel = (goal - from).normalized() * b.speed
	b.life = time * 1.5 + 0.6
	# In Trümmerfeldern geht viel daneben, Hindernisse fangen den Schuss ab.
	if b.hits and t.in_field and kind not in ["jaeger", "bombe"] and randf() < 0.35:
		b.hits = false
		b.aim.y += t.radii.y * 2.0
	if kind == "bombe":
		b.life = 5.0
		b.color = Color(1.0, 0.8, 0.45)
	if kind == "torpedo":
		b.vel = (by.forward() * 0.6 + b.vel.normalized()).normalized() * b.speed
		b.life = 16.0
		b.color = Color(1.0, 0.8, 0.45)
	var wall := battle.terrain.block_dist(from, goal) if kind not in ["torpedo", "bombe"] else INF
	if wall < INF:
		b.hits = false
		b.life = wall / b.speed
		b.wall = true
	bolts.append(b)
	battle.fx.muzzle(from, b.color, b.size)
	battle.sound.shot(kind, from, by.is_flagship)


func torpedoes_near(at: Vector3, reach: float, side: int) -> int:
	var n := 0
	for b in bolts:
		if b.kind == "torpedo" and b.by.side != side and b.pos.distance_to(at) < reach:
			n += 1
	return n


## Sperrfeuer: Zerstört anfliegende Torpedos und Bomben, gibt ihre Orte zurück.
func shoot_down(at: Vector3, reach: float, side: int, most: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for b in bolts:
		if out.size() < most and b.kind in ["torpedo", "bombe"] and b.life > 0.0 and b.by.side != side and b.pos.distance_to(at) < reach:
			b.life = 0.0
			b.hits = false
			out.append(b.pos)
	return out


## Nur Leuchtspur ohne Wirkung, für Flugabwehr und Luftkampf.
func tracer(from: Vector3, to: Vector3, faction: String, size: float) -> void:
	if bolts.size() >= MAX:
		return
	var b := Bolt.new()
	b.pos = from
	b.speed = 1400.0
	b.kind = "spur"
	b.hits = false
	b.size = size
	b.color = ShipDB.FACTIONS[faction].bolt
	b.vel = (to - from).normalized() * b.speed
	b.life = from.distance_to(to) / b.speed + 0.03
	bolts.append(b)
	battle.sound.shot("jaeger", from, false)


func step(dt: float) -> void:
	var i := 0
	while i < bolts.size():
		var b := bolts[i]
		b.life -= dt
		var t := b.target
		if b.kind in ["torpedo", "bombe"] and t.alive():
			var want := (t.global_transform * b.aim - b.pos).normalized()
			b.vel = b.vel.normalized().slerp(want, minf(1.0, dt * 1.6)) * b.speed
		var next := b.pos + b.vel * dt
		var hit := false
		if b.hits and t.alive():
			hit = _hit_test(b, t, next)
		b.pos = next
		if hit:
			t.take_hit(b.dmg, b.pos, b.sub, b.kind, b.by)
			battle.fx.impact(b.pos, b.color, b.size)
			if b.kind == "lanze":
				battle.fx.explosion(b.pos, 95.0)
			elif b.kind == "torpedo":
				battle.fx.explosion(b.pos, 38.0)
			elif b.kind == "bombe":
				battle.fx.explosion(b.pos, 24.0)
		if b.wall and b.life <= 0.0:
			battle.fx.hull_hit(b.pos, b.dmg)
		if hit or b.life <= 0.0:
			bolts[i] = bolts[bolts.size() - 1]
			bolts.pop_back()
		else:
			i += 1


## Prüft die Strecke dieses Schritts gegen das Schild- oder Rumpfellipsoid.
func _hit_test(b: Bolt, t: Ship, next: Vector3) -> bool:
	var f := t.facing_of(b.pos)
	var r := t.radii
	if t.shield_down[f]:
		r = t.half_size * 0.85
	var inv := t.global_transform.affine_inverse()
	var a := (inv * b.pos) / r
	var d := (inv * next) / r - a
	var qa := d.dot(d)
	var qb := 2.0 * a.dot(d)
	var qc := a.dot(a) - 1.0
	if qc <= 0.0:
		return true
	var disc := qb * qb - 4.0 * qa * qc
	if disc < 0.0 or qa <= 0.0:
		return false
	var s := (-qb - sqrt(disc)) / (2.0 * qa)
	if s < 0.0 or s > 1.0:
		return false
	return true


func render() -> void:
	var n := bolts.size()
	mm.visible_instance_count = n
	for i in n:
		var b := bolts[i]
		var dir := b.vel.normalized()
		var x := dir.cross(Vector3.UP)
		if x.length() < 0.01:
			x = Vector3.RIGHT
		x = x.normalized()
		var z := x.cross(dir)
		var th := b.size * 1.5
		var ln := b.size * 8.5
		if b.kind in ["torpedo", "bombe"]:
			th = 3.6 if b.kind == "torpedo" else 2.2
			ln = 3.0
		mm.set_instance_transform(i, Transform3D(x * th, dir * ln, z * th, b.pos))
		mm.set_instance_color(i, b.color)
