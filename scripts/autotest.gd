class_name AutoTest
## Entwicklungshilfen. Aufruf nach "--":
##   --autotest=10=1   spielt zehn Schlachten auf Stufe 1 (0 bis 2) ohne Bild und meldet die Ergebnisse
##   --shots=/ordner   nimmt feste Bilder auf


static func simulate(main: Node, runs: int, difficulty: int) -> void:
	var wins := 0
	for i in runs:
		seed(1000 + i)
		var b := Battle.new()
		b.difficulty = difficulty
		main.add_child(b)
		b.create_fleets()
		var res := {"done": false, "won": false}
		b.finished.connect(func(v: bool, _r: String) -> void:
			res.done = true
			res.won = v)
		var stats := {"funk": 0, "bitten": 0}
		b.radio.connect(func(_a: String, _t: String, _c: Color) -> void: stats.funk += 1)
		b.ships[3].group = "alpha"
		b.autopilot = true
		b.start()
		while not res.done and b.time < 1500.0:
			b.step(0.034)
			if not b.requests.is_empty() and b.requests[0].t < 17.0:
				stats.bitten += 1
				b.answer(true)
			if b.time > 60.0 and b.groups.alpha.state == "bereit":
				b.call_group("alpha")
		wins += int(res.won)
		var own := b.enemies_of(1).size()
		print("Schlacht %d: %s nach %d s, eigene Schiffe %d, Feinde %d, Flaggschiff %d %%, Funk %d, Bitten %d" % [
			i + 1, ("Sieg" if res.won else "Niederlage") if res.done else "KEIN ENDE", int(b.time), own, b.enemies_of(0).size(),
			int(100.0 * b.flagship.hull / b.flagship.max_hull), stats.funk, stats.bitten])
		b.free()
	print("Siege: %d von %d" % [wins, runs])
	main.get_tree().quit()


static func shots(m: Main, dir: String) -> void:
	seed(4)
	m.quality = 2
	m.space.apply_quality(2)
	m.set_process(false)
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
	m.mode = Main.Mode.END
	m.hud.visible = false
	for i in 5:
		var s: Ship = [b.flagship, b.captains[1].ship, b.captains[3].ship, b.captains[4].ship, b.ships[7]][i]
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
	m.get_tree().quit()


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
		for n in range(1, 10):           # jedes Gespräch mit jeder Antwort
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
	m.get_viewport().get_texture().get_image().save_png(path)
	print("Bild: ", path)
