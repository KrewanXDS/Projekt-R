class_name Galaxy
extends RefCounted
## Zustand und Regeln der Galaxiekarte: Wirtschaft, Flotten, Forschung, Diplomatie und Kriege.
## Läuft auch ohne Bild. Systeme, Reiche, Flotten und Schiffe sind einfache Dictionaries,
## damit ein Spielstand der ganze Zustand in einer Datei ist.

signal note(text: String, kind: String, system: int)     # kind: info, gut, warnung, krieg
signal battle_ready(battle: Dictionary)                  # Schlacht mit Beteiligung des Spielers
signal offer_received(offer: Dictionary)
signal ended(victory: bool)
signal borders_changed

const SAVE_VERSION := 2
const STEP := 0.25                   # Tage je Rechenschritt
const SAVED: Array[String] = ["seed_value", "day", "player", "difficulty", "systems", "empires", "fleets", "relations", "offers",
	"next_id", "over", "log_lines"]

var rng := RandomNumberGenerator.new()
var seed_value := 0
var day := 0.0
var player := ""
var difficulty := 1
var systems: Array = []
var empires := {}
var fleets: Array = []
var relations := {}
var offers: Array = []               # Angebote an den Spieler: {type, from, day}
var log_lines: Array = []
var next_id := 1
var over := false
var battle := {}                     # wartende Schlacht des Spielers, hält die Zeit an
var ai_plays_player := false         # nur für automatische Tests
var _rest := 0.0


# --- Speichern ----------------------------------------------------------------

func to_dict() -> Dictionary:
	var d := {"version": SAVE_VERSION, "rng": rng.state}
	for k in SAVED:
		d[k] = get(k)
	return d


static func from_dict(d: Dictionary) -> Galaxy:
	if int(d.get("version", 0)) != SAVE_VERSION:
		return null
	var g := Galaxy.new()
	for k in SAVED:
		if not d.has(k):
			return null
		g.set(k, d[k])
	g.rng.state = d.rng
	return g


# --- Abfragen -----------------------------------------------------------------

func me() -> Dictionary:
	return empires[player]


func fleet(id: int) -> Dictionary:
	for f: Dictionary in fleets:
		if f.id == id:
			return f
	return {}


func fleets_of(owner: String) -> Array:
	return fleets.filter(func(f: Dictionary) -> bool: return f.owner == owner)


func fleets_at(sys: int) -> Array:
	return fleets.filter(func(f: Dictionary) -> bool: return f.at == sys)


func systems_of(owner: String) -> Array:
	return systems.filter(func(s: Dictionary) -> bool: return s.owner == owner)


func rel(a: String, b: String) -> Dictionary:
	return relations.get(a + "|" + b if a < b else b + "|" + a, {})


func at_war(a: String, b: String) -> bool:
	if a == b or a == "" or b == "":
		return false
	if a == GalaxyDB.PIRATES or b == GalaxyDB.PIRATES:
		return true
	return rel(a, b).status == "krieg"


func allied(a: String, b: String) -> bool:
	return a != b and rel(a, b).get("status", "") == "buendnis"


func enemies_of(id: String) -> Array:
	return empires.keys().filter(func(o: String) -> bool: return empires[o].alive and at_war(id, o))


## Kriegsstand aus Sicht von a. Positiv: a liegt vorn.
func war_score(a: String, b: String) -> float:
	return float(rel(a, b).score) * (1.0 if a < b else -1.0)


func may_enter(owner: String, sys: int) -> bool:
	var o: String = systems[sys].owner
	return o == "" or o == owner or at_war(owner, o) or allied(owner, o)


func tech(id: String, line: String) -> float:
	return float(empires[id].tech[line]) * float(GalaxyDB.TECHS[line].step) if empires.has(id) else 0.0


func bonus(id: String, what: String) -> float:
	return float(GalaxyDB.EMPIRES[id].bonus.get(what, 0.0)) if GalaxyDB.EMPIRES.has(id) else 0.0


## Summe eines Bonus aus allen einzigartigen Orten des Reichs.
func perk(id: String, what: String) -> float:
	var v := 0.0
	for s: Dictionary in systems:
		if s.special != "" and s.owner == id:
			v += float(GalaxyDB.SPECIALS[s.special].perks.get(what, 0.0))
	return v


## Werte, die Forschung, Reich und besondere Orte allen Schiffen mitgeben.
func combat_mods(id: String) -> Dictionary:
	return {
		"dmg": 1.0 + tech(id, "waffen") + bonus(id, "waffen") + perk(id, "waffen"),
		"hull": 1.0 + tech(id, "panzerung"),
		"shield": 1.0 + tech(id, "schilde") + bonus(id, "schilde") + perk(id, "schilde"),
		"speed": 1.0 + tech(id, "antrieb") * 0.4,
	}


func ship_level(id: String, cls: String) -> int:
	return int(empires[id].tech["s_" + cls]) if empires.has(id) else 1


## combat_mods samt Verbesserungen der Klasse.
func ship_mods(id: String, cls: String) -> Dictionary:
	var m := combat_mods(id)
	var k := 1.0 + float(GalaxyDB.TECHS["s_" + cls].step) * maxi(0, ship_level(id, cls) - 1)
	m.dmg *= k
	m.hull *= k
	m.shield *= k
	return m


## Einfluss des Ortes auf eine Schlacht.
func site_mods(sys: int, defends: bool) -> Dictionary:
	match systems[sys].planet:
		"asteroiden": return {"hull": 1.15 if defends else 1.0, "shield": 1.0}
		"nebel": return {"hull": 1.0, "shield": 0.75}
	return {"hull": 1.0, "shield": 1.0}


func ship_power(owner: String, s: Dictionary, m := {}) -> float:
	var c: Dictionary = ShipDB.CLASSES[s["class"]]
	if m.is_empty():
		m = ship_mods(owner, s["class"])
	var guns := float(c.laser) * 8.5 + float(c.kanone) * 12.4 + float(c.torpedo) * 8.0 + float(GalaxyDB.SHIPS[s["class"]].support)
	var body := float(c.hull) * float(m.hull) * float(s.hull) + 4.0 * float(c.shield) * float(m.shield) * 0.6
	return sqrt(guns * float(m.dmg) * body) / 10.0


func power(f: Dictionary) -> float:
	var p := 0.0
	var mods := {}                     # je Klasse nur einmal ausrechnen, Flotten haben bis zu 50 Schiffe
	for s: Dictionary in f.ships:
		if not mods.has(s["class"]):
			mods[s["class"]] = ship_mods(f.owner, s["class"])
		p += ship_power(f.owner, s, mods[s["class"]])
	return p


func empire_power(id: String) -> float:
	var p := 0.0
	for f: Dictionary in fleets_of(id):
		p += power(f)
	return p


func fleet_speed(f: Dictionary) -> float:
	var v := INF
	for s: Dictionary in f.ships:
		v = minf(v, GalaxyDB.SHIPS[s["class"]].speed)
	return v * (1.0 + tech(f.owner, "antrieb") + perk(f.owner, "tempo"))


func fleet_hull(f: Dictionary) -> float:
	var h := 0.0
	for s: Dictionary in f.ships:
		h += float(s.hull)
	return h / maxf(1.0, f.ships.size())


func distance(a: int, b: int) -> float:
	return (systems[a].pos as Vector2).distance_to(systems[b].pos)


## Reiselänge einer Route. Knotenpunkte beschleunigen alles, was dort ankommt oder abfliegt.
func travel(a: int, b: int) -> float:
	return distance(a, b) / (GalaxyDB.HUB_SPEED if systems[a].hub or systems[b].hub else 1.0)


func fleet_pos(f: Dictionary) -> Vector2:
	if f.at >= 0:
		return systems[f.at].pos
	return (systems[f.from].pos as Vector2).lerp(systems[f.to].pos, f.prog)


## System, in dem die Flotte steht oder als Nächstes ankommt.
func anchor(f: Dictionary) -> int:
	return f.at if f.at >= 0 else f.to


## Kürzester erlaubter Weg ohne den Startpunkt. Leer: kein Weg.
func find_path(owner: String, from: int, to: int) -> Array:
	if from == to or not may_enter(owner, to):
		return []
	var dist := {from: 0.0}
	var prev := {}
	var open := [from]
	while not open.is_empty():
		var cur: int = open[0]
		for o: int in open:
			if dist[o] < dist[cur]:
				cur = o
		open.erase(cur)
		if cur == to:
			break
		for n: int in systems[cur].lanes:
			if not may_enter(owner, n):
				continue
			var d: float = dist[cur] + travel(cur, n)
			if d < dist.get(n, INF):
				dist[n] = d
				prev[n] = cur
				if n not in open:
					open.append(n)
	if not prev.has(to):
		return []
	var path := [to]
	while prev[path[0]] != from:
		path.push_front(prev[path[0]])
	return path


## Restliche Reisezeit in Tagen.
func eta(f: Dictionary) -> float:
	var d := 0.0
	var last: int = f.at
	if f.at < 0:
		d = travel(f.from, f.to) * (1.0 - float(f.prog))
		last = f.to
	for n: int in f.path:
		d += travel(last, n)
		last = n
	return d / fleet_speed(f)


func destination(f: Dictionary) -> int:
	if not f.path.is_empty():
		return f.path.back()
	return f.to if f.at < 0 else -1


## Aufklärung: Man sieht Flotten bei eigenen und verbündeten Systemen, bei eigenen Flotten und einen Sprung weiter,
## von Knotenpunkten aus zwei. In einen Nebel sieht nur, wer selbst dort ist.
func seen_systems(id: String) -> Dictionary:
	var out := {}
	if perk(id, "sicht") > 0.0:
		for s: Dictionary in systems:
			out[s.id] = true
		return out
	var eyes := {}
	for s: Dictionary in systems:
		if s.owner == id or allied(id, s.owner):
			eyes[s.id] = true
	for f: Dictionary in fleets_of(id):
		eyes[anchor(f)] = true
	for e: int in eyes:
		out[e] = true
		for n: int in systems[e].lanes:
			out[n] = true
			if systems[e].hub:
				for m: int in systems[n].lanes:
					out[m] = true
	for n: int in out.keys():
		if systems[n].planet == "nebel" and not eyes.has(n):
			out.erase(n)
	return out


# --- Wirtschaft ---------------------------------------------------------------

func system_output(s: Dictionary) -> Dictionary:
	var out := {}
	var grown := 1.0 + GalaxyDB.LEVEL_OUT * (int(s.level) - 1)
	for r in GalaxyDB.RESOURCES:
		var v: float = float(GalaxyDB.PLANETS[s.planet].out[r]) * grown
		if s.capital:
			v += float(GalaxyDB.CAPITAL_OUT[r])
		if s.hub:
			v += float(GalaxyDB.HUB_OUT.get(r, 0.0))
		if s.special != "":
			v += float(GalaxyDB.SPECIALS[s.special].get("out", {}).get(r, 0.0))
		for b: String in s.buildings:
			v += float(GalaxyDB.BUILDINGS[b].out.get(r, 0.0)) * int(s.buildings[b])
		if not s.occ.is_empty():
			v *= 0.3                  # belagerte Systeme liefern kaum noch
		out[r] = v
	return out


func level_cap(s: Dictionary) -> int:
	return int(GalaxyDB.PLANETS[s.planet].max)


## Entwicklungspunkte je Tag. Jedes Gebäude hilft, Siedlungen am meisten.
func development(s: Dictionary) -> float:
	if s.owner == "" or not s.occ.is_empty() or int(s.level) >= level_cap(s):
		return 0.0
	var v := GalaxyDB.DEV_BASE + GalaxyDB.DEV_PER_SETTLEMENT * int(s.buildings.get("siedlung", 0))
	for b: String in s.buildings:
		v += GalaxyDB.DEV_PER_BUILDING * int(s.buildings[b])
	return v


func _develop_day(s: Dictionary) -> void:
	s.dev += development(s)
	if int(s.level) < level_cap(s) and s.dev >= GalaxyDB.LEVEL_COST[int(s.level) - 1]:
		s.dev = 0.0
		s.level += 1
		if s.owner == player:
			_tell("%s ist jetzt Stufe %d. Gebäude lassen sich bis Stufe %d ausbauen." % [s.name, s.level, s.level], "gut", s.id)


## Mit der Stufe wächst auch der Platz.
func slots(s: Dictionary) -> int:
	return int(s.slots) + (1 if int(s.level) >= 3 else 0) + (1 if int(s.level) >= 5 else 0)


func income(id: String) -> Dictionary:
	var out := {"credits": 0.0, "metall": 0.0, "forschung": 0.0, "unterhalt": 0.0}
	for s: Dictionary in systems:
		if s.owner == id:
			var o := system_output(s)
			for r in GalaxyDB.RESOURCES:
				out[r] += o[r]
	var line := {"credits": "handel", "metall": "bergbau", "forschung": "wissenschaft"}
	for r in GalaxyDB.RESOURCES:
		out[r] *= 1.0 + tech(id, line[r]) + bonus(id, r) + perk(id, r)
		if id != player:
			out[r] *= GalaxyDB.DIFFICULTY_INCOME[difficulty]
	for f: Dictionary in fleets_of(id):
		for s: Dictionary in f.ships:
			out.unterhalt += float(GalaxyDB.SHIPS[s["class"]].upkeep)
	out.credits -= out.unterhalt
	return out


func can_pay(id: String, cost: Dictionary) -> bool:
	for r: String in cost:
		if float(empires[id][r]) < float(cost[r]):
			return false
	return true


func _pay(id: String, cost: Dictionary, factor := 1.0) -> void:
	for r: String in cost:
		empires[id][r] -= float(cost[r]) * factor


## Leer: Bau möglich. Sonst der Grund, warum nicht.
func building_problem(sys: int, b: String) -> String:
	var s: Dictionary = systems[sys]
	var level := int(s.buildings.get(b, 0))
	if not s.build.is_empty():
		return "Hier wird schon gebaut"
	if level >= GalaxyDB.MAX_LEVEL:
		return "Höchste Stufe erreicht"
	if level == 0 and s.buildings.size() >= slots(s):
		return "Alle Bauplätze belegt"
	if level >= int(s.level):
		return "Erst muss der Ort Stufe %d erreichen" % (level + 1) if level < level_cap(s) else "Mehr ist hier nicht möglich"
	if not s.occ.is_empty():
		return "System wird belagert"
	if not can_pay(s.owner, GalaxyDB.building_cost(b, level + 1)):
		return "Zu wenig Rohstoffe"
	return ""


func build(sys: int, b: String) -> bool:
	if building_problem(sys, b) != "":
		return false
	var s: Dictionary = systems[sys]
	var level := int(s.buildings.get(b, 0)) + 1
	_pay(s.owner, GalaxyDB.building_cost(b, level))
	var days := float(GalaxyDB.BUILDINGS[b].days) * (1.0 + 0.4 * (level - 1))
	s.build = {"what": b, "level": level, "left": days, "total": days}
	return true


func cancel_build(sys: int) -> void:
	var s: Dictionary = systems[sys]
	if not s.build.is_empty():
		_pay(s.owner, GalaxyDB.building_cost(s.build.what, s.build.level), -1.0)
		s.build = {}


func ship_cost(s: Dictionary, cls: String) -> Dictionary:
	var k: float = GalaxyDB.SPECIALS[s.special].get("yard_cost", 1.0) if s.special != "" else 1.0
	var out := {}
	for r: String in GalaxyDB.SHIPS[cls].cost:
		out[r] = roundi(float(GalaxyDB.SHIPS[cls].cost[r]) * k)
	return out


## Bauzeit in Tagen. Größere Werften arbeiten schneller.
func ship_days(s: Dictionary, cls: String) -> float:
	var k: float = GalaxyDB.SPECIALS[s.special].get("yard_speed", 1.0) if s.special != "" else 1.0
	return float(GalaxyDB.SHIPS[cls].days) / (k * (1.0 + tech(s.owner, "flottenbau")) * (0.75 + 0.25 * int(s.buildings.get("werft", 1))))


func ship_problem(sys: int, cls: String) -> String:
	var s: Dictionary = systems[sys]
	var info: Dictionary = GalaxyDB.SHIPS[cls]
	if ship_level(s.owner, cls) < 1:
		return "Erst unter Forschung freischalten"
	if int(s.buildings.get("werft", 0)) < int(info.yard):
		return "Braucht Werft Stufe %d" % int(info.yard)
	if s.yard.size() >= 20:
		return "Werft ist ausgelastet"
	if not can_pay(s.owner, ship_cost(s, cls)):
		return "Zu wenig Rohstoffe"
	return ""


func order_ship(sys: int, cls: String) -> bool:
	if ship_problem(sys, cls) != "":
		return false
	var s: Dictionary = systems[sys]
	var cost := ship_cost(s, cls)
	_pay(s.owner, cost)
	var days := ship_days(s, cls)
	s.yard.append({"class": cls, "left": days, "total": days, "cost": cost})
	return true


func cancel_ship(sys: int, index: int) -> void:
	var s: Dictionary = systems[sys]
	if index < s.yard.size():
		_pay(s.owner, s.yard[index].cost, -1.0)
		s.yard.remove_at(index)


func new_ship(owner: String, cls: String) -> Dictionary:
	var s := {"id": next_id, "name": _ship_name(owner), "class": cls, "hull": 1.0, "kills": 0, "flag": false, "captain": {}}
	next_id += 1
	if owner == player:
		s.captain = _new_captain(empires[owner])
	return s


func _ship_name(owner: String) -> String:
	if owner == GalaxyDB.PIRATES:
		return GalaxyDB.PIRATE_NAMES[rng.randi() % GalaxyDB.PIRATE_NAMES.size()]
	var used: Array = empires[owner].used_names
	var names: Array = GalaxyDB.EMPIRES[owner].names
	var n: int = used.size()
	used.append(n)
	var base: String = names[n % names.size()]
	return base if n < names.size() else "%s %s" % [base, ["II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][mini(n / names.size() - 1, 8)]]


## Die fünf Kapitäne des Prototyps zuerst, danach neue Namen mit denselben Persönlichkeiten.
func _new_captain(e: Dictionary) -> Dictionary:
	var personas := CaptainDB.CAPTAINS.keys()
	var n: int = e.used_captains.size()
	var persona: String = personas[(n - 1) % personas.size()] if n > 0 else personas[0]
	var full: String = CaptainDB.CAPTAINS[persona].name
	if n > personas.size():
		persona = personas[rng.randi() % personas.size()]
		full = "%s %s" % [GalaxyDB.CAPTAIN_FIRST[rng.randi() % GalaxyDB.CAPTAIN_FIRST.size()], GalaxyDB.CAPTAIN_LAST[rng.randi() % GalaxyDB.CAPTAIN_LAST.size()]]
	e.used_captains.append(full)
	return {"persona": persona, "name": full, "trust": float(CaptainDB.CAPTAINS[persona].loyal)}


# --- Forschung ----------------------------------------------------------------

func research_problem(id: String, line: String) -> String:
	var level: int = int(empires[id].tech[line]) + empires[id].queue.count(line)
	if empires[id].research.get("line", "") == line:
		level += 1
	if level >= 4:
		return "Vollständig erforscht"
	var needs: String = GalaxyDB.TECHS[line].get("needs", "")
	if needs != "" and ship_level(id, needs) < 1 and "s_" + needs not in empires[id].queue and empires[id].research.get("line", "") != "s_" + needs:
		return "Erst %s freischalten" % ShipDB.CLASSES[needs].label
	return ""


## Beginnt die nächste Stufe oder reiht sie ein.
func research(id: String, line: String) -> bool:
	if research_problem(id, line) != "":
		return false
	if empires[id].research.is_empty():
		empires[id].research = {"line": line, "points": 0.0}
	else:
		empires[id].queue.append(line)
	return true


func cancel_research(id: String, line: String) -> void:
	var e: Dictionary = empires[id]
	var i: int = e.queue.rfind(line)
	if i >= 0:
		e.queue.remove_at(i)
	elif e.research.get("line", "") == line:
		e.research = {}
		_next_research(e)


func _next_research(e: Dictionary) -> void:
	while e.research.is_empty() and not e.queue.is_empty():
		var line: String = e.queue.pop_front()
		var needs: String = GalaxyDB.TECHS[line].get("needs", "")
		if needs == "" or int(e.tech["s_" + needs]) > 0:      # Voraussetzung kann inzwischen abgebrochen sein
			e.research = {"line": line, "points": 0.0}


# --- Flotten ------------------------------------------------------------------

func new_fleet(owner: String, sys: int, ships: Array) -> Dictionary:
	var n := 1
	var used := fleets_of(owner).map(func(f: Dictionary) -> int: return f.number)
	while n in used:
		n += 1
	var f := {"id": next_id, "owner": owner, "number": n, "name": "%d. Flotte" % n if owner != GalaxyDB.PIRATES else "Piratenbande",
		"ships": ships, "at": sys, "from": sys, "to": -1, "prog": 0.0, "path": [], "retreat": false, "arrived": day}
	next_id += 1
	fleets.append(f)
	return f


## Gibt false zurück, wenn es keinen erlaubten Weg gibt. queue hängt das Ziel an den Weg an.
func move_fleet(f: Dictionary, to: int, queue := false) -> bool:
	if f.retreat:
		return false
	if queue and destination(f) >= 0:
		var more := find_path(f.owner, destination(f), to)
		f.path.append_array(more)
		return not more.is_empty()
	if f.at >= 0:
		if f.at == to:
			f.path = []
			return true
		var p := find_path(f.owner, f.at, to)
		if p.is_empty():
			return false
		f.path = p
		return true
	# Unterwegs: weiterfliegen oder umkehren, je nachdem was kürzer ist.
	var leg := travel(f.from, f.to)
	var ahead := find_path(f.owner, f.to, to)
	var back := find_path(f.owner, f.from, to)
	var d_ahead := INF if ahead.is_empty() and f.to != to else leg * (1.0 - float(f.prog)) + _path_length(f.to, ahead)
	var d_back := INF if back.is_empty() and f.from != to else leg * float(f.prog) + _path_length(f.from, back)
	if d_ahead == INF and d_back == INF:
		return false
	if d_back < d_ahead:
		var t: int = f.from
		f.from = f.to
		f.to = t
		f.prog = 1.0 - float(f.prog)
		f.path = back
	else:
		f.path = ahead
	return true


func _path_length(from: int, path: Array) -> float:
	var d := 0.0
	var last := from
	for n: int in path:
		d += travel(last, n)
		last = n
	return d


## Hält an. Unterwegs fliegt die Flotte noch bis zum nächsten System.
func stop_fleet(f: Dictionary) -> void:
	if not f.retreat:
		f.path = []


## Schiffe von b wandern zu a, solange dort Platz ist.
func merge(a: Dictionary, b: Dictionary) -> bool:
	if a.id == b.id or a.owner != b.owner or a.at < 0 or a.at != b.at or a.ships.size() >= GalaxyDB.MAX_SHIPS:
		return false
	while not b.ships.is_empty() and a.ships.size() < GalaxyDB.MAX_SHIPS:
		a.ships.append(b.ships.pop_front())
	if b.ships.is_empty():
		fleets.erase(b)
	return true


## Teilt die genannten Schiffe als neue Flotte ab.
func split(f: Dictionary, ids: Array) -> Dictionary:
	if f.at < 0 or ids.is_empty() or ids.size() >= f.ships.size():
		return {}
	var out: Array = f.ships.filter(func(s: Dictionary) -> bool: return s.id in ids)
	f.ships = f.ships.filter(func(s: Dictionary) -> bool: return s.id not in ids)
	return new_fleet(f.owner, f.at, out)


## Der Kapitän des neuen Flaggschiffs übernimmt das alte.
func set_flagship(ship_id: int) -> void:
	var ship := {}
	var old := {}
	for f: Dictionary in fleets_of(player):
		for s: Dictionary in f.ships:
			if s.id == ship_id:
				ship = s
			if s.flag:
				old = s
	if ship.is_empty() or ship == old:
		return
	if not old.is_empty():
		old.flag = false
		old.captain = ship.captain if not ship.captain.is_empty() else _new_captain(me())
	ship.flag = true
	ship.captain = {}


func scrap(f: Dictionary, ship_id: int) -> void:
	for s: Dictionary in f.ships.duplicate():
		if s.id == ship_id and f.ships.size() > 1:
			_pay(f.owner, GalaxyDB.SHIPS[s["class"]].cost, -0.4 * float(s.hull))
			f.ships.erase(s)


func nearest_system(f: Dictionary, wanted: Callable) -> int:
	var best := -1
	var bd := INF
	var from := anchor(f)
	for s: Dictionary in systems:
		if not wanted.call(s):
			continue
		var path := find_path(f.owner, from, s.id)
		if path.is_empty() and s.id != from:
			continue
		var d := _path_length(from, path)
		if d < bd:
			bd = d
			best = s.id
	return best


func nearest_yard(f: Dictionary) -> int:
	return nearest_system(f, func(s: Dictionary) -> bool: return s.owner == f.owner and int(s.buildings.get("werft", 0)) > 0)


## Geschlagene oder ausgewiesene Flotten ziehen ins nächste eigene System ab und nehmen so lange keine Befehle an.
func _send_home(f: Dictionary) -> void:
	var from := anchor(f)
	var best := -1
	var bd := INF
	for s: Dictionary in systems:
		if s.owner == f.owner and s.id != from and distance(from, s.id) < bd:
			bd = distance(from, s.id)
			best = s.id
	if best < 0 or f.ships.is_empty():
		fleets.erase(f)
		return
	f.retreat = true
	f.from = from
	f.at = -1
	f.to = best
	f.prog = 0.0
	f.path = []


# --- Diplomatie und Krieg -----------------------------------------------------

const STATUS_LABEL := {"frieden": "Frieden", "krieg": "Krieg", "buendnis": "Bündnis", "pakt": "Nichtangriffspakt"}


func declare_war(a: String, b: String) -> bool:
	var r := rel(a, b)
	if r.is_empty() or r.status in ["krieg", "buendnis"] or not empires[b].alive:
		return false
	if r.status == "pakt":
		# Vertragsbruch kostet Ansehen bei allen.
		for o: String in empires:
			if o != a:
				rel(a, o).value = maxf(-100.0, float(rel(a, o).value) - 25.0)
	_start_war(a, b)
	_tell("%s erklärt %s den Krieg!" % [GalaxyDB.empire_name(a), GalaxyDB.empire_name(b)], "krieg", empires[b].capital)
	for o: String in empires:
		if o in [a, b] or not empires[o].alive:
			continue
		if allied(o, b) and not allied(o, a) and not at_war(o, a):
			_start_war(o, a)
			_tell("%s steht %s bei." % [GalaxyDB.empire_name(o), GalaxyDB.empire_name(b)], "krieg", empires[o].capital)
	return true


func _start_war(a: String, b: String) -> void:
	var r := rel(a, b)
	r.status = "krieg"
	r.since = day
	r.score = 0.0
	r.value = minf(float(r.value), -60.0)
	offers = offers.filter(func(o: Dictionary) -> bool: return not (player in [a, b] and o.from in [a, b]))


func _set_status(a: String, b: String, status: String) -> void:
	var r := rel(a, b)
	r.status = status
	r.since = day
	if status == "frieden":
		r.value = maxf(float(r.value), -35.0)
		# Wer kein Durchflugrecht mehr hat, verlässt das fremde Gebiet. Eroberungen bleiben.
		for f: Dictionary in fleets.duplicate():
			if f.owner in [a, b] and not f.retreat and not may_enter(f.owner, anchor(f)):
				_send_home(f)
	elif status == "buendnis":
		r.value = maxf(float(r.value), 50.0)
	for s: Dictionary in systems:
		if not s.occ.is_empty() and not at_war(s.occ.by, s.owner):
			s.occ = {}


## Wie gern das Reich zustimmt. Ab 0 sagt es ja.
func willingness(from: String, to: String, type: String) -> float:
	var r := rel(from, to)
	match type:
		"frieden":
			var length := day - float(r.since)
			var score := war_score(to, from)
			# Wer weit vorn liegt, hat seine Kriegsziele erreicht und lässt mit sich reden.
			var mood := 18.0 if score > 55.0 else -score * 0.8
			return length / 25.0 + mood - 14.0 + (6.0 if enemies_of(to).size() > 1 else 0.0)
		"pakt":
			return float(r.value) - 10.0
		"buendnis":
			var shared := enemies_of(to).filter(func(o: String) -> bool: return at_war(from, o)).size()
			return float(r.value) - 45.0 + 20.0 * shared
	return -1.0


## Leer: Vorschlag möglich.
func proposal_problem(from: String, to: String, type: String) -> String:
	var r := rel(from, to)
	if not empires[to].alive:
		return "Das Reich ist untergegangen"
	match type:
		"krieg":
			if r.status == "krieg": return "Ihr seid schon im Krieg"
			if r.status == "buendnis": return "Erst das Bündnis auflösen"
		"frieden":
			if r.status != "krieg": return "Ihr seid nicht im Krieg"
			if day - float(r.since) < 30.0: return "Frühestens 30 Tage nach Kriegsbeginn"
		"pakt":
			if r.status != "frieden": return "Nur im Frieden möglich"
		"buendnis":
			if r.status not in ["frieden", "pakt"]: return "Nur im Frieden möglich"
		"kuendigen":
			if r.status not in ["pakt", "buendnis"]: return "Es gibt keinen Vertrag"
		"geschenk":
			if r.status == "krieg": return "Nicht im Krieg"
			if float(empires[from].credits) < 100.0: return "Kostet 100 Credits"
	if type in ["frieden", "pakt", "buendnis"] and day - float(r.get("asked", -99.0)) < 15.0:
		return "Sie haben gerade erst abgelehnt"
	return ""


## Handlung des Spielers gegenüber einem Reich. Rückgabe: Erfolg.
func propose(to: String, type: String) -> bool:
	if proposal_problem(player, to, type) != "":
		return false
	var r := rel(player, to)
	match type:
		"krieg":
			return declare_war(player, to)
		"kuendigen":
			_set_status(player, to, "frieden")
			r.value -= 20.0
			_tell("Vertrag mit %s aufgelöst." % GalaxyDB.empire_name(to), "info", -1)
			return true
		"geschenk":
			me().credits -= 100.0
			r.value = minf(100.0, float(r.value) + 12.0)
			return true
	if willingness(player, to, type) >= 0.0:
		_set_status(player, to, type)
		_tell("%s stimmt zu: %s." % [GalaxyDB.empire_name(to), STATUS_LABEL[type]], "gut", -1)
		return true
	r.asked = day
	_tell("%s lehnt ab: %s." % [GalaxyDB.empire_name(to), STATUS_LABEL[type]], "warnung", -1)
	return false


func answer_offer(offer: Dictionary, yes: bool) -> void:
	offers.erase(offer)
	var r := rel(player, offer.from)
	if yes and (r.status == "krieg") == (offer.type == "frieden"):
		_set_status(player, offer.from, offer.type)
		_tell("%s mit %s geschlossen." % [STATUS_LABEL[offer.type], GalaxyDB.empire_name(offer.from)], "gut", -1)
	elif not yes and offer.type != "frieden":
		r.value -= 5.0


## Vorschlag eines KI-Reichs. Andere KI-Reiche antworten sofort, der Spieler bekommt eine Anfrage.
func ai_propose(from: String, to: String, type: String) -> void:
	if to == player and not ai_plays_player:
		if offers.any(func(o: Dictionary) -> bool: return o.from == from) or day - float(rel(from, to).get("offered", -999.0)) < 90.0:
			return
		rel(from, to).offered = day
		var o := {"type": type, "from": from, "day": day}
		offers.append(o)
		offer_received.emit(o)
	elif willingness(from, to, type) >= 0.0:
		_set_status(from, to, type)
		_tell("%s und %s: %s." % [GalaxyDB.empire_name(from), GalaxyDB.empire_name(to), STATUS_LABEL[type]], "info", -1)


func _add_score(winner: String, loser: String, points: float) -> void:
	var r := rel(winner, loser)
	if not r.is_empty() and r.status == "krieg":
		r.score = clampf(float(r.score) + points * (1.0 if winner < loser else -1.0), -100.0, 100.0)


func _tell(text: String, kind: String, sys: int) -> void:
	log_lines.append({"text": text, "kind": kind, "sys": sys, "day": day})
	if log_lines.size() > 80:
		log_lines.pop_front()
	note.emit(text, kind, sys)


# --- Ablauf -------------------------------------------------------------------

## Lässt Zeit vergehen. Bricht ab, sobald eine Schlacht des Spielers wartet.
func advance(days: float) -> void:
	_rest += days
	while _rest >= STEP and battle.is_empty():
		_rest -= STEP
		var before := int(day)
		day += STEP
		for f: Dictionary in fleets.duplicate():
			_move(f, STEP)
		if int(day) != before:
			_daily()
		_check_battles()
	if not battle.is_empty():
		_rest = 0.0


func _move(f: Dictionary, dt: float) -> void:
	if f.at >= 0:
		if f.path.is_empty():
			return
		if not may_enter(f.owner, f.path[0]):
			f.path = []
			return
		f.from = f.at
		f.to = f.path.pop_front()
		f.at = -1
		f.prog = 0.0
	var speed := fleet_speed(f) * (1.6 if f.retreat else 1.0)
	f.prog += speed * dt / travel(f.from, f.to)
	if f.prog < 1.0:
		return
	f.at = f.to
	f.prog = 0.0
	f.arrived = day
	if not may_enter(f.owner, f.at):
		_send_home(f)
		return
	if f.retreat:
		f.retreat = false
	if f.owner == player and f.path.is_empty():
		_tell("%s hat %s erreicht." % [f.name, systems[f.at].name], "info", f.at)


func _daily() -> void:
	for id: String in empires:
		var e: Dictionary = empires[id]
		if not e.alive:
			continue
		var inc := income(id)
		for r: String in ["credits", "metall"]:
			e[r] = maxf(0.0, float(e[r]) + float(inc[r]))
		if id == player and e.credits <= 0.0 and int(day) % 30 == 0:
			_tell("Die Kasse ist leer. Unbezahlte Schiffe verfallen.", "warnung", -1)
		_research_day(e, inc.forschung)
		if e.credits <= 0.0:
			for f: Dictionary in fleets_of(id):
				for s: Dictionary in f.ships:
					s.hull = maxf(0.2, float(s.hull) - 0.004)
	for s: Dictionary in systems:
		_build_day(s)
		_develop_day(s)
		_recruit_day(s)
		_occupy_day(s)
	for f: Dictionary in fleets:
		_repair_day(f)
	for id: String in empires:
		if empires[id].alive and (id != player or ai_plays_player):
			GalaxyAI.think(self, id)
	GalaxyAI.drift(self)
	_check_empires()


func _research_day(e: Dictionary, points: float) -> void:
	_next_research(e)
	if e.research.is_empty():
		return
	var line: String = e.research.line
	e.research.points += points
	if e.research.points >= GalaxyDB.tech_cost(line, e.tech[line]):
		e.tech[line] += 1
		e.research = {}
		if e.id == player:
			_tell("Erforscht: %s." % GalaxyDB.TECHS[line].names[int(e.tech[line]) - 1], "gut", -1)
		_next_research(e)
		if e.id == player and e.research.is_empty():
			_tell("Die Labore haben keinen Auftrag mehr.", "warnung", -1)


func _build_day(s: Dictionary) -> void:
	if s.owner == "" or not s.occ.is_empty():
		return
	if not s.build.is_empty():
		s.build.left -= 1.0
		if s.build.left <= 0.0:
			s.buildings[s.build.what] = s.build.level
			if s.owner == player:
				_tell("%s Stufe %d auf %s fertig." % [GalaxyDB.BUILDINGS[s.build.what].label, s.build.level, s.name], "gut", s.id)
			s.build = {}
	if not s.yard.is_empty() and int(s.buildings.get("werft", 0)) > 0:
		s.yard[0].left -= 1.0
		if s.yard[0].left <= 0.0:
			var ship := new_ship(s.owner, s.yard.pop_front()["class"])
			_garrison(s, ship)
			if s.owner == player:
				_tell("%s %s läuft auf %s vom Stapel." % [ShipDB.CLASSES[ship["class"]].label, ship.name, s.name], "gut", s.id)


## Der Freihafen stellt dem Besitzer regelmäßig ein Schiff.
func _recruit_day(s: Dictionary) -> void:
	if s.special == "" or s.owner == "" or not s.occ.is_empty():
		return
	var every := int(GalaxyDB.SPECIALS[s.special].get("recruit", 0))
	if every == 0 or int(day) % every != 0:
		return
	var classes: Array[String] = ["fregatte", "fregatte", "torpedoschiff", "kreuzer"]
	var ship := new_ship(s.owner, classes[rng.randi() % classes.size()])
	_garrison(s, ship)
	if s.owner == player:
		_tell("Söldner schließen sich an: %s %s auf %s." % [ShipDB.CLASSES[ship["class"]].label, ship.name, s.name], "gut", s.id)


func _garrison(s: Dictionary, ship: Dictionary) -> void:
	for f: Dictionary in fleets_at(s.id):
		if f.owner == s.owner and f.path.is_empty() and f.ships.size() < (GalaxyDB.MAX_SHIPS if s.owner == player else GalaxyAI.stack_size(self, s.owner)):
			f.ships.append(ship)
			return
	new_fleet(s.owner, s.id, [ship])


func _repair_day(f: Dictionary) -> void:
	if f.at < 0 or not (systems[f.at].owner == f.owner or allied(f.owner, systems[f.at].owner)):
		return
	var rate := (0.006 + 0.012 * int(systems[f.at].buildings.get("werft", 0))) * (1.0 + perk(f.owner, "reparatur"))
	for s: Dictionary in f.ships:
		s.hull = minf(1.0, float(s.hull) + rate)


func occupation_days(s: Dictionary) -> float:
	if s.owner == "":
		return 20.0
	var days := 50.0 + 5.0 * int(s.level) + 25.0 * int(s.buildings.get("festung", 0)) + (45.0 if s.capital else 0.0)
	return days * float(GalaxyDB.SPECIALS[s.special].get("siege", 1.0) if s.special != "" else 1.0)


## Wer allein mit Schiffen in einem herrenlosen oder feindlichen System steht, nimmt es ein.
func _occupy_day(s: Dictionary) -> void:
	var force := {}
	var defended := false
	for f: Dictionary in fleets_at(s.id):
		if f.owner == GalaxyDB.PIRATES:
			defended = true
		elif f.owner == s.owner or allied(f.owner, s.owner):
			defended = true
		elif s.owner == "" or at_war(f.owner, s.owner):
			force[f.owner] = int(force.get(f.owner, 0)) + f.ships.size()
	if defended or force.is_empty():
		s.occ = {}
		return
	var by: String = s.occ.get("by", "")
	if not force.has(by):
		by = force.keys()[0]
		s.occ = {"by": by, "progress": 0.0}
		if s.owner == player:
			_tell("%s wird von %s belagert!" % [s.name, GalaxyDB.empire_name(by)], "krieg", s.id)
	s.occ.progress += clampf(0.4 + 0.2 * int(force[by]), 0.0, 1.6) / occupation_days(s)
	var fort := int(s.buildings.get("festung", 0)) if s.owner != "" else 0
	if fort > 0:
		for f: Dictionary in fleets_at(s.id):
			if at_war(f.owner, s.owner):
				for ship: Dictionary in f.ships:
					ship.hull = maxf(0.1, float(ship.hull) - 0.005 * fort)
	if s.occ.progress >= 1.0:
		_conquer(s, by)


func _conquer(s: Dictionary, by: String) -> void:
	var old: String = s.owner
	var was_capital: bool = s.capital
	s.owner = by
	s.occ = {}
	s.build = {}
	s.yard = []
	s.capital = false
	s.dev = 0.0
	if s.planet == "truemmer" and not s.salvaged:
		s.salvaged = true
		for r: String in GalaxyDB.SALVAGE:
			empires[by][r] += GalaxyDB.SALVAGE[r]
	if old != "":
		_add_score(by, old, 25.0 if was_capital else 12.0)
		for b: String in s.buildings.keys():
			s.buildings[b] -= 1            # Kampfschäden
			if s.buildings[b] <= 0:
				s.buildings.erase(b)
		if was_capital:
			var rest := systems_of(old)
			if not rest.is_empty():
				rest[0].capital = true
				empires[old].capital = rest[0].id
	if by == player:
		_tell("%s gehört jetzt zu deinem Reich." % s.name if old == "" else "%s ist erobert!" % s.name, "gut", s.id)
	elif old == player:
		_tell("%s ist an %s gefallen!" % [s.name, GalaxyDB.empire_name(by)], "krieg", s.id)
	elif old != "":
		_tell("%s erobert %s von %s." % [GalaxyDB.empire_name(by), s.name, GalaxyDB.empire_name(old)], "info", s.id)
	borders_changed.emit()


func _check_empires() -> void:
	for id: String in empires:
		var e: Dictionary = empires[id]
		if e.alive and systems_of(id).is_empty():
			e.alive = false
			for f: Dictionary in fleets_of(id):
				fleets.erase(f)
			offers = offers.filter(func(o: Dictionary) -> bool: return o.from != id)
			_tell("%s ist untergegangen." % GalaxyDB.empire_name(id), "krieg", -1)
	if over:
		return
	if not me().alive:
		over = true
		ended.emit(false)
	elif systems_of(player).size() >= ceili(systems.size() * GalaxyDB.VICTORY_SHARE) \
			or empires.values().filter(func(e: Dictionary) -> bool: return e.alive).size() == 1:
		over = true
		ended.emit(true)


# --- Schlachten ---------------------------------------------------------------

func _check_battles() -> void:
	for s: Dictionary in systems:
		while battle.is_empty():
			var pair := _hostile_pair(fleets_at(s.id))
			if pair.is_empty():
				break
			# Wer zuletzt ankam, greift an.
			if pair[0].arrived < pair[1].arrived:
				pair.reverse()
			var b := {"sys": s.id, "attacker": pair[0].id, "defender": pair[1].id}
			if player in [pair[0].owner, pair[1].owner] and not ai_plays_player:
				battle = b
				battle_ready.emit(b)
				return
			auto_resolve(b)


func _hostile_pair(list: Array) -> Array:
	var best := []
	var bp := -1.0
	for a: Dictionary in list:
		for b: Dictionary in list:
			if a.id < b.id and at_war(a.owner, b.owner):
				var p := power(a) + power(b)
				if p > bp:
					bp = p
					best = [a, b]
	return best


func battle_fleets() -> Array:
	var a := fleet(battle.attacker)
	var b := fleet(battle.defender)
	return [a, b] if a.owner == player else [b, a]


## Siegchance der ersten Flotte nach Stärke.
func win_chance(a: Dictionary, b: Dictionary) -> float:
	var pa := pow(power(a), 2.0) * _site_factor(a, b)
	var pb := pow(power(b), 2.0) * _site_factor(b, a)
	return clampf(0.5 + (pa - pb) / maxf(1.0, pa + pb) * 1.1, 0.02, 0.98)


## Wer länger da ist, verteidigt und nutzt die Deckung eines Asteroidenfelds.
func _site_factor(f: Dictionary, other: Dictionary) -> float:
	if f.at < 0 or systems[f.at].planet != "asteroiden":
		return 1.0
	return 1.15 if f.arrived < other.arrived else 1.0


func auto_resolve(b: Dictionary) -> Dictionary:
	var x := fleet(b.attacker)
	var y := fleet(b.defender)
	var pa := power(x)
	var pb := power(y)
	var a_wins := rng.randf() < win_chance(x, y)
	var win := x if a_wins else y
	var lose := y if a_wins else x
	var ratio := clampf((pb if a_wins else pa) / maxf(0.01, pa if a_wins else pb), 0.0, 1.2)
	var hulls := {}
	for s: Dictionary in win.ships:
		var loss := pow(ratio, 1.5) * rng.randf_range(0.15, 0.95)
		hulls[s.id] = float(s.hull) - loss
		# Angeschlagene Schiffe ziehen sich meist rechtzeitig aus der Linie zurück.
		if hulls[s.id] <= 0.0 and rng.randf() < 0.5:
			hulls[s.id] = 0.1
	if win.ships.all(func(s: Dictionary) -> bool: return hulls[s.id] <= 0.0):
		hulls[win.ships[0].id] = 0.1
	for s: Dictionary in lose.ships:
		hulls[s.id] = float(s.hull) * rng.randf_range(0.2, 0.6) if rng.randf() < 0.55 else 0.0
	return finish_battle(b, win.id, hulls)


## Trägt das Ergebnis ein. hulls: Schiffs-ID -> Rumpf von 0 bis 1, 0 heißt zerstört.
func finish_battle(b: Dictionary, winner_id: int, hulls: Dictionary) -> Dictionary:
	var x := fleet(b.attacker)
	var y := fleet(b.defender)
	var win := x if winner_id == x.id else y
	var lose := y if winner_id == x.id else x
	var res := {"sys": b.sys, "winner": win.owner, "loser": lose.owner, "lost": {win.owner: [], lose.owner: []}}
	var had_flag := false
	for f: Dictionary in [win, lose]:
		var other: Dictionary = lose if f == win else win
		for s: Dictionary in f.ships.duplicate():
			s.hull = clampf(float(hulls.get(s.id, s.hull)), 0.0, 1.0)
			if s.hull <= 0.0:
				f.ships.erase(s)
				res.lost[f.owner].append(s)
				had_flag = had_flag or s.flag
				_add_score(other.owner, f.owner, GalaxyDB.SHIPS[s["class"]].score)
	if win.ships.is_empty():
		fleets.erase(win)
	_send_home(lose)
	battle = {}
	var text := "Schlacht um %s: %s besiegt %s. Verluste %d zu %d." % [systems[b.sys].name, GalaxyDB.empire_name(win.owner), GalaxyDB.empire_name(lose.owner),
		res.lost[win.owner].size(), res.lost[lose.owner].size()]
	if player in [win.owner, lose.owner]:
		_tell(text, "gut" if win.owner == player else "krieg", b.sys)
		if had_flag:
			_new_flagship()
	elif GalaxyDB.PIRATES not in [win.owner, lose.owner]:
		_tell(text, "info", b.sys)
	return res


## Nach Verlust des Flaggschiffs steigt der Spieler auf das stärkste Schiff um.
func _new_flagship() -> void:
	var best := {}
	for f: Dictionary in fleets_of(player):
		for s: Dictionary in f.ships:
			if best.is_empty() or ship_power(player, s) > ship_power(player, best):
				best = s
	if not best.is_empty():
		set_flagship(best.id)
		_tell("Dein neues Flaggschiff ist die %s." % best.name, "warnung", -1)


## Der Spieler weicht vor der Schlacht aus. Verfolger beschädigen dabei seine Schiffe.
func evade() -> void:
	var own: Dictionary = battle_fleets()[0]
	var foe: Dictionary = battle_fleets()[1]
	var hulls := {}
	for s: Dictionary in own.ships:
		hulls[s.id] = maxf(0.08, float(s.hull) - rng.randf_range(0.05, 0.25))
	finish_battle(battle, foe.id, hulls)
