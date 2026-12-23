class_name GalaxyAI
## Entscheidungen der computergesteuerten Reiche.


static func think(g: Galaxy, id: String) -> void:
	# Jedes Reich denkt an einem anderen Tag, damit nicht alles auf einmal passiert.
	var turn := int(g.day) + g.empires.keys().find(id)
	if turn % 4 == 0:
		_research(g, id)
		_economy(g, id)
		_fleets(g, id)
	if turn % 15 == 0:
		_diplomacy(g, id)


static func _research(g: Galaxy, id: String) -> void:
	var e: Dictionary = g.empires[id]
	if not e.research.is_empty():
		return
	var best := ""
	var bs := -INF
	for line: String in GalaxyDB.TECHS:
		if g.research_problem(id, line) != "":
			continue
		var score := g.rng.randf() * 1.4 - float(e.tech[line])
		if GalaxyDB.TECHS[line].has("ship"):
			# Neue Klassen bald freischalten, danach die häufigsten verbessern.
			score += 1.1 if int(e.tech[line]) == 0 else (0.6 if line in ["s_kreuzer", "s_fregatte", "s_schlachtschiff"] else 0.0)
		if score > bs:
			bs = score
			best = line
	if best != "":
		g.research(id, best)


static func _economy(g: Galaxy, id: String) -> void:
	var e: Dictionary = g.empires[id]
	var inc := g.income(id)
	var gross := float(inc.credits) + float(inc.unterhalt)
	var own := g.systems_of(id)
	var war := not g.enemies_of(id).is_empty()
	# Schiffe, solange der Unterhalt bezahlbar bleibt.
	if float(inc.unterhalt) < gross * (0.62 if war else 0.45):
		var orders := 0
		for s: Dictionary in own:
			orders += s.yard.size()
		for s: Dictionary in own:
			if not s.yard.is_empty() or orders > 2:
				continue
			# Große Schiffe zuerst, Spezialschiffe seltener.
			if g.rng.randf() > 0.3 + 0.3 * int(s.buildings.get("werft", 0)):
				continue              # kleine Werften bauen seltener, sonst gibt es nur Fregatten
			for cls: String in ["schlachtschiff", "traeger", "kreuzer", "torpedoschiff", "reparaturschiff", "fregatte"]:
				if g.rng.randf() < (0.2 if cls == "reparaturschiff" else 0.35 if cls in ["traeger", "torpedoschiff"] else 0.5) and g.order_ship(s.id, cls):
					orders += 1
					break
	# Ausbau. Eine Reserve bleibt für Schiffe übrig.
	if e.credits < 160.0:
		return
	var start := g.rng.randi() % maxi(1, own.size())
	own = own.slice(start) + own.slice(0, start)
	for s: Dictionary in own:
		var wish := ""
		var bs := -INF
		for b: String in GalaxyDB.BUILDING_ORDER:
			if g.building_problem(s.id, b) != "":
				continue
			var score := g.rng.randf() * 1.5 - float(s.buildings.get(b, 0)) * 0.4
			match b:
				"mine": score += 1.0 if e.metall < e.credits else 0.0
				"handel": score += 1.2 if inc.credits < 4.0 else 0.3
				"siedlung": score += 0.9 if int(s.level) < g.level_cap(s) else -2.0
				"werft": score += 1.0 if s.capital else -0.9
				"festung": score += 0.4 if war else -0.6
			if score > bs:
				bs = score
				wish = b
		if wish != "" and g.build(s.id, wish):
			return


static func _fleets(g: Galaxy, id: String) -> void:
	var own := g.fleets_of(id)
	var limit := stack_size(g, id)
	for f: Dictionary in own:
		if f.at < 0 or not f.path.is_empty() or f.ships.is_empty():
			continue
		for o: Dictionary in g.fleets_at(f.at):
			if o.owner == id and o.path.is_empty() and o.id != f.id and f.ships.size() + o.ships.size() <= limit:
				g.merge(f, o)
	var taken := {}                  # Ziele, zu denen schon jemand unterwegs ist
	for f: Dictionary in g.fleets_of(id):
		var d := g.destination(f)
		if d >= 0:
			taken[d] = true
	for f: Dictionary in g.fleets_of(id):
		if f.retreat or f.at < 0 or not f.path.is_empty():
			continue
		var here: Dictionary = g.systems[f.at]
		if here.owner != id and not here.occ.is_empty() and here.occ.by == id:
			continue                  # Eroberung zu Ende bringen
		if g.fleet_hull(f) < (0.88 if here.owner == id and here.buildings.has("werft") else 0.55):
			var yard := g.nearest_yard(f)
			if yard >= 0 and yard != f.at:
				g.move_fleet(f, yard)
			continue
		var goal := _goal(g, id, f, taken)
		if goal >= 0 and g.move_fleet(f, goal):
			taken[goal] = true


## So groß lässt ein Reich seine Flotten werden. Es hält immer mehrere, damit nicht alles an einem Ort steht.
static func stack_size(g: Galaxy, id: String) -> int:
	var n := 0
	for f: Dictionary in g.fleets_of(id):
		n += f.ships.size()
	return clampi(n / 3 + 4, 8, GalaxyDB.MAX_SHIPS)


static func _guard(g: Galaxy, id: String, sys: int) -> float:
	var p := 0.0
	for o: Dictionary in g.fleets_at(sys):
		if g.at_war(id, o.owner):
			p += g.power(o)
	return p


## Bestes Ziel einer freien Flotte: eigenes Gebiet schützen, Feind angreifen, freie Systeme besetzen.
static func _goal(g: Galaxy, id: String, f: Dictionary, taken: Dictionary) -> int:
	var mine := g.power(f)
	var caution := 1.45 - 0.45 * float(GalaxyDB.EMPIRES[id].aggression)
	var best := -1
	var bs := 0.0
	for s: Dictionary in g.systems:
		if s.id == f.at or taken.has(s.id) or not g.may_enter(id, s.id):
			continue
		var guard := _guard(g, id, s.id)
		var worth := 0.0
		if s.owner == id:
			if guard <= 0.0 and s.occ.is_empty():
				continue
			worth = 4.0
		elif s.owner == "" or g.at_war(id, s.owner):
			var border: bool = s.lanes.any(func(n: int) -> bool: return g.systems[n].owner == id)
			if not border:
				continue
			worth = 1.6 if s.owner == "" else (3.0 if s.capital else 2.2)
			worth += (0.8 if s.hub else 0.0) + (1.2 if s.special != "" else 0.0)
		else:
			continue
		if guard * caution > mine or (guard > 0.0 and f.ships.size() < 2):
			continue
		if s.owner != "" and s.owner != id and f.ships.size() < 3:
			continue
		var score := worth / (60.0 + g.distance(f.at, s.id))
		if score > bs and not g.find_path(id, f.at, s.id).is_empty():
			bs = score
			best = s.id
	if best >= 0:
		return best
	# Nichts zu tun: heim zur Hauptstadt und dort sammeln.
	var cap: int = g.empires[id].capital
	return cap if f.at != cap and f.ships.size() < 6 else -1


static func _diplomacy(g: Galaxy, id: String) -> void:
	var war := g.enemies_of(id)
	var aggression := float(GalaxyDB.EMPIRES[id].aggression)
	for o: String in war:
		if g.willingness(o, id, "frieden") >= 0.0:
			g.ai_propose(id, o, "frieden")
	for o: String in g.empires:
		if o == id or not g.empires[o].alive or g.at_war(id, o):
			continue
		var r := g.rel(id, o)
		if r.status == "frieden" and float(r.value) > 20.0 and g.rng.randf() < 0.15:
			g.ai_propose(id, o, "pakt")
		elif r.status == "pakt" and float(r.value) > 45.0 and g.rng.randf() < 0.12:
			g.ai_propose(id, o, "buendnis")
		elif war.is_empty() and r.status == "frieden" and g.day - float(r.since) > 540.0 and _borders(g, id, o) > 0:
			var edge := g.empire_power(id) / maxf(1.0, g.empire_power(o))
			if float(r.value) < 10.0 - 40.0 * (1.0 - aggression) and edge > 1.35 - 0.4 * aggression and g.rng.randf() < 0.12 + 0.2 * aggression:
				g.declare_war(id, o)
				return


static func _borders(g: Galaxy, a: String, b: String) -> int:
	var n := 0
	for s: Dictionary in g.systems:
		if s.owner == a:
			for l: int in s.lanes:
				n += int(g.systems[l].owner == b)
	return n


## Beziehungen verändern sich monatlich: Grenzen reiben, gemeinsame Feinde und Verträge verbinden.
static func drift(g: Galaxy) -> void:
	if int(g.day) % 30 != 0:
		return
	for a: String in g.empires:
		for b: String in g.empires:
			if a >= b or not g.empires[a].alive or not g.empires[b].alive:
				continue
			var r := g.rel(a, b)
			var d := g.rng.randf_range(-2.0, 2.0) - 0.7 * mini(3, _borders(g, a, b))
			match r.status:
				"pakt": d += 2.2
				"buendnis": d += 2.8
				"krieg": d = -1.0
			for o: String in g.enemies_of(a):
				if o != b and g.at_war(b, o):
					d += 2.0
			r.value = clampf(float(r.value) + d, -100.0, 100.0)
