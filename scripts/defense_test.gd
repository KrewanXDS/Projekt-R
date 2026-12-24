class_name DefenseTest
## Entwicklungshilfen für Verteidigungsanlagen. Aufruf nach "--":
##   --shots=/ordner=anlagen   nimmt jede Anlage und eine Schlacht um eine Festung auf


static func shots(m: Main, dir: String) -> void:
	seed(7)
	m.space.apply_quality(2)
	m.set_process(false)
	m.ground = 1
	m.forts = 5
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
	m.get_tree().quit()
