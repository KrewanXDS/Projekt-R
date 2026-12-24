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
var wing := -1                       # eigener Verband: 0 Mutterschiff, 1 und 2 Kommandanten, -1 gehört zu keinem
var direct := false                  # im eigenen Verband: hat einen Befehl, der vom Mutterschiff abweicht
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
var parts := {}                       # id -> {id, kind, label, pos, dir, hp, max, mounts}
var weak_sub := ""                   # Teil-ID der versteckten Schwachstelle
var weak_known := false
var kills := 0
var damage_dealt := 0.0

var speed := 0.0
var yaw_rate := 0.0
var length := 100.0
var radii := Vector3.ONE             # Schildellipsoid
var half_size := Vector3.ONE         # Rumpf
var base_y := 0.0

var order := {"type": "halten", "target": null, "pos": Vector3.ZERO, "yaw": INF}
const EDGE := 4600.0                  # ab hier drehen Schiffe wieder zur Mitte
var formation := Vector3.ZERO
var fixed := false                    # Verteidigungsanlage: steht fest, ohne Antrieb, Verband und Kapitän
var role := ""                        # siehe ShipDB.ROLES
var leaderless := 0.0                 # Brücke zerstört, die Notbrücke übernimmt nach dieser Zeit
var guarded := 0.0                    # steht unter dem Schildwall eines Freundes
var jammed := 0.0                     # im Störfeld eines Feindes
var order_since := 0.0
var blind := 0.0                      # wie lange schon keine freie Schussbahn
var home_pos := Vector3.ZERO         # Platz bei Beginn der Aufstellung
var flank_stage := 0
var flank_sign := 1.0
var target: Ship
var target_sub := ""
var retarget_cd := 0.0
var target_kind := ""                # gewünschte Art von Teilziel, "rumpf" nur auf den Rumpf
var lead: Ship                       # Begleitschiffe folgen dem Schiff ihres Kapitäns
var hidden := false                  # im Nebel verborgen
var reveal := 0.0                    # nach einem Schuss kurz sichtbar
var in_field := false
var in_nebula := false
var clear_shot := true               # freie Schussbahn zum Ziel
var _look := 0.0
var abilities: Array[Dictionary] = []   # {id, cd, idle}
var effects := {}                    # laufende Fähigkeiten: id -> Restzeit
var hangar := {}                     # Staffeltyp -> {count, t}: t ist die restliche Reparaturzeit
var ai_cd := 0.0
var pd_cd := 0.0
var recent_damage := 0.0

# Kurs des Flaggschiffs, gesetzt über das Gespräch mit dem Steuer oder in der Vogelperspektive
var is_flagship := false
var helm := "auto"                   # auto, heck, abstand, schilde, deckung, halt, position
var helm_pos := Vector3.ZERO
var helm_yaw := INF

var mounts: Array[Dictionary] = []
var visual: ShipVisual
var exit_pos := Vector3.ZERO


## Farbe in Anzeigen und an Lichtern: in der Schlacht nach Seite, sonst nach Fraktion.
func tint() -> Color:
	return ShipDB.SIDES[side].ui if battle else ShipDB.FACTIONS[faction].ui


func setup(b: Battle, entry: Dictionary, s: int, f: String) -> void:
	battle = b
	info = entry
	ship_name = info.name
	cls = info["class"]
	role = ShipDB.CLASSES[cls].role
	fixed = role == DefenseDB.ROLE
	side = s
	faction = f
	spec = OutfitDB.spec(cls, info.get("outfit", {}))
	length = spec.length
	max_hull = spec.hull
	damage_mod = spec.power
	hull = max_hull
	max_shield = spec.shield
	shields.fill(max_shield)
	name = ship_name
	position = info.get("pos", Vector3.ZERO)
	base_y = position.y
	rotation.y = 0.0 if side == 0 else PI
	visual = ShipVisual.new()
	add_child(visual)
	visual.setup(self)
	mounts = visual.mounts
	radii = visual.radii
	half_size = visual.half_size
	_make_parts()
	for m in mounts:
		m.cd = randf_range(0.5, 1.0) * float(ShipDB.WEAPONS[m.kind].reload)
	for id: String in spec.abilities:
		abilities.append({"id": id, "cd": 0.0, "idle": 0.0})
		if ShipDB.SQUADRONS.has(id):
			hangar[id] = {"count": int(ShipDB.SQUADRONS[id].count), "t": 0.0}


## Boni aus der Galaxiekarte und mitgebrachte Schäden.
func apply_mods(mods: Dictionary, hull_ratio: float) -> void:
	damage_mod = float(spec.power) * float(mods.dmg)
	speed_mod = mods.speed
	max_hull *= float(mods.hull)
	for id: String in parts:
		parts[id].max *= float(mods.hull)
		parts[id].hp = parts[id].max
	hull = max_hull * hull_ratio
	max_shield *= float(mods.shield)
	shields.fill(max_shield)


## Fertigkeiten eines Kommandanten.
func boost(m: Dictionary) -> void:
	damage_mod *= float(m.dmg)
	speed_mod *= float(m.speed)
	for id: String in parts:
		parts[id].max *= float(m.hull)
		parts[id].hp *= float(m.hull)
	max_hull *= float(m.hull)
	hull *= float(m.hull)
	max_shield *= float(m.shield)
	for i in 4:
		shields[i] *= float(m.shield)


## Kampfwert für Verteilung und Beförderung.
func weight() -> float:
	return float(CommanderDB.XP_KILL.get(role, 0))


func alive_or_waiting() -> bool:
	return alive() or state == St.RESERVE


func alive() -> bool:
	return state in [St.ACTIVE, St.JUMP_IN, St.JUMP_OUT]


func forward() -> Vector3:
	return Vector3(-sin(rotation.y), 0, -cos(rotation.y))


func distance_to(o: Ship) -> float:
	return position.distance_to(o.position)


func _make_parts() -> void:
	var count := {}
	for p: Dictionary in visual.part_spots:
		count[p.kind] = count.get(p.kind, 0) + 1
	var seen := {}
	for p: Dictionary in visual.part_spots:
		var kind: String = p.kind
		seen[kind] = seen.get(kind, 0) + 1
		var info_kind: Dictionary = ShipDB.PARTS[kind]
		var hp := max_hull * (float(info_kind.share) + float(info_kind.get("grow", 0.0)) * length / 100.0)
		if kind == "triebwerk":
			hp *= float(spec.fit.engine)
		var id := kind + str(seen[kind])
		parts[id] = {"id": id, "kind": kind, "label": info_kind.label if count[kind] == 1 else "%s %d" % [info_kind.label, seen[kind]] if count[kind] > 2 else "%s %s" % [info_kind.label, "Backbord" if p.pos.x < 0.0 else "Steuerbord"],
			"pos": p.pos, "dir": p.dir, "hp": hp, "max": hp, "node": p.get("node"), "mounts": p.get("mounts", [])}
	var soft := parts.keys().filter(func(id: String) -> bool: return parts[id].kind != "kanone")
	weak_sub = soft[randi() % soft.size()]


func sub_pos(sub: String) -> Vector3:
	return parts[sub].pos if parts.has(sub) else Vector3.ZERO


func part_label(sub: String) -> String:
	return parts[sub].label if parts.has(sub) else "Rumpf"


func part_up(sub: String) -> bool:
	return parts.has(sub) and parts[sub].hp > 0.0


## Anteil der heilen Teile einer Art, 1.0 wenn das Schiff keine hat.
func working(kind: String) -> float:
	var n := 0
	var up := 0
	for id: String in parts:
		if parts[id].kind == kind:
			n += 1
			up += int(parts[id].hp > 0.0)
	return 1.0 if n == 0 else float(up) / n


## Liegt das Teil auf der Seite, von der aus geschossen wird?
func exposed(sub: String, from: Vector3) -> bool:
	var d: Vector3 = parts[sub].dir
	if d == Vector3.ZERO:
		return true
	var l := global_basis.orthonormalized().inverse() * (from - position)
	l.y = 0
	return l.normalized().dot(d) > -0.3


## Nächstes heiles Teil einer Art, möglichst eines mit freiem Schussfeld.
func find_part(kind: String, from: Vector3) -> String:
	var best := ""
	var bs := INF
	for id: String in parts:
		if parts[id].kind != kind or parts[id].hp <= 0.0:
			continue
		var score := (global_transform * (parts[id].pos as Vector3)).distance_to(from) + (0.0 if exposed(id, from) else 5000.0)
		if score < bs:
			bs = score
			best = id
	return best


func shield_ratio() -> float:
	return (shields[0] + shields[1] + shields[2] + shields[3]) / (4.0 * max_shield)


## Ohne Generatoren keine Schilde: Jeder verlorene senkt die Höchstladung.
func shield_cap() -> float:
	return max_shield * working("schild")


func give_part_order(kind: String, sub := "") -> void:
	target_kind = kind
	target_sub = sub
	_look = 0.0


func give_order(type: String, tgt: Ship = null, pos := Vector3.ZERO, yaw := INF) -> void:
	if state != St.ACTIVE or fixed:
		return
	if type == "deckung":
		var e := battle.nearest_enemy(self)
		pos = battle.terrain.cover(position, e.position if e else position + forward() * 3000.0, length * 0.5)
		if pos == Vector3.INF:
			type = "halten"
	order_since = battle.time
	order = {"type": type, "target": tgt, "pos": pos, "yaw": yaw}
	flank_stage = 0
	if tgt != null:
		target = tgt
		retarget_cd = 25.0
		target_sub = ""
		target_kind = ""
		if type == "flanke":
			var side_vec := tgt.forward().cross(Vector3.UP)
			flank_sign = 1.0 if side_vec.dot(position - tgt.position) >= 0.0 else -1.0


# --- Ablauf -----------------------------------------------------------------

func step(dt: float) -> void:
	state_time += dt
	match state:
		St.ACTIVE:
			_ground(dt)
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
	if state == St.ACTIVE and not fixed:
		state = St.JUMP_OUT
		state_time = 0.0


func mod_speed() -> float:
	var m := speed_mod * (0.25 + 0.75 * working("triebwerk"))
	if in_field and length > Terrain.FIELD_SLOW_FROM:
		m *= 0.55
	if leaderless > 0.0:
		m *= 0.6
	if effects.has("turbo"):
		m *= 2.3
	return m


## Gelände: Felder, Nebel, Hindernisse und Sog.
func _ground(dt: float) -> void:
	var ground := battle.terrain
	_look -= dt
	reveal = maxf(0.0, reveal - dt)
	if _look <= 0.0:
		_look = randf_range(0.35, 0.5)
		in_field = ground.in_zone(position, "feld")
		in_nebula = ground.in_zone(position, "nebel")
		var e := battle.nearest_enemy(self) if in_nebula else null
		hidden = in_nebula and reveal <= 0.0 and (e == null or distance_to(e) > Terrain.NEBULA_SIGHT)
		clear_shot = _valid(target) and not ground.blocked(position, target.position)
		_choose_part()
	if fixed:
		return
	var free: Vector3 = ground.clear_of(position, half_size.x + length * 0.12)
	if free != position:
		var push := (free - position).limit_length(60.0 * dt)
		if speed > 25.0:
			hull = maxf(max_hull * 0.05, hull - max_hull * 0.012 * dt)
			if randf() < dt * 4.0:
				battle.fx.hull_hit(position - push.normalized() * half_size.x, 90.0)
		position += push
		speed = move_toward(speed, 12.0, dt * 20.0)
	var apart := battle.squeeze(self)
	apart.y = 0.0
	position += apart.limit_length(55.0) * minf(1.0, dt * 1.5)
	position += ground.pull(position) * dt
	if not ground.hole.is_empty() and position.distance_to(ground.hole.pos) < float(ground.hole.r) + 130.0:
		take_hit(max_hull * 0.06 * dt, position + forward() * 10.0, "", "sog", null)


## Hält das gewünschte Teilziel aktuell: zerstörte oder abgewandte Teile werden gewechselt.
func _choose_part() -> void:
	if not _valid(target) or target.parts.is_empty() or target_kind == "rumpf":
		target_sub = ""
		return
	if target_sub != "" and target.part_up(target_sub) and target.exposed(target_sub, position):
		return
	if target_kind != "":
		target_sub = target.find_part(target_kind, position)
		if target_sub == "" and is_flagship and side == 0:
			battle.crew("waffen", "%s der %s zerstört. Wir feuern auf den Rumpf." % [ShipDB.PARTS[target_kind].many, target.ship_name])
			target_kind = ""
	elif target.weak_known and side == 0 and target.part_up(target.weak_sub):
		target_sub = target.weak_sub
	elif is_flagship and side == 0 and not battle.autopilot:
		target_sub = ""
	else:
		# Kapitäne wählen selbst: erst die Schilde, bei angeschlagenen Schiffen den Rumpf.
		var kind := "" if target.hull < target.max_hull * 0.35 else ["schild", "schild", "triebwerk", "kanone", "kanone", "torpedo", ""][randi() % 7] as String
		target_sub = "" if kind == "" else target.find_part(kind, position)


func _steer(dt: float) -> void:
	if fixed:
		return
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
					want = _strong_side(e)
					want_speed = top * 0.4
			"deckung":
				var d := position.distance_to(helm_pos)
				var e := battle.nearest_enemy(self)
				if d < 100.0:
					want = _strong_side(e) if e else forward()
				else:
					want = _to(helm_pos)
					want_speed = top * clampf(d / 500.0, 0.25, 1.0)
			"heck":
				var r := _rear_course(top)
				want = r[0]
				want_speed = r[1]
			"position":
				var d := position.distance_to(helm_pos)
				if d < 120.0:
					if helm_yaw != INF:
						want = Vector3(-sin(helm_yaw), 0, -cos(helm_yaw))
					else:
						helm = "halt"
				else:
					want = _to(helm_pos)
					want_speed = top * clampf(d / 500.0, 0.25, 1.0)
	else:
		var r := _order_course(top)
		want = r[0]
		want_speed = r[1]

	# Kämpfende Schiffe ziehen ihre Kreise nicht aus dem Schlachtfeld hinaus.
	var off := Vector2(position.x, position.z).length()
	if off > EDGE and want_speed > 1.0 and order.type != "rueckzug" and (not is_flagship or helm != "position"):
		want = (want + _to(Vector3.ZERO) * clampf((off - EDGE) / 900.0, 0.0, 2.0)).normalized()
	blind = 0.0 if clear_shot else blind + dt
	if want_speed > 1.0:
		want = battle.terrain.steer(position, want, length * 0.3)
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


## Richtung, in der die stärkste Schildseite zum Feind zeigt.
func _strong_side(e: Ship) -> Vector3:
	var best := 0
	for i in 4:
		if shields[i] > shields[best] + 50.0:
			best = i
	return _to(e.position).rotated(Vector3.UP, best * PI * 0.5)


## Setzt sich hinter das Ziel, wo Panzerung und Geschütze am schwächsten sind.
func _rear_course(top: float) -> Array:
	if not _valid(target):
		return [forward(), top * 0.4]
	var goal := target.position - target.forward() * (target.length * 0.5 + float(spec.range) * 0.42)
	var to_goal := goal - position
	to_goal.y = 0
	var me := position - target.position
	# Nicht durch das Ziel hindurch, sondern in weitem Bogen darum herum.
	if me.normalized().dot(target.forward()) > -0.2 and me.length() < float(spec.range) * 1.5:
		var out := target.forward().cross(Vector3.UP)
		if out.dot(me) < 0.0:
			out = -out
		goal = target.position + out * float(spec.range) * 0.6
	if to_goal.length() < 220.0:
		return [_broadside_dir(target, float(spec.range) * 0.45), minf(top, target.speed + 15.0)]
	return [_to(goal), top]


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
				order.pos = Vector3.ZERO
			return [_to(order.pos), top * clampf(d / 400.0, 0.2, 1.0)]
		"halten":
			if order.yaw != INF:
				return [Vector3(-sin(order.yaw), 0, -cos(order.yaw)), 0.0]
		"deckung":
			var d := position.distance_to(order.pos)
			# Ohne eigenen Kapitän kommt das Schiff von selbst wieder heraus, spätestens nach einer Dreiviertelminute.
			var ready := shield_ratio() > 0.92 * working("schild") and hull > max_hull * 0.35
			if (ready or battle.time - order_since > 45.0) and (side == 1 or lead):
				order.type = "angriff"
			if d < 90.0:
				var e := battle.nearest_enemy(self)
				return [_strong_side(e) if e else forward(), 0.0]
			return [_to(order.pos), top * clampf(d / 400.0, 0.25, 1.0)]
		"folgen":
			var lead := self.lead if _valid(self.lead) else battle.leader(side)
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
			var goal := lead.position + (e.position - lead.position).normalized() * (260.0 + lead.length * 0.5)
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


func _ready_soon(id: String) -> bool:
	for a in abilities:
		if a.id == id:
			return a.cd < 4.0
	return false


func _attack_course(pref: float, top: float) -> Array:
	if effects.has("turbo"):
		top = maxf(top, float(spec.speed) * mod_speed())
	if "reparatur" in spec.abilities:
		return _support_course(top)
	if not _valid(target):
		return [forward(), top * 0.4]
	if distance_to(target) > float(spec.range):
		# Im Anmarsch zusammenbleiben, damit schnelle Schiffe nicht allein ankommen.
		return [_to(target.position), minf(top, 58.0) if distance_to(target) > 2300.0 and not effects.has("turbo") else top]
	if not clear_shot:
		# Hindernis dazwischen: herum. Jagen sich beide im Kreis, schert eines weit nach außen aus.
		if blind > 25.0 and fmod(blind + side * 25.0, 50.0) > 25.0:
			return [_to(target.position).rotated(Vector3.UP, 1.9), top]
		return [_to(target.position), top * 0.8]
	if cls == "k_jagd":
		return _rear_course(top)
	# Der Lanzenkreuzer dreht den Bug zum Ziel, sobald die Lanze wieder geladen ist.
	if _ready_soon("lanze") and distance_to(target) < float(ShipDB.WEAPONS.lanze.range) * 0.9:
		return [_to(target.position), top * 0.45]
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
		if h.t > 0.0 and working("hangar") > 0.0:
			h.t = maxf(0.0, float(h.t) - dt)
			if h.t == 0.0:
				h.count = int(ShipDB.SQUADRONS[kind].count)
				if is_flagship and side == 0:
					battle.crew("funk", "%s repariert und startklar." % ShipDB.ABILITIES[kind].label)
	if effects.has("reparatur"):
		battle.repair_field(self, dt)
	leaderless = maxf(0.0, leaderless - dt)
	guarded = maxf(0.0, guarded - dt)
	jammed = maxf(0.0, jammed - dt)
	if effects.has("schildwall"):
		for s in battle.enemies_of(1 - side):
			if s.distance_to(self) < ShipDB.WALL_RANGE:
				s.guarded = 0.3
	if effects.has("stoerfeld"):
		for s in battle.enemies_of(side):
			if s.distance_to(self) < ShipDB.JAM_RANGE:
				s.jammed = 0.3
				if randf() < dt * 1.5:
					s.visual.shield_flash()
	if is_flagship and not battle.autopilot:
		return
	ai_cd -= dt
	if ai_cd <= 0.0:
		ai_cd = randf_range(0.8, 1.6)
		# Schiffe unter direktem Kommando lassen dem Spieler Zeit, den Moment selbst zu wählen.
		var patience := 14.0 if side == 0 and lead == battle.flagship and not battle.autopilot else 5.0
		for i in abilities.size():
			if abilities[i].cd <= 0.0 and abilities[i].idle > patience and _wants(abilities[i].id):
				use_ability(i)
				break


## Lohnt sich die Fähigkeit gerade?
func _wants(id: String) -> bool:
	match id:
		"torpedos":
			return _valid(target) and clear_shot and distance_to(target) < 2300.0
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
		"sperrfeuer":
			for q in battle.squadrons:
				if q.side != side and q.center.distance_to(position) < ShipDB.FLAK_RANGE:
					return true
			return battle.projectiles.torpedoes_near(position, ShipDB.FLAK_RANGE * 0.8, side) > 1
		"schildwall":
			var e := battle.nearest_enemy(self)
			return e != null and distance_to(e) < 2000.0 and shield_ratio() < 0.85
		"stoerfeld":
			var e := battle.nearest_enemy(self)
			return e != null and distance_to(e) < ShipDB.JAM_RANGE * 0.85
		"ueberladung":
			return _valid(target) and clear_shot and distance_to(target) < float(spec.range) and (shield_ratio() < 0.45 or target.shield_ratio() < 0.4)
		"lanze":
			return _lance_error() == ""
		"jaeger", "bomber", "drohnen":
			var q := battle.squadron_of(self, id)
			if q:
				return not q.returning and q.crafts.size() <= int(float(q.spec.count) * 0.4)
			var e := battle.nearest_enemy(self)
			return hangar[id].t <= 0.0 and e != null and distance_to(e) < 4200.0
	return false


## Gibt "" zurück, wenn es geklappt hat, sonst den Grund.
func use_ability(i: int) -> String:
	var a := abilities[i]
	var id: String = a.id
	if state != St.ACTIVE:
		return "Nicht im Einsatz"
	if leaderless > 0.0:
		return "Notbrücke übernimmt in %d Sekunden" % int(ceilf(leaderless))
	if a.cd > 0.0:
		return "Noch %d Sekunden" % int(ceilf(a.cd))
	match id:
		"torpedos":
			if not _valid(target) or distance_to(target) > float(ShipDB.WEAPONS.torpedo.range):
				return "Kein Ziel in Reichweite"
			if working("torpedo") <= 0.0:
				return "Torpedorohre zerstört"
			if not clear_shot:
				return "Kein freies Schussfeld"
			_torpedo_salvo()
		"schildschub":
			for f in 4:
				shields[f] = minf(shield_cap(), shields[f] + max_shield * 0.6)
				shield_down[f] = false
			visual.shield_flash()
		"lanze":
			var why := _lance_error()
			if why != "":
				return why
			battle.projectiles.launch(self, global_transform * Vector3(0, 0, -length * 0.5), target, target_sub, "lanze")
			battle.fx.ring(global_transform * Vector3(0, 0, -length * 0.5), 90.0, ShipDB.SIDES[side].bolt)
		"ueberladung":
			effects[id] = float(ShipDB.ABILITIES[id].dur)
			shields.fill(0.0)
			shield_down.fill(true)
			visual.shield_flash()
		"jaeger", "bomber", "drohnen":
			var err := battle.toggle_squadron(self, id)
			if err != "":
				return err
		_:
			effects[id] = float(ShipDB.ABILITIES[id].dur)
			if id == "reparatur":
				battle.fx.ring(position, ShipDB.REPAIR_RANGE, Color(0.35, 1.0, 0.6))
			elif id == "schildwall":
				battle.fx.ring(position, ShipDB.WALL_RANGE, Color(0.4, 0.75, 1.0))
			elif id == "stoerfeld":
				battle.fx.ring(position, ShipDB.JAM_RANGE, Color(0.85, 0.4, 1.0))
			elif id == "sperrfeuer":
				battle.fx.ring(position, ShipDB.FLAK_RANGE, Color(1.0, 0.85, 0.5))
	a.cd = float(ShipDB.ABILITIES[id].cd)
	a.idle = 0.0
	return ""


## Die Lanze ist fest im Rumpf eingebaut und schießt nur nach vorn.
func _lance_error() -> String:
	if not _valid(target) or distance_to(target) > float(ShipDB.WEAPONS.lanze.range):
		return "Kein Ziel in Reichweite"
	if forward().dot(_to(target.position)) < 0.9:
		return "Ziel nicht vor dem Bug"
	return "" if clear_shot else "Kein freies Schussfeld"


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


## Eine Maschine ist gelandet. Nach der letzten beginnt die Reparatur der Staffel.
func dock(kind: String, damage: float, last: bool) -> void:
	var h: Dictionary = hangar[kind]
	h.count += 1
	h.t += damage * 2.0
	if last:
		h.t += 6.0 + (int(ShipDB.SQUADRONS[kind].count) - int(h.count)) * float(ShipDB.SQUADRONS[kind].repair)


## Leichte Geschütze gegen Jäger in der Nähe.
func _point_defense(dt: float) -> void:
	pd_cd -= dt
	if pd_cd > 0.0:
		return
	pd_cd = 0.3
	var reach := 480.0 + length * 0.5
	var flak := effects.has("sperrfeuer")
	if flak:
		reach = ShipDB.FLAK_RANGE
		for at in battle.projectiles.shoot_down(position, reach, side, 2):
			battle.projectiles.tracer(position + Vector3(0, half_size.y, 0), at, side, 0.8)
			battle.fx.explosion(at, 14.0, false)
	for s in battle.squadrons:
		if s.side == side or s.center.distance_to(position) > reach + 700.0:
			continue
		for c in s.crafts:
			if c.delay <= 0.0 and c.pos.distance_to(position) < reach:
				var from := global_transform * Vector3(randf_range(-0.6, 0.6) * half_size.x, half_size.y * 0.5, randf_range(-0.7, 0.7) * half_size.z)
				battle.projectiles.tracer(from, c.pos, side, 0.6)
				if randf() < 0.45:
					c.hp -= float(spec.pd) * 0.3 / 0.45
				if not flak:
					return
				if randf() < 0.3:
					battle.fx.explosion(c.pos + Vector3(randf_range(-30, 30), randf_range(-20, 20), randf_range(-30, 30)), 9.0, false)


# --- Waffen -----------------------------------------------------------------

func _weapons(dt: float) -> void:
	retarget_cd -= dt
	if not _valid(target) or (retarget_cd <= 0.0 and not is_flagship and not (side == 0 and _valid(order.target))):
		if not (is_flagship and _valid(target)):
			target = battle.pick_target(self)
			target_sub = ""
			target_kind = ""
			_look = 0.0
		retarget_cd = randf_range(9.0, 15.0)
	var rate := 1.0
	if effects.has("feuersturm"):
		rate *= 2.0
	if jammed > 0.0:
		rate *= 0.6
	for m in mounts:
		if m.kind == "torpedo" or m.has("dead"):
			continue                  # Torpedos sind eine Spezialfähigkeit
		m.cd -= dt * rate
		if m.cd > 0.0:
			continue
		if not _fire_mount(m):
			m.cd = 0.35


func _fire_mount(m: Dictionary) -> bool:
	var w: Dictionary = ShipDB.WEAPONS[m.kind]
	var reach := float(w.range) * float(spec.fit.reach)
	var from := global_transform * (m.pos as Vector3)
	var dir := global_basis.orthonormalized() * (m.dir as Vector3)
	var t: Ship = null
	if _valid(target) and clear_shot and _in_arc(from, dir, m.arc, reach, target):
		t = target
	else:
		var best := reach
		for e in battle.enemies_of(side):
			var d := from.distance_to(e.position)
			if d < best and _in_arc(from, dir, m.arc, reach, e) and not battle.terrain.blocked(from, e.position):
				best = d
				t = e
	if t == null:
		return false
	m.cd = float(w.reload) * float(spec.fit.reload) * randf_range(0.9, 1.15)
	m.aim = t
	reveal = 2.5
	battle.projectiles.launch(self, from, t, target_sub if t == target else "", m.kind)
	return true


func _in_arc(from: Vector3, dir: Vector3, arc: float, rng: float, t: Ship) -> bool:
	if t.state == St.JUMP_IN or t.hidden:
		return false
	var v := t.position - from
	var d := v.length()
	return d < rng and v.dot(dir) > arc * d


# --- Schilde und Schaden ----------------------------------------------------

func _regen(dt: float) -> void:
	var cap := shield_cap()
	var r := 0.0 if in_nebula or jammed > 0.0 or effects.has("ueberladung") else float(spec.regen) * working("schild")
	# Lange Gefechte überhitzen die Generatoren, damit sich kein Duell endlos hinzieht.
	r *= clampf(1.0 - (battle.time - 480.0) / 600.0, 0.0, 1.0)
	for i in 4:
		shields[i] = minf(cap, shields[i] + r * dt)
		if shield_down[i] and shields[i] > max_shield * 0.25:
			shield_down[i] = false
		elif cap <= 0.0:
			shield_down[i] = true
	for id: String in parts:
		var p: Dictionary = parts[id]
		if p.hp > 0.0 and p.hp < p.max:
			p.hp = minf(p.max, float(p.hp) + float(p.max) * 0.003 * dt)


## Reparaturfeld: Heilt auch zerstörte Teile, sie arbeiten ab der Hälfte wieder.
func mend_parts(dt: float) -> void:
	for id: String in parts:
		var p: Dictionary = parts[id]
		if p.hp > 0.0:
			p.hp = minf(p.max, float(p.hp) + float(p.max) * 0.05 * dt)
		else:
			p.mend = p.get("mend", 0.0) + dt
			if p.mend > 14.0:
				p.mend = 0.0
				p.hp = p.max * 0.5
				_part_switch(p, true)


func _part_switch(p: Dictionary, on: bool) -> void:
	for i: int in p.mounts:
		if on:
			mounts[i].erase("dead")
		else:
			mounts[i]["dead"] = true
	visual.part_switch(p, on)


func facing_of(world_pos: Vector3) -> int:
	var l := global_basis.orthonormalized().inverse() * (world_pos - position)
	if absf(l.z) * radii.x > absf(l.x) * radii.z:
		return 0 if l.z < 0.0 else 2
	return 1 if l.x > 0.0 else 3


func _part_near(at: Vector3) -> String:
	var l := global_transform.affine_inverse() * at
	var best := ""
	var bd := length * 0.14
	for id: String in parts:
		var d := (parts[id].pos as Vector3).distance_to(l)
		if d < bd and parts[id].hp > 0.0:
			bd = d
			best = id
	return best


func take_hit(dmg: float, at: Vector3, sub: String, kind: String, by: Ship) -> void:
	if not alive():
		return
	if by:
		by.damage_dealt += dmg
	var f := facing_of(at)
	if effects.has("turbo"):
		dmg *= 0.7
	if guarded > 0.0:
		dmg *= 0.5
	var rest := dmg
	var guns := kind in ["laser", "kanone"]
	var bite_shield := float(by.spec.fit.vs_shield) if by and guns else 1.0
	if shields[f] > 0.0 and not shield_down[f]:
		var part := dmg if kind not in ["torpedo", "bombe", "lanze"] else dmg * float(spec.fit.hard)
		var soaked := minf(shields[f] / bite_shield, part)
		shields[f] -= soaked * bite_shield
		rest = dmg - soaked
		visual.shield_hit(at, clampf(dmg / 60.0, 0.35, 1.0))
		if shields[f] <= 1.0:
			shields[f] = 0.0
			shield_down[f] = true
			battle.on_shield_down(self, f)
	if by and guns:
		rest *= float(by.spec.fit.vs_hull)
	if rest <= 0.5:
		return
	battle.fx.hull_hit(at, rest)
	var on_hull := rest * (1.0 if fixed else ShipDB.ARMOR[f])      # Anlagen haben kein schwaches Heck
	# Ungezielte Treffer beschädigen manchmal, was gerade an der Stelle sitzt.
	if sub == "" and not parts.is_empty() and randf() < 0.3:
		sub = _part_near(at)
	if part_up(sub):
		var p: Dictionary = parts[sub]
		var weak := sub == weak_sub and weak_known
		var bite := rest * (1.0 if by == null or exposed(sub, by.position) else 0.2)
		p.hp = float(p.hp) - bite * (2.5 if weak else 1.0)
		on_hull *= 0.6
		if p.hp <= 0.0:
			p.hp = 0.0
			_part_switch(p, false)
			battle.fx.explosion(global_transform * (p.pos as Vector3), clampf(length * 0.09, 22.0, 60.0))
			if weak:
				hull -= max_hull * 0.12
				battle.fx.explosion(global_transform * (p.pos as Vector3), length * 0.3)
			if p.kind == "bruecke":
				leaderless = ShipDB.LEADERLESS
			battle.on_sub_down(self, sub)
	hull -= on_hull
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
