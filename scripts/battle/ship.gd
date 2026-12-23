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
var sub_fixed := false                # Teilziel vom Spieler vorgegeben
var abilities: Array[Dictionary] = []   # {id, cd, idle}
var effects := {}                    # laufende Fähigkeiten: id -> Restzeit
var hangar := {}                     # Staffeltyp -> {count, t}
var ai_cd := 0.0
var pd_cd := 0.0
var recent_damage := 0.0

# Kurs des Flaggschiffs, gesetzt über das Gespräch mit dem Steuer oder in der Vogelperspektive
var is_flagship := false
var helm := "auto"                   # auto, abstand, schilde, halt, position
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
	for id: String in spec.abilities:
		abilities.append({"id": id, "cd": 0.0, "idle": 0.0})
		if ShipDB.SQUADRONS.has(id):
			hangar[id] = {"count": ShipDB.SQUADRONS[id].count, "t": 0.0}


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
			_abilities(dt)
			_point_defense(dt)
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
	if effects.has("turbo"):
		m *= 2.3
	return m


func _steer(dt: float) -> void:
	var want := forward()
	var want_speed := 0.0
	var top := float(spec.speed) * mod_speed()
	var turn := deg_to_rad(spec.turn) * mod_speed()

	if is_flagship and state == St.ACTIVE:
		match helm:
			"halt":
				want_speed = 0.0
			"auto":
				var r := _attack_course(float(spec.range) * 0.72, top)
				want = r[0]
				want_speed = r[1]
			"abstand":
				var e := battle.nearest_enemy(self)
				if e:
					var gap := distance_to(e)
					want = -_to(e.position) if gap < 2000.0 else _broadside_dir(e, 2250.0)
					want_speed = top
			"schilde":
				var e := battle.nearest_enemy(self)
				if e:
					var best := 0
					for i in 4:
						if shields[i] > shields[best] + 50.0:
							best = i
					# Bug, Steuerbord, Heck oder Backbord zum Feind drehen
					want = _to(e.position).rotated(Vector3.UP, best * PI * 0.5)
					want_speed = top * 0.4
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

	var avoid := battle.avoidance(self)
	if avoid.length() > 0.01:
		want = (want + avoid).normalized()
	var diff := forward().signed_angle_to(want, Vector3.UP)
	var want_rate := clampf(diff * 0.7, -turn, turn)
	yaw_rate = move_toward(yaw_rate, want_rate, turn * 0.7 * dt)
	speed = move_toward(speed, want_speed, float(spec.accel) * dt * (3.0 if effects.has("turbo") else 1.0))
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
	if effects.has("turbo"):
		top = maxf(top, float(spec.speed) * mod_speed())
	if cls == "reparaturschiff":
		return _support_course(top)
	if not _valid(target):
		return [forward(), top * 0.4]
	if distance_to(target) > float(spec.range):
		# Im Anmarsch zusammenbleiben, damit schnelle Schiffe nicht allein ankommen.
		return [_to(target.position), minf(top, 58.0) if distance_to(target) > 2300.0 and not effects.has("turbo") else top]
	return [_broadside_dir(target, pref), top * 0.75]


## Reparaturschiffe suchen das Schiff, das sie am nötigsten braucht.
func _support_course(top: float) -> Array:
	var best: Ship = null
	var worst := INF
	for s in battle.enemies_of(1 - side):
		if s == self or s.state != St.ACTIVE:
			continue
		var need := s.hull / s.max_hull + 0.3 * s.shield_ratio() + distance_to(s) / 9000.0
		if need < worst:
			worst = need
			best = s
	if best == null:
		return [forward(), top * 0.3]
	var e := battle.nearest_enemy(best)
	var goal := best.position + (best.position - e.position).normalized() * (300.0 + best.length * 0.5) if e else best.position
	var d := position.distance_to(goal)
	if d < 200.0:
		return [best.forward(), minf(top, best.speed)]
	return [_to(goal), top * clampf(d / 600.0, 0.4, 1.0)]


# --- Spezialfähigkeiten -------------------------------------------------------

func _abilities(dt: float) -> void:
	for a in abilities:
		if a.cd > 0.0:
			a.cd = maxf(0.0, float(a.cd) - dt)
		elif battle.engaged:
			a.idle += dt
	for id: String in effects.keys():
		effects[id] -= dt
		if effects[id] <= 0.0:
			effects.erase(id)
	for kind: String in hangar:
		var h: Dictionary = hangar[kind]
		if h.count + battle.crafts_out(self, kind) < int(ShipDB.SQUADRONS[kind].count):
			h.t += dt
			if h.t >= float(ShipDB.SQUADRONS[kind].rebuild):
				h.t = 0.0
				h.count += 1
	if effects.has("reparatur"):
		battle.repair_field(self, dt)
	if is_flagship and not battle.autopilot:
		return
	ai_cd -= dt
	if ai_cd <= 0.0:
		ai_cd = randf_range(0.8, 1.6)
		# Eigene Kapitäne lassen dem Spieler Zeit, den Moment selbst zu wählen.
		var patience := 14.0 if side == 0 and not battle.autopilot else 5.0
		for i in abilities.size():
			if abilities[i].cd <= 0.0 and abilities[i].idle > patience and _wants(abilities[i].id):
				use_ability(i)
				break


## Lohnt sich die Fähigkeit gerade?
func _wants(id: String) -> bool:
	match id:
		"torpedos":
			return _valid(target) and distance_to(target) < 2300.0
		"turbo":
			return hull < max_hull * 0.4 or order.type == "flanke" or (_valid(target) and distance_to(target) > 1500.0)
		"feuersturm":
			return _valid(target) and distance_to(target) < float(spec.range)
		"schildschub":
			return shield_ratio() < 0.5
		"reparatur":
			for s in battle.enemies_of(1 - side):
				if s.position.distance_to(position) < ShipDB.REPAIR_RANGE and (s.hull < s.max_hull * 0.85 or s.shield_ratio() < 0.6):
					return true
			return false
		"jaeger", "bomber":
			return hangar[id].count >= int(ShipDB.SQUADRONS[id].count) * 0.75 and battle.nearest_enemy(self) != null
	return false


## Gibt "" zurück, wenn es geklappt hat, sonst den Grund.
func use_ability(i: int) -> String:
	var a := abilities[i]
	var id: String = a.id
	if state != St.ACTIVE:
		return "Nicht im Einsatz"
	if a.cd > 0.0:
		return "Noch %d Sekunden" % int(ceilf(a.cd))
	match id:
		"torpedos":
			if not _valid(target) or distance_to(target) > float(ShipDB.WEAPONS.torpedo.range):
				return "Kein Ziel in Reichweite"
			_torpedo_salvo()
		"schildschub":
			for f in 4:
				shields[f] = minf(max_shield, shields[f] + max_shield * 0.6)
				shield_down[f] = false
			visual.shield_flash()
		"jaeger", "bomber":
			var t := target if _valid(target) else battle.nearest_enemy(self)
			if t == null:
				return "Kein Ziel"
			var err := battle.launch_squadron(self, id, t)
			if err != "":
				return err
		_:
			effects[id] = float(ShipDB.ABILITIES[id].dur)
			if id == "reparatur":
				battle.fx.ring(position, ShipDB.REPAIR_RANGE, Color(0.35, 1.0, 0.6))
	a.cd = float(ShipDB.ABILITIES[id].cd)
	a.idle = 0.0
	return ""


func _torpedo_salvo() -> void:
	var k := 0
	for m in mounts:
		if m.kind == "torpedo":
			var t := target
			var sub := target_sub
			battle.after(k * 0.22, func() -> void:
				if state == St.ACTIVE and _valid(t):
					battle.projectiles.launch(self, global_transform * (m.pos as Vector3), t, sub, "torpedo"))
			k += 1


func dock(kind: String) -> void:
	hangar[kind].count += 1


## Leichte Geschütze gegen Jäger in der Nähe.
func _point_defense(dt: float) -> void:
	pd_cd -= dt
	if pd_cd > 0.0:
		return
	pd_cd = 0.3
	var reach := 480.0 + length * 0.5
	for s in battle.squadrons:
		if s.side == side or s.center.distance_to(position) > reach + 700.0:
			continue
		for c in s.crafts:
			if c.delay <= 0.0 and c.pos.distance_to(position) < reach:
				var from := global_transform * Vector3(randf_range(-0.6, 0.6) * half_size.x, half_size.y * 0.5, randf_range(-0.7, 0.7) * half_size.z)
				battle.projectiles.tracer(from, c.pos, faction, 0.6)
				if randf() < 0.45:
					c.hp -= float(spec.pd) * 0.3 / 0.45
				return


# --- Waffen -----------------------------------------------------------------

func _weapons(dt: float) -> void:
	retarget_cd -= dt
	if not _valid(target) or (retarget_cd <= 0.0 and not is_flagship and not (side == 0 and _valid(order.target))):
		if not (is_flagship and _valid(target)):
			target = battle.pick_target(self)
			target_sub = ""
			sub_fixed = false
		retarget_cd = randf_range(9.0, 15.0)
	if target_sub == "" and not sub_fixed and side == 0 and _valid(target) and target.weak_known:
		target_sub = target.weak_sub
	var rate := 1.0
	if subs.waffen <= 0.0:
		rate *= 0.4
	if subs.reaktor <= 0.0:
		rate *= 0.75
	if effects.has("feuersturm"):
		rate *= 2.0
	for m in mounts:
		if m.kind == "torpedo":
			continue                  # Torpedos sind eine Spezialfähigkeit
		m.cd -= dt * rate
		if m.cd > 0.0:
			continue
		if not _fire_mount(m):
			m.cd = 0.35


func _fire_mount(m: Dictionary) -> bool:
	var w: Dictionary = ShipDB.WEAPONS[m.kind]
	var from := global_transform * (m.pos as Vector3)
	var dir := global_basis.orthonormalized() * (m.dir as Vector3)
	var t: Ship = null
	if _valid(target) and _in_arc(from, dir, m.arc, w.range, target):
		t = target
	else:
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


# --- Schilde und Schaden ----------------------------------------------------

func _regen(dt: float) -> void:
	var r := float(spec.regen)
	if subs.schilde <= 0.0:
		r = 0.0
	for i in 4:
		shields[i] = minf(max_shield, shields[i] + r * dt)
		if shield_down[i] and shields[i] > max_shield * 0.25:
			shield_down[i] = false
	for sub in ShipDB.SUBS:
		if subs[sub] <= 0.0:
			continue
		subs[sub] = minf(1.0, float(subs[sub]) + dt * 0.002)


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
	if effects.has("turbo"):
		dmg *= 0.7
	var rest := dmg
	if shields[f] > 0.0 and not shield_down[f]:
		var part := dmg if kind not in ["torpedo", "bombe"] else dmg * 0.55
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
