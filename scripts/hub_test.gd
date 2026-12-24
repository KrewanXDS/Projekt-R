class_name HubTest
## Spielt die Brücke durch: Karte, alle Tasten, alle Fenster, Speichern und eine Schlacht. Aufruf nach "--":
##   --hubtest            nur prüfen, läuft auch ohne Bild
##   --hubtest=/ordner    dabei Bilder aufnehmen
##   --hubtest=/ordner=8,9    nur Bilder, deren Name so beginnt

static var _dir := ""
static var _only := PackedStringArray()


static func run(app: App, dir: String, only: String) -> void:
	_dir = dir
	_only = only.split(",", false)
	seed(3)
	SaveGames.dir = "user://test_spielstaende"            # keine Dateien des Spielers anfassen
	Career.path = "user://test_kampagne.sav"
	Settings.file = "user://test_einstellungen.cfg"
	Settings._values.clear()
	Settings.value("grafik/stufe")
	var h := app.hub
	h.set_process(false)
	app.get_viewport().disable_3d = true                 # nur für Bilder einschalten, sonst dauert es ewig
	await _shot(h, "1_hauptmenue", 0.6)
	await _options(h)
	var notes := PatchLog.all()
	var version: String = ProjectSettings.get_setting("application/config/version")
	_expect(notes[0].version == version, "patches/%s.json fehlt, Anleitung in patches/README.md" % version)
	h.ui.show_popup("patches")
	for i in notes.size():
		_expect(notes[i].titel != "" and not notes[i].punkte.is_empty() and not notes[i].bilder.is_empty(), "Patch-Notizen %s mit Titel, Punkten und Bild" % notes[i].version)
		h.ui._patch = i
		await _shot(h, "9_patch_" + notes[i].version, 0.3)
	h.ui.close_popup()
	h.ui.show_popup("neu")
	await _shot(h, "2_neue_kampagne")
	h.playing = true
	h._set_galaxy(GalaxyGen.create("republik", 1, 1, 11))
	h.ui.close_all()
	h._set_view(Hub.View.BRIDGE)
	h.bridge.pitch = -0.10
	h.bridge.yaw = 0.0
	await _shot(h, "3_bruecke_planet", 0.4)
	h.toggle_seat()
	for i in 40:
		h.bridge.step(0.034)
	_expect(h.bridge.seated and h.bridge.cam.position.distance_to(Vector3(0, 1.86, 4.62)) < 0.05, "Hinsetzen auf der Brücke")
	await _shot(h, "20_sessel", 0.4)
	h.toggle_seat()
	_expect(not h.bridge.seated and h.bridge._free(h.bridge.walker), "Aufstehen neben dem Sessel")
	h.toggle_view()
	h.zoom = 2.3
	h.focus = Vector2.ZERO
	await _shot(h, "4_karte", 2.0)
	var g := h.galaxy
	_borders(g, h.map)
	h.show_system(g.me().capital)
	await _shot(h, "5_system", 1.5)
	for i in 3:
		g.order_ship(g.me().capital, "r_fregatte")
	g.build(g.me().capital, "labor")
	g.research("republik", "waffen")
	g.research("republik", "s_r_rakete")
	h.show_fleet(h.flag_fleet())
	# Weites Ziel ohne Gegner auf dem Weg: Ein Teil wird sofort geflogen, der Rest in den nächsten Runden.
	var own := h.flag_fleet()
	for f: Dictionary in g.fleets.duplicate():
		if f.owner == GalaxyDB.PIRATES:
			g.fleets.erase(f)
	var goal := -1
	for s: Dictionary in g.systems:
		if s.owner == "" and g.find_path("republik", own.at, s.id).size() > (g.find_path("republik", own.at, goal).size() if goal >= 0 else 2):
			goal = s.id
	var start: int = own.at
	h.refresh_map()
	_expect(not h.reachable.is_empty(), "Reichweite wird angezeigt")
	h.order_move(goal)
	_expect(own.at != start and not own.path.is_empty() and g.eta(own) > 0, "Flotte fliegt sofort los und behält ihr Ziel")
	_expect(h.in_hyperspace(), "Flaggschiff ist unterwegs")
	await _shot(h, "6_flotte", 0.2)
	h._set_view(Hub.View.BRIDGE)
	h.set_process(false)               # langsame Bilder würden den Flug sonst schon beenden
	await _shot(h, "7_hyperraum", 0.9)
	_expect(h.in_hyperspace(), "Flug ist auf der Brücke zu sehen")
	h.set_process(true)
	_finish_flights(h)
	await _shot(h, "21_ankunft", 0.6)
	for i in 3:
		var turn := g.turn
		h.action("runde")
		_expect(g.ending, "Runde ist beendet")
		_run_turn(h)
		_expect(g.turn == turn + 1 and not g.ending, "Neue Runde beginnt")
	h._set_view(Hub.View.TABLE)
	h.zoom = 1.3
	await _shot(h, "22_neue_runde", 1.0)
	for p: Array in HubUi.PANELS:
		h.ui.toggle_panel(p[0])
		await _shot(h, "8_" + p[0], 0.4)
	h.ui.close_panel()
	await _outfits(h)
	g.offers.append({"type": "frieden", "from": "konfoederation"})
	h.ui.show_popup("angebot")
	await _shot(h, "8_angebot", 0.2)
	g.offers.clear()
	h.ui.close_popup()
	await _commanders(h)
	await _diplomacy(h)
	for p: String in ["pause", "optionen", "hilfe", "laden", "willkommen"]:
		h.ui.show_popup(p)
		await _shot(h, "9_" + p, 0.4)
		h.ui.close_popup()
	await _keys(h)
	# Spielstand hin und zurück
	h.playing = true
	h.ui.close_all()
	_expect(SaveGames.save(g, "Test"), "Speichern")
	var copy := SaveGames.load_game(SaveGames.path_of("Test"))
	_expect(copy != null and str(copy.to_dict()) == str(g.to_dict()), "Laden ergibt denselben Stand")
	SaveGames.remove(SaveGames.path_of("Test"))
	# Eine Schlacht im Großkampfschiff, eine von einer Fregatte aus
	for name_part: String in ["erste", "zweite"]:
		await _battle(app, name_part)
		var small := g.new_ship("republik", "r_fregatte")
		h.flag_fleet().ships.append(small)
		g.set_flagship(small.id)
	_expect(_promoted, "Eine Beförderung im Gefecht wurde geprüft")
	h.show_system(g.systems.filter(func(s: Dictionary) -> bool: return s.special == "titanwerft")[0].id)
	await _shot(h, "15_titanwerft", 1.0)
	h.show_system(g.systems.filter(func(s: Dictionary) -> bool: return s.hub)[0].id)
	await _shot(h, "16_knotenpunkt", 1.0)
	var cloud := g.systems.filter(func(s: Dictionary) -> bool: return s.planet == "nebel")
	if cloud.is_empty():
		cloud = [g.systems[3]]
		cloud[0].planet = "nebel"
		h.map.show_galaxy(g)
	h.show_system(cloud[0].id)
	h.zoom = 0.7
	await _shot(h, "19_nebel_karte", 1.5)
	# Große Flotte und die Orte ohne Planet
	own = h.flag_fleet()
	while own.ships.size() < GalaxyDB.max_ships("republik"):
		own.ships.append(g.new_ship("republik", ShipDB.FACTIONS.republik.classes[own.ships.size() % 6]))
	h.show_fleet(own)
	h.ui._open_class = "r_traeger"
	h.ui._mark_class(own.ships.slice(2, 5), 1)
	await _shot(h, "17_grosse_flotte", 0.5)
	h.selected.clear()
	h._set_view(Hub.View.BRIDGE)
	h.bridge.yaw = 0.35
	for kind: String in ["asteroiden", "nebel", "truemmer", "schwarzesloch"]:
		h.space.set_planet(kind, 12.3)
		await _shot(h, "18_" + kind, 0.4)
	h._set_galaxy(GalaxyGen.create("konfoederation", 2, 1, 5))
	h.ui.close_all()
	h._set_view(Hub.View.BRIDGE)
	h.bridge.yaw = 0.5
	await _shot(h, "14_konfoederation", 1.0)
	SaveGames.remove(SaveGames.path_of(SaveGames.BEFORE_BATTLE))
	DirAccess.remove_absolute(Settings.file)
	print("Brücke geprüft")
	app.get_tree().quit(1 if _failed else 0)


static var _failed := false
static var _promoted := false


static func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		printerr("FEHLER: " + what)


static func _battle(app: App, foe: String) -> void:
	var h := app.hub
	var g := h.galaxy
	h.ui.close_all()
	_finish_flights(h)
	var own := h.flag_fleet()
	var home: Dictionary = g.systems[own.at]
	home.owner = "republik"
	home.occ = {}
	home.level = maxi(int(home.level), 3)
	home.buildings.festung = 3
	home.erase("forts")
	var forts := g.forts_for(own)
	var roles := ["kreuzer", "torpedo", "hilfe", "traeger", "fregatte", "fregatte", "fregatte", "fregatte", "kreuzer", "torpedo"]
	var target := g.new_fleet("konfoederation", own.at, roles.map(func(r: String) -> Dictionary: return g.new_ship("konfoederation", ShipDB.class_of("konfoederation", r))))
	g.check_battles()
	h._process(0.02)
	_expect(not g.battle.is_empty() and h.ui.popup == "schlacht", "Die %s Schlacht meldet sich" % foe)
	h._set_view(Hub.View.TABLE)
	await _shot(h, "10_schlachtmeldung_" + foe, 1.0)
	h.battle_lead()
	var m := app.battle
	_expect(m != null and m.battle.ships.size() == own.ships.size() + target.ships.size() + forts.size() and forts.size() == 4, "Schlacht übernimmt beide Flotten und die Anlagen")
	var mother := m.battle.flagship
	_expect(mother.info.outfit == h.flag_ship().get("outfit", {}) and mother.info.paint == h.livery() and mother.ship_name == h.flag_ship().name, "Ausrüstung, Farben und Name gelten in der Schlacht")
	_expect(m.battle.captains.size() == g.commanders_in(own).size(), "Kommandanten führen die Verbände")
	m.set_process(false)
	await _wait(app)
	_picture(app, "11_aufstellung_" + foe)
	if not m.battle.captains.is_empty() and m.battle.wing(m.battle.captains[0].ship).is_empty():
		for x: Ship in m.battle.ships.filter(func(y: Ship) -> bool: return y.side == 0 and y != m.battle.flagship and y.captain == null).slice(0, 2):
			m.battle.assign(x, 1, false)
	m.start_battle()
	m._process(0.02)
	await _wait(app)
	_picture(app, "12_schlacht_" + foe)
	m.toggle_menu()
	m.open_options()
	m._process(0.0)
	await _wait(app)
	_picture(app, "23_optionen_schlacht_" + foe)
	_expect(app.find_children("*", "OptionsWindow", true, false).size() == 1, "Optionen öffnen sich in der Schlacht")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	app.get_viewport().push_input(esc)
	await _wait(app)
	_expect(app.find_children("*", "OptionsWindow", true, false).is_empty() and m.menu_open, "Esc schließt nur die Optionen")
	_picture(app, "24_menue_schlacht_" + foe)
	m.toggle_menu()
	var wreck: Ship = m.battle.defenses_of(0)[1]
	wreck.take_hit(1e9, wreck.position, "", "kanone", m.battle.enemies_of(0)[0])
	# Ein Kommandant fällt, ein Schiff aus seinem Verband steigt auf.
	var dead := ""
	var heir: Ship = null
	if m.battle.captains.size() > 0 and m.battle.wing(m.battle.captains[0].ship).any(func(x: Ship) -> bool: return x.state == Ship.St.ACTIVE):
		var c := m.battle.captains[0]
		dead = c.info.id
		c.ship.take_hit(1e9, c.ship.position, "", "kanone", m.battle.enemy_flagship)
		_expect(not m.battle.requests.is_empty(), "Funk fragt nach einem Nachfolger")
		m.battle.answer(true)
		heir = m.battle.captains[0].ship
		_expect(heir != c.ship and heir.captain != null and heir.alive(), "Ein Schiff steigt zum Flaggschiff auf")
	for e in m.battle.enemies_of(0):
		e.take_hit(1e9, e.position, "", "kanone", m.battle.flagship)
	for i in 300:
		m.battle.step(0.034)
	_expect(m.mode == Main.Mode.END and m.victory, "Schlacht endet mit Sieg")
	_promoted = _promoted or heir != null
	var heir_id: int = heir.info.id if heir else -1
	await _wait(app)
	if heir_id >= 0:
		_expect(g.commander(dead).is_empty() and not g.commander_on(heir_id).is_empty(), "Der Gefallene fehlt, der Nachfolger bleibt Kommandant")
		_expect(int(g.commander_on(heir_id).xp) >= CommanderDB.XP_BATTLE, "Der Nachfolger bekommt Erfahrung")
	await app.get_tree().process_frame
	await app.get_tree().process_frame
	_expect(app.battle == null and h.is_inside_tree() and g.battle.is_empty(), "Zurück auf der Brücke")
	_expect(g.fleet(target.id).is_empty(), "Besiegte Flotte ist weg")
	_expect(g.forts_ready(home.id).size() == 3 and g.forts_state(home.id) < 0.8, "Zerstörte Anlage fehlt danach auf der Karte")
	h.show_system(home.id)
	await _shot(h, "13b_anlagen_" + foe, 0.5)
	_expect(h.ui.popup == "ergebnis" and h.reports.size() == 1 and h.reports[0].won and not h.reports[0].auto, "Bericht nach der %s Schlacht" % foe)
	await _shot(h, "25_bericht_" + foe, 0.3)
	h.ui.popup_key("ja")
	_expect(h.ui.popup == "" and h.reports.is_empty(), "Bericht schließt sich")
	if foe == "erste":
		await _automatic(h)
	await _shot(h, "13_danach_" + foe, 1.0)


## Leveln, Reserve, Befördern und Zuteilen wie mit der Maus.
static func _commanders(h: Hub) -> void:
	var g := h.galaxy
	h.ui.toggle_panel("kommandanten")
	var c: Dictionary = g.active_commanders()[0]
	CommanderDB.gain(c, 320)
	_expect(CommanderDB.learn(c, "angriff") and int(c.points) == int(c.level) - 2, "Fertigkeit lernen")
	h.ui.rebuild()
	await _shot(h, "27_kommandanten", 0.3)
	var ship: int = c.ship
	g.move_commander(c.id, -1)
	CommanderView._pick(h, CommanderView.NEW)
	await _shot(h, "28_befoerdern", 0.3)
	CommanderView._pick(h, c.id)
	CommanderView._take(h, ship)
	_expect(c.ship == ship and CommanderView.picking == "" and g.active_commanders().size() == 2, "Kommandant bekommt sein Schiff zurück")
	h.ui.close_panel()
	var f := CommanderView.fleet_of(g, ship)
	var free: Array = f.ships.filter(func(s: Dictionary) -> bool: return not s.flag and g.commander_on(s.id).is_empty())
	var before: int = g.wings_of(f)[free[0].id]
	h.ui._next_wing(f, free[0])
	_expect(g.wings_of(f)[free[0].id] != before, "Schiff wechselt den Verband")


## Ein Verband ohne Mutterschiff trägt seine Schlacht ohne Rückfrage aus, danach kommt der Bericht.
static func _automatic(h: Hub) -> void:
	var g := h.galaxy
	g.ending = false                   # die Tasten davor haben eine Runde begonnen, deren Flüge hier stören
	var sys: int = g.systems.filter(func(s: Dictionary) -> bool: return g.fleets_at(s.id).is_empty())[0].id
	var ships := func(owner: String, n: int) -> Array:
		return range(n).map(func(i: int) -> Dictionary: return g.new_ship(owner, ShipDB.class_of(owner, ShipDB.ROLES[i % 6])))
	g.new_fleet("konfoederation", sys, ships.call("konfoederation", 24))
	g.new_fleet("republik", sys, ships.call("republik", 14))
	g.check_battles()
	_expect(g.battle.is_empty() and h.reports.size() == 1 and h.reports[0].auto, "Verband ohne Mutterschiff kämpft automatisch")
	var r: Dictionary = h.reports[0]
	for i in 2:
		var kills: int = r.sides[i].ships.reduce(func(a: int, s: Dictionary) -> int: return a + s.kills, 0)
		_expect(kills == r.sides[1 - i].lost, "Abschüsse passen zu den Verlusten")
	_finish_flights(h)                 # erst zieht sich der Verlierer sichtbar zurück
	h._process(0.02)
	_expect(h.ui.popup == "ergebnis", "Automatischer Bericht erscheint")
	await _shot(h, "26_bericht_automatisch", 0.3)
	h.ui.popup_key("ja")
	for f: Dictionary in g.fleets_at(sys).duplicate():
		g.fleets.erase(f)
	h.refresh_map()


## Jede Seite der Optionen, jeder Regler, Zurücksetzen und was davon am Ton ankommt.
static func _options(h: Hub) -> void:
	for bus: String in Settings.BUSES:
		_expect(AudioServer.get_bus_index(bus) >= 0, "Bus %s gibt es" % bus)
	for what: String in Sound.FILES:
		_expect(Settings.BUSES.has(Sound.bus_of(what)), "Ton %s hat einen Regler" % what)
	h.ui.show_popup("optionen")
	for t: Array in OptionsView.TABS:
		OptionsView.tab = t[0]
		Settings.revision += 1
		await _shot(h, "9_optionen_" + t[0], 0.4)
		var view: OptionsView = h.ui.find_children("*", "OptionsView", true, false)[0]
		var before := str(Settings._values)
		for s: HSlider in view.find_children("*", "HSlider", true, false):
			s.value = s.min_value
		if t[0] == "ton":
			for bus: String in Settings.BUSES:
				_expect(AudioServer.is_bus_mute(AudioServer.get_bus_index(bus)), "Regler auf null macht %s stumm" % bus)
			Settings.put("ton/dynamik", 2)
			Settings.apply()
			_expect(AudioServer.is_bus_effect_enabled(0, 0), "Nachtmodus wirkt")
		view._reset()
		_expect(str(Settings._values) == before, "Zurücksetzen der Seite " + t[1])
	_expect(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(0)), 0.8) and not AudioServer.is_bus_mute(0) and not AudioServer.is_bus_effect_enabled(0, 0), "Ton ist wieder wie vorher")
	Settings.put("ton/im_hintergrund", false)
	Settings.focused = false
	Settings.apply()
	_expect(AudioServer.is_bus_mute(0), "Stumm im Hintergrund")
	Settings.focused = true
	Settings.put("ton/im_hintergrund", true)
	Settings.apply()
	Settings._values.clear()
	Settings.put("ton/waffen", 0.35)
	Settings._values.clear()
	_expect(is_equal_approx(Settings.value("ton/waffen"), 0.35), "Einstellungen überstehen einen Neustart")
	Settings.put("ton/waffen", 1.0)
	h.ui.close_popup()


## Baupläne, Umrüsten in der Werft, Farben und Name des Mutterschiffs.
static func _outfits(h: Hub) -> void:
	var g := h.galaxy
	var me := g.me()
	var cls := "r_fregatte"
	var home: Dictionary = g.systems[int(me.capital)]
	var f := g.new_fleet("republik", home.id, [g.new_ship("republik", cls)])
	var own := h.flag_fleet()
	var back := {"at": own.at, "path": own.path, "credits": me.credits, "metall": me.metall, "waffen": me.tech.waffen}
	own.at = home.id
	own.path = []
	me.credits = 50000.0
	me.metall = 50000.0
	me.tech.waffen = 0
	_expect(not g.set_design(cls, "waffen", "schwer"), "Schwere Türme brauchen Forschung")
	me.tech.waffen = 2
	var plain := g.ship_cost(home, cls)
	_expect(g.set_design(cls, "waffen", "schwer") and g.set_design(cls, "schilde", "stark"), "Bauplan ändern")
	_expect(not g.set_design(cls, "waffen", "rohre"), "Torpedorohre passen nicht auf die Fregatte")
	_expect(int(g.ship_cost(home, cls).credits) > int(plain.credits), "Bessere Ausrüstung kostet mehr")
	home.buildings.werft = 3
	home.yard = []
	_expect(g.order_ship(home.id, cls), "Schiff nach Bauplan bestellen")
	g.set_design(cls, "schilde", "serie")
	home.yard[0].left = 0.1
	g._work(home)
	var built: Array = []
	for x: Dictionary in g.fleets:
		built.append_array(x.ships.filter(func(s: Dictionary) -> bool: return s.get("outfit", {}) == {"waffen": "schwer", "schilde": "stark"}))
	_expect(built.size() == 1, "Neues Schiff hat die bestellte Ausrüstung")
	OutfitView.target = cls
	h.ui.toggle_panel("ausruestung")
	await _shot(h, "8_ausruestung_bauplan", 0.4)
	var old := g.outdated(cls)
	_expect(f.ships[0] in old.here and g.refit(old.here, g.design("republik", cls)), "Umrüsten in der Werft")
	_expect(f.ships[0].outfit == {"waffen": "schwer"} and f.moves == 0.0 and f.ships[0] not in g.outdated(cls).here, "Umgerüstet, die Flotte bleibt liegen")
	OutfitView.target = ""
	var flag := h.flag_ship()
	_expect(g.refit([flag], {"waffen": "lang", "antrieb": "sprint"}), "Mutterschiff umrüsten")
	me["livery"] = OutfitDB.PRESETS[1][1].duplicate()
	h._refresh = 0.0
	OutfitView._draft_for = -1
	OutfitView._angle = 2.5
	await _shot(h, "30_ausruestung_mutterschiff", 0.6)
	_expect(h.flagship.info.outfit == flag.outfit and h.flagship.visual.hull_mat.get_shader_parameter("pattern") == 2, "Mutterschiff trägt Ausrüstung und Farben")
	var edit: LineEdit = h.ui.find_children("*", "LineEdit", true, false)[0]
	edit.text = "Donnerkeil"
	edit.text_changed.emit(edit.text)
	_expect(h.flag_ship().name == "Donnerkeil", "Mutterschiff umbenennen")
	h.ui.close_panel()
	g.fleets.erase(f)
	for k: String in ["at", "path"]:
		own[k] = back[k]
	for k: String in ["credits", "metall"]:
		me[k] = back[k]
	me.tech.waffen = back.waffen
	h.refresh_map()


## Kleinere Mächte, Waffenstillstand und jedes Ereignis mit jeder Antwort.
static func _diplomacy(h: Hub) -> void:
	var g := Galaxy.from_dict(bytes_to_var(var_to_bytes(h.galaxy.to_dict())))        # das Spiel dahinter bleibt, wie es ist
	var kept := h.galaxy
	h._set_galaxy(g)
	var foe := "konfoederation"
	var p: String = g.powers.keys()[0]
	var home := Diplomacy.home(g, p)
	_expect(g.systems[home].owner == p and g.may_enter("republik", home), "Kleinere Mächte lassen alle durch")
	g.rel("republik", p).value = 60.0
	g.rel("republik", p).gift = -99
	g.me().credits = 5000.0
	g.me().metall = 5000.0
	var before: float = g.income("republik").credits + g.income("republik").metall + g.income("republik").forschung
	_expect(g.propose(p, "handel") and g.income("republik").credits + g.income("republik").metall + g.income("republik").forschung > before, "Handel bringt Ertrag")
	_expect(g.proposal_problem("republik", p, "buendnis") != "", "Ein Bündnis braucht Zeit")
	g.rel("republik", p).trade_since = -20
	_expect(g.propose(p, "buendnis") and g.at_war(p, foe), "Verbündete ziehen mit in den Krieg")
	_expect(Diplomacy.realm_size(g, "republik") == g.systems_of("republik").size() + 1, "Verbündete zählen für den Sieg")
	g._set_status("republik", foe, "waffenruhe")
	_expect(not g.at_war("republik", foe) and not g.at_war(p, foe), "Waffenstillstand gilt auch für Verbündete")
	h.ui.toggle_panel("diplomatie")
	await _shot(h, "8_diplomatie_ruhe", 0.4)
	h.ui.close_panel()
	g.turn += PowersDB.TRUCE_TURNS
	Diplomacy.step(g)
	_expect(g.at_war("republik", foe) and g.at_war(p, foe), "Danach geht der Krieg weiter")
	# Alte Spielstände kennen das alles nicht.
	var old := g.to_dict()
	for k: String in Galaxy.SAVED_LATER:
		old.erase(k)
	for k: String in old.relations.keys():
		if p in k:
			old.relations.erase(k)
	var again := Galaxy.from_dict(bytes_to_var(var_to_bytes(old)))
	_expect(again != null and not again.powers.is_empty() and again.event.is_empty(), "Alte Spielstände bekommen kleinere Mächte")
	var fresh := var_to_bytes(g.to_dict())
	for id: String in EventsDB.EVENTS:
		for i in EventsDB.EVENTS[id].choices.size():
			var t := Galaxy.from_dict(bytes_to_var(fresh))
			h._set_galaxy(t)
			h.ui.close_all()
			var info: Dictionary = EventsDB.EVENTS[id]
			if info.need == "reich_frieden":
				t._set_status("republik", foe, "frieden")
			var c := {"id": id, "sys": Diplomacy.home(t, p) if info.need == "macht" else t.systems_of("republik")[-1].id, "fleet": h.flag_fleet().id, "macht": p, "macht2": t.powers.keys()[1], "reich": foe}
			GalaxyEvents.start(t, c)
			h._process(0.01)
			_expect(h.ui.popup == "ereignis", "Ereignis %s meldet sich" % id)
			if i == 0 and id in ["wrack", "hilferuf", "senat"]:
				await _shot(h, "27_ereignis_" + id, 0.3)
			h.action("flotte_%d" % (i + 1))
			_expect(GalaxyEvents.answered(t), "Antwort %d auf %s" % [i + 1, id])
			_expect("{" not in GalaxyEvents.fill(t, info.title + info.text) and "{" not in str(t.event.text), "Platzhalter in %s" % id)
			h.ui._tick = 0.0
			h._process(0.01)
			if i == 0 and id == "wrack":
				await _shot(h, "28_ergebnis", 0.3)
			h.action("ja")
			_expect(t.event.is_empty() and h.ui.popup == "" and t.income("republik").size() == 4, "Ereignis %s ist erledigt" % id)
	h.galaxy = kept                    # ohne _set_galaxy(), die Signale sind schon verbunden
	h.map.show_galaxy(kept)
	h.selected.clear()
	h.ui.close_all()


## Drückt jede Taste auf der Brücke und auf der Karte.
static func _keys(h: Hub) -> void:
	for v in 2:
		for cat: Array in MapHotkeys.LIST:
			for k: Array in cat[1]:
				if k[0] in ["vollbild", "schnellspeichern", "schnellladen", "ton"]:
					continue
				h.ui.close_all()
				h._set_view(v)
				h.selected.assign([h.flag_fleet().id])
				var e := InputEventKey.new()
				e.keycode = k[1][0]
				e.pressed = true
				h._unhandled_input(e)
				h._process(0.02)
		h.ui.close_all()
		h._set_view(v)
		for at: Vector2 in [Vector2(960, 540), Vector2(700, 400)]:
			for b: MouseButton in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				for down in [true, false]:
					var e := InputEventMouseButton.new()
					e.button_index = b
					e.pressed = down
					e.position = at
					h._unhandled_input(e)
				h._process(0.02)
	await h.get_tree().process_frame
	print("Alle Tasten geprüft")


## Zeigt alle Flüge zu Ende.
static func _finish_flights(h: Hub) -> void:
	for i in 400:
		if h.map.busy():
			h._process(0.1)


static func _run_turn(h: Hub) -> void:
	for n in 4000:
		h._process(0.1)
		if h.ui.popup == "schlacht":
			h.battle_auto()
		elif h.ui.popup == "ereignis":
			for i in 4:
				h.ui.event_choose(i)
			h.ui.event_close()
		elif h.ui.popup != "":
			h.ui.escape_popup()
		if not h.galaxy.ending and not h.map.busy():
			return


static func _wait(app: App) -> void:
	for i in 3:
		await app.get_tree().process_frame


## Jede Route zwischen zwei Systemen eines Reichs muss in dessen Gebiet liegen, auch wenn das Reich weit verstreut ist.
static func _borders(g: Galaxy, map: HoloMap) -> void:
	var before := g.systems.map(func(s: Dictionary) -> String: return s.owner)
	for s: Dictionary in g.systems:
		s.owner = "republik" if (s.pos as Vector2).x < 0.0 else "konfoederation"
	map.refresh([], -1)
	var want := 0
	for s: Dictionary in g.systems:
		want += s.lanes.filter(func(n: int) -> bool: return n > s.id and g.systems[n].owner == s.owner).size()
	_expect(want > 0 and map._area_mat.get_shader_parameter("band_count") == want, "Alle eigenen Routen gehören zum Gebiet")
	_expect(map._area_mat.get_shader_parameter("tri_count") > 0 and map.name_spots.size() == 2, "Flächen zwischen Nachbarn sind gefüllt")
	for s: Dictionary in g.systems:
		s.owner = before[s.id]
	map.refresh([], -1)


static func _shot(h: Hub, title: String, seconds := 0.2) -> void:
	var left := seconds
	while left > 0.0:
		h._process(0.05)
		left -= 0.05
	h.ui._tick = 0.0
	h._process(0.01)
	await _wait(h.get_parent())
	h._process(0.01)
	await _wait(h.get_parent())
	_picture(h.get_parent(), title)


static func _picture(app: App, title: String) -> void:
	if _dir == "" or not (_only.is_empty() or title.get_slice("_", 0) in _only):
		return
	app.get_viewport().disable_3d = title[0] in ["8", "9"]
	RenderingServer.force_draw()
	app.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_dir, title])
	app.get_viewport().disable_3d = true
	print("Bild: ", title)
