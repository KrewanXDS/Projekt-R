class_name CareerBattle
extends Battle
## Eine Schlacht der Kampagne: Das Mutterschiff führt, der Spieler ist Kanonier, Pilot, Kapitän oder Admiral.
## Dazu kommen Missionsziele, Gimmicks und die Befehle des Mutterschiffs.

signal ship_added(s: Ship)
signal ion_front

const RAMP := {"vorn": Vector3(0, 0, -3000), "hinten": Vector3(0, 0, 3300), "links": Vector3(-3300, 0, 200), "rechts": Vector3(3300, 0, 200)}
const ORDER_TIME := 80.0
const FAR := 2900.0                    # so weit müssen Frachter kommen

var data := {}                         # campaign.career
var mission := {}
var role := "admiral"
var mother: Ship
var mates: Array[Captain] = []         # Kapitäne, die mitreden, aber nicht auf den Spieler hören
var shots: GunShots
var mines: Mines
var freighters: Array[Ship] = []
var saved := 0
var relays: Array[Ship] = []           # Schildwerfer
var lame: Ship                         # manövrierunfähiges Schiff
var dock_t := 0.0
var flee_t := 0.0
var hold_t := 0.0
var storm_t := 0.0
var _waves: Array[Dictionary] = []
var _ids := 5000
var _wave_no := 0
var _give_up := 780.0                 # ab dann zieht sich der Feind zurück
var _allied := false
var _judge := 0.0
var _spark := 0.0
var _boss_hull := 0.0

## Was der Spieler geleistet hat
var merits := 0
var own_kills := 0
var own_parts := 0
var orders_done := 0
var bonus: Array[Array] = []           # zuletzt verdient: [Text, Punkte, Alter]
## Laufender Befehl: {type: teil/schiff/schutz, ship, kind, text, t, own}
var task := {}
var focus: Ship                        # Ziel, das dem Spieler angezeigt wird
var focus_part := ""
var _task_cd := 9.0
var pilot_at := Vector3.ZERO           # wo der Spieler im Jäger gerade ist
var _pilot_lost := ""                  # Grund, falls der Spieler im Cockpit gefallen ist


func _init() -> void:
	super()
	shots = GunShots.new()
	shots.battle = self
	add_child(shots)
	mines = Mines.new()
	mines.battle = self
	add_child(mines)
	comms = CareerComms.new(self)
	remove_child(fighters)
	fighters.free()
	fighters = CareerFighters.new()
	fighters.battle = self
	add_child(fighters)


func create_fleets() -> void:
	data = campaign.career
	mission = data.mission
	role = data.role
	super()
	mother = ships[0]
	if role != "admiral":
		autopilot = role != "kapitaen"
		flagship.is_flagship = false
		for s in ships:
			if s.side == 0 and int(s.info.id) == int(data.mine):
				flagship = s
		flagship.is_flagship = true
		for s in ships:
			if s.side == 0 and s.captain:
				mates.append(s.captain)
		captains.clear()
		slots = 0
		for s in ships:                    # alle folgen dem Mutterschiff, niemand dem Spieler
			if s.side == 0:
				s.lead = mother if s != mother and s != flagship else null
		place_wing(mother)
	_extras()


func leader(side: int) -> Ship:
	if side == 0 and role != "admiral":
		return mother if mother and mother.alive() else null
	return super(side)


# --- Aufbau der Mission -----------------------------------------------------------

func _entry(cls: String, title: String, mods := {}) -> Dictionary:
	_ids += 1
	var e := {"id": _ids, "name": title, "class": cls, "captain": "", "hull": 1.0, "pos": Vector3.ZERO}
	if not mods.is_empty():
		e["mods"] = mods
	return e


func _extra(cls: String, title: String, side: int, p: Vector3, mods := {}) -> Ship:
	var s := _spawn(_entry(cls, title, mods), side, factions[side], ships.size())
	_put(s, p)
	ship_added.emit(s)
	return s


func _extras() -> void:
	var weak := {"dmg": 0.4, "speed": 0.62, "hull": 1.0, "shield": 1.0}
	for i in int(mission.get("frachter", 0)):
		var s := _extra(ShipDB.class_of(factions[0], "hilfe"), "%s %d" % ["Forscher" if mission.has("sog") else "Frachter", i + 1], 0,
			Vector3(-FAR - 200.0 - i * 330.0, 0, 1750.0 + (i % 2) * 420.0), weak)
		s.rotation.y = -PI * 0.5
		s.abilities.clear()
		if factions[0] == "konfoederation":        # dünne Hüllen, sonst wäre das Geleit kaum zu schaffen
			s.max_hull *= 2.2
			s.hull = s.max_hull
		freighters.append(s)
	for i in int(mission.get("werfer", 0)):
		var a := (float(i) - 1.0) * 1.15
		var s := _extra(ShipDB.class_of(factions[1], "hilfe"), "Schildwerfer %d" % (i + 1), 1, enemy_flagship.position + Vector3(sin(a) * 1050.0, 0, 750.0 * cos(a) - 250.0),
			{"dmg": 0.8, "speed": 1.0, "hull": 0.6, "shield": 0.6})
		s.lead = enemy_flagship
		s.formation = enemy_flagship.basis.inverse() * (s.position - enemy_flagship.position)
		relays.append(s)
	if mission.has("dock"):
		dock_t = mission.dock
		add_child(DockLook.new(enemy_flagship))
		enemy_flagship.max_hull *= 1.8           # es wehrt sich lange nicht, soll aber Arbeit machen
		enemy_flagship.hull = enemy_flagship.max_hull
	if mission.has("flucht"):
		flee_t = mission.flucht
	if mission.has("time"):
		hold_t = mission.time
	if mission.has("sturm"):
		storm_t = float(mission.sturm) * 0.7
	if mission.has("minen"):
		mines.lay(int(mission.minen), int(float(campaign.seed) * 7.0))
	if mission.has("lahm"):
		lame = mother
		if mission.lahm != "mutter":
			lame = _extra(ShipDB.class_of(factions[0], mission.lahm), "Havarist", 0, Vector3(-350, 0, 500), {"dmg": 0.5, "speed": 1.0, "hull": 2.0, "shield": 1.0})
		lame.hull = lame.max_hull * 0.6
	if mission.has("versteckt"):
		for z in terrain.zones:
			if z.kind == "nebel":
				_put(enemy_flagship, z.pos)
				break
	for w: Dictionary in mission.get("wellen", []):
		_waves.append({"t": w.t, "side": 1, "from": w.from, "roles": w.foes, "text": w.text})
	for w: Dictionary in mission.get("hilfe", []):
		_waves.append({"t": w.t, "side": 0, "from": w.from, "roles": w.ships, "text": w.text})


func start() -> void:
	super()
	if role != "admiral":
		mother.give_order("angriff")
		for s in ships:
			if s.side == 0 and s != mother and s != flagship:
				s.give_order("folgen")
	for s in freighters:
		s.give_order("bewegen", null, Vector3(FAR, 0, s.position.z))
	for s in relays:
		s.give_order("folgen")
	if mission.has("versteckt"):
		enemy_flagship.give_order("halten")
	after(2.5, func() -> void: hail(briefing()))
	var side: Dictionary = CareerDB.SIDES[factions[0]]
	if side.funk.has(mission.id):             # die Erbauer melden sich vor wichtigen Einsätzen selbst
		after(9.0, func() -> void:
			radio.emit(side.boss, side.funk[mission.id], side.boss_color)
			sound.ui("call"))


func briefing() -> String:
	var who: String = data.name if data.name != "" else data.rank
	match role:
		"kanonier": return "Mutterschiff an alle Geschütze. %s, wir zählen auf Sie. Feuer frei nach eigenem Ermessen." % who
		"pilot": return "Staffel Rot, Sie haben Startfreigabe. Bleiben Sie in Bewegung und halten Sie sich an unsere Ziele."
		"kapitaen": return "Willkommen im Verband, %s. Führen Sie Ihr Schiff, wie Sie wollen, aber führen Sie unsere Befehle aus." % who
	return "Alle Schiffe melden sich bereit. Der Verband hört auf Sie."


# --- Funk -------------------------------------------------------------------------

func mother_speaker() -> String:
	return "%s · %s" % [data.admiral, mother.ship_name] if role != "admiral" else CREW.funk[0]


func hail(text: String) -> void:
	if role == "admiral":
		crew("funk", text)
	elif mother.alive():
		radio.emit(mother_speaker(), text, data.color)
		sound.ui("call")


## Die eigene Crew spricht den Spieler mit seinem Rang an.
func title(text: String) -> String:
	return text if role == "admiral" else text.replace("Admiral", "Kapitän")


func crew(post: String, text: String) -> void:
	super(post, title(text))


func face_of(speaker: String) -> String:
	for c in mates:
		if c.speaker() == speaker:
			return c.face
	return data.admiral if speaker == mother_speaker() and role != "admiral" else super(speaker)


## Bitten der anderen Kapitäne entscheidet das Mutterschiff.
func ask(c: Captain, text: String, yes_label: String, no_label: String, yes: Callable, no: Callable, urgent := false) -> bool:
	if role == "admiral":
		return super(c, text, yes_label, no_label, yes, no, urgent)
	if time - last_ask < ASK_GAP:
		return false
	last_ask = time
	radio.emit(c.speaker(), text, c.data.color)
	after(4.0, func() -> void:
		if c.ship.state == Ship.St.ACTIVE and yes.is_valid():
			yes.call())
	return true


## Bündelt das Feuer der anderen Schiffe. Das eigene bleibt dem Spieler überlassen.
func focus_all(t: Ship) -> void:
	if role == "admiral":
		super(t)
		return
	for s in ships:
		if s.side == 0 and s != flagship and s.state == Ship.St.ACTIVE and s not in freighters and s != lame:
			s.give_order("angriff", t)


# --- Ablauf ------------------------------------------------------------------------

func step(dt: float) -> void:
	super(dt)
	if not running:
		return
	for c in mates:
		c.step(dt)
	shots.step(dt)
	mines.step(dt)
	_step_waves()
	_step_gimmicks(dt)
	if role != "admiral" and not over:
		_step_allies()
		_step_task(dt)
	for b in bonus:
		b[2] += dt
	bonus = bonus.filter(func(b: Array) -> bool: return b[2] < 4.0)
	_judge -= dt
	if _judge <= 0.0 and not over:
		_judge = 0.4
		_check_goal()


func _step_waves() -> void:
	for w in _waves.duplicate():
		# Ist das Feld leer, kommt die nächste Welle früher.
		var early: bool = w.side == 1 and time > 20.0 and enemies_of(0).is_empty()
		if time < w.t and not early:
			continue
		_waves.erase(w)
		var at: Vector3 = RAMP[w.from]
		var yaw := atan2(at.x, at.z)
		var line := at.normalized().cross(Vector3.UP)
		var list := CareerDB.fleet(w.roles, factions[w.side], "", 0, true)
		var lead_ship: Ship = null
		for i in list.size():
			var s := _extra(list[i]["class"], _wave_name(w.side), w.side, at)
			s.state = Ship.St.RESERVE
			s.visible = false
			if w.side == 0 and role == "admiral":        # Verstärkung schließt sich dem Verband an
				s.lead = flagship
				s.wing = 0
				s.formation = _slot(flagship, i + 6)
			if lead_ship == null:
				lead_ship = s
			var p: Vector3 = terrain.clear_of(at + line * (i - (list.size() - 1) * 0.5) * 430.0, s.length * 0.5)
			p.y = s.base_y
			after(0.3 * i, _arrive.bind(s, p, yaw))
			if w.side == 1 and lame and i % 2 == 0:
				after(1.5, func() -> void:
					if s.state == Ship.St.ACTIVE and lame.alive():
						s.give_order("angriff", lame))
			elif w.side == 1 and not freighters.is_empty() and i % 2 == 0:
				after(1.5, _hunt_freighter.bind(s))
		if w.side == 0:
			hail(w.text)
			merit("Verstärkung erreicht", 0)
		else:
			crew("sensorik", w.text)
			sound.ui("alarm")


## Freier Name aus der Liste der Fraktion, sonst einer mit Nummer.
func _wave_name(side: int) -> String:
	if factions[side] != "piraten":
		for n: String in ShipDB.NAMES[factions[side]]:
			if ships.all(func(s: Ship) -> bool: return s.ship_name != n):
				return n
	_wave_no += 1
	return "%s %d" % ["Plünderer" if factions[side] == "piraten" else ("Geleit" if side == 0 else "Klinge"), 20 + _wave_no]


func _hunt_freighter(s: Ship) -> void:
	var left := freighters.filter(func(f: Ship) -> bool: return f.state == Ship.St.ACTIVE)
	if s.state == Ship.St.ACTIVE and not left.is_empty():
		s.give_order("angriff", left[randi() % left.size()])


func _step_gimmicks(dt: float) -> void:
	# Frachter springen, sobald sie den Rand erreicht haben.
	for f in freighters:
		if f.state == Ship.St.ACTIVE:
			if f.position.x > FAR - 250.0:
				f.start_retreat()
				saved += 1
				merit("%s ist durch" % f.ship_name, 30)
			elif f.order.type != "bewegen":
				f.give_order("bewegen", null, Vector3(FAR, 0, f.position.z))
	# Schildwerfer halten das Führungsschiff unverwundbar.
	if not relays.is_empty():
		relays = relays.filter(func(r: Ship) -> bool: return r.alive())
		if relays.is_empty():
			crew("sensorik", "Der letzte Schildwerfer ist weg! Die %s ist verwundbar!" % enemy_flagship.ship_name)
			enemy_flagship.shields.fill(enemy_flagship.max_shield * 0.3)
		elif enemy_flagship.alive():
			enemy_flagship.shields.fill(enemy_flagship.max_shield)
			enemy_flagship.shield_down.fill(false)
			_boss_hull = maxf(_boss_hull, enemy_flagship.hull)
			enemy_flagship.hull = _boss_hull
			_spark -= dt
			if _spark <= 0.0:
				_spark = 0.5
				for r in relays:
					fx.shield_beam(r.position, enemy_flagship.position, ShipDB.FACTIONS[factions[1]].ui)
	if dock_t > 0.0 and enemy_flagship.alive():
		dock_t -= dt
		var s := enemy_flagship
		s.speed_mod = 0.0
		s.speed = 0.0
		for m in s.mounts:
			m.cd = 2.0
		for a in s.abilities:
			a.cd = maxf(a.cd, 3.0)
		if relays.is_empty():
			s.shields.fill(0.0)
			s.shield_down.fill(true)
		if dock_t <= 0.0:
			s.speed_mod = 1.0
			s.shields.fill(s.max_shield)
			s.shield_down.fill(false)
			crew("sensorik", "Reaktoren der %s laufen! Sie legt ab!" % s.ship_name)
			sound.ui("alarm")
	if flee_t > 0.0 and enemy_flagship.alive():
		var was := flee_t
		flee_t -= dt
		if was > 60.0 and flee_t <= 60.0:
			crew("sensorik", "Die %s lädt ihren Sprungantrieb! Noch eine Minute!" % enemy_flagship.ship_name)
		if flee_t <= 0.0:
			enemy_flagship.give_order("rueckzug")
	if storm_t > 0.0:
		var was := storm_t
		storm_t -= dt
		if was > 6.0 and storm_t <= 6.0:
			crew("sensorik", "Ionenfront in sechs Sekunden! Alle Schilde fallen aus!")
		if storm_t <= 0.0:
			storm_t = mission.sturm
			_ion_front()
	if lame and lame.alive() and not over:
		lame.speed_mod = 0.0
		lame.speed = 0.0
	if hold_t > 0.0 and engaged:
		hold_t -= dt
	if mission.has("sog") and not terrain.hole.is_empty():
		var k := clampf(time / 240.0, 0.0, 1.4)
		for s in ships:
			if s.state == Ship.St.ACTIVE:
				s.position += terrain.pull(s.position) * k * dt


func _ion_front() -> void:
	for s in ships:
		if s.state == Ship.St.ACTIVE:
			s.shields.fill(0.0)
			s.shield_down.fill(true)
			s.visual.shield_flash()
	fx.ring(Vector3.ZERO, 5200.0, Color(0.55, 0.6, 1.0))
	sound.play_at("hyper", Vector3.ZERO, 12.0)
	ion_front.emit()


## Die anderen Schiffe kämpfen selbständig, das Mutterschiff wählt für sie die Ziele.
func _step_allies() -> void:
	if not engaged or _allied:
		return
	_allied = true
	for s in ships:
		if s.side != 0 or s in freighters or s == flagship or s == lame or s.state != Ship.St.ACTIVE:
			continue
		s.give_order("angriff", pick_target(s))
		if s.spec.role == "fregatte" and randf() < 0.5:
			s.give_order("flanke", s.target)


# --- Befehle des Mutterschiffs --------------------------------------------------------

func merit(text: String, n: int) -> void:
	merits += n
	bonus.append([text, n, 0.0])
	if bonus.size() > 4:
		bonus.pop_front()


func _step_task(dt: float) -> void:
	if task.is_empty():
		_task_cd -= dt
		if _task_cd <= 0.0 and mother.alive() and (engaged or role == "pilot"):
			_new_task()
		return
	task.t -= dt
	var s: Ship = task.ship
	var ok := false
	var dead := not s.alive()
	match task.type:
		"teil":
			ok = dead or not _has_part(s, task.kind)
			if not ok and focus_part != "" and not s.part_up(focus_part):
				ok = true
		"schiff":
			ok = dead
		"schutz":
			if flagship.distance_to(s) < 1000.0:
				task.near = float(task.near) + dt
			ok = task.near > 25.0
			if dead:
				task = {}
				_task_cd = 6.0
				return
	if ok:
		_task_done()
	elif task.t <= 0.0 or (dead and task.type != "schutz") or s.state == Ship.St.JUMP_OUT:
		hail(["Das dauert zu lange. Neues Ziel folgt.", "Ziel aufgegeben. Bereithalten."][randi() % 2])
		task = {}
		focus_part = ""
		_task_cd = 5.0


func _task_done() -> void:
	orders_done += 1
	var share := 1.0 if task.type == "schutz" or role == "kapitaen" or time - float(task.own) < 12.0 else 0.4
	merit("Befehl ausgeführt" if share == 1.0 else "Befehl erledigt, mit Hilfe", int((40 + 4 * int(data.skills.fuehrung)) * share))
	if randf() < 0.5:
		hail(["Ausgezeichnet. Weiter so.", "Bestätigt, Ziel ausgeschaltet.", "Saubere Arbeit. Der Admiral hat es gesehen." if role == "kanonier" else "Saubere Arbeit."][randi() % 3])
	task = {}
	focus_part = ""
	_task_cd = 6.0


func _has_part(s: Ship, kind: String) -> bool:
	for id: String in s.parts:
		if s.parts[id].kind == kind and s.parts[id].hp > 0.0:
			return true
	return false


## Von wo aus der Spieler gerade kämpft.
func player_pos() -> Vector3:
	return pilot_at if role == "pilot" else flagship.position


func _new_task() -> void:
	var me := player_pos()
	if role == "kapitaen" and lame == null and mother.hull < mother.max_hull * 0.55 and randf() < 0.5:
		_give("schutz", mother, "", "Unsere Schilde brechen! Kommen Sie an unsere Seite und geben Sie uns Deckung!")
		return
	var list := enemies_of(0).filter(func(e: Ship) -> bool: return e.state == Ship.St.ACTIVE and not e.hidden and not (e == enemy_flagship and not relays.is_empty()))
	if list.is_empty():
		_task_cd = 3.0
		return
	list.sort_custom(func(a: Ship, b: Ship) -> bool: return _worth(a, me) > _worth(b, me))
	var s: Ship = list[0]
	var kinds: Array[String] = []
	for kind: String in CareerDB.PART_TEXT:
		if _has_part(s, kind):
			kinds.append(kind)
	# Kleine oder angeschlagene Schiffe sollen ganz weg, bei großen erst die wichtigen Teile.
	var whole := s.hull < s.max_hull * 0.45 or s.length < 200.0 or kinds.is_empty() or s in relays
	if not whole or (role == "pilot" and not kinds.is_empty() and randf() < 0.4 and s not in relays):
		var kind: String = kinds[randi() % kinds.size()]
		if role == "pilot" and _has_part(s, "bruecke") and randf() < 0.35:
			kind = "bruecke"
		_give("teil", s, kind, CareerDB.PART_TEXT[kind].replace("{ziel}", s.ship_name))
	else:
		_give("schiff", s, "", ["Vernichten Sie die %s.", "Die %s ist Ihr Ziel. Holen Sie sie vom Schirm.", "Alles auf die %s!"][randi() % 3] % s.ship_name)


func _worth(e: Ship, me: Vector3) -> float:
	return -e.position.distance_to(me) / 1000.0 + (1.6 if e in relays else 0.0) + (1.2 if e == enemy_flagship and mission.goal == "ziele" else 0.0) + (0.5 if e.hull < e.max_hull * 0.5 else 0.0)


func _give(type: String, s: Ship, kind: String, text: String) -> void:
	task = {"type": type, "ship": s, "kind": kind, "text": text, "t": ORDER_TIME, "max": ORDER_TIME, "own": -99.0, "near": 0.0}
	sound.ui("call")                        # der Text steht im Befehlsfeld, nicht noch einmal im Funk
	if s.side == 1:
		focus = s
		focus_part = s.find_part(kind, player_pos()) if kind != "" else ""
		if role == "kapitaen":
			set_target(s, false)
			flagship.give_part_order(kind)


## Hält das markierte Ziel gültig: totes Ziel gegen das nächste tauschen, zerstörte Teile weiterschalten.
func refresh_focus() -> void:
	if focus == null or not focus.alive() or focus.hidden:
		focus = task.ship if not task.is_empty() and task.type != "schutz" and task.ship.alive() else nearest_enemy_at(player_pos(), 0)
		focus_part = ""
	if focus and focus_part != "" and not focus.part_up(focus_part):
		focus_part = ""
	if focus and focus_part == "" and not task.is_empty() and task.ship == focus and task.kind != "":
		focus_part = focus.find_part(task.kind, player_pos())


## Treffer aus der Hand des Spielers. was: "", wenn kein Teil zerstört wurde.
func own_hit(s: Ship, was: String, killed: bool) -> void:
	if not task.is_empty() and task.ship == s:
		task.own = time
	if was != "":
		own_parts += 1
		merit("%s der %s zerstört" % [s.part_label(was), s.ship_name], 12)
	if killed:
		own_kills += 1
		merit("%s vernichtet" % s.ship_name, 45)


func own_craft_kill(kind: String) -> void:
	own_kills += 1
	merit("Jäger abgeschossen" if kind != "bomber" else "Bomber abgeschossen", 8)


# --- Ereignisse und Ende ----------------------------------------------------------------

func on_ship_killed(s: Ship, by: Ship) -> void:
	if role == "kapitaen" and by == flagship and s.side == 1:
		own_hit(s, "", true)
	elif role == "admiral" and s.side == 1:
		own_kills += 1
		merit("%s vernichtet" % s.ship_name, 14)
	super(s, by)
	if s in freighters:
		merit("%s verloren" % s.ship_name, -15)


func on_sub_down(s: Ship, sub: String) -> void:
	super(s, sub)
	if role == "kapitaen" and s == flagship.target and s.side == 1:
		own_hit(s, sub, false)


func _change_flagship() -> void:
	if role == "admiral":
		super()


## Ersetzt die einfache Prüfung der freien Schlacht.
func _check_end() -> void:
	pass


func _check_goal() -> void:
	if _pilot_lost != "":
		_end(false, _pilot_lost)
	elif role == "admiral" and flagship.state == Ship.St.DEAD:
		_end(false, "Dein Verband ist vernichtet.")
	elif role != "admiral" and role != "pilot" and flagship.state == Ship.St.DEAD:
		_end(false, "Die %s wurde zerstört." % flagship.ship_name)
	elif role != "admiral" and mother.state == Ship.St.DEAD:
		_end(false, "Das Mutterschiff %s ist verloren." % mother.ship_name)
	elif lame and lame.state == Ship.St.DEAD:
		_end(false, "Die %s konnte nicht gerettet werden." % lame.ship_name)
	else:
		_check_mission()


func _check_mission() -> void:
	var clear := enemies_of(0).is_empty() and supply[1].is_empty() and _waves.all(func(w: Dictionary) -> bool: return w.side == 0) and not _arriving()
	match mission.goal:
		"vernichten":
			if clear:
				_end(true, "Der Feindverband ist geschlagen.")
		"halten":
			if hold_t <= 0.0:
				_end(true, "Ihr habt durchgehalten.")
			elif clear:
				_end(true, "Der Angriff ist abgewehrt.")
		"geleit":
			var left := freighters.filter(func(f: Ship) -> bool: return f.state == Ship.St.ACTIVE).size()
			if saved + left < int(mission.need):
				_end(false, "Zu viele Schiffe des Konvois sind verloren.")
			elif left == 0:
				_end(true, "%d von %d Schiffen sind durchgekommen." % [saved, freighters.size()])
		"ziele":
			if enemy_flagship.state == Ship.St.DEAD:
				_end(true, "Die %s ist vernichtet." % enemy_flagship.ship_name)
			elif enemy_flagship.state == Ship.St.GONE:
				_end(false, "Die %s ist entkommen." % enemy_flagship.ship_name)


func _arriving() -> bool:
	for s in ships:
		if s.side == 1 and s.state == Ship.St.RESERVE and s not in supply[1]:
			return true
	return false


func _end(won: bool, reason: String) -> void:
	over = true
	if won:
		merit("Mission erfüllt", 100)
		hail("Alle Einheiten: Gefecht beendet. Gut gemacht.")
	after(4.5, func() -> void: finished.emit(won, reason))


## Der Cockpitblick meldet, dass keine Maschine mehr übrig ist.
func pilot_lost(reason: String) -> void:
	_pilot_lost = reason


## Text und Fortschritt des Missionsziels für die Anzeige: [Text, Anteil oder -1].
func goal_state() -> Array:
	match mission.goal:
		"halten":
			var total: float = mission.time
			return ["Haltet durch: %s" % clock(hold_t) + (", schützt die %s" % lame.ship_name if lame else ""), 1.0 - hold_t / total]
		"geleit":
			var left := freighters.filter(func(f: Ship) -> bool: return f.state == Ship.St.ACTIVE).size()
			return ["Konvoi: %d durch, %d unterwegs, %d nötig" % [saved, left, mission.need], float(saved) / float(mission.need)]
		"ziele":
			var t := "Zerstört die %s" % enemy_flagship.ship_name
			if not relays.is_empty():
				t = "Schildwerfer zerstören: noch %d" % relays.size()
			if dock_t > 0.0:
				t += ", sie läuft aus in %s" % clock(dock_t)
			elif flee_t > 0.0:
				t += ", sie flieht in %s" % clock(flee_t)
			return [t, 1.0 - enemy_flagship.hull / enemy_flagship.max_hull]
	var more := _waves.filter(func(w: Dictionary) -> bool: return w.side == 1).size()
	return ["Vernichtet alle Feinde" + (", weitere Wellen erwartet" if more > 0 else ""), -1.0]


static func clock(t: float) -> String:
	var n := maxi(0, int(ceilf(t)))
	return "%d:%02d" % [n / 60, n % 60]


## Ein Kapitän befehligt nur die Staffeln, die von seinem eigenen Schiff gestartet sind.
func own_squadrons() -> Array[Squadron]:
	var list := super()
	if role == "admiral":
		return list
	return list.filter(func(q: Squadron) -> bool: return q.home == flagship)


## Zieht sich eine Mission zu lange hin, bricht der Feind Schiff für Schiff das Gefecht ab.
func _step_enemy() -> void:
	super()
	if time < _give_up or mission.goal != "vernichten" or not supply[1].is_empty() or _arriving():
		return
	_give_up = time + 25.0
	for s in enemies_of(0):
		if s.state == Ship.St.ACTIVE:
			s.start_retreat()
			return
