class_name Main
extends Node3D
## Ablauf des Prototyps: Menü, Aufstellung, Schlacht, Ergebnis. Nimmt alle Eingaben an.

signal left(result: Dictionary)        # zurück zur Brücke, result ist bei Einzelschlachten leer

enum Mode { MENU, DEPLOY, BATTLE, END }

const SPEEDS: Array[float] = [1.0, 2.0, 4.0, 0.5]
var campaign := {}                    # siehe Battle.campaign
var withdrawn := false
var mode: Mode = Mode.MENU
var battle: Battle
var space: Space
var bridge: Bridge
var bird: BirdCamera
var hud: Hud
var difficulty := 1
var own_side := 0                     # freie Schlacht: 0 Republik, 1 Konföderation
var fleet := 0                        # Index in ShipDB.FLEET_SIZE
var forts := 0                        # freie Schlacht: Index in DefenseDB.CHOICES
var ground := 0                       # 0 zufällig, sonst Gelände aus Terrain.LABEL
var show_help := false
var menu_open := false
var paused := false
var speed := 1.0
var bird_view := false
var selection: Array[Ship] = []
var flag_selected := false
var wings: Array[Squadron] = []       # gewählte Staffeln
var order_from := Vector2.INF         # Rechtsklick gedrückt, Ziehen gibt die Blickrichtung an
var looking := false
var box_from := Vector2.INF
var deploy_ship: Ship
var deploy_group := ""
var dragging := false
var victory := false
var end_reason := ""
var menu_time := 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest"):
			AutoTest.simulate(self, int(a.get_slice("=", 1)), int(a.get_slice("=", 2)), int(a.get_slice("=", 3)), int(a.get_slice("=", 4)),
				[int(a.get_slice("=", 5)), int(a.get_slice("=", 6))])
			return
	randomize()
	space = Space.new()
	add_child(space)
	bird = BirdCamera.new()
	add_child(bird)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = make_hud()
	hud.main = self
	layer.add_child(hud)
	_load_settings()
	space.apply_quality(Settings.value("grafik/stufe"))
	if not campaign.is_empty():
		space.set_planet(campaign.planet, campaign.seed)
	_new_battle()
	bird.current = true
	if not campaign.is_empty():
		start_deploy()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			if a.ends_with("=galerie"):
				AutoTest.gallery(self, a.get_slice("=", 1))
			elif a.ends_with("=aufmarsch"):
				AutoTest.deploy_shots(self, a.get_slice("=", 1))
			elif a.ends_with("=anlagen"):
				DefenseTest.shots(self, a.get_slice("=", 1))
			else:
				AutoTest.shots(self, a.get_slice("=", 1))


## Die Kampagne setzt hier ihre eigene Schlacht und Anzeige ein (scripts/career/).
func make_battle() -> Battle:
	return Battle.new()


func make_hud() -> Hud:
	return Hud.new()


func _load_settings() -> void:
	difficulty = Settings.value("spiel/gegner")
	Settings.apply()


func _save_settings() -> void:
	Settings.put("spiel/gegner", difficulty)


func _new_battle() -> void:
	if battle:
		battle.queue_free()
		remove_child(battle)
	bridge = null
	battle = make_battle()
	battle.difficulty = difficulty
	battle.campaign = campaign
	battle.fleet_size = ShipDB.FLEET_SIZE[fleet][1]
	battle.factions.assign(["republik", "konfoederation"] if own_side == 0 else ["konfoederation", "republik"])
	battle.terrain_kind = "" if ground == 0 else Terrain.LABEL.keys()[ground - 1]
	battle.forts = DefenseDB.CHOICES[forts][1]
	add_child(battle)
	battle.create_fleets()
	battle.radio.connect(hud.add_log)
	battle.finished.connect(_on_finished)
	battle.flagship_changed.connect(_board_flagship)
	battle.flagship_hit.connect(func(a: float) -> void: hud.flash = minf(1.0, hud.flash + a / 200.0))
	hud.log_lines.clear()
	selection.clear()
	wings.clear()
	flag_selected = false
	paused = false
	menu_open = false
	speed = 1.0


# --- Phasen -----------------------------------------------------------------

func start_deploy() -> void:
	if mode != Mode.MENU:
		_new_battle()
	mode = Mode.DEPLOY
	bird_view = true
	ShipVisual.show_rings(true)
	bird.current = true
	bird.focus = Vector3(0, 0, 2250)
	bird.turn = 0.0
	bird.tilt = deg_to_rad(66)
	bird.zoom = 6600.0
	bird.snap()
	deploy_ship = null
	deploy_group = ""
	_mouse()


func start_battle() -> void:
	mode = Mode.BATTLE
	battle.start()
	_build_bridge(true)
	battle.sound.start_hum()
	bird.zoom = 2300.0
	bird.tilt = deg_to_rad(58)
	bird.focus = battle.flagship.position + Vector3(0, 0, -450)
	bird.snap()
	set_bird(false)


func _build_bridge(seated: bool) -> void:
	bridge = Bridge.new()
	bridge.seated = seated
	battle.flagship.add_child(bridge)
	bridge.setup(battle)


## Das alte Flaggschiff ist verloren, die Brücke zieht auf das neue um.
func _board_flagship() -> void:
	bridge.queue_free()
	_build_bridge(true)
	selection.erase(battle.flagship)
	hud.flash = 1.0
	set_bird(bird_view)


func set_bird(on: bool) -> void:
	if not on and not battle.flagship.alive():
		return
	bird_view = on
	if bridge:
		bridge.outside(on)
	ShipVisual.show_rings(on)
	box_from = Vector2.INF
	battle.comms.close()
	if on:
		bird.focus = Vector3(battle.flagship.position.x, 0, battle.flagship.position.z)
		bird.current = true
	else:
		bridge.cam.current = true
	_mouse()


func _on_finished(won: bool, reason: String) -> void:
	victory = won
	end_reason = reason
	mode = Mode.END
	if campaign.get("direct_result", false):       # die Brücke zeigt das Ergebnis selbst
		quit.call_deferred()
		return
	show_help = false
	menu_open = false
	_mouse()


## Der Mauszeiger ist frei, außer man sieht sich auf der Brücke mit der rechten Maustaste um.
func mouse_free() -> bool:
	return not looking


func _mouse() -> void:
	order_from = Vector2.INF
	looking = walking() and not menu_open and not show_help
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if looking else Input.MOUSE_MODE_VISIBLE


## Steht der Spieler gerade auf der Brücke herum?
func walking() -> bool:
	return mode == Mode.BATTLE and not bird_view and bridge != null and not bridge.seated


func toggle_seat() -> void:
	if bird_view:
		set_bird(false)
	if bridge.seated:
		battle.comms.close()
		bridge.stand()
	else:
		bridge.sit()
	_mouse()


func camera() -> Camera3D:
	return get_viewport().get_camera_3d()


func click_sound() -> void:
	battle.sound.ui("order")


func quit() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	left.emit(_result() if not campaign.is_empty() else {})


## Bricht die Schlacht ab. Alle Schiffe, die noch fliegen, entkommen.
func withdraw() -> void:
	withdrawn = true
	battle.over = true
	battle.running = false
	_on_finished(false, "Die Flotte hat sich zurückgezogen.")


## Ergebnis für die Galaxiekarte, Aufbau siehe Galaxy.finish_battle().
func _result() -> Dictionary:
	var out := {"won": victory, "time": battle.time, "reason": end_reason, "hulls": {}, "ships": {}, "xp": {}, "trust": {}, "moved": {}, "recruits": []}
	var leads := {}
	for c: Captain in battle.captains + battle.fallen:
		if c.info.has("recruit"):
			c.info.erase("recruit")
			out.recruits.append(c.info)
		leads[c.ship] = c
		out.xp[c.info.id] = c.earned
		out.trust[c.info.id] = c.trust
		out.moved[c.info.id] = c.ship.info.id
	for s in battle.ships:
		out.hulls[s.info.id] = 0.0 if s.state == Ship.St.DEAD else maxf(0.02, s.hull / s.max_hull)
		var x := {"kills": s.kills, "damage": s.damage_dealt, "wing": s.wing}
		if s.side == 0 and s.wing == 0:
			x.cmd = ""
		elif s.side == 0 and s.wing > 0 and s.wing <= battle.captains.size():
			x.cmd = battle.captains[s.wing - 1].info.id
		out.ships[s.info.id] = x
	return out


func cycle_difficulty() -> void:
	difficulty = (difficulty + 1) % ShipDB.DIFFICULTY.size()
	_save_settings()
	if mode == Mode.MENU:
		_new_battle()


func cycle_side() -> void:
	own_side = 1 - own_side
	_new_battle()


func cycle_fleet() -> void:
	fleet = (fleet + 1) % ShipDB.FLEET_SIZE.size()
	_new_battle()


func cycle_ground() -> void:
	ground = (ground + 1) % (Terrain.LABEL.size() + 1)
	_new_battle()


func cycle_forts() -> void:
	forts = (forts + 1) % DefenseDB.CHOICES.size()
	_new_battle()


func cycle_speed() -> void:
	speed = SPEEDS[(SPEEDS.find(speed) + 1) % SPEEDS.size()]


func open_options() -> void:
	OptionsWindow.open(hud.get_parent())


func toggle_help() -> void:
	show_help = not show_help
	_mouse()


func toggle_menu() -> void:
	menu_open = not menu_open
	_mouse()


# --- Ablauf je Bild -----------------------------------------------------------

func _process(delta: float) -> void:
	if battle == null or hud == null:
		return
	var dt := minf(delta, 0.05)
	match mode:
		Mode.MENU:
			menu_time += dt
			var f := battle.ships[0]
			var a := 0.75 + sin(menu_time * 0.05) * 0.35
			var p := f.position + Vector3(sin(a) * 1000.0, 230.0, -cos(a) * 1000.0)
			bird.look_at_from_position(p, f.position + Vector3(-170, 25, -90))
		Mode.DEPLOY:
			_place_reserves()
			bird.step(dt)
		Mode.BATTLE, Mode.END:
			var halted := paused or menu_open or show_help
			if not halted:
				_simulate(dt)
			if bird_view:
				bird.step(dt)
			elif battle.flagship.alive():
				_show_speaker()
				if walking() and not halted:
					bridge.walk(dt)
			if battle.flagship.alive():
				bridge.step(dt if not halted else 0.0)
			elif not bird_view:
				set_bird(true)
				bird.zoom = 1700.0
			selection = selection.filter(func(s: Ship) -> bool: return s.alive() or s.state == Ship.St.RESERVE)
			wings = wings.filter(func(q: Squadron) -> bool: return not q.crafts.is_empty())
	battle.projectiles.render()
	battle.fighters.render()
	battle.fx.render()
	hud.step(dt)


## Zerlegt schnelle Zeit in kleine Schritte, damit nichts durch Schilde fliegt.
func _simulate(dt: float) -> void:
	var left := dt * speed
	while left > 0.0001:
		var s := minf(left, 0.034)
		battle.step(s)
		left -= s


## Wer gerade spricht, erscheint als Hologramm über dem Tisch.
func _show_speaker() -> void:
	var c := battle.comms
	if c.contact != 0:
		bridge.show_speaker(c.face, c.color, 1.0 if c.talk > 0.0 else 0.0)
	elif not battle.requests.is_empty():
		var r: Dictionary = battle.requests[0]
		bridge.show_speaker(r.face, r.color, 1.0 if r.max - r.t < 3.5 else 0.0)
	elif not hud.last_speaker.is_empty():
		var l := hud.last_speaker
		bridge.show_speaker(l.face, l.color, 1.0 if l.talk > 0.0 else 0.0)
	else:
		bridge.show_speaker("", Color.WHITE, 0.0)


# --- Eingaben ----------------------------------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	if hud == null:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		_key(e)
	elif e is InputEventMouseMotion:
		if mode == Mode.BATTLE and looking and not bird_view:
			bridge.look(e.relative)
		elif mode == Mode.DEPLOY and dragging:
			_drag(e.position)
	elif e is InputEventMouseButton:
		_mouse_button(e)


func _key(e: InputEventKey) -> void:
	var a := Hotkeys.action_for(e)
	if a == "hilfe":
		toggle_help()
		return
	if show_help:
		if a == "menue":
			toggle_help()
		return
	match mode:
		Mode.MENU:
			if a == "ja": start_deploy()
		Mode.DEPLOY:
			if a == "ja": start_battle()
		Mode.BATTLE:
			if a == "menue":
				if battle.comms.contact != 0:
					battle.comms.close()
				else:
					toggle_menu()
			elif not menu_open:
				var n := Hotkeys.digit(e)
				if n > 0:
					_digit(n, e.shift_pressed)
				else:
					_key_battle(a)
		Mode.END:
			if a == "ja":
				if campaign.is_empty():
					start_deploy()
				else:
					quit()


## Ziffern: auf der Brücke rufen und antworten, in der Vogelperspektive Schiffe wählen.
func _digit(n: int, shift: bool) -> void:
	if not bird_view:
		if battle.comms.contact != 0:
			battle.comms.choose(n - 1)
		else:
			battle.comms.open(n)
	elif n <= Comms.OWN:
		select_wing(n, shift)


## Klick auf einen Kapitän oder ein Crewmitglied in der Leiste.
func contact(n: int) -> void:
	if bird_view:
		if n >= 10:
			_pick_wing(n - 10)
		else:
			select_wing(n, Input.is_key_pressed(KEY_SHIFT))
	else:
		battle.comms.open(n)


func _pick_wing(i: int) -> void:
	var list := battle.own_squadrons()
	if i < list.size():
		selection.clear()
		flag_selected = false
		wings.assign([list[i]])


## Taste 0: die nächste eigene Staffel.
func _next_wing() -> void:
	var list := battle.own_squadrons()
	if list.is_empty():
		battle.crew("funk", "Keine Staffel im Flug.")
		return
	if bird_view:
		_pick_wing((list.find(wings[0]) + 1) % list.size() if not wings.is_empty() else 0)
	else:
		var c := battle.comms.contact
		battle.comms.open(10 + ((c - 9) % list.size() if c >= 10 else 0))


## Feuer auf ein Teil des Ziels: gewählte Schiffe, sonst das Flaggschiff.
func aim_part(kind: String, id := "") -> void:
	var t := battle.flagship.target
	if t == null or not t.alive():
		return
	battle.order_parts(selection, t, kind, id)
	if selection.is_empty() or flag_selected or not bird_view:
		battle.flagship.give_part_order(kind, id)


func _key_battle(a: String) -> void:
	match a:
		"pause": paused = not paused
		"ansicht": set_bird(not bird_view)
		"sitz": toggle_seat()
		"staffel": _next_wing()
		"ja":
			if battle.comms.contact == 0: battle.answer(true)
		"nein":
			if battle.comms.contact == 0: battle.answer(false)
		"eingriff":
			for id: String in battle.groups:
				if battle.groups[id].state == "bereit" and not battle.group_ships(id).is_empty():
					battle.call_group(id)
					return
			battle.crew("funk", "Keine Eingriffsgruppe mehr in Reserve.")
		"faehigkeit_1", "faehigkeit_2", "faehigkeit_3":
			_use_ability(int(a.right(1)) - 1)


## Schiff, dessen Fähigkeiten auf Q, E und R liegen.
func ability_ship() -> Ship:
	if bird_view:
		if not flag_selected and not selection.is_empty():
			return selection[0]
	elif battle.comms.one_ship:
		return battle.comms.one_ship
	elif battle.comms.contact >= 1 and battle.comms.contact <= battle.captains.size():
		return battle.captains[battle.comms.contact - 1].ship
	return battle.flagship


func _use_ability(i: int) -> void:
	if bird_view and not flag_selected and selection.size() > 1:
		for k in selection.size():
			battle.use_ability(selection[k], i, k == 0)
	else:
		battle.use_ability(ability_ship(), i)


## 1 und 2 wählen einen Kommandanten mit seinem Verband, 3 das Mutterschiff mit allen Schiffen unter direktem Kommando.
func select_wing(n: int, add := false) -> void:
	if not add:
		selection.clear()
		wings.clear()
		flag_selected = false
	if n == Comms.OWN:
		flag_selected = true
		for s in battle.own_wing():
			if s not in selection:
				selection.append(s)
	elif n <= battle.captains.size():
		select_one(battle.captains[n - 1].ship, true)
	battle.sound.ui("order")


func select_one(s: Ship, add := false) -> void:
	if not add:
		selection.clear()
		wings.clear()
		flag_selected = false
	if s.is_flagship:
		flag_selected = true
	elif s in selection:
		selection.erase(s)
	elif s.alive_or_waiting():
		selection.append(s)


## Klick auf ein Schiff des eigenen Verbands in der Leiste.
func pick_own(s: Ship) -> void:
	if bird_view:
		select_one(s, Input.is_key_pressed(KEY_SHIFT))
	else:
		battle.comms.call_ship(s)


## Befehl aus der Leiste der Vogelperspektive.
func order_selection(type: String) -> void:
	if type == "befoerdern":
		var c := battle.open_slot()
		if c and not selection.is_empty():
			battle.succeed(c, selection[0])
		return
	var t := battle.flagship.target
	if type == "flanke" and (t == null or not t.alive()):
		t = battle.best_target()
	battle.order_ships(selection, type, t if type == "flanke" else null)
	if flag_selected and type in ["halten", "deckung"]:
		battle.flagship.helm = "halt"
		if type == "deckung":
			battle.comms._helm_cover()


## Schiff unter einem Bildpunkt, mit etwas Toleranz.
func ship_at(p: Vector2, tolerance := 34.0) -> Ship:
	var cam := camera()
	var h := get_viewport().get_visible_rect().size.y
	var best: Ship = null
	var bd := INF
	for s in battle.ships:
		if not s.visible or not s.alive() or cam.is_position_behind(s.position) or (s.is_flagship and not bird_view) or (s.hidden and s.side == 1) or (s.fixed and s.side == 0):
			continue
		var d := cam.unproject_position(s.position).distance_to(p)
		var px := s.length * 0.5 * h / (cam.global_position.distance_to(s.position) * 2.0 * tan(deg_to_rad(cam.fov) * 0.5))
		if d < maxf(tolerance, px) and d < bd:
			bd = d
			best = s
	return best


func _mouse_button(e: InputEventMouseButton) -> void:
	if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if e.pressed and bird_view:
			bird.wheel(-1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0, e.position)
		elif e.pressed and mode == Mode.BATTLE and bridge and not menu_open and not show_help:
			bridge.wheel(-1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0, e.position)
		return
	if e.button_index == MOUSE_BUTTON_LEFT and e.pressed and hud.click(e.position):
		return
	if show_help or menu_open:
		return
	if mode == Mode.DEPLOY and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			if hud.deploy == null or not hud.deploy.press(e.position):
				_grab(e.position)
		else:
			if dragging and deploy_ship and deploy_group == "" and e.position.y > hud.deploy.bar_top():
				hud.deploy.drop(deploy_ship, e.position)       # vom Feld in die Leiste gezogen
			elif hud.deploy:
				hud.deploy.release(e.position)
			dragging = false
	elif mode == Mode.BATTLE:
		if bird_view:
			_bird_mouse(e)
		elif e.button_index == MOUSE_BUTTON_RIGHT and bridge.seated:
			looking = e.pressed
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if looking else Input.MOUSE_MODE_VISIBLE


func _bird_mouse(e: InputEventMouseButton) -> void:
	if e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			box_from = e.position
		elif box_from != Vector2.INF:
			var r := Rect2(box_from, e.position - box_from).abs()
			box_from = Vector2.INF
			_select_box(r, e.shift_pressed)
	elif e.button_index == MOUSE_BUTTON_RIGHT:
		if e.pressed:
			order_from = e.position
		elif order_from != Vector2.INF:
			_bird_order(order_from, e.position)
			order_from = Vector2.INF


## Rechtsklick: angreifen oder bewegen. Beim Ziehen zeigt der Bug am Ende in die gezogene Richtung.
func _bird_order(from: Vector2, to: Vector2) -> void:
	var s := ship_at(from)
	var f := battle.flagship
	var p := bird.ground(from)
	if not wings.is_empty():
		for q in wings:
			if s:
				battle.order_squadron(q, "angriff" if s.side == 1 else "schutz", s)
			else:
				battle.order_squadron(q, "punkt", null, p)
	if selection.is_empty() and not flag_selected:
		if not wings.is_empty():
			return
		selection = battle.subordinates()            # nichts gewählt: gilt für die ganze Flotte
		flag_selected = true
	if s and s.side == 1:
		battle.order_ships(selection, "angriff", s)
		if flag_selected and f.alive():
			battle.set_target(s)
			f.helm = "auto"
			battle.order_escorts(f, "angriff", s)
	elif s == null:
		var yaw := INF
		if from.distance_to(to) > 30.0:
			var d := bird.ground(to) - p
			yaw = atan2(-d.x, -d.z)
		var movers := selection
		if flag_selected and f.alive():              # der eigene Verband fährt in Formation mit
			movers = selection.filter(func(x: Ship) -> bool: return x.lead != f)
			battle.order_ships(selection.filter(func(x: Ship) -> bool: return x.lead == f), "folgen", null, Vector3.ZERO, false)
			if not movers.is_empty():                # die Kommandanten stellen sich daneben
				var ahead := (p - f.position).normalized() if yaw == INF else Basis(Vector3.UP, yaw) * Vector3.FORWARD
				for k in movers.size():
					var one: Array[Ship] = [movers[k]]
					battle.order_ships(one, "bewegen", null, p + ahead.cross(Vector3.UP) * (1300.0 if movers[k].wing == 2 else -1300.0), k == 0, yaw)
		else:
			battle.order_ships(movers, "bewegen", null, p, true, yaw)
		if flag_selected and f.alive():
			f.helm_pos = p
			f.helm_yaw = yaw
			f.helm = "position"
			battle.order_escorts(f, "folgen")
			battle.crew("steuer", "Neuer Kurs liegt an.")


## Ein Klick auf ein Schiff eines Kommandanten wählt seinen Verband. Schiffe des eigenen Verbands wählt man einzeln.
func _head(s: Ship) -> Ship:
	return s.lead if s.side == 0 and s.lead and s.lead != battle.flagship and s.lead.alive_or_waiting() else s


func _select_box(r: Rect2, add: bool) -> void:
	if not add:
		selection.clear()
		wings.clear()
		flag_selected = false
	for q in battle.own_squadrons():
		var at := bird.unproject_position(q.center) + Vector2(0, -28)
		if r.has_point(at) if r.size.length() >= 12.0 else at.distance_to(r.position) < 26.0:
			if q not in wings:
				wings.append(q)
			if r.size.length() < 12.0:
				return
	if r.size.length() < 12.0:
		var s := ship_at(r.position)
		if s == null:
			return
		s = _head(s)
		if s.side == 1:
			battle.set_target(s)
		elif s.is_flagship:
			flag_selected = true
		elif s.wing >= 0 and s not in selection:
			selection.append(s)
		return
	for s in battle.ships:
		if s.side == 0 and s.wing >= 0 and s.alive() and not bird.is_position_behind(s.position) and r.has_point(bird.unproject_position(s.position)):
			var h := _head(s)
			if h.is_flagship:
				flag_selected = true
			elif h not in selection:
				selection.append(h)


# --- Aufstellung --------------------------------------------------------------

## Der Aufmarschraum ist ein Bogen: vorn schmal, hinten breit.
static func zone_width(z: float) -> float:
	return 3000.0 * sqrt(maxf(0.0, 1.0 - pow((z - 3900.0) / 2500.0, 2.0)))


static func zone_clamp(p: Vector3) -> Vector3:
	p.z = clampf(p.z, 1480.0, 3650.0)
	var w := zone_width(p.z)
	p.x = clampf(p.x, -w, w)
	return p


func _grab(p: Vector2) -> void:
	deploy_ship = null
	deploy_group = ""
	var best := 46.0
	for id: String in battle.groups:
		var d := bird.unproject_position(battle.groups[id].pos).distance_to(p)
		if d < best:
			best = d
			deploy_group = id
			dragging = true
	if dragging:
		return
	var s := ship_at(p, 40.0)
	if s:
		if s.group != "" and s.side == 0:
			deploy_group = s.group
		else:
			deploy_ship = s
		dragging = s.side == 0 and s.wing >= 0


func _drag(p: Vector2) -> void:
	var g := bird.ground(p)
	if deploy_group != "":
		g = g.clamp(Vector3(-4200, 0, -4600), Vector3(4200, 0, 3600))
		for e in battle.enemies_of(0):
			var d := g - Vector3(e.position.x, 0, e.position.z)
			if d.length() < 1100.0:
				g += d.normalized() * (1100.0 - d.length())
		var grp: Dictionary = battle.groups[deploy_group]
		grp.pos = battle.terrain.clear_of(g, 260.0)
		# Zeigt beim Ziehen von selbst zum Feind.
		var to := Vector3(0, 0, -2500) - g
		grp.yaw = atan2(-to.x, -to.z)
	elif deploy_ship and p.y < hud.deploy.bar_top():
		place_ship(deploy_ship, g)


## Stellt ein Schiff an diesen Punkt. Ein Führungsschiff nimmt seinen ganzen Verband mit.
func place_ship(s: Ship, g: Vector3) -> void:
	g = zone_clamp(battle.terrain.clear_of(g, s.length * 0.5))
	s.position.x = g.x
	s.position.z = g.z
	_push_apart(s)
	if s.lead:
		s.formation = s.lead.basis.inverse() * (s.position - s.lead.position)
		s.formation.y = 0.0
	else:
		s.home_pos = s.position
		battle.line_up(s)


func _push_apart(s: Ship) -> void:
	for o in battle.ships:
		if o == s or o.side != 0 or o.group != "" or (o.lead and s.lead == null) or not o.visible:
			continue
		var d := s.position - o.position
		d.y = 0
		var r := (s.length + o.length) * (0.5 if s.lead == null else 0.35)
		if d.length() < r:
			var n := d.normalized() if d.length() > 1.0 else Vector3.RIGHT
			s.position += n * (r - d.length())


## Schiffe der Eingriffsgruppen stehen in der Aufstellung an ihrem Sprungpunkt.
func _place_reserves() -> void:
	for id: String in battle.groups:
		var list := battle.group_ships(id)
		var g: Dictionary = battle.groups[id]
		for i in list.size():
			var at := Battle.jump_spot(i, list.size())
			list[i].position = (g.pos as Vector3) + Basis(Vector3.UP, g.yaw) * at
			list[i].rotation.y = g.yaw


func apply_formation(i: int) -> void:
	battle.set_formation(i)
