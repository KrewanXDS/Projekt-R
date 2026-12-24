class_name AutoTest
## Entwicklungshilfen. Aufruf nach "--":
##   --autotest=10=1   spielt zehn Schlachten auf Stufe 1 (0 bis 2) ohne Bild und meldet die Ergebnisse
##   --autotest=2=1=25=1 dasselbe mit 25 Schiffen der Republik gegen 50, zuletzt die eigene Seite: 0 Republik, 1 Konföderation
##   --autotest=2=1=12=0=0=3 dasselbe mit Verteidigungsanlagen, zuletzt die Stufe auf der eigenen und auf der feindlichen Seite
##   AUSRUESTUNG=waffen:ionen,schilde:stark davor rüstet die eigene Seite aus, soweit es passt
##   --shots=/ordner   nimmt feste Bilder auf


static func simulate(main: Node, runs: int, difficulty: int, size := 0, side := 0, forts := [0, 0]) -> void:
	var wins := 0
	for i in runs:
		seed(1000 + i)
		var b := Battle.new()
		b.difficulty = difficulty
		b.forts = forts
		b.fleet_size = size if size > 0 else 6
		if side == 1:
			b.factions = ["konfoederation", "republik"]
		b.terrain_kind = Terrain.LABEL.keys()[i % 5]
		main.add_child(b)
		var outfit := {}
		for part in OS.get_environment("AUSRUESTUNG").split(",", false):
			outfit[part.get_slice(":", 0)] = part.get_slice(":", 1)
		b.outfit = outfit
		b.create_fleets()
		var res := {"done": false, "won": false}
		b.finished.connect(func(v: bool, _r: String) -> void:
			res.done = true
			res.won = v)
		var stats := {"funk": 0, "bitten": 0}
		b.radio.connect(func(who: String, text: String, _c: Color) -> void:
			stats.funk += 1
			if OS.has_environment("FUNK"):
				print("%4d %s: %s" % [b.time, who, text]))
		b.set_far(1, i % 2 == 1)
		var total := 0
		var steps := 0
		var next_plan := 0.0
		b.autopilot = true
		b.start()
		while not res.done and b.time < 1500.0:
			var t0 := Time.get_ticks_usec()
			b.step(0.034)
			total += Time.get_ticks_usec() - t0
			steps += 1
			if not b.requests.is_empty() and b.requests[0].t < 12.0:
				stats.bitten += 1
				b.answer(true)
			# Ein Spieler fragt ab und zu nach einem Plan und gibt ihn frei.
			if b.engaged and b.time > next_plan and b.flagship.alive():
				next_plan = b.time + 35.0
				b.comms.open(8)
				b.comms.choose(0)
				b.comms.choose(0)
				b.comms.close()
			if b.time > 60.0 and b.groups.alpha.state == "bereit" and not b.group_ships("alpha").is_empty():
				b.call_group("alpha")
		wins += int(res.won)
		if not res.done:
			for s in b.ships:
				if s.alive():
					print("   ", s.ship_name, " ", s.side, " ", s.position.round(), " ", s.order.type, " v", s.speed, " ziel ", s.target.ship_name if s.target else "-", " frei ", s.clear_shot, " versteckt ", s.hidden)
		var own := b.enemies_of(1).size()
		if forts != [0, 0]:
			print("   Anlagen übrig: %d eigene, %d feindliche" % [b.defenses_of(0).size(), b.defenses_of(1).size()])
		print("Schlacht %d: %s nach %d s, eigene Schiffe %d, Feinde %d, Flaggschiff %d %%, Funk %d, Bitten %d, %s, %.2f ms" % [
			i + 1, ("Sieg" if res.won else "Niederlage") if res.done else "KEIN ENDE", int(b.time), own, b.enemies_of(0).size(),
			int(100.0 * b.flagship.hull / b.flagship.max_hull), stats.funk, stats.bitten,
			b.terrain.kind, total / 1000.0 / steps])
		b.free()
	print("Siege: %d von %d" % [wins, runs])
	main.get_tree().quit()


static func shots(m: Main, dir: String) -> void:
	seed(4)
	m.space.apply_quality(2)
	m.set_process(false)
	m.ground = 2
	m._new_battle()
	await _shot(m, dir + "/1_menue.png", 0.1)
	m.start_deploy()
	await _shot(m, dir + "/2_aufstellung.png", 0.05)
	m.start_battle()
	await _shot(m, dir + "/3_bruecke.png", 2.0)
	var b := m.battle
	_run(m, 1.0)
	b.comms.open(1)
	await _shot(m, dir + "/3b_gespraech.png", 0.6)
	b.comms.close()
	b.autopilot = true
	_run(m, 48.0)
	b.autopilot = false
	m.bridge.shake = 0.0
	var l: Vector3 = b.flagship.global_transform.affine_inverse() * b.flagship.target.position
	m.bridge.yaw = clampf(atan2(-l.x, -l.z), -0.7, 0.7)
	await _shot(m, dir + "/4_kampf.png", 0.3)
	b.comms.open(8)
	b.comms.choose(0)
	await _shot(m, dir + "/4c_plan.png", 0.2)
	b.comms.close()
	b.call_group("alpha")
	m.set_bird(true)
	m.bird.zoom = 2600.0
	m.bird.focus = b.flagship.position + b.flagship.forward() * 800.0
	m.bird.snap()
	m.bridge.yaw = 2.0
	m.set_bird(false)
	await _shot(m, dir + "/4b_rueckwand.png", 0.0)
	m.set_bird(true)
	_run(m, 7.0)
	await _shot(m, dir + "/5_vogel.png", 0.3)
	# Teile des Ziels aus der Nähe
	b.set_target(b.enemy_flagship, false)
	m.bird.zoom = 760.0
	m.bird.focus = b.flagship.target.position
	m.bird.snap()
	m.aim_part("schild")
	await _shot(m, dir + "/5b_teile.png", 0.1)
	m.set_bird(false)
	m.toggle_seat()
	m.bridge.walker = Vector3(2.6, Bridge.PODIUM, 5.6)
	m.bridge.yaw = 0.5
	for i in 40:
		m.bridge.step(0.034)
	await _shot(m, dir + "/5c_stehen.png", 0.1)
	m.toggle_seat()
	for i in 40:
		m.bridge.step(0.034)
	m.set_bird(true)
	m.mode = Main.Mode.END
	m.hud.visible = false
	for i in 5:
		var s: Ship = b.ships[[0, 1, 2, 3, 7][i]]
		m.bird.look_at_from_position(s.position + s.basis.orthonormalized() * Vector3(0.75, 0.32, -0.75) * s.length, s.position)
		await _frame(m, dir + "/6_schiff%d.png" % i)
	m.hud.visible = true
	m.mode = Main.Mode.BATTLE
	m.toggle_help()
	await _shot(m, dir + "/8_hilfe.png", 0.0)
	m.toggle_help()
	await _press_all(m)
	b.enemy_flagship.take_hit(99999.0, b.enemy_flagship.position, "", "kanone", b.flagship)
	for e in b.enemies_of(0):
		e.take_hit(99999.0, e.position, "", "kanone", b.captains[1].ship)
	_run(m, 2.7)
	m.bird.focus = b.enemy_flagship.position
	m.bird.zoom = 1500.0
	m.bird.snap()
	await _shot(m, dir + "/9_explosion.png", 0.0)
	_run(m, 4.0)
	await _shot(m, dir + "/10_ende.png", 0.0)
	m.start_deploy()
	await _shot(m, dir + "/11_neustart.png", 0.0)
	# Flaggschiff verloren: die Brücke zieht auf das nächste Schiff um.
	m.fleet = 1
	m._new_battle()
	m.start_deploy()
	m.start_battle()
	_run(m, 5.0)
	m.battle.flagship.take_hit(99999.0, m.battle.flagship.position, "", "kanone", m.battle.enemy_flagship)
	_run(m, 8.0)
	await _shot(m, dir + "/11b_umzug.png", 0.1)
	print("Bild 11 Umzug auf: ", m.battle.flagship.ship_name)
	for i in 4:
		m.ground = [1, 3, 4, 5][i]
		m.fleet = 2 if i == 3 else 0
		m._new_battle()
		m.start_deploy()
		if i == 3:
			await _shot(m, dir + "/12_gross_aufstellung.png", 0.0)
			await _try_deploy(m)
			await _shot(m, dir + "/12b_gross_geaendert.png", 0.0)
		m.start_battle()
		m.battle.autopilot = true
		_run(m, 45.0)
		m.set_bird(true)
		m.bird.zoom = 3600.0
		m.bird.focus = m.battle.flagship.position * 0.5
		m.bird.snap()
		await _shot(m, dir + "/12_gelaende%d.png" % i, 0.1)
	m.get_tree().quit()


## Nur der Aufmarsch in kleiner und großer Flotte, Aufruf mit --shots=/ordner=aufmarsch
static func deploy_shots(m: Main, dir: String) -> void:
	seed(4)
	m.set_process(false)
	m.ground = 2
	for size in [0, 2]:
		m.fleet = size
		m.own_side = 1 if size == 2 else 0
		m._new_battle()
		m.start_deploy()
		await _frame(m, "")
		while m.hud.icons.get_child_count() > 0:          # Schiffsbilder abwarten
			await m.get_tree().process_frame
		var d := m.hud.deploy
		var b := m.battle
		b.captains[0].plan = "flanke"
		b.captains[1].plan = "nah"
		var spots := {"karte": d.cards[0].rect.get_center(), "feind": Vector2(m.hud.size.x - 340, 100), "formation": Vector2(m.hud.size.x - 190, m.hud.size.y - 240)}
		for what: String in spots:
			m.deploy_ship = b.members(1)[1] if what == "formation" else null
			m.get_viewport().warp_mouse(spots[what])
			await m.get_tree().process_frame
			m.hud.queue_redraw()
			await _shot(m, "%s/a_%d_%s.png" % [dir, size, what], 0.0)
		if size == 2:
			await _try_deploy(m)
			await _shot(m, dir + "/a_geaendert.png", 0.0)
	m.get_tree().quit()


## Zieht im Aufmarsch Karten mit der Maus und prüft, ob die Verbände danach stimmen.
static func _try_deploy(m: Main) -> void:
	var b := m.battle
	var d := m.hud.deploy
	var drag := func(from: Vector2, to: Vector2) -> void:
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = from if down else to
			m._unhandled_input(e)
		m.hud.queue_redraw()
	var card := func(wing: int, wait: bool) -> Vector2:
		return d.cards.filter(func(c: Dictionary) -> bool: return c.wing == wing and c.wait == wait)[0].rect.get_center()
	var zone := func(wing: int, wait: bool, seat: bool) -> Vector2:
		return d.zones.filter(func(z: Dictionary) -> bool: return z.wing == wing and z.wait == wait and z.seat == seat)[0].rect.get_center()
	var n0 := b.members(0).size()
	drag.call(card.call(0, true), zone.call(1, true, false))
	await _frame(m, "")
	_expect(b.members(0).size() == n0 - 1, "Karte wechselt in die Reserve eines Kommandanten")
	drag.call(card.call(0, true), zone.call(0, false, false))
	await _frame(m, "")
	_expect(b.field_count() == b.field_max(0) and d.note != "", "Ein volles Feld nimmt nichts mehr auf")
	drag.call(card.call(0, false), zone.call(0, true, false))
	await _frame(m, "")
	drag.call(card.call(2, true), Vector2(900, 600))
	await _frame(m, "")
	_expect(b.field_count() == b.field_max(0), "Reserve lässt sich aufs Feld ziehen")
	var old := b.head(1)
	drag.call(card.call(1, false), zone.call(1, false, true))
	await _frame(m, "")
	_expect(b.head(1) != old and old.captain == null and old.lead == b.head(1), "Kommandant wechselt das Flaggschiff")
	b.set_far(2, true)
	b.captains[0].plan = "flanke"


static func _expect(ok: bool, what: String) -> void:
	print(("Bild 11 geprüft: " if ok else "SCRIPT ERROR Bild 11 FEHLER: ") + what)


static func b_over(m: Main) -> bool:
	return m.mode != Main.Mode.BATTLE


## Drückt jede Taste einmal auf der Brücke und einmal in der Vogelperspektive.
static func _press_all(m: Main) -> void:
	for view in 2:
		for cat: Array in Hotkeys.LIST:
			for h: Array in cat[1]:
				if h[0] in ["vollbild", "menue"]:
					continue
				var e := InputEventKey.new()
				e.keycode = h[1][0]
				e.pressed = true
				m._unhandled_input(e)
				m._process(0.02)
		for n in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]:           # jedes Gespräch mit jeder Antwort
			for k in 9:
				if b_over(m):
					break
				m.battle.comms.open(n)
				m.battle.comms.choose(k)
				m.battle.comms.choose(0)
				m._process(0.02)
				m.battle.comms.close()
			m._digit(n, false)
			m._process(0.02)
			m.battle.comms.close()
		for btn: MouseButton in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_UP]:
			for down in [true, false]:
				var e := InputEventMouseButton.new()
				e.button_index = btn
				e.pressed = down
				e.position = Vector2(1100, 480)
				m._unhandled_input(e)
		m.show_help = false
		m.paused = false
		m.set_bird(true)
		await m.get_tree().process_frame
	print("Alle Tasten geprüft")


static func _run(m: Main, seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		m.battle.step(0.034)
		m.hud.step(0.034)
		if not m.battle.requests.is_empty() and m.battle.requests[0].t < 6.0:
			m.battle.answer(true)
		left -= 0.034


static func _shot(m: Main, path: String, seconds: float) -> void:
	m._process(0.0)
	_run(m, seconds) if m.mode == Main.Mode.BATTLE else null
	m._process(0.02)
	await _frame(m, path)


static func _frame(m: Main, path: String) -> void:
	m.battle.projectiles.render()
	m.battle.fighters.render()
	m.battle.fx.render()
	for i in 3:
		await RenderingServer.frame_post_draw
	if path == "":
		return
	m.get_viewport().get_texture().get_image().save_png(path)
	print("Bild: ", path)


## Alle Schiffstypen beider Fraktionen und alle Gesichter, Aufruf mit --shots=/ordner=galerie
static func gallery(m: Main, dir: String) -> void:
	m.space.apply_quality(2)
	m.set_process(false)
	m.ground = 1
	m.mode = Main.Mode.END
	for f in 2:
		m.own_side = f
		m._new_battle()
		m.hud.visible = false
		for s in m.battle.ships:
			s.visible = false
		var names: Array = ShipDB.FACTIONS[m.battle.factions[0]].classes
		for i in names.size():
			var s: Ship = m.battle.ships.filter(func(x: Ship) -> bool: return x.cls == names[i] and x.side == 0)[0]
			s.visible = true
			s.rotation.y = 0.0
			s.visual.step(0.02)
			m.bird.look_at_from_position(s.position + Vector3(0.62, 0.36, -0.66) * s.length, s.position)
			await _frame(m, "%s/g_%s.png" % [dir, names[i]])
			s.visible = false
		m.hud.visible = true
		m.start_deploy()
		await _shot(m, "%s/g_aufstellung%d.png" % [dir, f], 0.0)
		m.start_battle()
		await _shot(m, "%s/g_bruecke%d.png" % [dir, f], 2.0)
		m.battle.autopilot = true
		_run(m, 70.0)
		m.set_bird(true)
		m.bird.zoom = 3000.0
		m.bird.focus = m.battle.flagship.position * 0.5
		m.bird.snap()
		await _shot(m, "%s/g_kampf%d.png" % [dir, f], 0.1)
		var own := m.battle.squadrons.filter(func(x: Squadron) -> bool: return x.side == 0 and not x.crafts.is_empty())
		var q: Squadron = own[0] if not own.is_empty() else null
		m.bird.focus = q.center if q else m.battle.flagship.position
		m.bird.zoom = 420.0
		m.bird.snap()
		await _shot(m, "%s/g_nah%d.png" % [dir, f], 0.1)
		m.bird.focus = m.battle.flagship.position
		m.bird.zoom = 1500.0
		m.bird.snap()
		await _shot(m, "%s/g_mitte%d.png" % [dir, f], 0.1)
		m.battle.flagship.hull = m.battle.flagship.max_hull * 0.18          # schwer beschädigt: Feuer und Rauch
		_run(m, 5.0)
		m.bird.focus = m.battle.flagship.position
		m.bird.snap()
		await _shot(m, "%s/g_brand%d.png" % [dir, f], 0.1)
	m.get_tree().quit()
