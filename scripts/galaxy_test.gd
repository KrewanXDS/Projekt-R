class_name GalaxyTest
## Entwicklungshilfen für die Galaxiekarte. Aufruf nach "--":
##   --galaxytest=5=10   spielt fünf Galaxien je zehn Jahre (120 Runden) ohne Bild und prüft den Zustand
##   --galaxytest=2=10=3   dasselbe ab der dritten Galaxie, um mehrere Läufe zu verteilen


static func simulate(tree: SceneTree, runs: int, years: int, first := 0) -> void:
	var errors := 0
	for i in range(first, first + runs):
		seed(500 + i)
		var g := GalaxyGen.create(GalaxyDB.EMPIRES.keys()[i % 2], i % GalaxyDB.MAP_SIZES.size(), i % 3, 500 + i)
		g.ai_plays_player = i % 3 != 2
		var stats := {"kriege": 0, "schlachten": 0, "erobert": 0, "handel": 0, "buendnisse": 0, "ruhe": 0, "ereignisse": 0}
		g.note.connect(func(t: String, _k: String, _s: int) -> void:
			stats.kriege += int("den Krieg" in t)
			stats.schlachten += int(t.begins_with("Schlacht um"))
			stats.handel += int("Handelsabkommen" in t and "lehnt" not in t)
			stats.buendnisse += int(t.ends_with(": Bündnis."))
			stats.ruhe += int(t.ends_with(": Waffenstillstand.") or t.begins_with("Waffenstillstand mit"))
			stats.erobert += int(" erobert " in t))
		var start := Time.get_ticks_msec()
		var won_at := 0
		for d in years * 12:
			g.end_turn()
			while g.ending:
				g.step_turn()
				if not g.battle.is_empty():
					if d % 3 == 0:
						g.evade()
					else:
						g.auto_resolve(g.battle)
			if not g.event.is_empty():
				stats.ereignisse += 1
				var tried := 0
				while not GalaxyEvents.choose(g, (d + tried) % GalaxyEvents.info(g).choices.size()):
					tried += 1
					if tried > 3:
						errors += 1
						print("FEHLER: Keine Antwort möglich auf ", g.event.id)
						break
				GalaxyEvents.finish(g)
			while not g.offers.is_empty():
				g.answer_offer(g.offers[0], d % 2 == 0)
			if g.over and won_at == 0:
				won_at = g.turn
			if d % 3 == 0:
				errors += _check(g)
			if d == 24:
				var copy: Galaxy = Galaxy.from_dict(bytes_to_var(var_to_bytes(g.to_dict())))
				if copy == null or str(copy.to_dict()) != str(g.to_dict()):
					errors += 1
					print("FEHLER: Spielstand kommt verändert zurück")
		var biggest := 0
		for f: Dictionary in g.fleets:
			biggest = maxi(biggest, f.ships.size())
		var line: Array[String] = []
		for id: String in g.empires:
			var techs := 0
			for t: String in g.empires[id].tech:
				techs += int(g.empires[id].tech[t])
			var ships := 0
			for f: Dictionary in g.fleets_of(id):
				ships += f.ships.size()
			line.append("%s%s %d Systeme, %d Schiffe, %d Techs, %d Cr" % [ShipDB.FACTIONS[id].short, "*" if id == g.player else "", g.systems_of(id).size(), ships, techs, int(g.empires[id].credits)])
		print("Galaxie %d (%d ms): %s | %s | frei %d | größte Flotte %d | entschieden in Runde %d" % [i + 1, Time.get_ticks_msec() - start, stats, "; ".join(line), g.systems_of("").size(), biggest, won_at])
	print("Galaxien geprüft: %d, Fehler: %d" % [runs, errors])
	tree.quit(1 if errors > 0 else 0)


static func _check(g: Galaxy) -> int:
	var bad: Array[String] = []
	var seen := {}
	for f: Dictionary in g.fleets:
		if f.ships.is_empty() or f.ships.size() > GalaxyDB.max_ships(f.owner):
			bad.append("Flotte mit %d Schiffen" % f.ships.size())
		if f.at < 0 or f.moves < 0.0 or f.moves > 1.0:
			bad.append("Flotte ohne Ort")
		if not g.may_enter(f.owner, f.at) and f.owner != GalaxyDB.PIRATES:
			bad.append("%s von %s in verbotenem Gebiet bei %s (%s)" % [f.name, f.owner, g.systems[f.at].name, g.systems[f.at].owner])
		for s: Dictionary in f.ships:
			if seen.has(s.id):
				bad.append("Schiff doppelt")
			seen[s.id] = true
			if s.hull <= 0.0:
				bad.append("Wrack in Flotte")
	for id: String in g.empires:
		var e: Dictionary = g.empires[id]
		if e.alive and g.systems[e.capital].owner != id:
			bad.append("Hauptstadt verloren: " + id)
		for r: String in ["credits", "metall"]:
			if e[r] < -0.01 or is_nan(e[r]):
				bad.append("%s negativ: %s" % [r, id])
	for p: String in g.powers:
		if g.powers[p].alive:
			var sides: Array = g.empires.keys().filter(func(e: String) -> bool: return g.allied(e, p))
			if sides.size() > 1:
				bad.append("%s hat zwei Verbündete" % p)
			for e: String in g.empires:
				if not sides.is_empty() and g.empires[e].alive and g.empires[sides[0]].alive and g.at_war(sides[0], e) and not g.at_war(e, p):
					bad.append("%s hilft seinem Verbündeten nicht" % p)
	for s: Dictionary in g.systems:
		if int(s.level) < 1 or int(s.level) > g.level_cap(s):
			bad.append("Stufe %d auf %s" % [s.level, s.name])
		if s.buildings.size() > g.slots(s):
			bad.append("Zu viele Gebäude auf " + s.name)
		for b: String in s.buildings:
			if int(s.buildings[b]) > int(s.level):
				bad.append("%s über Stufe des Ortes auf %s" % [b, s.name])
	var flags := 0
	for f: Dictionary in g.fleets_of(g.player):
		flags += f.ships.filter(func(s: Dictionary) -> bool: return s.flag).size()
	if flags > 1:
		bad.append("mehrere Flaggschiffe")
	for b in bad:
		print("FEHLER Runde %d: %s" % [g.turn, b])
	return bad.size()
