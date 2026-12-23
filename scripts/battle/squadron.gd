class_name Squadron
extends RefCounted
## Eine Jäger- oder Bomberstaffel. Startet vom Hangar, greift an und kehrt von selbst zurück.

class Craft:
	var pos: Vector3
	var vel: Vector3
	var hp: float
	var cd: float
	var breaking := 0.0        # Restzeit des Abdrehens nach einem Anflug
	var away: Vector3
	var delay := 0.0           # Startet erst nach dieser Zeit

const DOGFIGHT_RANGE := 950.0
const HOME_RANGE := 190.0

var battle: Battle
var home: Ship
var kind := "jaeger"
var spec: Dictionary
var side := 0
var crafts: Array[Craft] = []
var target: Ship
var returning := false
var center := Vector3.ZERO
var foe: Squadron
var _think := 0.0


func _init(b: Battle, ship: Ship, k: String, count: int, t: Ship) -> void:
	battle = b
	home = ship
	kind = k
	spec = ShipDB.SQUADRONS[k]
	side = ship.side
	target = t
	center = ship.position
	for i in count:
		var c := Craft.new()
		c.hp = spec.hp
		c.cd = randf() * float(spec.reload)
		c.delay = i * 0.22
		crafts.append(c)


func step(dt: float) -> void:
	_think -= dt
	if _think <= 0.0:
		_think = 0.5
		_decide()
	var sum := Vector3.ZERO
	for i in range(crafts.size() - 1, -1, -1):
		var c := crafts[i]
		if c.hp <= 0.0:
			battle.fx.explosion(c.pos, 13.0, false)
			crafts.remove_at(i)
			continue
		if c.delay > 0.0:
			c.delay -= dt
			var out := 1.0 if i % 2 == 0 else -1.0
			c.pos = home.global_transform * Vector3(out * home.half_size.x * 0.8, 0, 0)
			c.vel = (home.global_basis.orthonormalized().x * out + home.forward()).normalized() * float(spec.speed) * 0.6
		elif returning and home.alive() and c.pos.distance_to(home.position) < HOME_RANGE:
			home.dock(kind)
			crafts.remove_at(i)
			continue
		else:
			_fly(c, i, dt)
		sum += c.pos
	if not crafts.is_empty():
		center = sum / crafts.size()


func _decide() -> void:
	foe = null
	if kind == "jaeger":
		var best := DOGFIGHT_RANGE
		for s in battle.squadrons:
			if s.side != side and not s.crafts.is_empty():
				var d := s.center.distance_to(center)
				if d < best:
					best = d
					foe = s
	if target == null or not target.alive():
		target = battle.nearest_enemy_at(center, side)
	returning = target == null or crafts.size() <= int(float(spec.count) * 0.3)
	if returning and not home.alive():
		returning = false


func _fly(c: Craft, i: int, dt: float) -> void:
	c.cd -= dt
	var goal := center + c.vel
	var prey: Craft = null
	if returning:
		goal = home.position
	elif foe and not foe.crafts.is_empty():
		prey = foe.crafts[i % foe.crafts.size()]
		goal = prey.pos
	elif target:
		var spot := target.sub_pos(ShipDB.SUBS[i % 4])
		goal = target.global_transform * spot
	if c.breaking > 0.0:
		c.breaking -= dt
		goal = c.pos + c.away * 500.0
	var want := (goal - c.pos).normalized()
	# Abstand zu den Nachbarn, damit die Staffel nicht zu einem Punkt wird.
	var next := crafts[(i + 1) % crafts.size()]
	var gap := c.pos - next.pos
	if next != c and gap.length() < 45.0:
		want = (want + gap.normalized() * 0.6 + Vector3(0, 0.05 * (i % 3 - 1), 0)).normalized()
	var dir := c.vel.normalized()
	if want.dot(dir) < -0.98:
		want = (want + dir.cross(Vector3.UP) * 0.4).normalized()
	dir = dir.slerp(want, minf(1.0, dt * float(spec.turn))).normalized()
	c.vel = dir * move_toward(c.vel.length(), spec.speed, dt * 120.0)
	c.pos += c.vel * dt
	if returning or c.breaking > 0.0:
		return
	if prey:
		_shoot_craft(c, prey, dir)
	elif target:
		_shoot_ship(c, i, goal, dir)


func _shoot_craft(c: Craft, prey: Craft, dir: Vector3) -> void:
	var to := prey.pos - c.pos
	var d := to.length()
	if d < 60.0:
		_break_off(c, dir)
	elif c.cd <= 0.0 and d < 420.0 and to.dot(dir) > 0.9 * d:
		c.cd = 0.45
		battle.projectiles.tracer(c.pos, prey.pos, home.faction, 0.5)
		if randf() < 0.42:
			prey.hp -= 13.0


func _shoot_ship(c: Craft, i: int, goal: Vector3, dir: Vector3) -> void:
	var to := goal - c.pos
	var d := to.length()
	var near := 150.0 + target.half_size.x + (180.0 if kind == "bomber" else 0.0)
	if d < near:
		_break_off(c, dir)
	elif c.cd <= 0.0 and d < float(spec.range) and to.dot(dir) > 0.93 * d:
		c.cd = float(spec.reload) * randf_range(0.85, 1.2)
		var sub := target.weak_sub if target.weak_known else ShipDB.SUBS[i % 4]
		battle.projectiles.launch(home, c.pos, target, sub, spec.weapon)
		if kind == "bomber":
			_break_off(c, dir)


func _break_off(c: Craft, dir: Vector3) -> void:
	c.breaking = randf_range(1.6, 2.8) * (1.5 if kind == "bomber" else 1.0)
	var side_dir := dir.cross(Vector3.UP).normalized() * (1.0 if randf() > 0.5 else -1.0)
	c.away = (dir * 0.35 + side_dir + Vector3(0, randf_range(-0.2, 0.7), 0)).normalized()
