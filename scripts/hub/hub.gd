class_name Hub
extends Node3D
## Die Kampagne auf der Brücke des Mutterschiffs. Der Holotisch ist die Galaxiekarte, die Konsolen
## öffnen Forschung, Schiffbau und so weiter. Vor dem Fenster liegt der Planet des Systems,
## in dem das Flaggschiff steht, oder der Hyperraum.

signal battle_wanted(setup: Dictionary)
signal single_battle_wanted
signal career_wanted

enum View { BRIDGE, TABLE }

const ZOOM_MIN := 0.42
const ZOOM_MAX := 2.55
const STATIONS := [
	["ansicht", "Galaxiekarte", Vector3(0, 1.1, -1.3)],
	["forschung", "Forschung", Vector3(-3.3, 1.25, -5.0)],
	["diplomatie", "Diplomatie", Vector3(3.3, 1.25, -5.0)],
	["schiffbau", "Schiffbau", Vector3(-6.7, 1.25, -3.2)],
	["flotten", "Flotten", Vector3(6.7, 1.25, -3.2)],
	["reich", "Reich", Vector3(-8.1, 1.25, 0.2)],
	["logbuch", "Logbuch", Vector3(8.1, 1.25, 0.2)],
	["optionen", "Optionen", Vector3(8.1, 1.25, 3.6)],
	["menue", "Hauptmenü", Vector3(-8.1, 1.25, 3.6)],
]
## Gelände der Schlacht je Ort, alles andere ist offener Raum.
const TERRAIN := {"asteroiden": "asteroiden", "nebel": "nebel", "truemmer": "truemmer", "schwarzesloch": "schwarzes_loch"}
## Begleitschiffe vor dem Fenster, relativ zum Flaggschiff.
const ESCORT := [Vector3(-520, -60, -1150), Vector3(560, -40, -1300), Vector3(-1150, 30, -1500), Vector3(1250, 60, -1750), Vector3(120, -130, -2300)]

var galaxy: Galaxy
var playing := false                 # false: Hauptmenü, die Galaxie auf dem Tisch ist nur Kulisse
var view: View = View.BRIDGE
var space: Space
var flagship: Ship
var escorts: Array[Ship] = []
var bridge: Bridge
var map: HoloMap
var ui: HubUi
var overlay: MapOverlay
var sound: Sound
var labels: Array[Label3D] = []
var station := -1                    # Station im Blick
var selected: Array[int] = []        # Flotten
var selected_system := -1
var marked: Array[int] = []          # markierte Schiffe zum Abteilen
var box_from := Vector2.INF
var last_event := -1
var focus := Vector2.ZERO            # Kartenmitte in Tischmetern
var reports: Array[Dictionary] = []   # noch nicht gelesene Schlachtberichte
var zoom := 2.4
var _zoom := 2.4
var _blend := 0.0                    # 0 Brücke, 1 Kartentisch
var _hyper := 0.0
var _flash := 0.0
var _tunnel: ShaderMaterial
var _tunnel_node: MeshInstance3D
var _look := ""                      # was gerade vor dem Fenster ist
var _fleet_look := ""
var _refresh := 0.0
var _panning := false
var reachable := {}                  # Systeme, die die gewählte Flotte in dieser Runde erreicht
var _menu_time := 0.0


func _ready() -> void:
	space = Space.new()
	add_child(space)
	sound = Sound.new()
	add_child(sound)
	_tunnel_mesh()
	map = HoloMap.new()
	var layer := CanvasLayer.new()
	add_child(layer)
	overlay = MapOverlay.new()
	overlay.hub = self
	layer.add_child(overlay)
	ui = HubUi.new()
	ui.hub = self
	layer.add_child(ui)
	Settings.apply()
	space.apply_quality(Settings.value("grafik/stufe"))
	to_main_menu()
	sound.start_hum()


func _tunnel_mesh() -> void:
	_tunnel_node = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 15000.0
	s.height = 30000.0
	_tunnel_node.mesh = s
	_tunnel = ShaderMaterial.new()
	_tunnel.shader = preload("res://shaders/hyperspace.gdshader")
	_tunnel.render_priority = -10          # vor Glas und Beschriftung zeichnen
	_tunnel_node.material_override = _tunnel
	_tunnel_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tunnel_node.visible = false
	add_child(_tunnel_node)


# --- Spiel beginnen, laden, speichern ---------------------------------------------

func to_main_menu() -> void:
	playing = false
	_set_galaxy(GalaxyGen.create("republik", 1, 1, 7))
	_set_view(View.BRIDGE)
	ui.show_popup("haupt")


func new_game(faction: String, size: int, difficulty: int) -> void:
	playing = true
	_set_galaxy(GalaxyGen.create(faction, size, difficulty, randi()))
	ui.close_all()
	_set_view(View.BRIDGE)
	ui.show_popup("willkommen")


func load_game(path: String) -> void:
	var g := SaveGames.load_game(path)
	if g == null:
		ui.toast("Dieser Spielstand lässt sich nicht laden.", "warnung")
		return
	playing = true
	_set_galaxy(g)
	ui.close_all()
	_set_view(View.TABLE)
	ui.close_popup()                   # öffnet ein wartendes Angebot
	ui.toast("Spielstand geladen.", "gut")


func save_game(title: String) -> void:
	if playing:
		var ok := SaveGames.save(galaxy, title)
		ui.toast("Gespeichert: %s" % title if ok else "Speichern fehlgeschlagen.", "gut" if ok else "warnung")


func _set_galaxy(g: Galaxy) -> void:
	galaxy = g
	selected.clear()
	marked.clear()
	selected_system = -1
	last_event = -1
	g.note.connect(_on_note)
	g.moved.connect(_on_moved)
	g.turn_started.connect(_on_turn_started)
	g.battle_ready.connect(func(_b: Dictionary) -> void:
		if playing:
			SaveGames.save(galaxy, SaveGames.BEFORE_BATTLE))
	reports.clear()
	CommanderView.picking = ""
	g.battle_reported.connect(func(r: Dictionary) -> void:
		if playing:
			reports.append(r))
	g.offer_received.connect(func(_o: Dictionary) -> void:
		sound.ui("call")
		ui.show_popup("angebot"))
	g.ended.connect(func(_v: bool) -> void: ui.show_popup("ende"))
	g.borders_changed.connect(refresh_map)
	ui.clear_toasts()
	_fleet_look = ""
	_look = ""
	_update_ships()
	map.show_galaxy(g)
	_update_window(true)
	var home := flag_fleet()
	focus = _table2(g.systems[home.at if not home.is_empty() else int(g.me().capital)].pos)
	zoom = 1.5
	_zoom = zoom
	ui.rebuild()


# --- Flaggschiff und Blick aus dem Fenster -------------------------------------------

func flag_fleet() -> Dictionary:
	for f: Dictionary in galaxy.fleets_of(galaxy.player):
		for s: Dictionary in f.ships:
			if s.flag:
				return f
	return {}


func flag_ship() -> Dictionary:
	for s: Dictionary in flag_fleet().get("ships", []):
		if s.flag:
			return s
	return {}


## Baut Flaggschiff, Brücke und Begleitschiffe neu auf, wenn sich die Flotte geändert hat.
func _update_ships() -> void:
	var own := flag_ship()
	var cls: String = own.get("class", ShipDB.class_of(galaxy.player, "schlachtschiff"))
	var others := []
	for s: Dictionary in flag_fleet().get("ships", []):
		if not s.flag and others.size() < ESCORT.size():
			others.append({"name": "Begleiter", "class": s["class"], "outfit": s.get("outfit", {})})
	var outfit: Dictionary = own.get("outfit", {})
	if flagship:
		flagship.visual.repaint(livery())
	var key := "%s %s %s %s" % [galaxy.player, cls, outfit, others]
	if key == _fleet_look:
		return
	_fleet_look = key
	for e in escorts:
		e.queue_free()
	escorts.clear()
	if flagship == null or flagship.cls != cls or flagship.faction != galaxy.player or flagship.info.outfit != outfit:
		_build_bridge(cls, own.get("name", "Morgenstern"), outfit)
	for i in others.size():
		var e := Ship.new()
		add_child(e)
		e.setup(null, others[i].merged({"pos": ESCORT[i]}), 0, galaxy.player)
		escorts.append(e)


## Eigene Farben des Mutterschiffs, leer sind die der Fraktion.
func livery() -> Dictionary:
	return galaxy.me().get("livery", {})


func _build_bridge(cls: String, ship_name: String, outfit: Dictionary) -> void:
	var yaw := 0.0
	var pitch := -0.12
	var walker := Vector3(0, 0, 3.4)
	var seated := false
	if map.get_parent():
		map.get_parent().remove_child(map)
	if flagship:
		yaw = bridge.yaw
		pitch = bridge.pitch
		walker = bridge.walker
		seated = bridge.seated
		flagship.queue_free()
	labels.clear()
	flagship = Ship.new()
	add_child(flagship)
	flagship.setup(null, {"name": ship_name, "class": cls, "pos": Vector3.ZERO, "outfit": outfit, "paint": livery()}, 0, galaxy.player)
	bridge = Bridge.new()
	flagship.add_child(bridge)
	bridge.seated = seated
	bridge.setup(null, flagship)
	bridge.yaw = yaw
	bridge.pitch = pitch
	bridge.walker = walker
	bridge.holo_root.add_child(map)
	bridge.cam.current = true
	for s: Array in STATIONS:
		var l := Label3D.new()
		l.text = s[1]
		l.font = preload("res://fonts/Exo2.ttf")
		l.font_size = 60
		l.outline_size = 14
		l.outline_modulate = Color(0, 0.02, 0.05, 0.8)
		l.pixel_size = 0.0022 if s[0] == "ansicht" else 0.0040
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = s[2] + Vector3(0, 0.42 if s[0] != "ansicht" else 0.38, 0)
		l.layers = 2
		bridge.add_child(l)
		labels.append(l)


## Das Flaggschiff fliegt gerade von einem System zum nächsten.
func in_hyperspace() -> bool:
	var f := flag_fleet()
	return not f.is_empty() and map.trips.has(f.id)


func window_system() -> int:
	var f := flag_fleet()
	return int(f.at) if not f.is_empty() else int(galaxy.me().capital)


func _update_window(instantly := false) -> void:
	var hyper := in_hyperspace()
	var key := "hyper" if hyper else str(window_system())
	if key == _look:
		return
	var was := _look
	_look = key
	if not instantly and was != "":
		_flash = 1.0
		sound.ui("hyper", -12.0)
	if instantly:
		_hyper = 1.0 if hyper else 0.0
	if not hyper:
		var s: Dictionary = galaxy.systems[window_system()]
		space.set_planet(s.planet, s.seed)


func _step_window(dt: float) -> void:
	_update_window()
	_hyper = move_toward(_hyper, 1.0 if _look == "hyper" else 0.0, dt * 1.6)
	_flash = maxf(0.0, _flash - dt * 1.4)
	_tunnel_node.visible = _hyper > 0.0 or _flash > 0.0
	_tunnel.set_shader_parameter("amount", smoothstep(0.0, 1.0, _hyper))
	_tunnel.set_shader_parameter("flash", _flash * _flash)
	# Im Hyperraum kommt das Licht blau von vorn, am Kartentisch wird der Raum dunkler.
	var dim := 1.0 - 0.72 * _blend
	space.sun.light_energy = lerpf(2.2, 0.45, _hyper) * dim
	space.sun.light_color = Color(1.0, 0.94, 0.86).lerp(Color(0.45, 0.68, 1.0), _hyper)
	space.show_site(_hyper < 1.0)
	for l in bridge.room_lights:
		l.light_energy = 3.6 * dim


# --- Ablauf --------------------------------------------------------------------

func _process(delta: float) -> void:
	var dt := minf(delta, 0.1)
	if playing:
		_step_turn()
	_refresh -= dt
	if _refresh <= 0.0:
		_refresh = 0.25
		_drop_lost()
		_update_ships()
		refresh_map()
	if playing and not galaxy.ending and not map.busy():
		_next_report()
		_next_event()
	_step_window(dt)
	# Auf der Brücke soll man den Hyperraum auch sehen, auf der Karte zählt Tempo.
	map.pace = 3.0 if view == View.BRIDGE and in_hyperspace() else 0.45
	map.step(dt)
	_step_camera(dt)
	ui.step(dt)
	overlay.queue_redraw()
	var want := Input.MOUSE_MODE_VISIBLE if mouse_free() else Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode != want:
		Input.mouse_mode = want


## Lässt die Reiche nacheinander ziehen. Sichtbare Flüge und Schlachten halten den Ablauf an.
func _step_turn() -> void:
	if ui.popup != "" or map.busy():
		return
	var until := Time.get_ticks_msec() + 12
	while galaxy.ending and galaxy.battle.is_empty() and not map.busy() and Time.get_ticks_msec() < until and ui.popup == "":
		galaxy.step_turn()
	if not galaxy.battle.is_empty() and not map.busy():
		_battle_found()


## Beendet die Runde des Spielers.
func end_turn() -> void:
	if galaxy.ending or map.busy() or not galaxy.battle.is_empty() or galaxy.over and not galaxy.me().alive:
		return
	sound.ui("order")
	galaxy.end_turn()


func _on_moved(id: int, from: int, to: int) -> void:
	var f := galaxy.fleet(id)
	if playing and (f.owner == galaxy.player or Settings.value("karte/gegnerzuege") and (map.seen.has(from) or map.seen.has(to))):
		map.fly(id, from, to)


func _on_turn_started() -> void:
	if not playing:
		return
	refresh_map()
	_update_ships()
	sound.ui("call", -14.0)
	var every: int = [0, 1, 3][int(Settings.value("karte/autospeichern"))]
	if every > 0 and galaxy.turn % every == 0:
		SaveGames.save(galaxy, SaveGames.AUTO)


## Was vor dem Ende der Runde noch offen ist.
func open_points() -> Array[String]:
	var out: Array[String] = []
	if galaxy.me().research.is_empty() and GalaxyDB.tech_lines(galaxy.player).any(func(l: String) -> bool: return galaxy.research_problem(galaxy.player, l) == ""):
		out.append("Forschung ohne Auftrag")
	var idle := galaxy.fleets_of(galaxy.player).filter(_idle).size()
	if idle > 0:
		out.append("1 Flotte untätig" if idle == 1 else "%d Flotten untätig" % idle)
	var yards := galaxy.systems_of(galaxy.player).filter(func(s: Dictionary) -> bool: return s.buildings.has("werft") and s.yard.is_empty() and s.occ.is_empty()).size()
	if yards > 0:
		out.append("1 Werft ohne Auftrag" if yards == 1 else "%d Werften ohne Auftrag" % yards)
	return out


## Steht ohne Befehl herum, obwohl sie noch fliegen könnte. Wer gerade ein System einnimmt, hat zu tun.
func _idle(f: Dictionary) -> bool:
	return f.path.is_empty() and f.moves > 0.3 and galaxy.systems[f.at].owner == galaxy.player


func mouse_free() -> bool:
	return view == View.TABLE or ui.wants_mouse()


func refresh_map() -> void:
	map.refresh(selected, selected_system)
	var own := own_selected()
	reachable = galaxy.reach(own[0], map.seen) if own.size() == 1 and not galaxy.ending else {}


func _drop_lost() -> void:
	selected = selected.filter(func(id: int) -> bool: return not galaxy.fleet(id).is_empty() and map.is_seen(galaxy.fleet(id)))
	marked = marked.filter(func(id: int) -> bool: return selected.any(func(f: int) -> bool:
		return galaxy.fleet(f).ships.any(func(s: Dictionary) -> bool: return s.id == id)))



func _step_camera(dt: float) -> void:
	_blend = move_toward(_blend, 1.0 if view == View.TABLE else 0.0, dt * 2.6)
	_zoom = lerpf(_zoom, zoom, minf(1.0, dt * 10.0))
	if view == View.BRIDGE and not ui.wants_mouse() and not bridge.seated:
		bridge.walk(dt)
	if ui.popup == "haupt" or ui.popup == "neu":
		_menu_time += dt
		bridge.seated = false
		bridge.walker = Vector3(0.5, 0, 4.0)
		bridge.yaw = sin(_menu_time * 0.07) * 0.10 + 0.12
		bridge.pitch = -0.13
	elif view == View.TABLE:
		_pan_keys(dt)
	bridge.step(dt)
	var t := smoothstep(0.0, 1.0, _blend)
	if t > 0.0:
		bridge.cam.transform = bridge.cam.transform.interpolate_with(_table_view(), t)
		bridge.cam.fov = lerpf(72.0, 48.0, t)
	else:
		bridge.cam.fov = 72.0
	_find_station()


func _table_view() -> Transform3D:
	var k := inverse_lerp(ZOOM_MIN, ZOOM_MAX, _zoom)
	var tilt := deg_to_rad(lerpf(52.0, 74.0, k))
	var b := Basis(Vector3.RIGHT, -tilt)
	return Transform3D(b, bridge.holo_root.position + Vector3(focus.x, 0, focus.y) + b.z * _zoom)


func _pan_keys(dt: float) -> void:
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return                       # hier wird gerade getippt
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1.0
	if Settings.value("spiel/randscrollen") and DisplayServer.window_is_focused():
		var m := overlay.get_local_mouse_position()
		if m.x < 4.0: v.x -= 1.0
		if m.y < 4.0: v.y -= 1.0
		if m.x > overlay.size.x - 5.0: v.x += 1.0
		if m.y > overlay.size.y - 5.0: v.y += 1.0
	focus = (focus + v * _zoom * 0.85 * dt * float(Settings.value("spiel/kartentempo"))).limit_length(HoloMap.RADIUS * 0.85)


func _find_station() -> void:
	station = -1
	var active := view == View.BRIDGE and not ui.wants_mouse()
	var best := 0.955
	for i in STATIONS.size():
		var to: Vector3 = (STATIONS[i][2] - bridge.cam.position).normalized()
		var d := to.dot(-bridge.cam.basis.z)
		if active and d > best:
			best = d
			station = i
	for i in labels.size():
		labels[i].visible = view == View.BRIDGE and _blend < 0.3 and ui.popup == "" and i != station
		labels[i].modulate = Color(0.70, 0.86, 1.0, 0.85)


func _set_view(v: View) -> void:
	view = v
	box_from = Vector2.INF
	_panning = false
	if v == View.BRIDGE:
		ui.close_panel()


## Der Kommandosessel ist von überall aus erreichbar, auch direkt von der Karte.
func toggle_seat() -> void:
	if view == View.TABLE:
		_set_view(View.BRIDGE)
		bridge.sit()
	elif bridge.seated:
		bridge.stand()
	else:
		bridge.sit()
	sound.ui("order")


func toggle_view() -> void:
	_set_view(View.BRIDGE if view == View.TABLE else View.TABLE)
	sound.ui("order")


# --- Meldungen und Schlachten ----------------------------------------------------

func _on_note(text: String, kind: String, sys: int) -> void:
	if not playing:
		return
	if sys >= 0:
		last_event = sys
	ui.toast(text, kind)
	if kind == "krieg" and (GalaxyDB.empire_name(galaxy.player) in text or "belagert" in text or "gefallen" in text):
		sound.ui("alarm", -14.0)


func _battle_found() -> void:
	sound.ui("alarm", -10.0)
	jump_to(galaxy.battle.sys)
	ui.show_popup("schlacht")


func battle_auto() -> void:
	ui.close_popup()
	galaxy.auto_resolve(galaxy.battle)
	_after_battle()


func battle_evade() -> void:
	ui.close_popup()
	galaxy.evade()
	_after_battle()


func battle_lead() -> void:
	ui.close_popup()
	battle_wanted.emit(battle_setup())


## Zeigt den nächsten Schlachtbericht. Während die anderen ziehen, sammeln sie sich bis zum Ende der Runde.
func _next_report() -> void:
	if not reports.is_empty() and ui.popup == "" and playing:
		jump_to(reports[0].sys)
		ui.show_popup("ergebnis")
		sound.ui("call", -12.0)


## Ein Ereignis kommt erst, wenn alles andere gelesen ist. Nach dem Laden meldet es sich wieder.
func _next_event() -> void:
	if not galaxy.event.is_empty() and reports.is_empty() and galaxy.battle.is_empty() and ui.popup == "":
		sound.ui("call")
		ui.show_popup("ereignis")


func report_read() -> void:
	reports.pop_front()
	ui.close_popup()
	_next_report()


func reports_skip() -> void:
	reports.clear()
	ui.close_popup()


func _after_battle() -> void:
	_next_report()
	_drop_lost()
	_update_ships()
	refresh_map()
	ui.rebuild()


## Was die Schlacht über beide Flotten wissen muss. Siehe Battle.campaign.
func battle_setup() -> Dictionary:
	var pair := galaxy.battle_fleets()
	var s: Dictionary = galaxy.systems[galaxy.battle.sys]
	var out := {"title": "Schlacht um %s" % s.name, "planet": s.planet, "seed": s.seed, "terrain": TERRAIN.get(s.planet, "offen"),
		"direct_result": true}                 # Das Ergebnis zeigt der Bericht auf der Karte
	for i in 2:
		var f: Dictionary = pair[i]
		var list: Array = f.ships.duplicate()
		# Das Flaggschiff führt. Fehlt es, übernimmt das stärkste Schiff.
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return galaxy.ship_power(f.owner, a) + (1e6 if a.flag else 0.0) > galaxy.ship_power(f.owner, b) + (1e6 if b.flag else 0.0))
		var site := galaxy.site_mods(s.id, f.arrived < pair[1 - i].arrived)
		var ships := []
		var wings := galaxy.wings_of(f) if i == 0 else {}
		for k in list.size():
			var ship: Dictionary = list[k]
			var mods := galaxy.ship_mods(f.owner, ship["class"])
			mods.hull *= site.hull
			mods.shield *= site.shield
			ships.append({"id": ship.id, "name": ship.name, "class": ship["class"], "hull": ship.hull, "mods": mods, "wing": wings.get(ship.id, 0),
				"outfit": ship.get("outfit", {}), "paint": livery() if ship.flag else {}})
			var lead := galaxy.commander_on(ship.id) if i == 0 else {}
			if not lead.is_empty():
				ships[-1].merge({"captain": lead.persona, "captain_name": lead.name, "trust": lead.trust})
		var defenses := galaxy.forts_for(f)
		for d: Dictionary in defenses:
			d.mods = galaxy.combat_mods(s.owner)
			d.mods.hull *= site.hull
			d.mods.shield *= site.shield
			d.faction = s.owner
		out["player" if i == 0 else "enemy"] = {"faction": f.owner, "mods": galaxy.combat_mods(f.owner), "ships": ships, "defenses": defenses}
	# Kommandanten, die in anderen Flotten fliegen, belegen ihren Platz auch hier.
	out.player.commanders = galaxy.commanders_in(pair[0]).duplicate(true)
	out.player.slots = CommanderDB.ACTIVE - galaxy.active_commanders().size() + out.player.commanders.size()
	out.player.used_names = galaxy.me().used_captains
	return out


func battle_done(result: Dictionary) -> void:
	var pair := galaxy.battle_fleets()
	if not result.has("ships"):                # älteres Ergebnis der Schlacht
		result.ships = result.crew
		result.trust = {}
		for id: int in result.crew:
			if not galaxy.commander_on(id).is_empty():
				result.trust[galaxy.commander_on(id).id] = result.crew[id].trust
	for id: int in result.ships:               # im Aufmarsch geänderte Zuteilung merken
		if result.ships[id].has("cmd"):
			galaxy.assign_ship(id, result.ships[id].cmd)
	galaxy.finish_battle(galaxy.battle, pair[0 if result.won else 1].id, result.hulls, result)
	bridge.cam.current = true
	_after_battle()


# --- Auswahl und Befehle ----------------------------------------------------------

func _table2(p: Vector2) -> Vector2:
	return p * map.scale_k


func jump_to(sys: int) -> void:
	if sys >= 0:
		focus = _table2(galaxy.systems[sys].pos)
		zoom = minf(zoom, 1.1)


func select_system(id: int) -> void:
	selected.clear()
	marked.clear()
	selected_system = id
	refresh_map()


func select_fleet(id: int, add := false) -> void:
	if not add:
		selected.clear()
	marked.clear()
	selected_system = -1
	if id in selected:
		selected.erase(id)
	else:
		selected.append(id)
	refresh_map()


## Nur eigene Flotten nehmen Befehle an.
func own_selected() -> Array:
	return selected.map(func(id: int) -> Dictionary: return galaxy.fleet(id)).filter(
		func(f: Dictionary) -> bool: return f.get("owner", "") == galaxy.player)


func order_move(sys: int, queue := false) -> void:
	var list := own_selected()
	if list.is_empty() or galaxy.ending or not galaxy.battle.is_empty():
		return
	var ok := false
	for f: Dictionary in list:
		ok = galaxy.move_fleet(f, sys, queue) or ok
	if not ok:
		var o: String = galaxy.systems[sys].owner
		ui.toast("Kein Weg dorthin. %s" % ("Ohne Bündnis oder Krieg darfst du nicht in das Gebiet von %s." % GalaxyDB.empire_name(o) if not galaxy.may_enter(galaxy.player, sys) else "Fremdes Gebiet versperrt die Route."), "warnung")
		return
	sound.ui("order")
	for f: Dictionary in list:
		galaxy.advance(f)
	_drop_lost()
	refresh_map()


func merge_selected() -> void:
	var list := own_selected()
	if list.size() == 1:
		list.append_array(galaxy.fleets_at(list[0].at).filter(func(f: Dictionary) -> bool: return f.owner == galaxy.player and f.id != list[0].id))
	var done := false
	for i in range(1, list.size()):
		done = galaxy.merge(list[0], list[i]) or done
	if done:
		select_fleet(list[0].id)
		sound.ui("order")
	else:
		ui.toast("Hier gibt es nichts zu vereinen. Flotten müssen im selben System stehen und haben höchstens %d Schiffe." % GalaxyDB.max_ships(galaxy.player), "warnung")


func split_selected() -> void:
	var list := own_selected()
	if list.size() != 1:
		return
	var f: Dictionary = list[0]
	var ids: Array = marked.duplicate()
	if ids.is_empty():               # ohne Markierung: die hintere Hälfte
		ids = f.ships.slice(ceili(f.ships.size() / 2.0)).map(func(s: Dictionary) -> int: return s.id)
	var n := galaxy.split(f, ids)
	if n.is_empty():
		ui.toast("Teilen geht nur in einem System und mit mindestens zwei Schiffen.", "warnung")
	else:
		select_fleet(n.id)
		sound.ui("order")


func stop_selected() -> void:
	for f: Dictionary in own_selected():
		galaxy.stop_fleet(f)
	sound.ui("order")


func repair_selected() -> void:
	for f: Dictionary in own_selected():
		var y := galaxy.nearest_yard(f)
		if y < 0:
			ui.toast("Keine Werft erreichbar.", "warnung")
		elif y == f.at:
			ui.toast("%s liegt schon an einer Werft und wird bis zur nächsten Runde repariert." % f.name, "info")
		else:
			order_move_to(f, y)


func order_move_to(f: Dictionary, sys: int) -> void:
	if not galaxy.ending and galaxy.battle.is_empty() and galaxy.move_fleet(f, sys):
		galaxy.advance(f)


func _cycle_fleet(idle_only: bool) -> void:
	var list := galaxy.fleets_of(galaxy.player).filter(func(f: Dictionary) -> bool:
		return not idle_only or _idle(f))
	if list.is_empty():
		ui.toast("Keine untätige Flotte.", "info")
		return
	var i := -1
	for k in list.size():
		if list[k].id in selected:
			i = k
	var f: Dictionary = list[(i + 1) % list.size()]
	show_fleet(f)


func show_fleet(f: Dictionary) -> void:
	_set_view(View.TABLE)
	select_fleet(f.id)
	focus = _table2(galaxy.systems[f.at].pos)
	zoom = minf(zoom, 1.3)


func show_system(id: int) -> void:
	_set_view(View.TABLE)
	select_system(id)
	jump_to(id)


func _next_free_system() -> void:
	var list := galaxy.systems_of(galaxy.player).filter(func(s: Dictionary) -> bool:
		return s.build.is_empty() and GalaxyDB.BUILDING_ORDER.any(func(b: String) -> bool:
			return galaxy.building_problem(s.id, b) in ["", "Zu wenig Rohstoffe"]))
	if list.is_empty():
		ui.toast("Alle Systeme bauen oder sind voll ausgebaut.", "info")
		return
	var i := -1
	for k in list.size():
		if list[k].id == selected_system:
			i = k
	show_system(list[(i + 1) % list.size()].id)


# --- Eingaben -------------------------------------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		var a := MapHotkeys.action_for(e)
		if a != "":
			action(a)
			get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion:
		if not mouse_free():
			bridge.look(e.relative)
		elif _panning:
			focus = (focus - e.relative * _zoom * 0.00083).limit_length(HoloMap.RADIUS * 0.85)
	elif e is InputEventMouseButton:
		_mouse_button(e)



func action(a: String) -> void:
	match a:
		"hilfe":
			ui.toggle_popup("hilfe")
			return
		"ton":
			Settings.toggle_mute()
			ui.toast("Ton aus" if Settings.value("ton/stumm") else "Ton an", "info")
			return
		"vollbild":
			Settings.toggle_fullscreen()
			return
		"menue":
			_escape()
			return
	if ui.popup != "":
		ui.popup_key(a)
		return
	if not playing:
		return
	match a:
		"runde", "ja": end_turn()
		"ansicht": toggle_view()
		"sessel": toggle_seat()
		"benutzen":
			if view == View.TABLE:
				toggle_view()
			else:
				use_station()
		"forschung", "schiffbau", "ausruestung", "flotten", "kommandanten", "diplomatie", "reich", "logbuch":
			ui.toggle_panel(a)
			sound.ui("order")
		"optionen": ui.show_popup("optionen")
		"naechster_bau": _next_free_system()
		"flaggschiff":
			if not flag_fleet().is_empty():
				show_fleet(flag_fleet())
		"zentrieren":
			if not selected.is_empty():
				focus = _table2(galaxy.systems[galaxy.fleet(selected[0]).at].pos)
			elif selected_system >= 0:
				jump_to(selected_system)
		"ereignis":
			if last_event >= 0:
				show_system(last_event)
		"flotte_weiter": _cycle_fleet(false)
		"untaetig": _cycle_fleet(true)
		"flotte_1", "flotte_2", "flotte_3", "flotte_4", "flotte_5", "flotte_6", "flotte_7", "flotte_8", "flotte_9":
			for f: Dictionary in galaxy.fleets_of(galaxy.player):
				if f.number == int(a.right(1)):
					show_fleet(f)
		"vereinen": merge_selected()
		"teilen": split_selected()
		"stopp": stop_selected()
		"werft": repair_selected()
		"schnellspeichern": save_game(SaveGames.QUICK)
		"schnellladen": load_game(SaveGames.path_of(SaveGames.QUICK))


func use_station() -> void:
	if station >= 0:
		action(STATIONS[station][0])


func _escape() -> void:
	if ui.popup != "":
		ui.escape_popup()
	elif ui.panel != "":
		ui.close_panel()
	elif view == View.TABLE and (not selected.is_empty() or selected_system >= 0):
		select_system(-1)
	elif view == View.TABLE:
		toggle_view()
	else:
		ui.show_popup("pause")


func _mouse_button(e: InputEventMouseButton) -> void:
	if ui.popup != "":
		return
	if view == View.BRIDGE:
		if e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not ui.wants_mouse():
			use_station()
		return
	match e.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if e.pressed:
				_wheel(e.button_index == MOUSE_BUTTON_WHEEL_UP, e.position)
		MOUSE_BUTTON_MIDDLE:
			_panning = e.pressed
		MOUSE_BUTTON_LEFT:
			if e.pressed:
				box_from = e.position
			elif box_from != Vector2.INF:
				var r := Rect2(box_from, e.position - box_from).abs()
				box_from = Vector2.INF
				_select_at(r, e.shift_pressed)
		MOUSE_BUTTON_RIGHT:
			if e.pressed:
				var s := system_at(e.position)
				if s < 0:                  # Rechtsklick auf eine fremde Flotte: zu ihrem System
					var f := fleet_at(e.position)
					s = int(galaxy.fleet(f).at) if f >= 0 else -1
				if s >= 0:
					order_move(s, e.shift_pressed)


## Zoomt auf den Punkt unter dem Mauszeiger.
func _wheel(closer: bool, at: Vector2) -> void:
	var before := zoom
	zoom = clampf(zoom * (0.86 if closer else 1.16), ZOOM_MIN, ZOOM_MAX)
	if closer:
		var p := table_point(at)
		if p != Vector2.INF:
			focus = p.lerp(focus, zoom / before).limit_length(HoloMap.RADIUS * 0.85)


func table_point(at: Vector2) -> Vector2:
	var cam := bridge.cam
	var from := map.global_transform.affine_inverse() * cam.project_ray_origin(at)
	var dir := map.global_basis.inverse() * cam.project_ray_normal(at)
	if dir.y > -0.01:
		return Vector2.INF
	var p := from + dir * (-from.y / dir.y)
	return Vector2(p.x, p.z)


func fleet_at(at: Vector2) -> int:
	var best := -1
	var bd := 22.0
	for id: int in map.ships:
		var d := bridge.cam.unproject_position(map.fleet_point(id)).distance_to(at)
		if galaxy.fleet(id).get("owner", "") == galaxy.player:
			d *= 0.7
		if d < bd:
			bd = d
			best = id
	return best


func system_at(at: Vector2) -> int:
	var best := -1
	var bd := 38.0
	for s: Dictionary in galaxy.systems:
		var d := bridge.cam.unproject_position(map.system_point(s.id)).distance_to(at)
		if d < bd:
			bd = d
			best = s.id
	return best


func _select_at(r: Rect2, add: bool) -> void:
	if r.size.length() < 10.0:
		var f := fleet_at(r.position)
		if f >= 0:
			select_fleet(f, add)
		else:
			select_system(system_at(r.position))
		sound.ui("order", -16.0)
		return
	if not add:
		selected.clear()
	marked.clear()
	selected_system = -1
	for f: Dictionary in galaxy.fleets_of(galaxy.player):
		if f.id not in selected and map.ships.has(f.id) and r.has_point(bridge.cam.unproject_position(map.fleet_point(f.id))):
			selected.append(f.id)
	refresh_map()
