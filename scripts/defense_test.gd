class_name DefenseTest
## Entwicklungshilfen für Verteidigungsanlagen. Aufruf nach "--":
##   --shots=/ordner=anlagen   nimmt jede Anlage und eine Schlacht um eine Festung auf


static func shots(m: Main, dir: String) -> void:
	seed(7)
	m.space.apply_quality(2)
	m.set_process(false)
	m.ground = 1
	m.forts = 3
	for f in 2:
		m.own_side = f
		m._new_battle()
		m.mode = Main.Mode.END
		m.hud.visible = false
		var seen := {}
		for s in m.battle.ships:
			s.visible = false
		for s in m.battle.ships:
			if not s.fixed or s.side != 0 or seen.has(s.cls):
				continue
			seen[s.cls] = true
			s.visible = true
			s.visual.step(0.02)
			m.bird.look_at_from_position(s.position + Vector3(0.62, 0.42, 0.72) * s.length, s.position)
			await AutoTest._frame(m, "%s/a_%s.png" % [dir, s.cls])
			s.visible = false
		m.hud.visible = true
	m.own_side = 0
	m._new_battle()
	m.mode = Main.Mode.MENU
	await AutoTest._shot(m, dir + "/b_menue.png", 0.0)
	m.start_deploy()
	await AutoTest._shot(m, dir + "/c_aufstellung.png", 0.0)
	m.forts = 2
	m._new_battle()
	m.start_deploy()
	m.start_battle()
	var b := m.battle
	b.autopilot = true
	AutoTest._run(m, 75.0)
	m.set_bird(true)
	m.bird.focus = b.defenses_of(1)[1].position
	m.bird.zoom = 3000.0
	m.bird.snap()
	await AutoTest._shot(m, dir + "/d_kampf.png", 0.1)
	var base := b.defenses_of(1)[0]
	base.take_hit(base.max_hull * 0.5 + base.max_shield, base.position + Vector3(0, 0, 300), "", "kanone", b.flagship)
	b.set_target(base, false)
	AutoTest._run(m, 3.0)
	m.bird.focus = base.position
	m.bird.zoom = 1500.0
	m.bird.snap()
	await AutoTest._shot(m, dir + "/e_station.png", 0.1)
	m.get_tree().quit()
