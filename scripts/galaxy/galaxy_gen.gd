class_name GalaxyGen
## Erzeugt eine neue Galaxie: Sternensysteme, Hyperraumrouten, Reiche und Piraten.

const SPACING := 92.0


static func create(player: String, size: int, difficulty: int, seed_value: int) -> Galaxy:
	var g := Galaxy.new()
	g.rng.seed = seed_value
	g.seed_value = seed_value
	g.player = player
	g.difficulty = difficulty
	var count: int = GalaxyDB.MAP_SIZES[size][1]
	_place_systems(g, count)
	_connect(g)
	_make_hubs(g)
	_found_empires(g)
	_place_specials(g, GalaxyDB.SPECIAL_COUNT[size])
	Diplomacy.found(g)
	_spawn_pirates(g)
	return g


static func _place_systems(g: Galaxy, count: int) -> void:
	var radius := SPACING * sqrt(float(count)) * 0.72
	var points: Array[Vector2] = []
	var min_d := SPACING
	var tries := 0
	while points.size() < count:
		tries += 1
		if tries % 400 == 0:
			min_d *= 0.95
		var a := g.rng.randf() * TAU
		var p := Vector2(cos(a), sin(a)) * radius * sqrt(g.rng.randf())
		if points.all(func(q: Vector2) -> bool: return q.distance_to(p) >= min_d):
			points.append(p)
	var names := GalaxyDB.SYSTEM_NAMES.duplicate()
	for i in count:
		var k := g.rng.randi() % names.size()
		g.systems.append({
			"id": i, "name": names.pop_at(k), "pos": points[i], "star": g.rng.randf(), "lanes": [],
			"planet": _kind(g), "level": 1, "dev": 0.0, "hub": false, "special": "", "salvaged": false,
			"seed": g.rng.randf() * 40.0, "slots": g.rng.randi_range(2, 4),
			"owner": "", "capital": false, "buildings": {}, "build": {}, "yard": [], "occ": {},
		})


## Gabriel-Graph: verbindet Nachbarn ohne kreuzende Routen und bleibt immer zusammenhängend.
static func _connect(g: Galaxy) -> void:
	for a: Dictionary in g.systems:
		for b: Dictionary in g.systems:
			if b.id <= a.id:
				continue
			var mid: Vector2 = (a.pos + b.pos) * 0.5
			var r2: float = mid.distance_squared_to(a.pos)
			var free := g.systems.all(func(c: Dictionary) -> bool:
				return c.id == a.id or c.id == b.id or mid.distance_squared_to(c.pos) >= r2)
			if free:
				a.lanes.append(b.id)
				b.lanes.append(a.id)


static func _kind(g: Galaxy) -> String:
	var list := GalaxyDB.BODIES if g.rng.randf() < GalaxyDB.BODY_SHARE else GalaxyDB.PLANET_ORDER
	return list[g.rng.randi() % list.size()]


## Macht zentrale Systeme zu Knotenpunkten: Umgehungsrouten fallen weg, der Verkehr läuft über sie.
static func _make_hubs(g: Galaxy) -> void:
	var want := maxi(3, roundi(g.systems.size() / 7.0))
	var list := g.systems.duplicate()
	var middle := func(s: Dictionary) -> float: return s.lanes.size() - (s.pos as Vector2).length() / SPACING * 0.5
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return middle.call(a) > middle.call(b))
	var hubs: Array = []
	for s: Dictionary in list:
		if hubs.size() < want and s.lanes.size() >= 3 and hubs.all(func(h: Dictionary) -> bool: return g.distance(h.id, s.id) > SPACING * 1.9):
			hubs.append(s)
			s.hub = true
			s.level = GalaxyDB.START_LEVEL.hub
			s.slots = maxi(4, s.slots)
			if not GalaxyDB.is_planet(s.planet):
				s.planet = GalaxyDB.PLANET_ORDER[g.rng.randi() % GalaxyDB.PLANET_ORDER.size()]
	for s: Dictionary in g.systems:
		if not s.hub and GalaxyDB.is_planet(s.planet) and g.rng.randf() < 0.3:
			s.level = 2
		for n: int in s.lanes.duplicate():
			var o: Dictionary = g.systems[n]
			if n < s.id or s.hub or o.hub or s.lanes.size() < 3 or o.lanes.size() < 3 or g.rng.randf() > 0.7:
				continue
			s.lanes.erase(n)
			o.lanes.erase(s.id)
			if not _reachable(g, s.id, n):
				s.lanes.append(n)
				o.lanes.append(s.id)


static func _reachable(g: Galaxy, from: int, to: int) -> bool:
	var seen := {from: true}
	var open := [from]
	while not open.is_empty():
		var cur: int = open.pop_back()
		if cur == to:
			return true
		for n: int in g.systems[cur].lanes:
			if not seen.has(n):
				seen[n] = true
				open.append(n)
	return false


## Verteilt einzigartige Orte auf herrenlose Systeme, möglichst weit auseinander und nicht direkt vor einer Hauptstadt.
static func _place_specials(g: Galaxy, count: int) -> void:
	var ids := GalaxyDB.SPECIALS.keys()
	ids.erase("titanwerft")
	for i in range(ids.size() - 1, 0, -1):
		var k := g.rng.randi_range(0, i)
		var t: String = ids[i]
		ids[i] = ids[k]
		ids[k] = t
	ids.push_front("titanwerft")
	var taken: Array[int] = []
	for id: String in ids.slice(0, count):
		var best := -1
		var bs := -INF
		for s: Dictionary in g.systems:
			if s.owner != "" or s.hub or s.special != "" or (id == "titanwerft" and not GalaxyDB.is_planet(s.planet)):
				continue
			var score := g.rng.randf() * SPACING
			for o in taken:
				score += minf(g.distance(s.id, o), SPACING * 2.5) / taken.size()
			if s.lanes.any(func(n: int) -> bool: return g.systems[n].capital):
				score -= SPACING * 2.0
			if score > bs:
				bs = score
				best = s.id
		if best < 0:
			return
		taken.append(best)
		var spot: Dictionary = g.systems[best]
		spot.special = id
		spot.level = GalaxyDB.START_LEVEL.special
		spot.slots = maxi(spot.slots, 3)
		spot.buildings = GalaxyDB.SPECIALS[id].buildings.duplicate()


static func _found_empires(g: Galaxy) -> void:
	# Heimatsysteme möglichst weit voneinander entfernt.
	var homes: Array[int] = []
	var first := 0
	for s: Dictionary in g.systems:
		if not s.hub and (s.pos as Vector2).length() > (g.systems[first].pos as Vector2).length():
			first = s.id
	homes.append(first)
	while homes.size() < GalaxyDB.EMPIRES.size():
		var best := -1
		var bd := -1.0
		for s: Dictionary in g.systems:
			var d := INF
			for h in homes:
				d = minf(d, (s.pos as Vector2).distance_to(g.systems[h].pos))
			if s.lanes.size() > 1 and not s.hub and d > bd:
				bd = d
				best = s.id
		homes.append(best)
	var order := GalaxyDB.EMPIRES.keys()
	for i in range(order.size() - 1, 0, -1):
		var k := g.rng.randi_range(0, i)
		var t: String = order[i]
		order[i] = order[k]
		order[k] = t
	for i in order.size():
		var id: String = order[i]
		var home: Dictionary = g.systems[homes[i]]
		home.name = GalaxyDB.EMPIRES[id].systems
		home.planet = "terran"
		home.slots = 5
		home.level = GalaxyDB.START_LEVEL.capital
		home.owner = id
		home.capital = true
		home.buildings = {"werft": 2, "mine": 1, "handel": 1}
		g.empires[id] = {
			"id": id, "alive": true, "capital": home.id,
			"credits": 400.0, "metall": 350.0,
			"tech": {}, "research": {}, "queue": [], "used_names": [], "used_captains": [], "commanders": [],
		}
		for t: String in GalaxyDB.tech_lines(id):
			g.empires[id].tech[t] = 0
		g.empires[id].tech["s_" + ShipDB.class_of(id, "fregatte")] = 1
	for id: String in order:
		var home: Dictionary = g.systems[g.empires[id].capital]
		var extra := 2
		for n: int in home.lanes:
			if extra > 0 and g.systems[n].owner == "" and not g.systems[n].hub:
				g.systems[n].owner = id
				extra -= 1
		var roles: Array = GalaxyDB.EMPIRES[id].start.duplicate()
		if id != g.player:
			roles[0] = "kreuzer"
		var ships: Array = roles.map(func(r: String) -> Dictionary: return g.new_ship(id, ShipDB.class_of(id, r)))
		if id == g.player:
			ships[0].flag = true
		g.new_fleet(id, home.id, ships)
		if id == g.player:
			for i in range(1, mini(ships.size(), 1 + CommanderDB.ACTIVE)):
				g.promote(ships[i].id)
	for a: String in order:
		for b: String in order:
			if a < b:
				g.relations[a + "|" + b] = {"value": -60.0 if GalaxyDB.START_STATUS == "krieg" else float(g.rng.randi_range(-25, 25)), "status": GalaxyDB.START_STATUS, "since": 1, "score": 0.0}


static func _spawn_pirates(g: Galaxy) -> void:
	for s: Dictionary in g.systems:
		if s.owner != "" or (g.rng.randf() > 0.55 and not s.hub and s.special == ""):
			continue
		var near_home := false
		for n: int in s.lanes:
			near_home = near_home or g.systems[n].capital
		var ships: Array = []
		# Wertvolle Orte sind besser bewacht.
		var prize: bool = s.hub or s.special != ""
		for i in (g.rng.randi_range(7, 12) if prize else (2 if near_home else g.rng.randi_range(3, 6))):
			var role := "kreuzer" if (prize or not near_home) and i == 0 and g.rng.randf() < 0.5 else ("torpedo" if prize and i == 1 else "fregatte")
			ships.append(g.new_ship(GalaxyDB.PIRATES, ShipDB.class_of(GalaxyDB.PIRATES, role)))
		g.new_fleet(GalaxyDB.PIRATES, s.id, ships)
