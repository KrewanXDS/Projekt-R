class_name GalaxyAI
## Entscheidungen der computergesteuerten Reiche.


## Alles, was ein Reich in seinem Zug entscheidet. Die Flotten fliegen danach ihre Wege ab.
static func think(g: Galaxy, id: String) -> void:
	_diplomacy(g, id)
	_research(g, id)
	_economy(g, id)
	_fleets(g, id)


static func _research(g: Galaxy, id: String) -> void:
	var e: Dictionary = g.empires[id]
	if not e.research.is_empty():
		return
	var best := ""
	var bs := -INF
	for line: String in GalaxyDB.tech_lines(id):
		if g.research_problem(id, line) != "":
			continue
		var score := g.rng.randf() * 1.4 - float(e.tech[line])
		if GalaxyDB.TECHS[line].has("ship"):
			# Neue Klassen bald freischalten, danach die häufigsten verbessern.
			score += 1.1 if int(e.tech[line]) == 0 else (0.6 if ShipDB.CLASSES[GalaxyDB.TECHS[line].ship].role in ["kreuzer", "fregatte", "schlachtschiff"] else 0.0)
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
	# Schiffe, solange der Unterhalt bezahlbar bleibt. Jede Werft bekommt Arbeit für etwa eine Runde.
	var upkeep := float(inc.unterhalt)
	for s: Dictionary in own:
		for q: Dictionary in s.yard:
			upkeep += float(GalaxyDB.SHIPS[q["class"]].upkeep)
	var limit := gross * (0.62 if war else 0.45)
	var yards := own.filter(func(s: Dictionary) -> bool: return s.buildings.has("werft") and s.occ.is_empty())
	yards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return g.yard_work(a) > g.yard_work(b))
	for s: Dictionary in yards:
		for i in 12:
			var busy := 0.0
			for q: Dictionary in s.yard:
				busy += float(q.left)
			if busy >= g.yard_work(s) or upkeep >= limit:
				break
			var cls := _wanted_ship(g, id, s)
			if cls == "" or not g.order_ship(s.id, cls):
				break
			upkeep += float(GalaxyDB.SHIPS[cls].upkeep)
	# Ausbau. Eine Reserve bleibt für Schiffe übrig.
	var start := g.rng.randi() % maxi(1, own.size())
	own = own.slice(start) + own.slice(0, start)
	for s: Dictionary in own:
		if e.credits < 160.0:
			return
		var wish := ""
		var bs := -INF
		for b: String in GalaxyDB.BUILDING_ORDER:
			if g.building_problem(s.id, b) != "":
				continue
			var score := g.rng.randf() * 1.5 - float(s.buildings.get(b, 0)) * 0.4
			match b:
				"mine": score += 1.0 if e.metall < e.credits else 0.0
				"handel": score += 1.2 if inc.credits < 120.0 else 0.3
				"siedlung": score += 0.9 if int(s.level) < g.level_cap(s) else -2.0
				"werft": score += 1.0 if s.capital else -0.9
				"festung": score += 0.4 if war else -0.6
			if score > bs:
				bs = score
				wish = b
		if wish != "":
			g.build(s.id, wish)


## Große Schiffe zuerst, Spezialschiffe seltener. Leer: Es wird gespart.
static func _wanted_ship(g: Galaxy, id: String, yard: Dictionary) -> String:
	for role: String in ["schlachtschiff", "traeger", "kreuzer", "torpedo", "hilfe"]:
		var cls := ShipDB.class_of(id, role)
		var chance: float = {"hilfe": 0.12, "torpedo": 0.3, "traeger": 0.25}.get(role, 0.4)
		if g.rng.randf() < chance and g.ship_problem(yard.id, cls) == "":
			return cls
	var small := ShipDB.class_of(id, "fregatte")
	return small if g.ship_problem(yard.id, small) == "" and g.rng.randf() < 0.75 else ""


static func _fleets(g: Galaxy, id: String) -> void:
	var own := g.fleets_of(id)
	var limit := stack_size(g, id)
	for f: Dictionary in own:
		if f not in g.fleets or f.ships.is_empty():
			continue
		for o: Dictionary in g.fleets_at(f.at):
			if o.owner == id and o.id != f.id and f.ships.size() + o.ships.size() <= limit:
				g.merge(f, o)
	var taken := {}                  # Ziele, die in dieser Runde schon jemand hat
	for f: Dictionary in g.fleets_of(id):
		f.path = []                    # jede Runde neu entscheiden
		var here: Dictionary = g.systems[f.at]
		if (here.owner == "" or g.at_war(id, here.owner)) and _guard(g, id, f.at) <= 0.0 and g.fleet_hull(f) > 0.3 and not taken.has(f.at):
			taken[f.at] = true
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
	return clampi(n / 3 + 3, GalaxyDB.max_ships(id) / 5, GalaxyDB.max_ships(id))


static func _guard(g: Galaxy, id: String, sys: int) -> float:
	var p := 0.0
	for o: Dictionary in g.fleets_at(sys):
		if g.at_war(id, o.owner):
			p += g.battle_power(o)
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
			var border: bool = s.lanes.any(func(n: int) -> bool: return _near(g, id, n))
			if not border:
				continue
			worth = 1.6 if s.owner == "" else (3.0 if s.capital else 2.2)
			worth += (0.8 if s.hub else 0.0) + (1.2 if s.special != "" else 0.0)
		else:
			continue
		if guard * caution > mine or (guard > 0.0 and f.ships.size() < 2):
			continue
		if s.owner != "" and s.owner != id and f.ships.size() * 50 / GalaxyDB.max_ships(id) < 4:
			continue
		var score := worth / (60.0 + g.distance(f.at, s.id))
		if score > bs and not g.find_path(id, f.at, s.id).is_empty():
			bs = score
			best = s.id
	if best >= 0:
		return best
	# Nichts zu tun: heim zur Hauptstadt und dort sammeln.
	var cap: int = g.empires[id].capital
	return cap if f.at != cap and f.ships.size() < stack_size(g, id) / 2 else -1


## Eigenes System oder das einer kleineren Macht direkt daneben. Hinter ihr geht es weiter, sie lässt alle durch.
static func _near(g: Galaxy, id: String, n: int) -> bool:
	return g.systems[n].owner == id or (g.powers.has(g.systems[n].owner)
		and g.systems[n].lanes.any(func(m: int) -> bool: return g.systems[m].owner == id))


static func _diplomacy(g: Galaxy, id: String) -> void:
	var war := g.enemies_of(id)
	var aggression := float(GalaxyDB.EMPIRES[id].aggression)
	for o: String in war:
		if g.willingness(o, id, "frieden") >= 0.0:
			g.ai_propose(id, o, "frieden")
		elif g.war_score(id, o) < -6.0 and g.willingness(o, id, "waffenruhe") >= 0.0 and g.rng.randf() < 0.3:
			g.ai_propose(id, o, "waffenruhe")      # wer zurückliegt, braucht eine Pause
	Diplomacy.court(g, id)
	for o: String in g.empires:
		if o == id or not g.empires[o].alive or g.at_war(id, o):
			continue
		var r := g.rel(id, o)
		if r.status == "waffenruhe":
			if g.willingness(o, id, "frieden") >= 0.0:
				g.ai_propose(id, o, "frieden")
		elif not Diplomacy.trades(g, id, o) and float(r.value) > -20.0 and g.rng.randf() < 0.2:
			g.ai_propose(id, o, "handel")
		elif r.status == "frieden" and float(r.value) > 20.0 and g.rng.randf() < 0.25:
			g.ai_propose(id, o, "pakt")
		elif r.status == "pakt" and g.empires.size() > 2 and float(r.value) > 45.0 and g.rng.randf() < 0.2:
			g.ai_propose(id, o, "buendnis")
		elif war.is_empty() and r.status == "frieden" and g.turn - int(r.since) > 18 and _borders(g, id, o) > 0:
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


## Beziehungen verändern sich jede Runde: Grenzen reiben, gemeinsame Feinde und Verträge verbinden.
static func drift(g: Galaxy) -> void:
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
				"waffenruhe": d = 0.5
			if Diplomacy.trades(g, a, b):
				d += 1.5
			for o: String in g.enemies_of(a):
				if o != b and g.at_war(b, o):
					d += 2.0
			r.value = clampf(float(r.value) + d, -100.0, 100.0)
