class_name GunView
extends Bridge
## Ego-Perspektive in einem Geschützturm. Maus zielt, die Sicht bleibt stabil, auch wenn das Schiff dreht.
## Ersetzt in der Kampagne die Brücke, deshalb dieselben Funktionen.

const ARC := 2.2                        # Schwenkbereich nach beiden Seiten ab der Bordwand
const EASE := 0.35

var gun: Dictionary
var trigger := false
var zoomed := false
var turrets: Array[int] = []            # Indizes in ship.mounts
var at := 0
var heat := 0.0
var overheated := false
var cd := 0.0
var special_cd := 0.0
var burst := 0.0                        # Restzeit Schnellfeuer
var pierce := 0                         # Schüsse Panzerbrecher
var flash := 0.0                        # Trefferanzeige
var flash_kind := ""
var damage := 1.0
var cooling := 1.0
var all_dead := 0.0                     # Wartezeit, bis die Technik ein Geschütz geflickt hat
var _kick := 0.0
var _barrel := 0
var _head := 0.0                        # Blickrichtung in der Welt
var _cradle: Node3D
var _tubes: Array[Node3D] = []


func setup(b: Battle, own: Ship = null) -> void:
	battle = b
	ship = b.flagship if b else own
	var career := b as CareerBattle
	gun = CareerDB.GUNS[career.data.gun]
	damage = 1.0 + 0.08 * int(career.data.skills.waffen)
	cooling = 1.0 + 0.08 * int(career.data.skills.technik)
	for i in ship.mounts.size():
		if ship.mounts[i].kind == gun.mount:
			turrets.append(i)
	cam = Camera3D.new()
	cam.fov = 64.0
	cam.near = 0.06
	cam.far = 150000.0
	_materials()
	add_child(cam)
	_cabin()
	_own_layer(self)
	career.shots.struck.connect(func(kind: String) -> void:
		flash = 1.0
		flash_kind = kind)
	battle.flagship_hit.connect(func(a: float) -> void: shake = minf(1.0, shake + a / 320.0))
	# Beginnt an der Seite, die dem Feind näher ist, möglichst weit vorn.
	var foe := battle.enemy_flagship.position if battle.enemy_flagship else ship.position + ship.forward() * 1000.0
	at = _best_turret(foe)
	_take(at)
	_head = atan2(-(foe - ship.position).x, -(foe - ship.position).z)


func mount() -> Dictionary:
	return ship.mounts[turrets[at]]


func _best_turret(world: Vector3) -> int:
	var l := ship.global_basis.orthonormalized().inverse() * (world - ship.position).normalized()
	var best := 0
	var score := -INF
	for i in turrets.size():
		var m: Dictionary = ship.mounts[turrets[i]]
		var s := l.dot(m.dir) - (4.0 if m.has("dead") else 0.0) - 0.0004 * (m.pos as Vector3).z
		if s > score:
			score = s
			best = i
	return best


func _take(i: int) -> void:
	for k in turrets:
		var m: Dictionary = ship.mounts[k]
		if m.node:
			(m.node as Node3D).visible = not m.has("dead")
	for n in ship.visual.big_guns:
		n.visible = false                      # die großen Geschütze stünden sonst im Bild
	at = i
	var m := mount()
	if m.node:
		(m.node as Node3D).visible = false     # wir sitzen darin
	# Der Sitz liegt etwas über dem Turm, damit Aufbauten die Sicht nicht versperren.
	position = m.pos
	position.y = maxf(position.y + clampf(ship.length * 0.004, 1.0, 3.0), ship.half_size.y * 0.6)
	cd = 0.35


## Taste E: Geschütz auf der Seite, auf die man gerade schaut oder schauen will.
func next_turret() -> void:
	var here: Vector3 = mount().dir
	var order := range(1, turrets.size())
	for k: int in order:                       # erst die andere Bordseite
		var i := (at + k) % turrets.size()
		var m: Dictionary = ship.mounts[turrets[i]]
		if not m.has("dead") and signf((m.dir as Vector3).x) != signf(here.x):
			_take(i)
			_head = ship.rotation.y + _out_yaw()
			return
	for k: int in order:
		var i := (at + k) % turrets.size()
		if not ship.mounts[turrets[i]].has("dead"):
			_take(i)
			return


func _out_yaw() -> float:
	var d: Vector3 = mount().dir
	return atan2(-signf(d.x), -0.0001)


func look(rel: Vector2) -> void:
	var k := 0.0022 * float(Settings.value("spiel/maus")) * (0.3 if zoomed else 1.0)
	_head -= rel.x * k
	pitch = clampf(pitch - rel.y * k, -0.42, 1.3)


func walk(_dt: float) -> void:
	pass


func show_speaker(_id: String, _color: Color, _talking: float) -> void:
	pass


func aim_dir() -> Vector3:
	return -cam.global_basis.z.normalized()


## Kann dieses Geschütz den Punkt überhaupt anvisieren?
func covers(world: Vector3) -> bool:
	var l := ship.global_basis.orthonormalized().inverse() * (world - ship.position)
	return absf(wrapf(atan2(-l.x, -l.z) - _out_yaw(), -PI, PI)) < ARC


func special() -> void:
	if special_cd > 0.0 or all_dead > 0.0:
		return
	var b := battle as CareerBattle
	match str(gun.special):
		"Schnellfeuer":
			burst = 6.0
			heat = 0.0
			overheated = false
		"Panzerbrecher":
			pierce = 3
		"Lenktorpedos":
			b.refresh_focus()
			if b.focus == null:
				return
			for i in 4:
				b.after(i * 0.25, func() -> void:
					if b.focus and b.focus.alive() and ship.alive():
						b.shots.rocket(cam.global_position + aim_dir() * 14.0 + cam.global_basis.x * (i - 1.5) * 3.0, (aim_dir() + Vector3.UP * 0.12).normalized(), 420.0 * damage, b.focus, b.focus_part))
	special_cd = gun.special_cd
	battle.sound.ui("order")


func _fire() -> void:
	var b := battle as CareerBattle
	var tube := _tubes[_barrel % _tubes.size()]
	_barrel += 1
	var muzzle := tube.global_transform * Vector3(0, 0, -7.2)
	var goal := cam.global_position + aim_dir() * _range_ahead()
	var dir := (goal - muzzle).normalized()
	b.shots.fire(muzzle, dir * float(gun.speed), float(gun.dmg) * damage, gun.size, gun.splash, pierce > 0)
	pierce = maxi(0, pierce - 1)
	battle.fx.muzzle(muzzle, ShipDB.FACTIONS[ship.faction].bolt, 0.06 + 0.025 * float(gun.size))
	battle.sound.shot(gun.mount, muzzle, true)
	tube.position.z = EASE * float(gun.bore) * 6.0
	_kick = minf(1.0, _kick + 0.12 * float(gun.size))
	cd = float(gun.reload) * (0.5 if burst > 0.0 else 1.0)
	if burst <= 0.0:
		heat += float(gun.heat)
		if heat >= 1.0:
			heat = 1.0
			overheated = true
			battle.sound.ui("alarm", -14.0)


## Entfernung, auf die sich Rohre und Fadenkreuz treffen.
func _range_ahead() -> float:
	var f := (battle as CareerBattle).focus
	return clampf(cam.global_position.distance_to(f.position), 300.0, 3000.0) if f and f.alive() else 1400.0


func step(dt: float) -> void:
	shake = maxf(0.0, shake - dt * 1.6)
	flash = maxf(0.0, flash - dt * 4.0)
	_kick = maxf(0.0, _kick - dt * 5.0)
	special_cd = maxf(0.0, special_cd - dt)
	burst = maxf(0.0, burst - dt)
	cd -= dt
	heat = maxf(0.0, heat - float(gun.cool) * cooling * dt * (1.0 if cd < -0.15 or overheated else 0.25))
	if overheated and heat < 0.25:
		overheated = false
	_damage_control(dt)
	# Blick im Schwenkbereich halten, auch wenn das Schiff darunter wegdreht.
	var out := _out_yaw()
	var local := clampf(wrapf(_head - ship.rotation.y - out, -PI, PI), -ARC, ARC)
	_head = ship.rotation.y + out + local
	yaw = out + local
	rotation = Vector3(0, yaw, 0)
	var q := shake * shake * 0.05 + _kick * 0.004
	cam.rotation = Vector3(pitch + _kick * 0.012, randf_range(-q, q) * 0.4, randf_range(-q, q) * 0.4 - ship.rotation.z * 0.5)
	cam.position = Vector3(randf_range(-q, q), randf_range(-q, q), 0.0)
	cam.fov = lerpf(cam.fov, 22.0 if zoomed else 64.0, minf(1.0, dt * 12.0)) if dt > 0.0 else cam.fov
	_cradle.rotation.x = pitch
	for t in _tubes:
		t.position.z = lerpf(t.position.z, 0.0, minf(1.0, dt * 7.0))
	for m: Dictionary in [mount()]:
		m.cd = 9.0                         # dieses Geschütz feuert nur der Spieler
	(battle as CareerBattle).refresh_focus()
	if trigger and cd <= 0.0 and not overheated and all_dead <= 0.0 and dt > 0.0 and ship.alive():
		_fire()
	var hot := clampf(heat * 1.2 - 0.2, 0.0, 1.0)
	strips.albedo_color = Color(1.2, 1.1, 0.95).lerp(Color(2.6, 0.4, 0.12), hot)


## Ein zerstörtes Geschütz tauscht man gegen das nächste heile, sonst flickt die Technik eines.
func _damage_control(dt: float) -> void:
	if all_dead > 0.0:
		all_dead -= dt
		if all_dead <= 0.0:
			for id: String in ship.parts:
				var p: Dictionary = ship.parts[id]
				if turrets[at] in p.mounts and p.hp <= 0.0:
					p.hp = p.max * 0.6
					ship._part_switch(p, true)
			mount().erase("dead")
			_take(at)
			battle.crew("technik", "Dein Geschütz läuft wieder. Halt drauf!")
		return
	if not mount().has("dead"):
		return
	shake = 1.0
	for i in turrets.size():
		if not ship.mounts[turrets[i]].has("dead"):
			battle.crew("technik", "Turm zerstört! Rüber zum nächsten Geschütz!")
			_take(_best_turret(cam.global_position + aim_dir() * 1000.0))
			return
	all_dead = 12.0
	battle.crew("technik", "Alle Türme sind hin! Gib uns zwölf Sekunden!")


# --- Kabine ---------------------------------------------------------------------

func _cabin() -> void:
	# Fensterrahmen: unten breit, oben schmal, mit schrägen Seitenflügeln
	var lo: Array[Vector3] = [Vector3(-2.1, -1.05, 0.9), Vector3(-1.75, -1.05, -1.0), Vector3(-0.85, -1.05, -1.75), Vector3(0.85, -1.05, -1.75), Vector3(1.75, -1.05, -1.0), Vector3(2.1, -1.05, 0.9)]
	var hi: Array[Vector3] = [Vector3(-1.55, 1.25, 0.9), Vector3(-1.3, 1.25, -0.5), Vector3(-0.62, 1.32, -1.0), Vector3(0.62, 1.32, -1.0), Vector3(1.3, 1.25, -0.5), Vector3(1.55, 1.25, 0.9)]
	for i in 5:
		_beam("frame", lo[i], lo[i + 1], 0.16, 0.12)
		_beam("frame", hi[i], hi[i + 1], 0.12, 0.12)
		_glass(lo[i], lo[i + 1], hi[i + 1], hi[i])
	for i in 6:
		_beam("frame", lo[i], hi[i], 0.045 if i in [2, 3] else 0.09, 0.09)
	_box("wall", Vector3(0, 1.42, 0.3), Vector3(3.0, 0.2, 2.6), Vector3.ZERO, 0.05)
	_box("wall", Vector3(0, 0.1, 1.5), Vector3(4.0, 2.8, 0.2), Vector3.ZERO, 0.05)
	_box("frame", Vector3(0, -1.75, 0.2), Vector3(4.2, 0.3, 3.4), Vector3.ZERO, 0.08)
	for s: float in [-1.0, 1.0]:
		_box("wall", Vector3(s * 1.95, -1.4, -0.1), Vector3(0.35, 0.7, 2.3), Vector3.ZERO, 0.06)
		_strip(Vector3(s * 1.2, 1.30, 0.2), Vector3(0.04, 0.02, 1.8))
		# Seitenpulte mit Anzeigen
		_box("frame", Vector3(s * 1.22, -1.06, -0.62), Vector3(0.78, 0.12, 0.62), Vector3(0.45, s * -0.5, 0), 0.04)
		_screen(Vector3(s * 1.2, -0.975, -0.60), Vector2(0.62, 0.42), Vector3(-PI * 0.5 + 0.45, s * -0.5, 0), 0 if s < 0.0 else 3)
		for k in 4:                               # Kabelbündel zum Verschluss
			_beam("seat", Vector3(s * (0.55 + k * 0.07), -1.6, -0.2), Vector3(s * (0.42 + k * 0.05), -1.35, -1.5), 0.045, 0.045)
	_cradle = Node3D.new()
	add_child(_cradle)
	var bore: float = gun.bore
	var n: int = gun.barrels
	var gap := bore * 3.4 + 0.25
	var root := Node3D.new()                     # Rohre liegen unter der Blicklinie
	root.position = Vector3(0, -0.95 - bore * 0.9, -0.9)
	_cradle.add_child(root)
	_into(root, _box("frame", Vector3(0, 0, -0.3), Vector3(gap * n + 0.3, bore * 2.0 + 0.36, 1.5), Vector3.ZERO, 0.09))
	# Verschluss: je Rohr ein Gehäuse mit Rippen, dazwischen Leitungen, vorn ein Joch
	var top := bore + 0.18
	for i in n:
		var x := (i - (n - 1) * 0.5) * gap
		_into(root, _box("wall", Vector3(x, top + 0.03, -0.42), Vector3(gap * 0.62, 0.10, 1.05), Vector3.ZERO, 0.04))
		for k in 7:
			_into(root, _box("frame", Vector3(x, top + 0.085, -0.86 + k * 0.10), Vector3(gap * 0.50, 0.045, 0.035), Vector3.ZERO, 0.012))
		_into(root, _box("trim", Vector3(x, top + 0.10, -0.06), Vector3(gap * 0.34, 0.07, 0.13), Vector3.ZERO, 0.03))
		for s: float in [-1.0, 1.0]:
			_into(root, _box("seat", Vector3(x + s * gap * 0.38, top + 0.03, -0.3), Vector3(0.05, 0.05, 1.4), Vector3.ZERO, 0.02))
			for k in 4:
				_into(root, _box("trim", Vector3(x + s * gap * 0.27, top + 0.09, -0.88 + k * 0.29), Vector3(0.035, 0.03, 0.035), Vector3.ZERO, 0.012))
	_into(root, _box("trim", Vector3(0, top + 0.02, -1.02), Vector3(gap * n + 0.2, 0.16, 0.12), Vector3.ZERO, 0.04))
	for i in n:
		var x := (i - (n - 1) * 0.5) * gap
		var tube := Node3D.new()
		tube.position.x = x
		root.add_child(tube)
		for p: Array in [[bore, bore * 0.92, 6.4, -3.8, "trim"], [bore * 1.55, bore * 1.45, 1.8, -1.6, "frame"], [bore * 1.35, bore * 1.35, bore * 2.6, -6.9, "frame"],
				[bore * 1.2, bore * 1.2, 0.12, -3.0, "frame"], [bore * 1.2, bore * 1.2, 0.12, -4.4, "frame"], [bore * 1.2, bore * 1.2, 0.12, -5.6, "frame"]]:
			var c := CylinderMesh.new()
			c.top_radius = p[1]
			c.bottom_radius = p[0]
			c.height = p[2]
			c.radial_segments = 32
			var m := MeshInstance3D.new()
			m.mesh = c
			m.material_override = mats[p[4]]
			m.rotation.x = -PI * 0.5
			m.position.z = p[3]
			tube.add_child(m)
		_tubes.append(tube)
	for d: Array in [[Vector3(-1.1, 1.0, 0.5), 3.2], [Vector3(1.1, 1.0, 0.5), 3.2]]:
		var l := OmniLight3D.new()
		l.position = d[0]
		l.light_color = Color(1.0, 0.88, 0.74)
		l.light_energy = d[1]
		l.omni_range = 6.0
		l.light_cull_mask = 2
		add_child(l)
		room_lights.append(l)


func _into(root: Node3D, m: MeshInstance3D) -> void:
	remove_child(m)
	root.add_child(m)
