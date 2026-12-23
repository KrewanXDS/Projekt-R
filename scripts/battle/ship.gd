class_name Ship
extends Node3D
## Ein Schiff in der Schlacht: Bewegung, Waffen, Schilde, Schäden und Befehle.
## Vorn ist -Z. Die Schlacht spielt auf einer Ebene mit kleinen Höhenunterschieden.

enum St { RESERVE, JUMP_IN, ACTIVE, JUMP_OUT, GONE, DEAD }

var battle: Battle
var ship_name := ""
var side := 0
var cls := ""
var faction := ""
var spec: Dictionary
var info := {}                       # Eintrag aus der Flottenliste
var captain: Captain
var group := ""                      # "" = Linie, "alpha"/"beta" = Eingriffsgruppe
var state: St = St.ACTIVE
var state_time := 0.0

var damage_mod := 1.0                # Forschung und Reich, nur in der Kampagne
var speed_mod := 1.0
var max_hull := 1.0
var hull := 1.0
var max_shield := 1.0
var shields: Array[float] = [1.0, 1.0, 1.0, 1.0]   # Bug, Steuerbord, Heck, Backbord
var shield_down: Array[bool] = [false, false, false, false]
var subs := {}
var weak_sub := "reaktor"
var weak_known := false
var kills := 0
var damage_dealt := 0.0

var speed := 0.0
var yaw_rate := 0.0
var length := 100.0
var radii := Vector3.ONE             # Schildellipsoid
var half_size := Vector3.ONE         # Rumpf
var base_y := 0.0

var order := {"type": "halten", "target": null, "pos": Vector3.ZERO}
var formation := Vector3.ZERO
var flank_stage := 0
var flank_sign := 1.0
var target: Ship
var target_sub := ""
var retarget_cd := 0.0
var fire_free := true
var energy := ""                     # "", "waffen", "schilde", "antrieb"
var recent_damage := 0.0

# Handsteuerung, nur beim eigenen Schiff
var is_flagship := false
var helm := "manuell"                # manuell, kurs, breitseite, halt, position
var throttle := 0.0
var rudder := 0.0
var helm_pos := Vector3.ZERO

var mounts: Array[Dictionary] = []
var visual: ShipVisual
var exit_pos := Vector3.ZERO


func setup(b: Battle, entry: Dictionary, s: int, f: String) -> void:
	battle = b
	info = entry
	ship_name = info.name
	cls = info["class"]
	side = s
	faction = f
	spec = ShipDB.CLASSES[cls]
	length = spec.length
	max_hull = spec.hull
	hull = max_hull
	max_shield = spec.shield
	shields.fill(max_shield)
	for sub in ShipDB.SUBS:
		subs[sub] = 1.0
	weak_sub = ShipDB.SUBS[randi() % ShipDB.SUBS.size()]
	name = ship_name
	position = info.pos
	base_y = position.y
	rotation.y = 0.0 if side == 0 else PI
	visual = ShipVisual.new()
	add_child(visual)
	visual.setup(self)
	mounts = visual.mounts
	radii = visual.radii
	half_size = visual.half_size
	for m in mounts:
		m.cd = randf_range(0.5, 1.0) * float(ShipDB.WEAPONS[m.kind].reload)


## Boni aus der Galaxiekarte und mitgebrachte Schäden.
func apply_mods(mods: Dictionary, hull_ratio: float) -> void:
	damage_mod = mods.dmg
	speed_mod = mods.speed
	max_hull *= float(mods.hull)
	hull = max_hull * hull_ratio
	max_shield *= float(mods.shield)
	shields.fill(max_shield)


func alive() -> bool:
	return state in [St.ACTIVE, St.JUMP_IN, St.JUMP_OUT]


func forward() -> Vector3:
	return Vector3(-sin(rotation.y), 0, -cos(rotation.y))


func distance_to(o: Ship) -> float:
	return position.distance_to(o.position)


func sub_pos(sub: String) -> Vector3:
	return visual.sub_points.get(sub, Vector3.ZERO)


func shield_ratio() -> float:
	return (shields[0] + shields[1] + shields[2] + shields[3]) / (4.0 * max_shield)


func give_order(type: String, tgt: Ship = null, pos := Vector3.ZERO) -> void:
	if state != St.ACTIVE:
		return
	order = {"type": type, "target": tgt, "pos": pos}
	flank_stage = 0
	if tgt != null:
		target = tgt
		retarget_cd = 25.0
		if type == "flanke":
			var side_vec := tgt.forward().cross(Vector3.UP)
			flank_sign = 1.0 if side_vec.dot(position - tgt.position) >= 0.0 else -1.0


# --- Ablauf -----------------------------------------------------------------

func step(dt: float) -> void:
	state_time += dt
	match state:
		St.ACTIVE:
			_steer(dt)
			_weapons(dt)
			_regen(dt)
		St.JUMP_IN:
			var t := clampf(state_time / 0.55, 0.0, 1.0)
			var k := pow(1.0 - t, 3.0)
			position = exit_pos - forward() * 9000.0 * k
			visual.stretch(1.0 + 14.0 * k)
			if t >= 1.0:
				state = St.ACTIVE
				speed = spec.speed
				visual.stretch(1.0)
		St.JUMP_OUT:
			if state_time < 7.0:
				_steer(dt)
				_weapons(dt)
			else:
				var t := state_time - 7.0
				position += forward() * dt * 16000.0 * t
				visual.stretch(1.0 + 26.0 * t)
				if t > 0.7:
					state = St.GONE
					visible = false
					battle.on_ship_gone(self)
		St.DEAD:
			position += forward() * speed * dt
			speed = move_toward(speed, 6.0, dt * 4.0)
			rotation.x += dt * 0.012
			rotation.z += dt * 0.03 * flank_sign
	recent_damage = maxf(0.0, recent_damage - dt * max_hull * 0.02)
	visual.step(dt)


func jump_in(pos: Vector3, yaw: float) -> void:
	exit_pos = pos
	rotation = Vector3(0, yaw, 0)
	position = pos - forward() * 9000.0
	state = St.JUMP_IN
	state_time = 0.0
	visible = true


func start_retreat() -> void:
	if state == St.ACTIVE:
		state = St.JUMP_OUT
		state_time = 0.0


func mod_speed() -> float:
	var m := speed_mod
	if subs.antrieb <= 0.0:
		m *= 0.3
	if subs.reaktor <= 0.0:
		m *= 0.7
	if energy == "antrieb":
		m *= 1.45
	elif energy != "":
		m *= 0.85
	return m


func _steer(dt: float) -> void:
	var want := forward()
	var want_speed := 0.0
	var top := float(spec.speed) * mod_speed()
	var turn := deg_to_rad(spec.turn) * mod_speed()
	var manual_turn := false

	if is_flagship and state == St.ACTIVE:
		match helm:
			"manuell":
				want_speed = throttle * top
				manual_turn = true
			"halt":
				want_speed = 0.0
			"kurs":
				if _valid(target):
					want = _to(target.position)
					want_speed = top if distance_to(target) > float(spec.range) * 0.6 else top * 0.3
			"breitseite":
				if _valid(target):
					want = _broadside_dir(target, float(spec.range) * 0.75)
					want_speed = top * 0.6
			"position":
				var d := position.distance_to(helm_pos)
				if d < 120.0:
					helm = "halt"
				else:
					want = _to(helm_pos)
					want_speed = top * clampf(d / 500.0, 0.25, 1.0)
	else:
		var r := _order_course(top)
		want = r[0]
		want_speed = r[1]

	if not manual_turn:
		var avoid := battle.avoidance(self)
		if avoid.length() > 0.01:
			want = (want + avoid).normalized()
	var want_rate := rudder * turn
	if not manual_turn:
		var diff := forward().signed_angle_to(want, Vector3.UP)
		want_rate = clampf(diff * 0.7, -turn, turn)
	yaw_rate = move_toward(yaw_rate, want_rate, turn * 0.7 * dt)
	speed = move_toward(speed, want_speed, float(spec.accel) * dt)
	rotation.y = wrapf(rotation.y + yaw_rate * dt, -PI, PI)
	rotation.z = lerpf(rotation.z, yaw_rate * 0.8, minf(1.0, dt))
	position += forward() * speed * dt
	position.y = lerpf(position.y, base_y, minf(1.0, dt * 0.3))


func _valid(s: Ship) -> bool:
	return s != null and s.alive()


func _to(p: Vector3) -> Vector3:
	var d := p - position
	d.y = 0
	return d.normalized() if d.length() > 1.0 else forward()


## Fährt quer zum Ziel, damit möglichst viele Geschütze tragen.
func _broadside_dir(t: Ship, dist: float) -> Vector3:
	var to := _to(t.position)
	var d := distance_to(t)
	var side_dir := to.cross(Vector3.UP)
	if side_dir.dot(forward()) < 0.0:
		side_dir = -side_dir
	return (side_dir + to * clampf((d - dist) / 500.0, -0.7, 1.6)).normalized()


func _order_course(top: float) -> Array:
	var pref := float(spec.range) * 0.72
	match order.type:
		"rueckzug":
			start_retreat()
			var e := battle.nearest_enemy(self)
			return [-_to(e.position) if e else forward(), top]
		"bewegen":
			var d := position.distance_to(order.pos)
			if d < 130.0:
				order.type = "halten"
			return [_to(order.pos), top * clampf(d / 400.0, 0.2, 1.0)]
		"folgen":
			var lead := battle.leader(side)
			if lead == null or lead == self:
				return _attack_course(pref, top)
			var goal := lead.position + lead.basis.orthonormalized() * formation
			goal.y = position.y
			var d := position.distance_to(goal)
			if d < 170.0:
				return [lead.forward(), minf(top, lead.speed)]
			return [_to(goal), top * clampf(d / 500.0, 0.35, 1.0)]
		"decken":
			var lead := battle.leader(side)
			var e := battle.nearest_enemy(lead) if lead else null
			if lead == null or e == null:
				return _attack_course(pref, top)
			var goal := lead.position + (e.position - lead.position).normalized() * 520.0
			var d := position.distance_to(goal)
			if d < 160.0:
				return [_broadside_dir(e, pref), minf(top, lead.speed + 5.0)]
			return [_to(goal), top]
		"flanke":
			var t: Ship = order.target
			if not _valid(t):
				order.type = "angriff"
				return _attack_course(pref, top)
			var out := t.forward().cross(Vector3.UP) * flank_sign
			var goal := t.position + out * 1500.0
			if flank_stage == 1:
				goal = t.position - t.forward() * 900.0 + out * 350.0
			if position.distance_to(goal) < 380.0:
				flank_stage += 1
			if flank_stage >= 2:
				order.type = "angriff"
			return [_to(goal), top]
		"angriff":
			return _attack_course(pref, top)
	return [forward(), 0.0]


func _attack_course(pref: float, top: float) -> Array:
	if not _valid(target):
		return [forward(), top * 0.4]
	if distance_to(target) > float(spec.range):
		# Im Anmarsch zusammenbleiben, damit schnelle Schiffe nicht allein ankommen.
		return [_to(target.position), minf(top, 58.0) if distance_to(target) > 2300.0 else top]
	return [_broadside_dir(target, pref), top * 0.75]


# --- Waffen -----------------------------------------------------------------

func _weapons(dt: float) -> void:
	retarget_cd -= dt
	if not _valid(target) or (retarget_cd <= 0.0 and not is_flagship):
		if not (is_flagship and _valid(target)):
			target = battle.pick_target(self)
			if side == 1 or not (target and target.weak_known):
				target_sub = ""
			else:
				target_sub = target.weak_sub
		retarget_cd = randf_range(9.0, 15.0)
	var rate := 1.0
	if subs.waffen <= 0.0:
		rate *= 0.4
	if subs.reaktor <= 0.0:
		rate *= 0.75
	if energy == "waffen":
		rate *= 1.4
	elif energy != "":
		rate *= 0.85
	for m in mounts:
		m.cd -= dt * rate
		if m.cd > 0.0 or not fire_free:
			continue
		if m.kind == "torpedo" and is_flagship:
			continue                  # Torpedos des eigenen Schiffs löst der Spieler aus
		if not _fire_mount(m):
			m.cd = 0.35


func _fire_mount(m: Dictionary) -> bool:
	var w: Dictionary = ShipDB.WEAPONS[m.kind]
	var from := global_transform * (m.pos as Vector3)
	var dir := global_basis.orthonormalized() * (m.dir as Vector3)
	var t: Ship = null
	if _valid(target) and _in_arc(from, dir, m.arc, w.range, target):
		t = target
	elif m.kind != "torpedo":
		var best: float = w.range
		for e in battle.enemies_of(side):
			var d := from.distance_to(e.position)
			if d < best and _in_arc(from, dir, m.arc, w.range, e):
				best = d
				t = e
	if t == null:
		return false
	m.cd = float(w.reload) * randf_range(0.9, 1.15)
	m.aim = t
	battle.projectiles.launch(self, from, t, target_sub if t == target else "", m.kind)
	return true


func _in_arc(from: Vector3, dir: Vector3, arc: float, rng: float, t: Ship) -> bool:
	if t.state == St.JUMP_IN:
		return false
	var v := t.position - from
	var d := v.length()
	return d < rng and v.dot(dir) > arc * d


func torpedoes_ready() -> int:
	var n := 0
	for m in mounts:
		if m.kind == "torpedo" and m.cd <= 0.0:
			n += 1
	return n


func torpedo_wait() -> float:
	var t := 0.0
	for m in mounts:
		if m.kind == "torpedo":
			t = maxf(t, m.cd)
	return t


## Rückgabe: Zahl der abgefeuerten Torpedos.
func fire_torpedoes() -> int:
	var n := 0
	for m in mounts:
		if m.kind == "torpedo" and m.cd <= 0.0 and _valid(target) and _fire_mount(m):
			n += 1
	return n


# --- Schilde und Schaden ----------------------------------------------------

func _regen(dt: float) -> void:
	var r := float(spec.regen)
	if subs.schilde <= 0.0:
		r = 0.0
	if energy == "schilde":
		r *= 2.4
	elif energy != "":
		r *= 0.6
	for i in 4:
		shields[i] = minf(max_shield, shields[i] + r * dt)
		if shield_down[i] and shields[i] > max_shield * 0.25:
			shield_down[i] = false
	for sub in ShipDB.SUBS:
		if subs[sub] <= 0.0:
			continue
		subs[sub] = minf(1.0, float(subs[sub]) + dt * 0.002)


## Repariert das am stärksten beschädigte System. Rückgabe: Name oder "".
func repair_worst() -> String:
	var worst := ""
	var v := 0.95
	for sub in ShipDB.SUBS:
		if subs[sub] < v:
			v = subs[sub]
			worst = sub
	if worst != "":
		subs[worst] = minf(1.0, maxf(0.0, subs[worst]) + 0.6)
	hull = minf(max_hull, hull + max_hull * 0.05)
	return worst


func facing_of(world_pos: Vector3) -> int:
	var l := global_basis.orthonormalized().inverse() * (world_pos - position)
	if absf(l.z) * radii.x > absf(l.x) * radii.z:
		return 0 if l.z < 0.0 else 2
	return 1 if l.x > 0.0 else 3


func take_hit(dmg: float, at: Vector3, sub: String, kind: String, by: Ship) -> void:
	if not alive():
		return
	if by:
		by.damage_dealt += dmg
	var f := facing_of(at)
	var rest := dmg
	if shields[f] > 0.0 and not shield_down[f]:
		var part := dmg if kind != "torpedo" else dmg * 0.55
		var soaked := minf(shields[f], part)
		shields[f] -= soaked
		rest = dmg - soaked
		visual.shield_hit(at, clampf(dmg / 60.0, 0.35, 1.0))
		if shields[f] <= 1.0:
			shields[f] = 0.0
			shield_down[f] = true
			battle.on_shield_down(self, f)
	if rest <= 0.5:
		return
	battle.fx.hull_hit(at, rest)
	if sub != "" and subs[sub] > 0.0:
		var weak := sub == weak_sub and weak_known
		if weak:
			rest *= 1.5
		subs[sub] = float(subs[sub]) - rest / (max_hull * (0.13 if weak else 0.26))
		if subs[sub] <= 0.0:
			subs[sub] = 0.0
			if sub == "reaktor" and weak:
				hull -= max_hull * 0.18
				battle.fx.explosion(global_transform * sub_pos(sub), length * 0.3)
			battle.on_sub_down(self, sub)
	hull -= rest
	recent_damage += rest
	if is_flagship:
		battle.flagship_hit.emit(rest)
	if hull <= 0.0:
		hull = 0.0
		state = St.DEAD
		state_time = 0.0
		flank_sign = 1.0 if randf() > 0.5 else -1.0
		if by:
			by.kills += 1
		visual.die()
		battle.on_ship_killed(self, by)
