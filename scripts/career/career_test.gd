class_name CareerTest
## Prüft den Kampagnenmodus. Aufruf nach "--":
##   --careertest               spielt alle Missionen beider Fraktionen mit einem einfachen Bot durch
##   --careertest=4=6           nur die Missionen 4 bis 6 (ab 1)
##   --careertest=4=6=republik  nur eine Fraktion
##   --careershots=/ordner      nimmt Bilder auf, mit =2,geschuetz nur bestimmte

static var _failed := false


static func run(app: App, arg: String) -> void:
	Career.path = "user://test_kampagne.sav"          # den Spielstand des Spielers nicht anfassen
	seed(5)
	var p := arg.split("=")
	if arg.begins_with("--careershots"):
		await _shots(app, p[1], p[2].split(",", false) if p.size() > 2 else PackedStringArray())
		return
	_file()
	var from := int(p[1]) if p.size() > 1 else 1
	var to := int(p[2]) if p.size() > 2 else CareerDB.MISSIONS.size()
	var wins := 0
	var runs := 0
	for side: String in ([p[3]] if p.size() > 3 else CareerDB.SIDES.keys()):
		for i in range(from - 1, to):
			seed(100 + i)
			runs += 1
			wins += int(await _play(app, side, i))
	print("Kampagne geprüft: %d von %d Missionen gewonnen, Fehler: %d" % [wins, runs, int(_failed)])
	app.get_tree().quit(1 if _failed else 0)


static func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		printerr("FEHLER: " + what)


## Laufbahn, Beförderung und Speichern ohne Schlacht.
static func _file() -> void:
	var c := Career.start("Test", "konfoederation")
	for side: Dictionary in CareerDB.SIDES.values():
		for id: String in side.texte.keys() + side.funk.keys():
			_expect(CareerDB.MISSIONS.any(func(m: Dictionary) -> bool: return m.id == id), "Text für unbekannte Mission " + id)
	for i in CareerDB.MISSIONS.size():
		_expect(not c.done(), "Kampagne endet zu früh")
		var before := c.rank()
		var lost := c.finish({"won": false, "merits": 10, "kills": 0, "parts": 0})
		_expect(c.mission == i and not lost.promoted, "Niederlage darf nicht weiterführen")
		var res := c.finish({"won": true, "merits": 500, "kills": 1, "parts": 1})
		_expect(res.medal == 3 and res.promoted == (not c.done() and c.rank() > before), "Beförderung nach Mission %d" % (i + 1))
	_expect(c.done() and c.medals.size() == CareerDB.MISSIONS.size(), "Kampagne ist am Ende abgeschlossen")
	c.train("waffen")
	var copy := Career.load_saved()
	_expect(copy != null and copy.skills.waffen == 1 and copy.medals == c.medals, "Laufbahn speichern und laden")


static func _career(side: String, i: int) -> Career:
	var c := Career.start("Test", side)
	c.mission = i
	for k in i:
		c.medals.append(1 + k % 3)
	for k in i:                                       # Punkte wie ein Spieler verteilen
		c.skills[c.skills.keys()[k % 3]] = mini(5, k / 3 + 1)
	return c


static func _main(app: App, side: String, i: int) -> CareerMain:
	var m := CareerMain.new()
	m.campaign = _career(side, i).setup()
	app.add_child(m)
	m.set_process(false)
	if m.role() == "admiral":
		m.start_battle()
	return m


static func _play(app: App, side: String, i: int) -> bool:
	var m := _main(app, side, i)
	var b := m.battle as CareerBattle
	if OS.has_environment("FUNK"):
		b.radio.connect(func(who: String, text: String, _c: Color) -> void: print("   %4d %s: %s" % [b.time, who, text]))
	var steps := 0
	var t0 := Time.get_ticks_usec()
	while m.mode == Main.Mode.BATTLE and b.time < 1100.0:
		bot(m)
		m._simulate(0.034)
		if m.bridge and b.flagship.alive():
			m.bridge.step(0.034)
		steps += 1
		if steps % 600 == 0:
			await app.get_tree().process_frame
	_expect(m.mode == Main.Mode.END, "Mission %d (%s) endet nicht" % [i + 1, side])
	print("%-14s %2d %-20s %-10s %s nach %4d s, Verdienste %4d, Abschüsse %2d, Teile %2d, Befehle %2d, Schiffe %d:%d, %.2f ms, %s" % [side, i + 1, b.mission.title, b.role,
		"Sieg      " if m.victory else "Niederlage", int(b.time), b.merits, b.own_kills, b.own_parts, b.orders_done, b.enemies_of(1).size(), b.enemies_of(0).size(),
		(Time.get_ticks_usec() - t0) / 1000.0 / steps, m.end_reason])
	var won := m.victory
	m.queue_free()
	app.remove_child(m)
	await app.get_tree().process_frame
	return won


## Mittelmäßiger Spieler: zielt mit Vorhalt, aber nicht genau, und feuert, wenn es ungefähr passt.
static func bot(m: CareerMain) -> void:
	var b := m.battle as CareerBattle
	if m.bridge is GunView:
		var g := m.bridge as GunView
		var from := g.cam.global_position
		var at := Vector3.INF
		var near := 900.0
		for q in b.squadrons:
			for c in q.crafts:
				if q.side == 1 and c.delay <= 0.0 and c.pos.distance_to(from) < near and g.covers(c.pos):
					near = c.pos.distance_to(from)
					at = c.pos + c.vel * near / float(g.gun.speed)
		if at == Vector3.INF and b.focus and b.focus.alive():
			if not g.covers(b.focus.position):
				if randf() < 0.05:
					g.next_turret()
				g.trigger = false
				return
			at = b.focus.global_transform * b.focus.sub_pos(b.focus_part)
			at += b.focus.forward() * b.focus.speed * at.distance_to(from) / float(g.gun.speed)
		g.trigger = false
		if at != Vector3.INF:
			var d := (at - from).normalized()
			var wobble := 0.012
			g._head = atan2(-d.x, -d.z) + randf_range(-wobble, wobble)
			g.pitch = asin(clampf(d.y, -1, 1)) + randf_range(-wobble, wobble)
			g.trigger = g.heat < 0.85 and g.aim_dir().angle_to(d) < 0.05
			if g.special_cd <= 0.0 and randf() < 0.02:
				g.special()
	elif m.bridge is FighterView:
		var j := m.bridge as FighterView
		j.trigger = false
		if j.down > 0.0 or b.focus == null or not b.focus.alive():
			return
		var at := b.focus.global_transform * b.focus.sub_pos(b.focus_part)
		if j.hp < j.max_hp * 0.35:
			at = j.home.position + Vector3(0, 200, 0)
		elif int(b.time / 6.0) % 3 == 2:                # zwischendurch abdrehen und neu anfliegen
			at = b.focus.position + Vector3(sin(b.time) * 900.0, 420.0, cos(b.time) * 900.0)
		var d := (at - j.pos).normalized()
		j.look(Vector2(-wrapf(atan2(-d.x, -d.z) - j.aim_yaw, -PI, PI), -(asin(clampf(d.y, -1, 1)) - j.aim_pitch)) * 40.0)
		j.trigger = j.aim_dir().angle_to(d) < 0.06 and at.distance_to(j.pos) < 1300.0
		if j.trigger and randf() < 0.05:
			j.rocket()
	elif b.role == "kapitaen":
		var f := b.flagship
		if not b.task.is_empty() and b.task.type != "schutz" and f.target != b.task.ship:
			b.set_target(b.task.ship, false)
		if f.target == null or not f.target.alive():
			var t := b.best_target()
			if t:
				b.set_target(t, false)
		f.helm = "deckung" if f.helm == "deckung" and f.shield_ratio() < 0.6 else "auto"
		if f.hull < f.max_hull * 0.5 and f.shield_ratio() < 0.15 and f.helm != "deckung":
			b.comms._helm_cover()
		for i in f.abilities.size():
			if f.abilities[i].cd <= 0.0 and b.engaged and f._wants(f.abilities[i].id):
				f.use_ability(i)
	else:
		b.autopilot = true
		if not b.requests.is_empty() and b.requests[0].t < 12.0:
			b.answer(true)
		if b.engaged and b.flagship.alive() and int(b.time / 0.034) % 1000 == 0:
			b.comms.open(8)
			b.comms.choose(0)
			b.comms.choose(0)
			b.comms.close()


# --- Bilder ---------------------------------------------------------------------------

static func _shots(app: App, dir: String, only: PackedStringArray) -> void:
	var wants := func(n: String) -> bool:
		return only.is_empty() or Array(only).any(func(o: String) -> bool: return n.begins_with(o))
	if wants.call("akte"):
		DirAccess.remove_absolute(Career.path)
		var menu := CareerMenu.new()
		app.add_child(menu)
		await _frame(app, dir + "/akte1_neu.png")
		menu.career = _career("republik", 5)
		menu.career.points = 2
		menu.career.merits = 1240
		menu.news = {"won": true, "medal": 3, "promoted": true, "done": false}
		menu.rebuild()
		await _frame(app, dir + "/akte2_republik.png")
		menu.career = _career("konfoederation", 16)
		menu.news = {}
		menu.rebuild()
		await _frame(app, dir + "/akte3_konfoederation.png")
		menu.queue_free()
		app.remove_child(menu)
	# [Name, Fraktion, Mission, Sekunden]
	for d: Array in [["geschuetz1", "republik", 0, 45.0], ["geschuetz2_minen", "republik", 2, 30.0], ["geschuetz3_schwer", "konfoederation", 6, 60.0], ["jaeger1", "republik", 4, 38.0], ["jaeger2", "konfoederation", 5, 55.0],
			["dock", "republik", 7, 60.0], ["kapitaen", "republik", 8, 50.0], ["admiral", "republik", 14, 45.0]]:
		if not wants.call(d[0]):
			continue
		seed(9)
		var m := _main(app, d[1], d[2])
		m._mouse()
		var t := 0.0
		while t < float(d[3]):
			bot(m)
			m._simulate(0.034)
			m.hud.step(0.034)
			m.bridge.step(0.034)
			t += 0.034
		if m.bridge is GunView and m.battle.focus:              # auf das Ziel schauen
			(m.bridge as GunView).trigger = true
			for k in 6:
				bot(m)
				m.bridge.step(0.034)
		m._process(0.001)
		await _frame(app, "%s/%s.png" % [dir, d[0]])
		if m.hands_on():
			m.show_help = true
			m.hud.step(0.0)
			await _frame(app, "%s/%s_hilfe.png" % [dir, d[0]])
			m.show_help = false
		m.victory = true
		m.end_reason = "Der Feindverband ist geschlagen."
		m.mode = Main.Mode.END
		if d[0] == "geschuetz1":
			m.hud.step(0.0)
			await _frame(app, "%s/ende.png" % dir)
		m.queue_free()
		app.remove_child(m)
	app.get_tree().quit()


static func _frame(app: App, path: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	app.get_viewport().get_texture().get_image().save_png(path)
	print("Bild: ", path)
