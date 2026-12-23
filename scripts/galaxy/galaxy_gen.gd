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
	_found_empires(g)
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
			"planet": GalaxyDB.PLANET_ORDER[g.rng.randi() % GalaxyDB.PLANET_ORDER.size()],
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


static func _found_empires(g: Galaxy) -> void:
	# Heimatsysteme möglichst weit voneinander entfernt.
	var homes: Array[int] = []
	var first := 0
	for s: Dictionary in g.systems:
		if (s.pos as Vector2).length() > (g.systems[first].pos as Vector2).length():
			first = s.id
	homes.append(first)
	while homes.size() < GalaxyDB.EMPIRES.size():
		var best := -1
		var bd := -1.0
		for s: Dictionary in g.systems:
			var d := INF
			for h in homes:
				d = minf(d, (s.pos as Vector2).distance_to(g.systems[h].pos))
			if s.lanes.size() > 1 and d > bd:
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
		home.owner = id
		home.capital = true
		home.buildings = {"werft": 2, "mine": 1, "handel": 1}
		g.empires[id] = {
			"id": id, "alive": true, "capital": home.id,
			"credits": 400.0, "metall": 350.0, "besatzung": 200.0,
			"tech": {}, "research": {}, "queue": [], "used_names": [], "used_captains": [],
		}
		for t: String in GalaxyDB.TECHS:
			g.empires[id].tech[t] = 0
	for id: String in order:
		var home: Dictionary = g.systems[g.empires[id].capital]
		for n: int in home.lanes:
			if g.systems[n].owner == "":
				g.systems[n].owner = id
				break
		var classes := ["kreuzer", "torpedoschiff", "fregatte", "reparaturschiff", "fregatte"]
		if id == g.player:
			classes.push_front("schlachtschiff")
		else:
			classes.push_front("kreuzer")
		var ships: Array = []
		for c: String in classes:
			ships.append(g.new_ship(id, c))
		if id == g.player:
			ships[0].flag = true
			ships[0].captain = {}
		g.new_fleet(id, home.id, ships)
	for a: String in order:
		for b: String in order:
			if a < b:
				g.relations[a + "|" + b] = {"value": float(g.rng.randi_range(-25, 25)), "status": "frieden", "since": 0.0, "score": 0.0}


static func _spawn_pirates(g: Galaxy) -> void:
	for s: Dictionary in g.systems:
		if s.owner != "" or g.rng.randf() > 0.55:
			continue
		var near_home := false
		for n: int in s.lanes:
			near_home = near_home or g.systems[n].capital
		var ships: Array = []
		for i in (1 if near_home else g.rng.randi_range(2, 4)):
			ships.append(g.new_ship(GalaxyDB.PIRATES, "kreuzer" if not near_home and i == 0 and g.rng.randf() < 0.5 else "fregatte"))
		g.new_fleet(GalaxyDB.PIRATES, s.id, ships)
