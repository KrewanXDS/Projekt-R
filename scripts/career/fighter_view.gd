class_name FighterView
extends Bridge
## Ego-Perspektive im eigenen Jäger. Die Maus gibt die Richtung vor, der Jäger dreht nach.
## W und S regeln den Schub, A und D weichen seitlich aus, Umschalt zündet den Nachbrenner.

const TURN := 2.1
const SPEED_MIN := 55.0
const SPEED_CRUISE := 190.0
const SPEED_MAX := 320.0
const SPEED_BOOST := 560.0
const LIMIT := 6400.0
const REARM := 420.0

var squad: PlayerSquadron
var home: Ship
var pos := Vector3.ZERO
var speed := 160.0
var aim_yaw := 0.0
var aim_pitch := 0.0
var roll := 0.0
var strafe := 0.0
var trigger := false
var heat := 0.0
var overheated := false
var hp := 300.0
var max_hp := 300.0
var energy := 1.0
var rockets := 6
var lives := 3
var damage := 1.0
var cooling := 1.0
var flash := 0.0
var flash_kind := ""
var warn := ""
var down := 0.0                         # Zeit bis zur nächsten Maschine
var _facing := Basis()
var _cd := 0.0
var _rocket_cd := 0.0
var _calm := 0.0
var _side := 1.0
var _refit := 0.0
var _stick: Node3D
var _throttle: Node3D


func setup(b: Battle, own: Ship = null) -> void:
	battle = b
	ship = b.flagship if b else own
	home = ship
	var career := b as CareerBattle
	var spec: Dictionary = CareerDB.FIGHTER
	damage = 1.0 + 0.08 * int(career.data.skills.waffen)
	cooling = 1.0 + 0.08 * int(career.data.skills.technik)
	max_hp = float(spec.hp) * cooling
	lives = spec.lives
	top_level = true
	_materials()
	cam = Camera3D.new()
	cam.fov = 78.0
	cam.near = 0.05
	cam.far = 150000.0
	add_child(cam)
	_cockpit()
	_own_layer(self)
	career.shots.struck.connect(func(kind: String) -> void:
		flash = 1.0
		flash_kind = kind)
	# Mutterschiffe ohne Jägerhangar bekommen einen, damit Verluste verbucht werden können.
	if not home.hangar.has("jaeger"):
		home.hangar["jaeger"] = {"count": 0, "t": 0.0}
	_launch()


func _launch() -> void:
	var career := battle as CareerBattle
	squad = PlayerSquadron.new(battle, home, int(CareerDB.FIGHTER.wing))
	battle.squadrons.append(squad)
	_board(squad.me)
	pos = squad.me.pos
	aim_yaw = home.rotation.y
	aim_pitch = 0.03
	_facing = Basis.from_euler(Vector3(aim_pitch, aim_yaw, 0))
	speed = SPEED_CRUISE
	rockets = CareerDB.FIGHTER.rockets
	(career.fighters as CareerFighters).hidden = squad.me


func _board(c: Squadron.Craft) -> void:
	c.hp = max_hp
	hp = max_hp
	heat = 0.0
	energy = 1.0


func look(rel: Vector2) -> void:
	var k := 0.0019 * float(Settings.value("spiel/maus"))
	aim_yaw -= rel.x * k
	aim_pitch = clampf(aim_pitch - rel.y * k * (-1.0 if Settings.value("spiel/jaeger_umkehren") else 1.0), -1.35, 1.35)
	# Die Zielrichtung darf dem Jäger nicht davonlaufen.
	var f := _facing.get_euler()
	aim_yaw = f.y + clampf(wrapf(aim_yaw - f.y, -PI, PI), -0.75, 0.75)
	aim_pitch = f.x + clampf(aim_pitch - f.x, -0.6, 0.6)


func walk(_dt: float) -> void:
	pass


func show_speaker(_id: String, _color: Color, _talking: float) -> void:
	pass


func aim_dir() -> Vector3:
	return -_facing.z


func wanted_dir() -> Vector3:
	return -Basis.from_euler(Vector3(aim_pitch, aim_yaw, 0)).z


func rocket() -> void:
	var b := battle as CareerBattle
	if rockets <= 0 or _rocket_cd > 0.0 or down > 0.0 or b.focus == null or not b.focus.alive():
		return
	rockets -= 1
	_rocket_cd = 0.45
	b.shots.rocket(pos + _facing.x * _side * 3.0 - _facing.y * 1.5, aim_dir(), float(CareerDB.FIGHTER.rocket_dmg) * damage, b.focus, b.focus_part)


## Taste Q: Staffel zum Angriff schicken oder ins Geleit zurückholen.
func toggle_wing() -> void:
	squad.with_me = not squad.with_me
	battle.radio.emit(squad.call_sign, "Verstanden, wir bleiben an dir dran." if squad.with_me else "Verstanden, wir greifen dein Ziel an!", squad.color)
	battle.sound.ui("order")


## Taste E: Teil oder Schiff, das dem Fadenkreuz am nächsten ist, wird das Ziel.
func pick_focus() -> void:
	var b := battle as CareerBattle
	var best := 0.35
	var found: Ship = null
	for e in b.enemies_of(0):
		if e.hidden or not e.alive():
			continue
		var a := aim_dir().angle_to(e.position - pos) - atan2(e.length * 0.4, maxf(1.0, e.position.distance_to(pos)))
		if a < best:
			best = a
			found = e
	if found == null:
		return
	b.focus = found
	b.focus_part = ""
	var near := 0.12
	for id: String in found.parts:
		if found.part_up(id):
			var a := aim_dir().angle_to(found.global_transform * found.sub_pos(id) - pos)
			if a < near:
				near = a
				b.focus_part = id
	battle.sound.ui("order")


func _fire() -> void:
	var spec: Dictionary = CareerDB.FIGHTER
	_side = -_side
	var muzzle := pos + _facing.x * _side * 3.4 - _facing.y * 0.9 - _facing.z * 5.0
	var f := (battle as CareerBattle).focus
	var ahead := clampf(pos.distance_to(f.position), 250.0, 1500.0) if f and f.alive() else 700.0
	var dir := (pos + aim_dir() * ahead - muzzle).normalized()
	(battle as CareerBattle).shots.fire(muzzle, dir * (float(spec.speed) + speed), float(spec.dmg) * damage, spec.size)
	battle.fx.muzzle(muzzle, ShipDB.FACTIONS[home.faction].bolt, 0.25)
	battle.sound.shot("laser", muzzle, true)
	_cd = spec.reload
	heat += float(spec.heat)
	if heat >= 1.0:
		overheated = true
		battle.sound.ui("alarm", -14.0)


func step(dt: float) -> void:
	shake = maxf(0.0, shake - dt * 2.0)
	flash = maxf(0.0, flash - dt * 4.0)
	_cd -= dt
	_rocket_cd -= dt
	heat = maxf(0.0, heat - float(CareerDB.FIGHTER.cool) * cooling * dt * (1.0 if _cd < -0.1 or overheated else 0.2))
	if overheated and heat < 0.25:
		overheated = false
	if dt <= 0.0:
		_seat()
		return
	(battle as CareerBattle).refresh_focus()
	if down > 0.0:
		_wait_for_next(dt)
		return
	_take_damage(dt)
	if hp <= 0.0:
		_shot_down()
		return
	_fly_self(dt)
	_supply(dt)
	if trigger and _cd <= 0.0 and not overheated:
		_fire()
	_seat()


func _fly_self(dt: float) -> void:
	var goal := Basis.from_euler(Vector3(aim_pitch, aim_yaw, 0))
	var angle := _facing.z.angle_to(goal.z)
	var nose := _facing.orthonormalized().slerp(goal, minf(1.0, dt * minf(5.0, TURN / maxf(angle, 0.2))))
	var turning := wrapf(aim_yaw - _facing.get_euler().y, -PI, PI)
	_facing = nose.orthonormalized()
	var push := 0.0
	var side_want := 0.0
	var boost := false
	if DisplayServer.get_name() != "headless":
		push = float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
		side_want = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		boost = Input.is_key_pressed(KEY_SHIFT) and energy > 0.03
	var want := SPEED_CRUISE if push == 0.0 else (SPEED_MAX if push > 0.0 else SPEED_MIN)
	if boost:
		want = SPEED_BOOST
	energy = clampf(energy + dt * (-0.28 if boost else 0.12), 0.0, 1.0)
	speed = move_toward(speed, want, dt * (420.0 if boost else 170.0))
	strafe = move_toward(strafe, side_want * 130.0, dt * 380.0)
	roll = lerpf(roll, clampf(turning * 1.3, -0.9, 0.9) - strafe * 0.004, minf(1.0, dt * 4.0))
	var vel := -_facing.z * speed + _facing.x * strafe + battle.terrain.pull(pos) * 2.0
	var next := pos + vel * dt
	next = _collide(pos, next)
	var flat := Vector2(next.x, next.z)
	warn = ""
	if flat.length() > LIMIT - 900.0:
		warn = "Du verlässt das Schlachtfeld"
		if flat.length() > LIMIT:
			next.x = flat.normalized().x * LIMIT
			next.z = flat.normalized().y * LIMIT
	next.y = clampf(next.y, -1500.0, 1500.0)
	pos = next
	squad.me.pos = pos
	squad.me.vel = vel
	(battle as CareerBattle).pilot_at = pos


## Rümpfe, Felsen und Minen sind fest. Wer dagegen fliegt, prallt ab und nimmt Schaden.
func _collide(a: Vector3, b: Vector3) -> Vector3:
	var d := (b - a).normalized()
	var probe := b + d * 9.0
	for s in battle.ships:
		if not s.visible or s.state in [Ship.St.RESERVE, Ship.St.GONE, Ship.St.JUMP_IN] or s.position.distance_to(b) > s.length * 0.75 + 40.0:
			continue
		var inv := s.global_transform.affine_inverse()
		var hit := GunShots.mesh_of(s).intersect_segment(inv * a, inv * probe)
		if hit.is_empty():
			continue
		var n := (s.global_basis.orthonormalized() * (hit.normal as Vector3)).normalized()
		if n.dot(d) > 0.0:
			n = -n
		return _bounce(a, d, n)
	var free := battle.terrain.clear_of(b, 12.0)
	if free != b and absf(b.y) < 420.0:
		for o in battle.terrain.rocks:
			var v: Vector3 = b - (o.pos as Vector3)
			if v.length() < float(o.r) + 12.0:
				return _bounce(a, d, v.normalized())
	var mine := (battle as CareerBattle).mines.hit(a, probe)
	if mine >= 0:
		(battle as CareerBattle).mines.blow(mine)
		squad.me.hp -= 160.0
	return b


func _bounce(at: Vector3, d: Vector3, n: Vector3) -> Vector3:
	squad.me.hp -= 25.0 + speed * 0.22
	shake = 1.0
	speed = 70.0
	var out := (d.slide(n) + n * 0.7).normalized()
	aim_yaw = atan2(-out.x, -out.z)
	aim_pitch = clampf(asin(clampf(out.y, -1.0, 1.0)), -1.2, 1.2)
	_facing = _facing.slerp(Basis.from_euler(Vector3(aim_pitch, aim_yaw, 0)), 0.5).orthonormalized()
	battle.sound.ui("hit", -4.0)
	return at + n * 7.0


## Treffer kommen über die Staffel herein (Flugabwehr und feindliche Jäger). Tempo und Haken helfen.
func _take_damage(dt: float) -> void:
	var lost := hp - squad.me.hp
	if lost > 0.0:
		var luck := 0.55 * clampf(1.35 - speed / 420.0 - absf(strafe) / 400.0, 0.3, 1.0) if lost < 20.0 else 1.0
		hp -= lost * luck
		shake = minf(1.0, shake + lost * 0.02)
		_calm = 0.0
		battle.flagship_hit.emit(0.0)
		if lost > 4.0:
			battle.sound.ui("hit", -14.0)
	else:
		_calm += dt
		if _calm > 4.0:
			hp = minf(max_hp, hp + max_hp * 0.07 * dt)
	if not battle.terrain.hole.is_empty() and pos.distance_to(battle.terrain.hole.pos) < float(battle.terrain.hole.r) + 40.0:
		hp -= 200.0 * dt
	squad.me.hp = hp


## Nahe am Mutterschiff wird im Vorbeiflug repariert und nachgeladen.
func _supply(dt: float) -> void:
	if not home.alive() or pos.distance_to(home.position) > REARM + home.length * 0.5:
		return
	hp = minf(max_hp, hp + 28.0 * dt)
	squad.me.hp = hp
	if rockets < int(CareerDB.FIGHTER.rockets):
		_refit += dt
		if _refit > 1.2:
			_refit = 0.0
			rockets += 1
			battle.sound.ui("order", -14.0)


func _shot_down() -> void:
	battle.fx.explosion(pos, 30.0)
	battle.sound.play_at("boom", pos, 4.0)
	squad.me.hp = 0.0
	(battle.fighters as CareerFighters).hidden = null
	squad.me = null
	squad.with_me = false
	lives -= 1
	shake = 1.0
	trigger = false
	if lives <= 0:
		down = 1e9
		(battle as CareerBattle).pilot_lost("Du wurdest abgeschossen, Ersatzmaschinen gibt es keine mehr.")
	else:
		down = 5.0
		battle.radio.emit(squad.call_sign, CareerDB.SIDES[battle.factions[0]].eject, squad.color)


## Nach dem Abschuss startet eine neue Maschine vom Mutterschiff. Bis dahin sieht man von oben zu.
func _wait_for_next(dt: float) -> void:
	down -= dt
	if home.alive():
		cam.global_position = home.position + Vector3(home.length * 0.8, home.length * 0.55, home.length * 0.9)
		cam.look_at(home.position)
	if down <= 0.0 and home.alive():
		down = 0.0
		var old := squad
		_launch()
		for c in old.crafts:                     # Überlebende schließen sich an
			if squad.crafts.size() < 9:
				squad.crafts.insert(0, c)
		old.crafts.clear()


func _seat() -> void:
	var q := shake * shake * 0.05
	global_transform = Transform3D(_facing * Basis(Vector3.BACK, roll * 0.55), pos)
	cam.transform = Transform3D(Basis.from_euler(Vector3(randf_range(-q, q) * 0.4, randf_range(-q, q) * 0.4, 0)), Vector3(randf_range(-q, q), randf_range(-q, q), 0))
	cam.fov = lerpf(cam.fov, 78.0 + 14.0 * clampf((speed - SPEED_MAX) / 240.0, 0.0, 1.0), 0.1)
	if _stick:
		_stick.rotation = Vector3((aim_pitch - _facing.get_euler().x) * 0.5, 0, wrapf(aim_yaw - _facing.get_euler().y, -PI, PI) * 0.6)
		_throttle.rotation.x = lerpf(0.4, -0.5, clampf(speed / SPEED_MAX, 0.0, 1.0))


# --- Cockpit ---------------------------------------------------------------------

func _cockpit() -> void:
	# Kanzelrahmen: zwei Holme nach vorn, ein Bogen über dem Kopf
	for s: float in [-1.0, 1.0]:
		_beam("frame", Vector3(s * 0.86, -0.46, 0.5), Vector3(s * 0.44, -0.36, -1.55), 0.10, 0.10)
		_beam("frame", Vector3(s * 0.44, -0.36, -1.55), Vector3(s * 0.40, 0.62, -0.62), 0.045, 0.06)
		_beam("frame", Vector3(s * 0.40, 0.62, -0.62), Vector3(s * 0.46, 0.70, 0.6), 0.05, 0.05)
		_beam("frame", Vector3(s * 0.86, -0.46, 0.05), Vector3(s * 0.43, 0.66, 0.0), 0.05, 0.07)
		_glass(Vector3(s * 0.86, -0.46, 0.5), Vector3(s * 0.44, -0.36, -1.55), Vector3(s * 0.40, 0.62, -0.62), Vector3(s * 0.46, 0.70, 0.6))
		_box("wall", Vector3(s * 0.82, -0.72, -0.2), Vector3(0.22, 0.5, 1.7), Vector3(0, s * 0.18, 0), 0.05)
		# Seitenkonsole mit Schaltern
		_box("frame", Vector3(s * 0.62, -0.60, -0.45), Vector3(0.26, 0.10, 0.8), Vector3(0.12, 0, s * 0.18), 0.03)
		for k in 6:
			_box("trim", Vector3(s * (0.57 + 0.07 * (k % 2)), -0.545, -0.72 + 0.09 * (k / 2)), Vector3(0.022, 0.035, 0.022), Vector3(0.3, 0, 0), 0.006)
		_screen(Vector3(s * 0.33, -0.474, -0.881), Vector2(0.27, 0.21), Vector3(-0.5, 0, 0), 3 if s < 0.0 else 0)
	_beam("frame", Vector3(-0.44, -0.36, -1.55), Vector3(0.44, -0.36, -1.55), 0.08, 0.08)
	_beam("frame", Vector3(-0.40, 0.62, -0.62), Vector3(0.40, 0.62, -0.62), 0.05, 0.05)
	_glass(Vector3(-0.44, -0.36, -1.55), Vector3(0.44, -0.36, -1.55), Vector3(0.40, 0.62, -0.62), Vector3(-0.40, 0.62, -0.62))
	# Instrumentenbrett mit Blendschutz
	_box("frame", Vector3(0, -0.55, -1.02), Vector3(1.06, 0.30, 0.30), Vector3(-0.5, 0, 0), 0.05)
	_box("seat", Vector3(0, -0.385, -1.10), Vector3(1.02, 0.035, 0.36), Vector3(0.10, 0, 0), 0.015)
	_screen(Vector3(0, -0.474, -0.881), Vector2(0.30, 0.21), Vector3(-0.5, 0, 0), 1)
	_box("trim", Vector3(0, -0.40, -1.5), Vector3(0.5, 0.05, 0.3), Vector3(0.05, 0, 0), 0.02)
	_box("frame", Vector3(0, -1.0, 0.1), Vector3(1.7, 0.16, 2.2), Vector3.ZERO, 0.04)
	_box("seat", Vector3(0, -0.1, 0.55), Vector3(0.7, 1.4, 0.16), Vector3(0.12, 0, 0), 0.06)
	# Knüppel und Schubhebel
	_stick = Node3D.new()
	_stick.position = Vector3(0.0, -0.92, -0.55)
	add_child(_stick)
	_throttle = Node3D.new()
	_throttle.position = Vector3(-0.58, -0.58, -0.35)
	add_child(_throttle)
	for d: Array in [[_stick, "trim", Vector3(0, 0.12, 0), Vector3(0.035, 0.26, 0.035)], [_stick, "seat", Vector3(0, 0.29, 0), Vector3(0.055, 0.14, 0.065)],
			[_throttle, "trim", Vector3(0, 0.05, 0), Vector3(0.025, 0.14, 0.03)], [_throttle, "seat", Vector3(0, 0.13, 0), Vector3(0.10, 0.045, 0.05)]]:
		var m := _box(d[1], d[2], d[3], Vector3.ZERO, 0.014)
		remove_child(m)
		(d[0] as Node3D).add_child(m)
	# Nase mit Geschützläufen, durch die Scheibe zu sehen
	_box("trim", Vector3(0, -0.92, -2.9), Vector3(0.9, 0.34, 2.6), Vector3(0.10, 0, 0), 0.14)
	for d: Array in [[Vector3(-0.5, 0.3, 0.2), 1.5], [Vector3(0.5, 0.3, 0.2), 1.5]]:
		var l := OmniLight3D.new()
		l.position = d[0]
		l.light_color = Color(0.75, 0.86, 1.0)
		l.light_energy = d[1]
		l.omni_range = 4.0
		l.light_cull_mask = 2
		add_child(l)
