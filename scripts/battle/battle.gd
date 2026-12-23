class_name Battle
extends Node3D
## Die Schlacht: Flotten, Befehle, Funk, Eingriffsgruppen und Siegbedingungen.
## Läuft auch ohne Fenster, damit sie automatisch getestet werden kann.

signal radio(speaker: String, text: String, color: Color)
signal flagship_hit(amount: float)
signal finished(victory: bool, reason: String)

const CREW := {
	"steuer": ["Steuer · Ltn. Haas", Color(0.75, 0.88, 1.0)],
	"waffen": ["Waffen · Ltn. Moreau", Color(0.75, 0.88, 1.0)],
	"technik": ["Technik · Chief Adeyemi", Color(0.75, 0.88, 1.0)],
	"sensorik": ["Sensorik · Fhr. Tanaka", Color(0.75, 0.88, 1.0)],
	"funk": ["Funk · Fhr. Weiss", Color(0.75, 0.88, 1.0)],
}
const GROUP_LABEL := {"alpha": "Alpha", "beta": "Beta"}
const JUMP_CHARGE := 6.0

var ships: Array[Ship] = []
var captains: Array[Captain] = []
var flagship: Ship
var enemy_flagship: Ship
var projectiles: Projectiles
var fx: Fx
var sound: Sound
var difficulty := 1
var running := false
var over := false
var time := 0.0
## Gesetzt, wenn die Schlacht von der Galaxiekarte kommt: {title, planet, seed, player, enemy}.
## player und enemy: {faction, mods, ships}, Schiffe wie in ShipDB.PLAYER_FLEET.
var campaign := {}
var player_list: Array = ShipDB.PLAYER_FLEET
var factions: Array[String] = ["union", "dominion"]
var groups := {
	"alpha": {"pos": Vector3(-2300, 0, -2000), "yaw": -PI * 0.5, "state": "bereit", "t": 0.0},
	"beta": {"pos": Vector3(2300, 0, -2000), "yaw": PI * 0.5, "state": "bereit", "t": 0.0},
}
var requests: Array[Dictionary] = []
var repair_cd := 0.0
var _timers: Array[Dictionary] = []
var _enemy_engaged := false
var _scan := 0.0
var _said_hull := {}


func _init() -> void:
	projectiles = Projectiles.new()
	projectiles.battle = self
	fx = Fx.new()
	fx.battle = self
	sound = Sound.new()
	add_child(projectiles)
	add_child(fx)
	add_child(sound)


func create_fleets() -> void:
	var enemies: Array = ShipDB.ENEMY_FLEET + ShipDB.ENEMY_EXTRA[difficulty]
	if not campaign.is_empty():
		player_list = campaign.player.ships
		enemies = campaign.enemy.ships
		factions = [campaign.player.faction, campaign.enemy.faction]
	for i in player_list.size():
		var info: Dictionary = player_list[i]
		var s := _spawn(info, 0, factions[0], i)
		if info.captain != "":
			s.captain = Captain.new(info.captain, s, self, info)
			captains.append(s.captain)
	flagship = ships[0]
	flagship.is_flagship = true
	var first_enemy := ships.size()
	for i in enemies.size():
		_spawn(enemies[i], 1, factions[1], i)
	enemy_flagship = ships[first_enemy]


func _spawn(info: Dictionary, side: int, faction: String, idx: int) -> Ship:
	var s := Ship.new()
	add_child(s)
	s.setup(self, info, side, faction)
	if not campaign.is_empty():
		s.apply_mods((campaign.player if side == 0 else campaign.enemy).mods, info.hull)
	# Leichte Höhenstaffelung gegen Kollisionen und für mehr Tiefe im Bild.
	s.base_y = 0.0 if idx == 0 else (float((idx * 37) % 5) - 2.0) * 55.0
	s.position.y = s.base_y
	ships.append(s)
	return s


func start() -> void:
	running = true
	for s in ships:
		if s.group != "":
			s.state = Ship.St.RESERVE
			s.visible = false
		var lead := leader(s.side)
		s.formation = lead.basis.inverse() * (s.position - lead.position)
		s.formation.y = 0
		if s != lead:
			s.give_order("folgen")
		else:
			s.give_order("angriff")
	flagship.helm = "manuell"
	flagship.throttle = 0.5
	for m in flagship.mounts:
		if m.kind == "torpedo":
			m.cd = 0.0
	crew("sensorik", "Feindverband voraus. %d Kontakte, der größte ist ein%s %s." % [enemies_of(0).size(),
		"e" if enemy_flagship.cls == "fregatte" else "", enemy_flagship.spec.label])
	after(5.0, func() -> void: crew("waffen", "Alle Geschütze besetzt. Warte auf Ihre Zielvorgabe, Admiral."))


func after(seconds: float, what: Callable) -> void:
	_timers.append({"t": seconds, "call": what})


func crew(post: String, text: String) -> void:
	radio.emit(CREW[post][0], text, CREW[post][1])


# --- Ablauf -----------------------------------------------------------------

func step(dt: float) -> void:
	if not running:
		return
	time += dt
	repair_cd = maxf(0.0, repair_cd - dt)
	for t in _timers.duplicate():
		t.t -= dt
		if t.t <= 0.0:
			_timers.erase(t)
			t.call.call()
	for s in ships:
		if s.state != Ship.St.RESERVE and s.state != Ship.St.GONE:
			s.step(dt)
	for c in captains:
		c.step(dt)
	projectiles.step(dt)
	fx.step(dt)
	_step_groups(dt)
	_step_enemy()
	_step_requests(dt)
	_step_crew(dt)


func _step_groups(dt: float) -> void:
	for id: String in groups:
		var g: Dictionary = groups[id]
		if g.state != "laedt":
			continue
		g.t -= dt
		if g.t <= 0.0:
			g.state = "da"
			var list := group_ships(id)
			for i in list.size():
				var s := list[i]
				var b := Basis(Vector3.UP, g.yaw)
				var spread := (float(i) - (list.size() - 1) * 0.5) * 480.0
				var p: Vector3 = g.pos + b.x * spread
				p.y = s.base_y
				after(0.35 * i, _arrive.bind(s, p, float(g.yaw)))
			after(1.5, _alarm_enemy.bind(g.pos))


func _arrive(s: Ship, p: Vector3, yaw: float) -> void:
	s.jump_in(p, yaw)
	fx.hyper_flash(p, s.length)
	sound.play_at("hyper", p, 6.0)
	after(0.8, func() -> void:
		if s.state != Ship.St.ACTIVE:
			return
		s.give_order("angriff", pick_target(s))
		if s.captain:
			s.captain.say("jump", [], true))


## Der Feind reagiert auf eine Flanke, aber nur mit den nächsten Schiffen.
func _alarm_enemy(pos: Vector3) -> void:
	crew("funk", "Eingriffsgruppe ist eingetroffen!")
	for s in enemies_of(0):
		if s != enemy_flagship and s.position.distance_to(pos) < 1400.0 and randf() < 0.6:
			s.target = nearest_enemy(s)
			s.retarget_cd = 12.0


func _step_enemy() -> void:
	if _enemy_engaged:
		return
	for s in enemies_of(0):
		var e := nearest_enemy(s)
		if e and s.distance_to(e) < 2500.0:
			_enemy_engaged = true
	if _enemy_engaged:
		for s in enemies_of(0):
			if s != enemy_flagship:
				s.give_order("angriff", pick_target(s))
				if s.cls == "fregatte" and randf() < 0.5:
					s.give_order("flanke", s.target)


func _step_requests(dt: float) -> void:
	if requests.is_empty():
		return
	var r: Dictionary = requests[0]
	var s: Ship = r.captain.ship
	if s.state != Ship.St.ACTIVE:
		requests.pop_front()
		return
	r.t -= dt
	if r.t <= 0.0:
		answer(false)


func _step_crew(dt: float) -> void:
	# Die eigene Sensorik sucht ebenfalls nach der Schwachstelle des Ziels.
	var t := flagship.target
	if t and t.alive() and not t.weak_known and flagship.distance_to(t) < 2600.0:
		_scan += dt
		if _scan > 30.0:
			_scan = 0.0
			t.weak_known = true
			crew("sensorik", "Schwachstelle der %s gefunden: %s! Mit R anvisieren." % [t.ship_name, ShipDB.SUB_LABEL[t.weak_sub]])
	for limit: float in [0.7, 0.45, 0.2]:
		if flagship.hull < flagship.max_hull * limit and not _said_hull.has(limit):
			_said_hull[limit] = true
			crew("technik", "Rumpf bei %d Prozent! %s" % [int(100.0 * flagship.hull / flagship.max_hull),
				"Mit L schicke ich Reparaturtrupps los." if limit > 0.3 else "Lange hält sie das nicht mehr aus!"])


# --- Abfragen ---------------------------------------------------------------

func enemies_of(side: int) -> Array[Ship]:
	var out: Array[Ship] = []
	for s in ships:
		if s.side != side and s.alive():
			out.append(s)
	return out


func leader(side: int) -> Ship:
	var l := flagship if side == 0 else enemy_flagship
	return l if l and l.alive() else null


func nearest_enemy(s: Ship) -> Ship:
	var best: Ship = null
	var bd := INF
	for e in enemies_of(s.side):
		var d := s.distance_to(e)
		if d < bd:
			bd = d
			best = e
	return best


func pick_target(s: Ship) -> Ship:
	var best: Ship = null
	var bs := INF
	for e in enemies_of(s.side):
		var score := s.distance_to(e) * randf_range(0.8, 1.25)
		score *= 0.65 + 0.35 * e.hull / e.max_hull
		if s.cls == "fregatte" and e.cls == "schlachtschiff":
			score *= 1.35
		if s.side == 1 and e.is_flagship:
			score *= 0.92
		if score < bs:
			bs = score
			best = e
	return best


func avoidance(s: Ship) -> Vector3:
	var out := Vector3.ZERO
	for o in ships:
		if o == s or o.state in [Ship.St.RESERVE, Ship.St.GONE, Ship.St.JUMP_IN]:
			continue
		var d := s.position - o.position
		d.y = 0
		var r := (s.length + o.length) * 0.62
		var l := d.length()
		if l < r and l > 1.0:
			out += d / l * (1.0 - l / r) * 2.6
	return out


func group_ships(id: String) -> Array[Ship]:
	var out: Array[Ship] = []
	for s in ships:
		if s.group == id:
			out.append(s)
	return out


# --- Befehle des Spielers -----------------------------------------------------

func call_group(id: String) -> void:
	var g: Dictionary = groups[id]
	var label: String = GROUP_LABEL[id]
	if group_ships(id).is_empty():
		crew("funk", "Eingriffsgruppe %s hat keine Schiffe." % label)
	elif g.state == "bereit":
		g.state = "laedt"
		g.t = JUMP_CHARGE
		crew("funk", "Eingriffsgruppe %s bestätigt. Sprung in %d Sekunden." % [label, int(JUMP_CHARGE)])
		sound.ui("order")


func order_ships(list: Array[Ship], type: String, tgt: Ship = null, pos := Vector3.ZERO) -> void:
	var spoken := false
	for i in list.size():
		var s := list[i]
		if s.state != Ship.St.ACTIVE or s.is_flagship:
			continue
		if s.captain and not s.captain.accept_order(type):
			continue
		var p := pos
		if type == "bewegen" and list.size() > 1:
			var line_dir := (pos - s.position).cross(Vector3.UP).normalized()
			p += line_dir * (i - (list.size() - 1) * 0.5) * 420.0
		s.give_order(type, tgt, p)
		if s.captain and not spoken:
			spoken = true
			s.captain.say("ack", [], true)
	sound.ui("order")


func focus_all(t: Ship) -> void:
	if not t.alive():
		return
	for s in ships:
		if s.side == 0 and s.state == Ship.St.ACTIVE:
			s.target = t
			s.target_sub = t.weak_sub
			s.retarget_cd = 40.0
			if not s.is_flagship and s.order.type != "decken":
				s.give_order("angriff", t)
				s.retarget_cd = 40.0
	crew("waffen", "Alle Schiffe feuern auf %s der %s!" % [ShipDB.SUB_LABEL[t.weak_sub], t.ship_name])


func ask(c: Captain, text: String, yes_label: String, no_label: String, yes: Callable, no: Callable, urgent := false) -> void:
	var r := {"captain": c, "text": text, "yes_label": yes_label, "no_label": no_label,
		"yes": yes, "no": no, "t": 20.0, "max": 20.0}
	if urgent and requests.size() > 1:
		requests.insert(1, r)         # nie die Bitte austauschen, die gerade zu sehen ist
	else:
		requests.append(r)
	if urgent:
		requests[0].t = minf(requests[0].t, 8.0) if requests[0] != r else r.t
	radio.emit(c.speaker(), text, c.data.color)
	sound.ui("call")


func answer(yes: bool) -> void:
	if requests.is_empty():
		return
	var r: Dictionary = requests.pop_front()
	var what: Callable = r.yes if yes else r.no
	if what.is_valid():
		what.call()


func repair() -> void:
	if repair_cd > 0.0:
		crew("technik", "Die Trupps sind noch %d Sekunden beschäftigt." % int(ceilf(repair_cd)))
		return
	repair_cd = 45.0
	var sub := flagship.repair_worst()
	crew("technik", "Reparaturtrupps unterwegs%s." % (": " + ShipDB.SUB_LABEL[sub] if sub != "" else ", wir flicken den Rumpf"))


# --- Ereignisse -------------------------------------------------------------

func on_shield_down(s: Ship, f: int) -> void:
	if s.captain:
		s.captain.on_shield_down(f)
	elif s.is_flagship:
		crew("technik", "%s-Schild ausgefallen! Drehen Sie die Seite weg!" % ShipDB.FACING_LABEL[f])
		sound.ui("alarm")
	elif s == flagship.target:
		crew("sensorik", "%s-Schild der %s ist unten!" % [ShipDB.FACING_LABEL[f], s.ship_name])


func on_sub_down(s: Ship, sub: String) -> void:
	if s.captain:
		s.captain.on_sub_down(sub)
	elif s.is_flagship:
		crew("technik", "%s ausgefallen! Mit L Reparatur anfordern!" % ShipDB.SUB_LABEL[sub])
		sound.ui("alarm")
	else:
		crew("sensorik", "%s der %s ist ausgefallen!" % [ShipDB.SUB_LABEL[sub], s.ship_name])


func on_ship_killed(s: Ship, by: Ship) -> void:
	fx.ship_death(s)
	if s.side == 1:
		if by and by.captain:
			by.captain.say("kill", [s.ship_name], true)
		elif by and by.is_flagship:
			crew("waffen", "Treffer im Kern! Die %s ist zerstört!" % s.ship_name)
		if s == enemy_flagship:
			crew("sensorik", "Das feindliche Flaggschiff ist vernichtet! Ihr Verband löst sich auf!")
			for e in enemies_of(0):
				if randf() < 0.65:
					after(randf_range(3.0, 12.0), e.give_order.bind("rueckzug"))
				elif e.order.type == "folgen":
					e.give_order("angriff")
	elif s.captain:
		var friends := captains.filter(func(c: Captain) -> bool: return c.ship.state == Ship.St.ACTIVE)
		if not friends.is_empty():
			var c: Captain = friends[randi() % friends.size()]
			c.say("loss", [s.ship_name], true)
		for c: Captain in friends:
			c.trust = maxf(0.0, c.trust - 0.05)
	_check_end()


func on_ship_gone(s: Ship) -> void:
	if s.side == 1:
		crew("sensorik", "Die %s flieht in den Hyperraum." % s.ship_name)
	_check_end()


func _check_end() -> void:
	if over:
		return
	if flagship.state == Ship.St.DEAD:
		over = true
		after(5.0, func() -> void: finished.emit(false, "Die %s wurde zerstört." % flagship.ship_name))
	elif enemies_of(0).is_empty():
		over = true
		after(5.0, func() -> void: finished.emit(true, "Der Feindverband ist geschlagen."))
