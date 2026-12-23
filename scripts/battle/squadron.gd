class_name Squadron
extends RefCounted
## Eine Jäger- oder Bomberstaffel. Nach dem Start ist sie eine eigene Einheit mit eigenen Befehlen.
## Zurück in den Hangar geht es nur auf Befehl, dort wird sie eine Weile repariert.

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
const NAMES: Array[String] = ["Rot", "Blau", "Gold", "Grün", "Silber", "Violett", "Schwarz", "Weiß"]
const COLORS: Array[Color] = [Color(1.0, 0.5, 0.45), Color(0.45, 0.7, 1.0), Color(1.0, 0.82, 0.4), Color(0.5, 1.0, 0.6),
	Color(0.82, 0.88, 0.95), Color(0.8, 0.6, 1.0), Color(0.6, 0.66, 0.75), Color(0.95, 0.97, 1.0)]
const MODE_LABEL := {"angriff": "Greift an", "jagd": "Jagt Staffeln", "schutz": "Gibt Geleit", "punkt": "Patrouille"}

var battle: Battle
var home: Ship
var kind := "jaeger"
var spec: Dictionary
var side := 0
var crafts: Array[Craft] = []
var target: Ship
var mode := "angriff"                 # angriff, jagd, schutz, punkt
var guard: Ship
var point := Vector3.ZERO
var call_sign := ""
var color := Color.WHITE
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
	guard = ship
	if t == null:
		mode = "schutz"
	center = ship.position
	var n := b.wing_names[side] as int
	b.wing_names[side] = n + 1
	call_sign = "Staffel %s" % NAMES[n % NAMES.size()]
	color = COLORS[n % COLORS.size()]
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
			home.dock(kind, 1.0 - c.hp / float(spec.hp), crafts.size() == 1)
			crafts.remove_at(i)
			continue
		else:
			_fly(c, i, dt)
		sum += c.pos
	if not crafts.is_empty():
		center = sum / crafts.size()


func order(m: String, t: Ship = null, p := Vector3.ZERO) -> void:
	mode = m
	returning = false
	point = p
	if m == "schutz":
		guard = t if t else home
	else:
		target = t


## Ruft die Staffel in den Hangar. Ist das Mutterschiff verloren, nimmt sie ein anderes auf.
func recall() -> bool:
	if not home.alive() or home.working("hangar") <= 0.0:
		for s in battle.enemies_of(1 - side):
			if s.hangar.has(kind) and s.working("hangar") > 0.0 and battle.squadron_of(s, kind) == null:
				home = s
				home.hangar[kind].count = 0
				break
	if not home.alive() or home.working("hangar") <= 0.0:
		return false
	returning = true
	return true


func _decide() -> void:
	foe = null
	if returning:
		if not home.alive() or home.working("hangar") <= 0.0:
			returning = recall()
		return
	var reach := INF if mode == "jagd" else (DOGFIGHT_RANGE * 1.4 if mode == "schutz" else DOGFIGHT_RANGE)
	if kind == "jaeger":
		for s in battle.squadrons:
			if s.side != side and not s.crafts.is_empty():
				var d := s.center.distance_to(center)
				if d < reach:
					reach = d
					foe = s
	match mode:
		"schutz":
			if guard == null or not guard.alive():
				guard = home if home.alive() else battle.leader(side)
			target = null
			if guard:
				var e := battle.nearest_enemy_at(guard.position, side)
				if e and e.position.distance_to(guard.position) < 1500.0:
					target = e
		"punkt":
			target = null
			var e := battle.nearest_enemy_at(point, side)
			if e and e.position.distance_to(point) < 1100.0:
				target = e
		"jagd":
			target = null
		_:
			if target == null or not target.alive():
				target = battle.nearest_enemy_at(center, side)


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
		var spot := target.sub_pos(_aim(i))
		goal = target.global_transform * spot
	else:
		# Ohne Ziel kreist die Staffel um ihren Schützling oder Punkt.
		var hub := point if mode == "punkt" else (guard.position if guard else center)
		var a := battle.time * 0.55 + i * 0.5
		goal = hub + Vector3(cos(a) * 420.0, 60.0 + 25.0 * (i % 3), sin(a) * 420.0)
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
	c.pos = battle.terrain.clear_of(c.pos + c.vel * dt, 14.0) if absf(c.pos.y) < 330.0 else c.pos + c.vel * dt
	if returning or c.breaking > 0.0:
		return
	if prey:
		_shoot_craft(c, prey, dir)
	elif target:
		_shoot_ship(c, i, goal, dir)


## Jeder fliegt ein anderes Teil an, Bomber zuerst Schildgeneratoren und Triebwerke.
func _aim(i: int) -> String:
	if target.parts.is_empty():
		return ""
	if target.weak_known and target.part_up(target.weak_sub):
		return target.weak_sub
	var up := target.parts.keys().filter(func(id: String) -> bool:
		return target.part_up(id) and (kind != "bomber" or target.parts[id].kind in ["schild", "triebwerk", "hangar"]))
	return "" if up.is_empty() else up[(i * 7) % up.size()]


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
		var sub := _aim(i)
		battle.projectiles.launch(home, c.pos, target, sub, spec.weapon)
		if kind == "bomber":
			_break_off(c, dir)


func _break_off(c: Craft, dir: Vector3) -> void:
	c.breaking = randf_range(1.6, 2.8) * (1.5 if kind == "bomber" else 1.0)
	var side_dir := dir.cross(Vector3.UP).normalized() * (1.0 if randf() > 0.5 else -1.0)
	c.away = (dir * 0.35 + side_dir + Vector3(0, randf_range(-0.2, 0.7), 0)).normalized()
