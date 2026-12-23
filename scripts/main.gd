class_name Main
extends Node3D
## Ablauf des Prototyps: Menü, Aufstellung, Schlacht, Ergebnis. Nimmt alle Eingaben an.

signal left(result: Dictionary)        # zurück zur Brücke, result ist bei Einzelschlachten leer

enum Mode { MENU, DEPLOY, BATTLE, END }

const ZONE := Rect2(-2600, 1500, 5200, 2100)
const SPEEDS: Array[float] = [0.25, 0.5, 1.0, 2.0, 4.0]
## Positionen relativ zum Flaggschiff, in der Reihenfolge der Kapitäne.
const FORMATIONS := [
	["Linie", [Vector3(-800, 0, -50), Vector3(800, 0, -50), Vector3(-1500, 0, -100), Vector3(1500, 0, -100), Vector3(-2150, 0, -100)]],
	["Keil", [Vector3(-600, 0, -350), Vector3(600, 0, -350), Vector3(-1150, 0, 50), Vector3(1150, 0, 50), Vector3(0, 0, -900)]],
	["Schutz", [Vector3(-450, 0, -550), Vector3(450, 0, -550), Vector3(-700, 0, 100), Vector3(700, 0, 100), Vector3(0, 0, -850)]],
]

var campaign := {}                    # siehe Battle.campaign
var withdrawn := false
var mode: Mode = Mode.MENU
var battle: Battle
var space: Space
var bridge: Bridge
var bird: BirdCamera
var hud: Hud
var quality := 2
var difficulty := 1
var show_help := false
var menu_open := false
var paused := false
var speed := 1.0
var bird_view := false
var selection: Array[Ship] = []
var flag_selected := false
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
			AutoTest.simulate(self, int(a.get_slice("=", 1)), int(a.get_slice("=", 2)))
			return
	randomize()
	space = Space.new()
	add_child(space)
	bird = BirdCamera.new()
	add_child(bird)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.main = self
	layer.add_child(hud)
	_load_settings()
	space.apply_quality(quality)
	if not campaign.is_empty():
		space.set_planet(campaign.planet, campaign.seed)
	_new_battle()
	bird.current = true
	if not campaign.is_empty():
		start_deploy()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			AutoTest.shots(self, a.get_slice("=", 1))


func _load_settings() -> void:
	quality = Settings.value("grafik/stufe")
	difficulty = Settings.value("spiel/gegner")
	Settings.apply()


func _save_settings() -> void:
	Settings.put("grafik/stufe", quality)
	Settings.put("spiel/gegner", difficulty)


func _new_battle() -> void:
	if battle:
		battle.queue_free()
		remove_child(battle)
	bridge = null
	battle = Battle.new()
	battle.difficulty = difficulty
	battle.campaign = campaign
	add_child(battle)
	battle.create_fleets()
	battle.radio.connect(hud.add_log)
	battle.finished.connect(_on_finished)
	battle.flagship_hit.connect(func(a: float) -> void: hud.flash = minf(1.0, hud.flash + a / 200.0))
	hud.log_lines.clear()
	selection.clear()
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
	bird.current = true
	bird.focus = Vector3(500, 0, 150)
	bird.turn = 0.0
	bird.tilt = deg_to_rad(66)
	bird.zoom = 7900.0
	bird.snap()
	if battle.captains.size() > 2:
		assign_group(battle.captains[2].ship, "alpha")
	deploy_ship = null
	deploy_group = ""
	_mouse()


func start_battle() -> void:
	mode = Mode.BATTLE
	battle.start()
	bridge = Bridge.new()
	battle.flagship.add_child(bridge)
	bridge.setup(battle)
	if battle.sound.hum:
		battle.sound.hum.play()
	bird.zoom = 3600.0
	bird.tilt = deg_to_rad(58)
	bird.focus = battle.flagship.position + Vector3(0, 0, -900)
	bird.snap()
	set_bird(false)


func set_bird(on: bool) -> void:
	if not on and not battle.flagship.alive():
		return
	bird_view = on
	box_from = Vector2.INF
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
	show_help = false
	menu_open = false
	_mouse()


func mouse_free() -> bool:
	return mode != Mode.BATTLE or bird_view or menu_open or show_help


func _mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if mouse_free() else Input.MOUSE_MODE_CAPTURED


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


## Ergebnis für die Galaxiekarte: Rumpf je Schiff von 0 bis 1 und was die Kapitäne erlebt haben.
func _result() -> Dictionary:
	var hulls := {}
	var crew := {}
	for s in battle.ships:
		hulls[s.info.id] = 0.0 if s.state == Ship.St.DEAD else maxf(0.02, s.hull / s.max_hull)
		if s.side == 0:
			crew[s.info.id] = {"kills": s.kills, "trust": s.captain.trust if s.captain else 1.0}
	return {"won": victory, "hulls": hulls, "crew": crew}


func cycle_quality() -> void:
	quality = (quality + 1) % 3
	space.apply_quality(quality)
	_save_settings()


func cycle_difficulty() -> void:
	difficulty = (difficulty + 1) % ShipDB.DIFFICULTY.size()
	_save_settings()
	if mode == Mode.MENU:
		_new_battle()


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
			var p := f.position + Vector3(sin(a) * 620.0, 130.0, -cos(a) * 620.0)
			bird.look_at_from_position(p, f.position + Vector3(-110, 20, -60))
		Mode.DEPLOY:
			_deploy_keys(dt)
			_place_reserves()
			bird.step(dt, false)
		Mode.BATTLE, Mode.END:
			var halted := paused or menu_open or show_help
			if not halted:
				_simulate(dt)
			if mode == Mode.BATTLE:
				_helm(dt)
			if bird_view:
				bird.step(dt)
			elif not menu_open and mode == Mode.BATTLE:
				bridge.walk(dt)
			if battle.flagship.alive():
				bridge.step(dt if not halted else 0.0)
			elif not bird_view:
				set_bird(true)
				bird.zoom = 2200.0
			selection = selection.filter(func(s: Ship) -> bool: return s.alive() or s.state == Ship.St.RESERVE)
	battle.projectiles.render()
	battle.fx.render()
	hud.step(dt)


## Zerlegt schnelle Zeit in kleine Schritte, damit nichts durch Schilde fliegt.
func _simulate(dt: float) -> void:
	var left := dt * speed
	while left > 0.0001:
		var s := minf(left, 0.034)
		battle.step(s)
		left -= s


func _helm(dt: float) -> void:
	var f := battle.flagship
	var r := 0.0
	if Input.is_key_pressed(KEY_LEFT): r += 1.0
	if Input.is_key_pressed(KEY_RIGHT): r -= 1.0
	f.rudder = r
	if r != 0.0:
		_manual()
	var t := 0.0
	if Input.is_key_pressed(KEY_UP): t += 1.0
	if Input.is_key_pressed(KEY_DOWN): t -= 1.0
	if t != 0.0:
		_manual()
		f.throttle = clampf(f.throttle + t * dt * 0.6, 0.0, 1.0)


func _manual() -> void:
	var f := battle.flagship
	if f.helm != "manuell":
		f.throttle = clampf(f.speed / float(f.spec.speed), 0.0, 1.0)
		f.helm = "manuell"


# --- Eingaben ----------------------------------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	if hud == null:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		_key(e)
	elif e is InputEventMouseMotion:
		if mode == Mode.BATTLE and not mouse_free():
			bridge.look(e.relative)
		elif mode == Mode.DEPLOY and dragging:
			_drag(e.position)
	elif e is InputEventMouseButton:
		_mouse_button(e)


func _key(e: InputEventKey) -> void:
	var a := Hotkeys.action_for(e)
	match a:
		"hilfe":
			toggle_help()
			return
		"vollbild":
			Settings.toggle_fullscreen()
			return
		"ton":
			Settings.toggle_mute()
			return
	if show_help:
		if a == "menue":
			toggle_help()
		return
	match mode:
		Mode.MENU:
			if a == "ja": start_deploy()
		Mode.DEPLOY:
			_key_deploy(e.keycode)
		Mode.BATTLE:
			if a == "menue":
				toggle_menu()
			elif not menu_open:
				_key_battle(a, e.shift_pressed)
		Mode.END:
			if a == "ja":
				if campaign.is_empty():
					start_deploy()
				else:
					quit()


func _key_deploy(k: Key) -> void:
	match k:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			if k - KEY_1 < battle.captains.size():
				deploy_ship = battle.captains[k - KEY_1].ship
		KEY_L, KEY_A, KEY_B:
			if deploy_ship:
				assign_group(deploy_ship, {KEY_L: "", KEY_A: "alpha", KEY_B: "beta"}[k])
		KEY_F1, KEY_F2, KEY_F3:
			apply_formation(k - KEY_F1)
		KEY_ENTER, KEY_KP_ENTER:
			start_battle()


func _key_battle(a: String, shift: bool) -> void:
	var f := battle.flagship
	var snd := battle.sound
	match a:
		"pause": paused = not paused
		"ansicht": set_bird(not bird_view)
		"schneller": speed = SPEEDS[mini(SPEEDS.find(speed) + 1, SPEEDS.size() - 1)]
		"langsamer": speed = SPEEDS[maxi(SPEEDS.find(speed) - 1, 0)]
		"ja": battle.answer(true)
		"nein": battle.answer(false)
		"alpha", "beta": battle.call_group(a)
		"alle":
			selection.clear()
			for c in battle.captains:
				if c.ship.state == Ship.St.ACTIVE:
					selection.append(c.ship)
		"schiff_1", "schiff_2", "schiff_3", "schiff_4", "schiff_5":
			select_ship(int(a.right(1)) - 1, shift)
		"o_angriff", "o_flanke", "o_folgen", "o_halten", "o_decken", "o_rueckzug":
			_order(a.trim_prefix("o_"))
	if not f.alive():
		return
	match a:
		"kurs", "breitseite":
			if _need_target():
				f.helm = a
				battle.crew("steuer", "Kurs auf die %s liegt an." % f.target.ship_name if a == "kurs" else "Aye, ich drehe die Breitseite zur %s." % f.target.ship_name)
				snd.ui("order")
		"stopp":
			f.helm = "halt"
			f.throttle = 0.0
			battle.crew("steuer", "Maschinen stopp.")
		"ziel_blick": _target_under_cursor()
		"ziel_weiter": _next_target()
		"teilziel":
			if _need_target():
				var list: Array[String] = [""]
				list.append_array(ShipDB.SUBS)
				f.target_sub = list[(list.find(f.target_sub) + 1) % list.size()]
				snd.ui("order")
		"feuer":
			f.fire_free = not f.fire_free
			battle.crew("waffen", "Feuer frei!" if f.fire_free else "Feuer eingestellt.")
		"torpedo":
			if _need_target():
				if f.torpedoes_ready() == 0:
					battle.crew("waffen", "Rohre werden geladen, noch %d Sekunden." % int(ceilf(f.torpedo_wait())))
				else:
					var n := f.fire_torpedoes()
					battle.crew("waffen", "%d Torpedos unterwegs zur %s!" % [n, f.target.ship_name] if n > 0 else "Ziel außerhalb des Schussfelds. Bug zum Ziel drehen!")
		"e_waffen", "e_schilde", "e_antrieb", "e_normal":
			f.energy = "" if a == "e_normal" else a.trim_prefix("e_")
			battle.crew("technik", "Energie ausgeglichen." if f.energy == "" else "Energie auf %s umgeleitet." % Hud.ENERGY_LABEL[f.energy])
			snd.ui("order")
		"reparatur": battle.repair()


func _need_target() -> bool:
	var t := battle.flagship.target
	if t and t.alive():
		return true
	battle.crew("waffen", "Kein Ziel erfasst. Mit Tab eines wählen.")
	return false


func set_target(t: Ship) -> void:
	var f := battle.flagship
	if f.target != t:
		f.target_sub = ""
	f.target = t
	battle.sound.ui("order")


func _next_target() -> void:
	var f := battle.flagship
	var list := battle.enemies_of(0)
	list.sort_custom(func(a: Ship, b: Ship) -> bool: return f.distance_to(a) < f.distance_to(b))
	if not list.is_empty():
		set_target(list[(list.find(f.target) + 1) % list.size()])


func select_ship(i: int, add := false) -> void:
	if i >= battle.captains.size():
		return
	var s := battle.captains[i].ship
	if not add:
		selection.clear()
		flag_selected = false
	if s.alive() or s.state == Ship.St.RESERVE:
		if s in selection:
			selection.erase(s)
		else:
			selection.append(s)
	battle.sound.ui("order")


func _order(type: String) -> void:
	if selection.is_empty():
		battle.crew("funk", "Welches Schiff, Admiral? Wählen Sie mit 1 bis 5 oder 0 für alle.")
		return
	if type in ["angriff", "flanke"]:
		if _need_target():
			battle.order_ships(selection, type, battle.flagship.target)
	else:
		battle.order_ships(selection, type)


## Schiff unter einem Bildpunkt, mit etwas Toleranz.
func ship_at(p: Vector2, tolerance := 34.0) -> Ship:
	var cam := camera()
	var h := get_viewport().get_visible_rect().size.y
	var best: Ship = null
	var bd := INF
	for s in battle.ships:
		if not s.visible or not s.alive() or cam.is_position_behind(s.position) or (s.is_flagship and not bird_view):
			continue
		var d := cam.unproject_position(s.position).distance_to(p)
		var px := s.length * 0.5 * h / (cam.global_position.distance_to(s.position) * 2.0 * tan(deg_to_rad(cam.fov) * 0.5))
		if d < maxf(tolerance, px) and d < bd:
			bd = d
			best = s
	return best


func _pointer() -> Vector2:
	return hud.get_local_mouse_position() if bird_view else hud.size * 0.5


func _target_under_cursor() -> void:
	var s := ship_at(_pointer(), 60.0)
	if s and s.side == 1:
		set_target(s)


func _mouse_button(e: InputEventMouseButton) -> void:
	if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if e.pressed and bird_view:
			bird.wheel(-1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0)
		return
	if e.button_index == MOUSE_BUTTON_LEFT and e.pressed and mouse_free() and hud.click(e.position):
		return
	if show_help or menu_open:
		return
	if mode == Mode.DEPLOY and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_grab(e.position)
		else:
			dragging = false
	elif mode == Mode.BATTLE:
		if bird_view:
			_bird_mouse(e)
		elif e.pressed:
			_bridge_mouse(e)


func _bridge_mouse(e: InputEventMouseButton) -> void:
	var s := ship_at(_pointer(), 60.0)
	if s == null:
		return
	if e.button_index == MOUSE_BUTTON_LEFT:
		if s.side == 1:
			set_target(s)
		else:
			select_ship(battle.captains.find(s.captain), e.shift_pressed)
	elif e.button_index == MOUSE_BUTTON_RIGHT and s.side == 1:
		battle.order_ships(selection, "angriff", s)


func _bird_mouse(e: InputEventMouseButton) -> void:
	if e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			box_from = e.position
		elif box_from != Vector2.INF:
			var r := Rect2(box_from, e.position - box_from).abs()
			box_from = Vector2.INF
			_select_box(r, e.shift_pressed)
	elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		var s := ship_at(e.position)
		var f := battle.flagship
		if s and s.side == 1:
			battle.order_ships(selection, "angriff", s)
			if flag_selected and f.alive():
				set_target(s)
				f.helm = "breitseite"
		elif s == null:
			var p := bird.ground(e.position)
			battle.order_ships(selection, "bewegen", null, p)
			if flag_selected and f.alive():
				f.helm_pos = p
				f.helm = "position"
				battle.crew("steuer", "Neuer Kurs liegt an.")


func _select_box(r: Rect2, add: bool) -> void:
	if not add:
		selection.clear()
		flag_selected = false
	if r.size.length() < 12.0:
		var s := ship_at(r.position)
		if s == null:
			return
		if s.side == 1:
			set_target(s)
		elif s.is_flagship:
			flag_selected = true
		elif s not in selection:
			selection.append(s)
		return
	for s in battle.ships:
		if s.side == 0 and s.alive() and not bird.is_position_behind(s.position) and r.has_point(bird.unproject_position(s.position)):
			if s.is_flagship:
				flag_selected = true
			elif s not in selection:
				selection.append(s)


# --- Aufstellung --------------------------------------------------------------

func _deploy_keys(dt: float) -> void:
	var v := Vector3.ZERO
	if Input.is_key_pressed(KEY_UP): v.z -= 1.0
	if Input.is_key_pressed(KEY_DOWN): v.z += 1.0
	if Input.is_key_pressed(KEY_LEFT): v.x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT): v.x += 1.0
	bird.focus += v * bird.zoom * 0.7 * dt
	if deploy_group != "":
		if Input.is_key_pressed(KEY_Q): battle.groups[deploy_group].yaw += dt * 1.6
		if Input.is_key_pressed(KEY_E): battle.groups[deploy_group].yaw -= dt * 1.6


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
	if s and s.side == 0:
		if s.group != "":
			deploy_group = s.group
		else:
			deploy_ship = s
		dragging = true


func _drag(p: Vector2) -> void:
	var g := bird.ground(p)
	if deploy_group != "":
		g = g.clamp(Vector3(-4200, 0, -4600), Vector3(4200, 0, 3600))
		for e in battle.enemies_of(0):
			var d := g - Vector3(e.position.x, 0, e.position.z)
			if d.length() < 1100.0:
				g += d.normalized() * (1100.0 - d.length())
		var grp: Dictionary = battle.groups[deploy_group]
		grp.pos = g
		# Zeigt beim Ziehen von selbst zum Feind.
		var to := Vector3(0, 0, -2500) - g
		grp.yaw = atan2(-to.x, -to.z)
	elif deploy_ship:
		deploy_ship.position.x = clampf(g.x, ZONE.position.x, ZONE.end.x)
		deploy_ship.position.z = clampf(g.z, ZONE.position.y, ZONE.end.y)
		_push_apart(deploy_ship)


func _push_apart(s: Ship) -> void:
	for o in battle.ships:
		if o == s or o.side != 0 or o.group != "":
			continue
		var d := s.position - o.position
		d.y = 0
		var r := (s.length + o.length) * 0.5
		if d.length() < r:
			var n := d.normalized() if d.length() > 1.0 else Vector3.RIGHT
			s.position += n * (r - d.length())


func assign_group(s: Ship, g: String) -> void:
	s.group = g
	deploy_ship = s
	if g == "":
		s.rotation.y = 0.0
		var i := battle.ships.find(s)
		var p: Vector3 = battle.player_list[i].pos
		s.position = Vector3(p.x, s.base_y, p.z)
		_push_apart(s)


## Schiffe der Eingriffsgruppen stehen in der Aufstellung an ihrem Sprungpunkt.
func _place_reserves() -> void:
	for id: String in battle.groups:
		var list := battle.group_ships(id)
		var g: Dictionary = battle.groups[id]
		for i in list.size():
			var x: float = (float(i) - (list.size() - 1) * 0.5) * 480.0
			list[i].position = (g.pos as Vector3) + Basis(Vector3.UP, g.yaw).x * x
			list[i].rotation.y = g.yaw


func apply_formation(i: int) -> void:
	var f := battle.flagship
	f.position = Vector3(0, f.base_y, 2700)
	for k in battle.captains.size():
		var s := battle.captains[k].ship
		if s.group == "":
			var p: Vector3 = f.position + (FORMATIONS[i][1][k] as Vector3)
			s.position = Vector3(p.x, s.base_y, p.z)
