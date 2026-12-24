class_name Galaxy
extends RefCounted
## Zustand und Regeln der Galaxiekarte: Wirtschaft, Flotten, Forschung, Diplomatie und Kriege.
## Der Spieler zieht zuerst, dann nacheinander die anderen Reiche, danach beginnt die nächste Runde.
## Läuft auch ohne Bild. Systeme, Reiche, Flotten und Schiffe sind einfache Dictionaries,
## damit ein Spielstand der ganze Zustand in einer Datei ist.

signal note(text: String, kind: String, system: int)     # kind: info, gut, warnung, krieg
signal battle_ready(battle: Dictionary)                  # Schlacht mit Beteiligung des Spielers
signal battle_reported(report: Dictionary)              # Aufbau siehe _begin_report()
signal offer_received(offer: Dictionary)
signal ended(victory: bool)
signal borders_changed
signal moved(fleet_id: int, from: int, to: int)
signal turn_started

const SAVE_VERSION := 3
const SAVED: Array[String] = ["seed_value", "turn", "clock", "player", "difficulty", "systems", "empires", "fleets", "relations", "offers",
	"next_id", "over", "log_lines", "battle", "ending", "acting", "movers"]
## Später dazugekommen. Ältere Spielstände haben sie nicht und bekommen die Vorgaben.
const SAVED_LATER: Array[String] = ["powers", "effects", "event", "event_next", "events_seen"]

const DETOUR := 240.0                 # so viel Umweg ist es wert, Gegnern auszuweichen

var rng := RandomNumberGenerator.new()
var seed_value := 0
var turn := 1
var clock := 0                       # zählt Ankünfte: Wer später kommt, greift an
var player := ""
var difficulty := 1
var systems: Array = []
var empires := {}
var fleets: Array = []
var relations := {}
var offers: Array = []               # Angebote an den Spieler: {type, from}
var log_lines: Array = []
var next_id := 1
var over := false
var battle := {}                     # wartende Schlacht des Spielers, hält alle Züge an
var ending := false                  # Runde ist beendet, die Reiche ziehen gerade
var acting: Array = []               # Reiche, die in dieser Runde noch ziehen
var movers: Array = []               # Flotten, die gerade ihren Weg abfliegen
var powers := {}                     # kleinere Mächte, siehe Diplomacy
var effects: Array = []              # befristete Folgen von Ereignissen: {owner, sys, what, value, until, label}
var event := {}                      # Ereignis, auf das der Spieler antworten muss, siehe GalaxyEvents
var event_next := 5                  # frühestens in dieser Runde kommt das nächste
var events_seen: Array = []          # zuletzt gezeigte Ereignisse
var last_report := {}                # Ergebnis der letzten Schlacht des Spielers, siehe _report()
var ai_plays_player := false         # nur für automatische Tests


# --- Speichern ----------------------------------------------------------------

func to_dict() -> Dictionary:
	var d := {"version": SAVE_VERSION, "rng": rng.state}
	for k in SAVED + SAVED_LATER:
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
	for k in SAVED_LATER:
		if d.has(k):
			g.set(k, d[k])
	if not d.has("powers"):
		g.event_next = g.turn + 3
		Diplomacy.found(g)
	g._upgrade_captains()
	return g


## Bis 0.8.3 hatte jedes Schiff einen Kapitän. Die beiden auf den stärksten Schiffen werden Kommandanten.
func _upgrade_captains() -> void:
	for id: String in empires:
		if not empires[id].has("commanders"):
			empires[id].commanders = []
	var old := []
	for f: Dictionary in fleets:
		for s: Dictionary in f.ships:
			if f.owner == player and not s.get("captain", {}).is_empty():
				old.append(s)
	old.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return ship_power(player, a) > ship_power(player, b))
	for s: Dictionary in old:
		if me().commanders.size() < CommanderDB.ACTIVE:
			var c := CommanderDB.create(s.captain.persona, s.captain.name)
			c.trust = s.captain.trust
			c.ship = s.id
			me().commanders.append(c)
	for f: Dictionary in fleets:
		for s: Dictionary in f.ships:
			s.erase("captain")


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
	return rel(a, b).get("status", "") == "krieg"


func allied(a: String, b: String) -> bool:
	return a != b and rel(a, b).get("status", "") == "buendnis"


func enemies_of(id: String) -> Array:
	return empires.keys().filter(func(o: String) -> bool: return empires[o].alive and at_war(id, o))


## Kriegsstand aus Sicht von a. Positiv: a liegt vorn.
func war_score(a: String, b: String) -> float:
	return float(rel(a, b).score) * (1.0 if a < b else -1.0)


func may_enter(owner: String, sys: int) -> bool:
	var o: String = systems[sys].owner
	return o == "" or o == owner or powers.has(o) or at_war(owner, o) or allied(owner, o)


func tech(id: String, line: String) -> float:
	return float(empires[id].tech[line]) * float(GalaxyDB.TECHS[line].step) if empires.has(id) else 0.0


func bonus(id: String, what: String) -> float:
	return float(GalaxyDB.EMPIRES[id].bonus.get(what, 0.0)) if GalaxyDB.EMPIRES.has(id) else 0.0


## Summe eines Bonus aus einzigartigen Orten, verbündeten Mächten und Ereignissen.
func perk(id: String, what: String) -> float:
	var v := Diplomacy.perk(self, id, what) + GalaxyEvents.perk(self, id, what)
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


## Kampfwert für Anzeige, KI und automatische Auswertung. ShipDB "power" bleibt absichtlich außen vor: Der Aufschlag der Konföderation
## gleicht in der Schlacht vor allem aus, dass ihre Schiffe früher ausfallen. Was darüber hinaus bleibt, steckt in SWARM. Gemessen an
## den Aufstellungen aus ShipDB.lineup(), die in Probeschlachten 6 gegen 12, 12 gegen 24 und 25 gegen 50 ausgeglichen sind.
const SWARM := 1.13


func ship_power(owner: String, s: Dictionary, m := {}) -> float:
	var c := OutfitDB.spec(s["class"], s.get("outfit", {}))
	if m.is_empty():
		m = ship_mods(owner, s["class"])
	var guns := (float(c.laser) * 8.5 + float(c.kanone) * 12.4) * OutfitDB.gun_factor(c.fit) + float(c.torpedo) * 8.0 + float(GalaxyDB.SHIPS.get(s["class"], {}).get("support", 0.0))
	var body := float(c.hull) * float(m.hull) * float(s.hull) + 4.0 * float(c.shield) * float(m.shield) * 0.6
	# Tempo, Wendigkeit und Flugabwehr zählen nur etwas gegenüber der Serie.
	var base: Dictionary = ShipDB.CLASSES[s["class"]]
	var agile := 0.2 * (float(c.speed) / maxf(1.0, base.speed) - 1.0) + 0.08 * (float(c.turn) / maxf(1.0, base.turn) - 1.0) + 0.05 * (float(c.pd) / float(base.pd) - 1.0)
	if base.role == DefenseDB.ROLE:
		agile = 0.0
	return sqrt(guns * float(m.dmg) * body) / 10.0 * (1.0 + agile) * float(c.fit.worth) * (1.0 if c.faction == "republik" else SWARM)


func power(f: Dictionary) -> float:
	var p := 0.0
	var mods := {}                     # je Klasse nur einmal ausrechnen, Flotten haben bis zu 50 Schiffe
	for s: Dictionary in f.ships:
		if not mods.has(s["class"]):
			mods[s["class"]] = ship_mods(f.owner, s["class"])
		var lead := commander(s.get("cmd", "")) if f.owner == player else {}
		var m: Dictionary = {} if lead.is_empty() else CommanderDB.mods(lead)
		p += ship_power(f.owner, s, mods[s["class"]]) * (1.0 if m.is_empty() else sqrt(float(m.dmg) * float(m.hull)))
	return p


## Verteidigungsanlagen eines Systems: [{id, key, class, name, hull}]. Die IDs sind negativ, damit sie nie auf ein Schiff passen.
func forts(sys: int) -> Array:
	var s: Dictionary = systems[sys]
	var out := []
	for d: Dictionary in DefenseDB.list(s.owner, int(s.buildings.get("festung", 0))):
		d.id = -1 - out.size()
		d.hull = float(s.get("forts", {}).get(d.key, 1.0))
		out.append(d)
	return out


func forts_ready(sys: int) -> Array:
	return forts(sys).filter(func(d: Dictionary) -> bool: return d.hull >= DefenseDB.READY)


## Anteil der Verteidigung, der noch steht, von 0 bis 1.
func forts_state(sys: int) -> float:
	var list := forts(sys)
	var sum := 0.0
	for d: Dictionary in list:
		sum += d.hull
	return sum / list.size() if not list.is_empty() else 0.0


## Anlagen, die dieser Flotte in einer Schlacht beistehen.
func forts_for(f: Dictionary) -> Array:
	var owner: String = systems[f.at].owner
	return forts_ready(f.at) if owner != "" and (owner == f.owner or allied(f.owner, owner)) else []


func forts_power(sys: int, list: Array) -> float:
	var owner: String = systems[sys].owner
	var p := 0.0
	for d: Dictionary in list:
		p += ship_power(owner, d, combat_mods(owner))
	return p * DefenseDB.POWER


## Kampfwert einer Flotte dort, wo sie steht, samt Anlagen.
func battle_power(f: Dictionary) -> float:
	return power(f) + forts_power(f.at, forts_for(f))


## Merkt sich den Zustand der Anlagen nach einer Schlacht. Gibt zurück, was aus ihnen geworden ist.
func _damage_forts(sys: int, hulls: Dictionary) -> Array:
	var s: Dictionary = systems[sys]
	var out := []
	for d: Dictionary in forts_ready(sys):
		if not hulls.has(d.id):
			continue
		var left := clampf(hulls[d.id], 0.0, 1.0)
		out.append({"name": d.name, "class": d["class"], "before": d.hull, "hull": left, "lost": left <= 0.0})
		if not s.has("forts"):
			s.forts = {}
		s.forts[d.key] = left
	return out


func _repair_forts(s: Dictionary) -> void:
	if not s.has("forts") or not s.occ.is_empty():
		return
	for key: String in s.forts.keys():
		s.forts[key] += DefenseDB.REPAIR
		if s.forts[key] >= 1.0:
			s.forts.erase(key)


func empire_power(id: String) -> float:
	var p := 0.0
	for f: Dictionary in fleets_of(id):
		p += power(f)
	return p


## So weit kommt die Flotte in einer Runde, das langsamste Schiff bestimmt es.
func fleet_range(f: Dictionary) -> float:
	var v := INF
	for s: Dictionary in f.ships:
		v = minf(v, float(GalaxyDB.SHIPS[s["class"]].range) * float(OutfitDB.spec(s["class"], s.get("outfit", {})).fit.jump))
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





## Kürzester erlaubter Weg ohne den Startpunkt. Leer: kein Weg. Bekannte Gegner auf der Strecke werden umflogen.
func find_path(owner: String, from: int, to: int) -> Array:
	if from == to or not may_enter(owner, to):
		return []
	var danger := {}
	var known := seen_systems(owner) if owner == player and not ai_plays_player else {}
	for f: Dictionary in fleets:
		if at_war(owner, f.owner) and (known.is_empty() or known.has(f.at)):
			danger[f.at] = true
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
			var d: float = dist[cur] + travel(cur, n) + (DETOUR if n != to and (danger.has(n) or at_war(owner, systems[n].owner)) else 0.0)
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


## Anteil der Reichweite, den der Sprung dorthin kostet.
func jump_cost(f: Dictionary, from: int, to: int) -> float:
	return travel(from, to) / fleet_range(f)


## Ein Sprung geht mit voller Reichweite immer, auch wenn er zu weit wäre.
func _enough(moves: float, cost: float) -> bool:
	return moves >= cost - 0.001 or moves >= 0.999


## In wie vielen Runden die Flotte am Ziel ist. 0: noch in dieser.
func eta(f: Dictionary) -> int:
	var moves: float = f.moves
	var last: int = f.at
	var turns := 0
	for n: int in f.path:
		var cost := jump_cost(f, last, n)
		if not _enough(moves, cost):
			turns += 1
			moves = 1.0
		moves = maxf(0.0, moves - cost) if not at_war(f.owner, systems[n].owner) else 0.0
		last = n
	return turns


## Systeme, die die Flotte in dieser Runde noch erreicht. seen: Gegner nur dort beachten.
func reach(f: Dictionary, seen: Dictionary) -> Dictionary:
	var best := {f.at: float(f.moves)}
	var open := [f.at]
	while not open.is_empty():
		var cur: int = open.pop_front()
		for n: int in systems[cur].lanes:
			var cost := jump_cost(f, cur, n)
			if not may_enter(f.owner, n) or not _enough(best[cur], cost):
				continue
			var left := maxf(0.0, best[cur] - cost)
			if at_war(f.owner, systems[n].owner) or (seen.has(n) and _guarded(f.owner, n)):
				left = 0.0
			if left > best.get(n, -1.0):
				best[n] = left
				open.append(n)
	best.erase(f.at)
	return best


func _guarded(owner: String, sys: int) -> bool:
	return fleets.any(func(o: Dictionary) -> bool: return o.at == sys and at_war(owner, o.owner))


func destination(f: Dictionary) -> int:
	return f.path.back() if not f.path.is_empty() else -1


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
		eyes[f.at] = true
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
	var mood := GalaxyEvents.output(self, s.id)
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
		out[r] = v * mood
	return out


func level_cap(s: Dictionary) -> int:
	return int(GalaxyDB.PLANETS[s.planet].max)


## Entwicklungspunkte je Runde. Jedes Gebäude hilft, Siedlungen am meisten.
func development(s: Dictionary) -> float:
	if s.owner == "" or not s.occ.is_empty() or int(s.level) >= level_cap(s):
		return 0.0
	var v := GalaxyDB.DEV_BASE + GalaxyDB.DEV_PER_SETTLEMENT * int(s.buildings.get("siedlung", 0))
	for b: String in s.buildings:
		v += GalaxyDB.DEV_PER_BUILDING * int(s.buildings[b])
	return v


func _develop(s: Dictionary) -> void:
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
	var trade := Diplomacy.trade_income(self, id)
	for r in GalaxyDB.RESOURCES:
		out[r] += trade[r]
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
	var turns := GalaxyDB.building_turns(b, level)
	s.build = {"what": b, "level": level, "left": turns, "total": turns}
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
	var extra := OutfitDB.change_cost(cls, {}, design(s.owner, cls))
	for r: String in extra:
		out[r] += extra[r]
	return out


## Bauaufwand, den die Werft je Runde schafft.
func yard_work(s: Dictionary) -> float:
	var k: float = GalaxyDB.SPECIALS[s.special].get("yard_speed", 1.0) if s.special != "" else 1.0
	return GalaxyDB.YARD_WORK * k * (1.0 + tech(s.owner, "flottenbau") + bonus(s.owner, "werft") + perk(s.owner, "werft")) * (0.75 + 0.25 * int(s.buildings.get("werft", 1)))


## In wie vielen Runden der Auftrag mit dieser Nummer fertig ist. extra: weiterer Aufwand am Ende der Liste.
func yard_turns(s: Dictionary, index: int, extra := 0.0) -> int:
	var work := extra
	for i in mini(index + 1, s.yard.size()):
		work += float(s.yard[i].left)
	return maxi(1, ceili(work / yard_work(s) - 0.001))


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
	var work: float = GalaxyDB.SHIPS[cls].work
	s.yard.append({"class": cls, "left": work, "total": work, "cost": cost, "outfit": design(s.owner, cls).duplicate()})
	return true


func cancel_ship(sys: int, index: int) -> void:
	var s: Dictionary = systems[sys]
	if index < s.yard.size():
		_pay(s.owner, s.yard[index].cost, -1.0)
		s.yard.remove_at(index)


# --- Ausrüstung -----------------------------------------------------------------
# Der Spieler legt je Klasse einen Bauplan fest, neue Schiffe entstehen danach. Vorhandene rüstet eine eigene Werft um.
# Die Schlüssel "outfit", "designs" und "livery" fehlen in älteren Spielständen, deshalb immer mit get() lesen.

func design(id: String, cls: String) -> Dictionary:
	return empires[id].get("designs", {}).get(cls, {}) if empires.has(id) else {}


## Leer: Bauteil ist erforscht und passt zur Klasse.
func item_problem(id: String, cls: String, slot: String, item: String) -> String:
	if not OutfitDB.fits(cls, slot, item):
		return "Passt nicht auf diese Klasse"
	var needs: Array = OutfitDB.item(slot, item).get("needs", [])
	if not needs.is_empty() and int(empires[id].tech[needs[0]]) < int(needs[1]):
		return "Braucht Forschung %s Stufe %d" % [GalaxyDB.TECHS[needs[0]].label, needs[1]]
	return ""


func set_design(cls: String, slot: String, item: String) -> bool:
	if item_problem(player, cls, slot, item) != "":
		return false
	var plan := design(player, cls).duplicate()
	plan[slot] = item
	var all: Dictionary = me().get_or_add("designs", {})
	all[cls] = OutfitDB.clean(plan)
	return true


func at_yard(f: Dictionary) -> bool:
	var s: Dictionary = systems[f.at]
	return s.owner == f.owner and int(s.buildings.get("werft", 0)) > 0 and s.occ.is_empty()


## Eigene Schiffe einer Klasse mit anderer Ausrüstung als im Bauplan, ohne das Flaggschiff. here: an einer Werft, away: unterwegs.
func outdated(cls: String) -> Dictionary:
	var out := {"here": [], "away": []}
	for f: Dictionary in fleets_of(player):
		for s: Dictionary in f.ships:
			if s["class"] == cls and not s.flag and OutfitDB.clean(s.get("outfit", {})) != design(player, cls):
				out["here" if at_yard(f) else "away"].append(s)
	return out


func refit_cost(ships: Array, outfit: Dictionary) -> Dictionary:
	var out := {"credits": 0, "metall": 0}
	for s: Dictionary in ships:
		var c := OutfitDB.change_cost(s["class"], s.get("outfit", {}), outfit)
		for r: String in c:
			out[r] += c[r]
	return out


func refit_problem(ships: Array, outfit: Dictionary) -> String:
	if ending or not battle.is_empty():
		return "Erst wieder in deinem Zug"
	if ships.is_empty():
		return "Kein Schiff an einer deiner Werften"
	for s: Dictionary in ships:
		for slot: String in outfit:
			if outfit[slot] != s.get("outfit", {}).get(slot, OutfitDB.SERIES):
				var why := item_problem(player, s["class"], slot, outfit[slot])
				if why != "":
					return why
		if not fleets_of(player).any(func(f: Dictionary) -> bool: return s in f.ships and at_yard(f)):
			return "Muss an einer deiner Werften liegen"
	return "" if can_pay(player, refit_cost(ships, outfit)) else "Zu wenig Rohstoffe"


## Rüstet sofort um. Die Flotten der Schiffe liegen dafür den Rest der Runde in der Werft.
func refit(ships: Array, outfit: Dictionary) -> bool:
	if refit_problem(ships, outfit) != "":
		return false
	_pay(player, refit_cost(ships, outfit))
	for s: Dictionary in ships:
		s["outfit"] = OutfitDB.clean(outfit)
	for f: Dictionary in fleets_of(player):
		if f.ships.any(func(s: Dictionary) -> bool: return s in ships):
			f.moves = 0.0
	return true


func new_ship(owner: String, cls: String) -> Dictionary:
	var s := {"id": next_id, "name": _ship_name(owner), "class": cls, "hull": 1.0, "kills": 0, "flag": false}
	next_id += 1
	return s


func _ship_name(owner: String) -> String:
	if owner == GalaxyDB.PIRATES:
		return GalaxyDB.PIRATE_NAMES[rng.randi() % GalaxyDB.PIRATE_NAMES.size()]
	if PowersDB.POWERS.has(owner):
		var own: Array = PowersDB.POWERS[owner].names
		return own[rng.randi() % own.size()]
	var used: Array = empires[owner].used_names
	var names: Array = GalaxyDB.EMPIRES[owner].names
	var n: int = used.size()
	used.append(n)
	var base: String = names[n % names.size()]
	return base if n < names.size() else "%s %s" % [base, ["II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][mini(n / names.size() - 1, 8)]]


# --- Kommandanten -------------------------------------------------------------
# Sie stehen in empires[..].commanders, Aufbau siehe CommanderDB. Ein Schiff merkt sich in "cmd", wem es zugeteilt ist:
# die ID eines Kommandanten, "" für das Mutterschiff. Fehlt der Eintrag, verteilt wings_of() es von selbst.

func commander(id: String) -> Dictionary:
	if id != "":
		for c: Dictionary in me().commanders:
			if c.id == id:
				return c
	return {}


## Kommandant, dessen Flaggschiff dieses Schiff ist.
func commander_on(ship_id: int) -> Dictionary:
	for c: Dictionary in me().commanders:
		if c.ship == ship_id:
			return c
	return {}


## Schiff mit dieser ID aus einer Flotte des Spielers.
func own_ship(id: int) -> Dictionary:
	for f: Dictionary in fleets_of(player):
		for s: Dictionary in f.ships:
			if s.id == id:
				return s
	return {}


## Kommandanten mit Flaggschiff, höchstens CommanderDB.ACTIVE.
func active_commanders() -> Array:
	return me().commanders.filter(func(c: Dictionary) -> bool: return c.ship >= 0)


func commanders_in(f: Dictionary) -> Array:
	return [] if f.owner != player else me().commanders.filter(
		func(c: Dictionary) -> bool: return f.ships.any(func(s: Dictionary) -> bool: return s.id == c.ship))


## Wer führt welches Schiff der Flotte? Schiffs-ID -> 0 Mutterschiff, 1 oder 2 für commanders_in(f).
func wings_of(f: Dictionary) -> Dictionary:
	var list := commanders_in(f)
	var entries := []
	for s: Dictionary in f.ships:
		var wing := -1
		if s.has("cmd"):
			wing = 0 if s.cmd == "" else -1
			for i in list.size():
				if list[i].id == s.cmd:
					wing = i + 1
		for i in list.size():
			if list[i].ship == s.id:
				wing = i + 1
		entries.append({"id": s.id, "class": s["class"], "wing": 0 if s.flag else wing})
	CommanderDB.distribute(entries, list.size(), f.ships.any(func(s: Dictionary) -> bool: return s.flag))
	var out := {}
	for e: Dictionary in entries:
		out[e.id] = e.wing
	return out


func assign_ship(ship_id: int, commander_id: String) -> void:
	var s := own_ship(ship_id)
	if not s.is_empty():
		s.cmd = commander_id


## Grund, warum dieses Schiff kein Flaggschiff eines Kommandanten werden kann, sonst "".
func promote_problem(ship_id: int) -> String:
	var s := own_ship(ship_id)
	if s.is_empty():
		return "Dieses Schiff gibt es nicht mehr"
	if s.flag:
		return "Das ist dein eigenes Flaggschiff"
	if not commander_on(ship_id).is_empty():
		return "Hier führt schon ein Kommandant"
	return ""


## Befördert den Offizier dieses Schiffs zum Kommandanten. Gibt ihn zurück, {} wenn es nicht geht.
func promote(ship_id: int) -> Dictionary:
	if promote_problem(ship_id) != "" or active_commanders().size() >= CommanderDB.ACTIVE:
		return {}
	var c := CommanderDB.recruit(player, me().used_captains, rng)
	c.ship = ship_id
	me().used_captains.append(c.name)
	me().commanders.append(c)
	own_ship(ship_id).erase("cmd")
	return c


## Gibt einem Kommandanten ein anderes Flaggschiff. ship_id -1 schickt ihn in die Reserve.
func move_commander(id: String, ship_id: int) -> bool:
	var c := commander(id)
	if c.is_empty():
		return false
	if ship_id >= 0:
		if promote_problem(ship_id) != "" or (c.ship < 0 and active_commanders().size() >= CommanderDB.ACTIVE):
			return false
		own_ship(ship_id).erase("cmd")
	c.ship = ship_id
	return true


## Wessen Flaggschiff es nicht mehr gibt, der ist mit ihm gefallen. Gibt die Gefallenen zurück.
func _bury_commanders() -> Array:
	var lost: Array = active_commanders().filter(func(c: Dictionary) -> bool: return own_ship(c.ship).is_empty())
	for c: Dictionary in lost:
		me().commanders.erase(c)
		for f: Dictionary in fleets_of(player):
			for s: Dictionary in f.ships:
				if s.get("cmd", "") == c.id:
					s.erase("cmd")
		_tell("%s ist mit dem eigenen Flaggschiff gefallen. Befördere ein anderes Schiff." % c.name, "krieg", -1)
	return lost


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
		"ships": ships, "at": sys, "moves": 1.0, "path": [], "retreat": false, "arrived": clock}
	next_id += 1
	fleets.append(f)
	return f


## Legt den Weg fest, geflogen wird mit advance(). false: kein erlaubter Weg. queue hängt das Ziel an den Weg an.
func move_fleet(f: Dictionary, to: int, queue := false) -> bool:
	if queue and destination(f) >= 0:
		var more := find_path(f.owner, destination(f), to)
		f.path.append_array(more)
		return not more.is_empty()
	var path := find_path(f.owner, f.at, to)
	if path.is_empty() and f.at != to:
		return false
	f.path = path
	return true


func can_jump(f: Dictionary) -> bool:
	return not f.path.is_empty() and may_enter(f.owner, f.path[0]) and _enough(f.moves, jump_cost(f, f.at, f.path[0]))


## Ein Sprung auf dem Weg. Feindliche Systeme und Flotten halten für diese Runde auf.
func jump(f: Dictionary) -> void:
	var from: int = f.at
	var to: int = f.path.pop_front()
	f.moves = maxf(0.0, float(f.moves) - jump_cost(f, from, to))
	f.at = to
	clock += 1
	f.arrived = clock
	if at_war(f.owner, systems[to].owner) or _guarded(f.owner, to):
		f.moves = 0.0
	moved.emit(f.id, from, to)
	check_battles()


## Fliegt den Weg so weit ab, wie es in dieser Runde geht. Der Rest folgt am Ende der nächsten Runden.
func advance(f: Dictionary) -> void:
	while battle.is_empty() and f in fleets and can_jump(f):
		jump(f)


func _path_length(from: int, path: Array) -> float:
	var d := 0.0
	var last := from
	for n: int in path:
		d += travel(last, n)
		last = n
	return d


func stop_fleet(f: Dictionary) -> void:
	f.path = []


## Schiffe von b wandern zu a, solange dort Platz ist.
func merge(a: Dictionary, b: Dictionary) -> bool:
	if a.id == b.id or a.owner != b.owner or a.at != b.at or a.ships.size() >= GalaxyDB.max_ships(a.owner):
		return false
	a.moves = minf(a.moves, b.moves)
	while not b.ships.is_empty() and a.ships.size() < GalaxyDB.max_ships(a.owner):
		a.ships.append(b.ships.pop_front())
	if b.ships.is_empty():
		fleets.erase(b)
	return true


## Teilt die genannten Schiffe als neue Flotte ab.
func split(f: Dictionary, ids: Array) -> Dictionary:
	if ids.is_empty() or ids.size() >= f.ships.size():
		return {}
	var out: Array = f.ships.filter(func(s: Dictionary) -> bool: return s.id in ids)
	f.ships = f.ships.filter(func(s: Dictionary) -> bool: return s.id not in ids)
	var n := new_fleet(f.owner, f.at, out)
	n.moves = f.moves
	n.arrived = f.arrived
	return n


## Ein Kommandant auf dem neuen Flaggschiff übernimmt das alte. Gibt es das nicht mehr, wartet er in der Reserve.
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
	var c := commander_on(ship_id)
	if not c.is_empty():
		c.ship = -1 if old.is_empty() else old.id
	if not old.is_empty():
		old.flag = false
		old.erase("cmd")
	ship.flag = true
	ship.erase("cmd")


func scrap(f: Dictionary, ship_id: int) -> void:
	for s: Dictionary in f.ships.duplicate():
		if s.id == ship_id and f.ships.size() > 1:
			_pay(f.owner, GalaxyDB.SHIPS[s["class"]].cost, -0.4 * float(s.hull))
			f.ships.erase(s)
			if f.owner == player and not commander_on(ship_id).is_empty():
				commander_on(ship_id).ship = -1        # er geht vorher von Bord


func nearest_system(f: Dictionary, wanted: Callable) -> int:
	var best := -1
	var bd := INF
	var from: int = f.at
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


## Geschlagene oder ausgewiesene Flotten ziehen sich ins nächste sichere eigene System zurück und sind danach erschöpft.
## Gibt es keines, ist die Flotte verloren.
func _send_home(f: Dictionary) -> void:
	var from: int = f.at
	var best := -1
	var bd := INF
	for s: Dictionary in systems:
		if s.owner == f.owner and s.id != from and distance(from, s.id) < bd and not _guarded(f.owner, s.id):
			bd = distance(from, s.id)
			best = s.id
	if best < 0 or f.ships.is_empty():
		fleets.erase(f)
		if f.owner == player and not f.ships.is_empty():
			_tell("%s findet keinen sicheren Hafen mehr und ist verloren." % f.name, "krieg", from)
		return
	f.retreat = true
	f.moves = 0.0
	f.path = []
	f.at = best
	clock += 1
	f.arrived = clock
	moved.emit(f.id, from, best)


## Schickt die Flotte heim, wenn sie hier kein Durchflugrecht mehr hat.
func _expel(f: Dictionary) -> void:
	if f.owner != GalaxyDB.PIRATES and not may_enter(f.owner, f.at):
		_send_home(f)


# --- Diplomatie und Krieg -----------------------------------------------------

const PEACE_AFTER := 4                # Runden
const STATUS_LABEL := {"frieden": "Frieden", "krieg": "Krieg", "buendnis": "Bündnis", "pakt": "Nichtangriffspakt",
	"waffenruhe": "Waffenstillstand", "handel": "Handelsabkommen"}


func declare_war(a: String, b: String) -> bool:
	var r := rel(a, b)
	if r.is_empty() or r.status in ["krieg", "buendnis"] or not Diplomacy.alive(self, b):
		return false
	# Vertragsbruch kostet Ansehen bei allen, ein Überfall auf eine kleinere Macht bei den übrigen.
	var shame := 25.0 if r.status in ["pakt", "waffenruhe"] or r.get("trade", false) else 0.0
	for o: String in empires.keys() + powers.keys():
		if o != a and (shame > 0.0 or (powers.has(b) and o != b)):
			Diplomacy.change(self, a, o, -maxf(shame, 12.0))
	_start_war(a, b)
	_tell("%s erklärt %s den Krieg!" % [GalaxyDB.empire_name(a), GalaxyDB.empire_name(b)], "krieg", Diplomacy.home(self, b))
	for o: String in empires:
		if o in [a, b] or not empires[o].alive:
			continue
		if allied(o, b) and not allied(o, a) and not at_war(o, a):
			_start_war(o, a)
			_tell("%s steht %s bei." % [GalaxyDB.empire_name(o), GalaxyDB.empire_name(b)], "krieg", empires[o].capital)
	Diplomacy.sync(self)
	return true


func _start_war(a: String, b: String) -> void:
	var r := rel(a, b)
	r.status = "krieg"
	r.since = turn
	r.score = 0.0
	r.trade = false
	r.value = minf(float(r.value), -60.0)
	offers = offers.filter(func(o: Dictionary) -> bool: return not (player in [a, b] and o.from in [a, b]))


func _set_status(a: String, b: String, status: String) -> void:
	var r := rel(a, b)
	if status == "waffenruhe":
		r.until = turn + PowersDB.TRUCE_TURNS
		r.war_turns = turn - int(r.since)
		r.truces = int(r.get("truces", 0)) + 1
	elif status == "frieden":
		r.truces = 0
		r.war_turns = 0
	r.status = status
	r.since = turn
	if status in ["frieden", "waffenruhe"]:
		r.value = maxf(float(r.value), -35.0)
		# Wer kein Durchflugrecht mehr hat, verlässt das fremde Gebiet. Eroberungen bleiben.
		for f: Dictionary in fleets.duplicate():
			if f.owner in [a, b]:
				_expel(f)
	elif status == "buendnis":
		r.value = maxf(float(r.value), 50.0)
	Diplomacy.sync(self)
	for s: Dictionary in systems:
		if not s.occ.is_empty() and s.owner != "" and not at_war(s.occ.by, s.owner):
			s.occ = {}


## Setzt eine Einigung um, auch ein Handelsabkommen.
func _agree(a: String, b: String, type: String) -> void:
	if type == "handel":
		Diplomacy.open_trade(self, a, b)
	else:
		_set_status(a, b, type)


## Passt der Vorschlag zum jetzigen Verhältnis?
func _fits(a: String, b: String, type: String) -> bool:
	var status: String = rel(a, b).status
	match type:
		"frieden": return status in ["krieg", "waffenruhe"]
		"waffenruhe": return status == "krieg"
		"pakt": return status == "frieden"
		"buendnis": return status in ["frieden", "pakt"]
		"handel": return status in ["frieden", "pakt", "buendnis"] and not Diplomacy.trades(self, a, b)
	return false


## Wie gern das Reich zustimmt. Ab 0 sagt es ja.
func willingness(from: String, to: String, type: String) -> float:
	var r := rel(from, to)
	match type:
		"frieden", "waffenruhe":
			var length := turn - int(r.since) + int(r.get("war_turns", 0)) * int(r.status == "waffenruhe")
			var score := war_score(to, from)
			# Wer weit vorn liegt, hat seine Kriegsziele erreicht und lässt mit sich reden.
			var mood := 18.0 if score > 55.0 else -score * 0.8
			# Eine Pause fällt leichter als ein Friede, aber nicht immer wieder.
			var price := 14.0
			if type == "waffenruhe":
				price = 4.0 + 6.0 * int(r.get("truces", 0))
				mood *= 0.5
			return length * 1.2 + mood - price + (6.0 if enemies_of(to).size() > 1 else 0.0)
		"handel":
			return float(r.value) + 20.0
		"pakt":
			return float(r.value) - 10.0
		"buendnis":
			var shared := enemies_of(to).filter(func(o: String) -> bool: return at_war(from, o)).size()
			return float(r.value) - 45.0 + 20.0 * shared
	return -1.0


## Leer: Vorschlag möglich.
func proposal_problem(from: String, to: String, type: String) -> String:
	if powers.has(to):
		return Diplomacy.problem(self, from, to, type)
	var r := rel(from, to)
	if not empires[to].alive:
		return "Das Reich ist untergegangen"
	match type:
		"krieg":
			if r.status == "krieg": return "Ihr seid schon im Krieg"
			if r.status == "buendnis": return "Erst das Bündnis auflösen"
		"frieden":
			if r.status not in ["krieg", "waffenruhe"]: return "Ihr seid nicht im Krieg"
			if r.status == "krieg" and turn - int(r.since) < PEACE_AFTER: return "Frühestens %d Runden nach Kriegsbeginn" % PEACE_AFTER
		"waffenruhe":
			if r.status != "krieg": return "Ihr seid nicht im Krieg"
		"handel":
			if r.status in ["krieg", "waffenruhe"]: return "Nur im Frieden möglich"
			if Diplomacy.trades(self, from, to): return "Ihr handelt schon miteinander"
		"handel_ende":
			if not Diplomacy.trades(self, from, to): return "Ihr handelt nicht miteinander"
		"pakt":
			if r.status != "frieden": return "Nur im Frieden möglich"
		"buendnis":
			if r.status not in ["frieden", "pakt"]: return "Nur im Frieden möglich"
		"kuendigen":
			if r.status not in ["pakt", "buendnis"]: return "Es gibt keinen Vertrag"
		"geschenk":
			if r.status == "krieg": return "Nicht im Krieg"
			if float(empires[from].credits) < 100.0: return "Kostet 100 Credits"
	if type in ["frieden", "waffenruhe", "handel", "pakt", "buendnis"] and turn - int(r.get("asked", -99)) < 2:
		return "Sie haben gerade erst abgelehnt"
	return ""


## Handlung des Spielers gegenüber einem Reich. Rückgabe: Erfolg.
func propose(to: String, type: String) -> bool:
	if powers.has(to):
		return Diplomacy.act(self, player, to, type)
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
		"handel_ende":
			r.trade = false
			r.value -= 10.0
			_tell("Handel mit %s beendet." % GalaxyDB.empire_name(to), "info", -1)
			return true
		"geschenk":
			me().credits -= 100.0
			r.value = minf(100.0, float(r.value) + 12.0)
			return true
	if willingness(player, to, type) >= 0.0:
		_agree(player, to, type)
		_tell("%s stimmt zu: %s." % [GalaxyDB.empire_name(to), STATUS_LABEL[type]], "gut", -1)
		return true
	r.asked = turn
	_tell("%s lehnt ab: %s." % [GalaxyDB.empire_name(to), STATUS_LABEL[type]], "warnung", -1)
	return false


func answer_offer(offer: Dictionary, yes: bool) -> void:
	offers.erase(offer)
	var r := rel(player, offer.from)
	if yes and _fits(player, offer.from, offer.type):
		_agree(player, offer.from, offer.type)
		_tell("%s mit %s geschlossen." % [STATUS_LABEL[offer.type], GalaxyDB.empire_name(offer.from)], "gut", -1)
	elif not yes and offer.type not in ["frieden", "waffenruhe"]:
		r.value -= 5.0


## Vorschlag eines KI-Reichs. Andere KI-Reiche antworten sofort, der Spieler bekommt eine Anfrage.
func ai_propose(from: String, to: String, type: String) -> void:
	if to == player and not ai_plays_player:
		if offers.any(func(o: Dictionary) -> bool: return o.from == from) or turn - int(rel(from, to).get("offered", -999)) < 4:
			return
		rel(from, to).offered = turn
		var o := {"type": type, "from": from}
		offers.append(o)
		offer_received.emit(o)
	elif _fits(from, to, type) and willingness(from, to, type) >= 0.0:
		_agree(from, to, type)
		_tell("%s und %s: %s." % [GalaxyDB.empire_name(from), GalaxyDB.empire_name(to), STATUS_LABEL[type]], "info", -1)


func _add_score(winner: String, loser: String, points: float) -> void:
	var r := rel(winner, loser)
	if not r.is_empty() and r.status == "krieg":
		r.score = clampf(float(r.score) + points * (1.0 if winner < loser else -1.0), -100.0, 100.0)


func _tell(text: String, kind: String, sys: int) -> void:
	log_lines.append({"text": text, "kind": kind, "sys": sys, "turn": turn})
	if log_lines.size() > 80:
		log_lines.pop_front()
	note.emit(text, kind, sys)


# --- Ablauf -------------------------------------------------------------------

## Beendet den Zug des Spielers. Danach step_turn() aufrufen, bis ending wieder false ist.
func end_turn() -> void:
	if ending or not battle.is_empty():
		return
	ending = true
	acting = [player] + empires.keys().filter(func(id: String) -> bool: return id != player)
	movers = []


## Ein kleiner Schritt: ein Sprung, ein Reich überlegt oder die neue Runde beginnt. Wartet, solange eine Schlacht ansteht.
func step_turn() -> void:
	if not ending or not battle.is_empty():
		return
	if not movers.is_empty():
		var f := fleet(movers[0])
		if not f.is_empty() and can_jump(f):
			jump(f)
		else:
			movers.pop_front()
	elif acting.is_empty():
		_new_turn()
	else:
		var id: String = acting.pop_front()
		if empires[id].alive:
			if id != player or ai_plays_player:
				GalaxyAI.think(self, id)
			movers = fleets_of(id).map(func(f: Dictionary) -> int: return f.id)


func _new_turn() -> void:
	ending = false
	turn += 1
	for s: Dictionary in systems:
		_occupy(s)
	for id: String in empires:
		var e: Dictionary = empires[id]
		if not e.alive:
			continue
		var inc := income(id)
		for r: String in ["credits", "metall"]:
			e[r] = maxf(0.0, float(e[r]) + float(inc[r]))
		if e.credits <= 0.0:
			if id == player:
				_tell("Die Kasse ist leer. Unbezahlte Schiffe verfallen.", "warnung", -1)
			for f: Dictionary in fleets_of(id):
				for s: Dictionary in f.ships:
					s.hull = maxf(0.2, float(s.hull) - 0.1)
		_study(e, inc.forschung)
	for s: Dictionary in systems:
		_work(s)
		_repair_forts(s)
		_develop(s)
		_recruit(s)
	for f: Dictionary in fleets:
		_repair(f)
		f.moves = 0.5 if f.retreat else 1.0        # nach einem Rückzug fehlt Zeit
		f.retreat = false
		if not f.path.is_empty() and not may_enter(f.owner, f.path[0]):
			f.path = []
	_bury_commanders()
	if not fleets_of(player).is_empty() and not fleets_of(player).any(func(f: Dictionary) -> bool: return f.ships.any(func(s: Dictionary) -> bool: return s.flag)):
		_new_flagship()
	GalaxyAI.drift(self)
	Diplomacy.step(self)
	_check_empires()
	GalaxyEvents.step(self)
	turn_started.emit()


func _study(e: Dictionary, points: float) -> void:
	_next_research(e)
	while points > 0.0 and not e.research.is_empty():
		var line: String = e.research.line
		var need: float = GalaxyDB.tech_cost(line, e.tech[line]) - float(e.research.points)
		if points < need:
			e.research.points += points
			return
		points -= need                 # der Rest geht in den nächsten Auftrag
		e.tech[line] += 1
		e.research = {}
		if e.id == player:
			_tell("Erforscht: %s." % GalaxyDB.TECHS[line].names[int(e.tech[line]) - 1], "gut", -1)
		_next_research(e)
		if e.id == player and e.research.is_empty():
			_tell("Die Labore haben keinen Auftrag mehr.", "warnung", -1)


func _work(s: Dictionary) -> void:
	if s.owner == "" or not s.occ.is_empty():
		return
	if not s.build.is_empty():
		s.build.left -= 1
		if s.build.left <= 0:
			s.buildings[s.build.what] = s.build.level
			if s.owner == player:
				_tell("%s Stufe %d auf %s fertig." % [GalaxyDB.BUILDINGS[s.build.what].label, s.build.level, s.name], "gut", s.id)
			s.build = {}
	if int(s.buildings.get("werft", 0)) == 0:
		return
	var work := yard_work(s)
	var done: Array[String] = []
	while work > 0.0 and not s.yard.is_empty():
		var used := minf(work, s.yard[0].left)
		s.yard[0].left -= used
		work -= used
		if s.yard[0].left > 0.01:
			break
		var order: Dictionary = s.yard.pop_front()
		var ship := new_ship(s.owner, order["class"])
		ship["outfit"] = order.get("outfit", {})
		_garrison(s, ship)
		done.append("%s %s" % [ShipDB.CLASSES[ship["class"]].label, ship.name])
	if s.owner == player and not done.is_empty():
		_tell("Neu auf %s: %s." % [s.name, ", ".join(done)], "gut", s.id)


## Der Freihafen stellt dem Besitzer regelmäßig ein Schiff.
func _recruit(s: Dictionary) -> void:
	if s.special == "" or s.owner == "" or not s.occ.is_empty():
		return
	var every := int(GalaxyDB.SPECIALS[s.special].get("recruit", 0))
	if every == 0 or turn % every != 0:
		return
	var roles: Array[String] = ["fregatte", "fregatte", "torpedo", "kreuzer"]
	var ship := new_ship(s.owner, ShipDB.class_of(s.owner, roles[rng.randi() % roles.size()]))
	_garrison(s, ship)
	if s.owner == player:
		_tell("Söldner schließen sich an: %s %s auf %s." % [ShipDB.CLASSES[ship["class"]].label, ship.name, s.name], "gut", s.id)


func _garrison(s: Dictionary, ship: Dictionary) -> void:
	for f: Dictionary in fleets_at(s.id):
		if f.owner == s.owner and f.path.is_empty() and f.ships.size() < (GalaxyDB.max_ships(s.owner) if s.owner == player else GalaxyAI.stack_size(self, s.owner)):
			f.ships.append(ship)
			return
	new_fleet(s.owner, s.id, [ship])


func _repair(f: Dictionary) -> void:
	if not (systems[f.at].owner == f.owner or allied(f.owner, systems[f.at].owner)):
		return
	var rate := (0.15 + 0.2 * int(systems[f.at].buildings.get("werft", 0))) * (1.0 + perk(f.owner, "reparatur"))
	for s: Dictionary in f.ships:
		s.hull = minf(1.0, float(s.hull) + rate)


## Runden bis zur Eroberung mit genug Schiffen.
func occupation_turns(s: Dictionary) -> float:
	if s.owner == "":
		return 1.0
	var turns := 1.0 + 0.12 * int(s.level) + 0.5 * int(s.buildings.get("festung", 0)) * forts_state(s.id) + (0.8 if s.capital else 0.0)
	return turns * float(GalaxyDB.SPECIALS[s.special].get("siege", 1.0) if s.special != "" else 1.0)


## Fortschritt je Runde. Wenige Schiffe brauchen länger, bei Reichen mit kleinen Flotten zählt jedes mehr.
func siege_rate(s: Dictionary, by: String) -> float:
	var n := 0.0
	for f: Dictionary in fleets_at(s.id):
		if f.owner == by:
			n += f.ships.size()
	return clampf(0.3 + 0.15 * n * 50.0 / GalaxyDB.max_ships(by), 0.0, 1.0) / occupation_turns(s)


## Wer am Ende einer Runde allein mit Schiffen in einem herrenlosen oder feindlichen System steht, nimmt es ein.
func _occupy(s: Dictionary) -> void:
	var force := {}
	var defended := false
	for f: Dictionary in fleets_at(s.id):
		if f.owner == GalaxyDB.PIRATES:
			defended = true
		elif f.owner == s.owner or allied(f.owner, s.owner):
			defended = true
		elif s.owner == "" or at_war(f.owner, s.owner):
			force[f.owner] = true
	if defended or force.is_empty():
		s.occ = {}
		return
	var by: String = s.occ.get("by", "")
	if not force.has(by):
		by = force.keys()[0]
		s.occ = {"by": by, "progress": 0.0}
		if s.owner == player:
			_tell("%s wird von %s belagert!" % [s.name, GalaxyDB.empire_name(by)], "krieg", s.id)
	s.occ.progress += siege_rate(s, by)
	var fort := int(s.buildings.get("festung", 0)) * forts_state(s.id) if s.owner != "" else 0.0
	if fort > 0.0:
		for f: Dictionary in fleets_at(s.id):
			if at_war(f.owner, s.owner):
				for ship: Dictionary in f.ships:
					ship.hull = maxf(0.1, float(ship.hull) - 0.05 * fort)
	if s.occ.progress >= 0.999:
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
	s.erase("forts")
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
	# Stand im Frieden noch jemand in dem herrenlosen System, muss er jetzt gehen.
	for f: Dictionary in fleets_at(s.id):
		_expel(f)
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
	elif Diplomacy.realm_size(self, player) >= ceili(systems.size() * GalaxyDB.VICTORY_SHARE) \
			or empires.values().filter(func(e: Dictionary) -> bool: return e.alive).size() == 1:
		over = true
		ended.emit(true)


# --- Schlachten ---------------------------------------------------------------

func check_battles() -> void:
	for s: Dictionary in systems:
		while battle.is_empty():
			var pair := _hostile_pair(fleets_at(s.id))
			if pair.is_empty():
				break
			# Wer zuletzt ankam, greift an.
			if pair[0].arrived < pair[1].arrived:
				pair.reverse()
			var b := {"sys": s.id, "attacker": pair[0].id, "defender": pair[1].id}
			if _led_by_player(pair):
				battle = b
				battle_ready.emit(b)
				return
			auto_resolve(b)


## Nur mit dem Mutterschiff führt der Spieler selbst. Seine anderen Verbände tragen ihre Schlachten allein aus.
func _led_by_player(pair: Array) -> bool:
	return not ai_plays_player and pair.any(func(f: Dictionary) -> bool:
		return f.owner == player and f.ships.any(func(s: Dictionary) -> bool: return s.flag))


func _hostile_pair(list: Array) -> Array:
	var best := []
	var bp := -1.0
	for a: Dictionary in list:
		for b: Dictionary in list:
			if a.id < b.id and at_war(a.owner, b.owner):
				var p := power(a) + power(b)
				if _led_by_player([a, b]):
					p += 1e9                    # Steht das Mutterschiff dabei, führt es die Schlacht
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
	var pa := pow(battle_power(a), 2.0) * _site_factor(a, b)
	var pb := pow(battle_power(b), 2.0) * _site_factor(b, a)
	return clampf(0.5 + (pa - pb) / maxf(1.0, pa + pb) * 1.1, 0.02, 0.98)


## Wer länger da ist, verteidigt und nutzt die Deckung eines Asteroidenfelds.
func _site_factor(f: Dictionary, other: Dictionary) -> float:
	if systems[f.at].planet != "asteroiden":
		return 1.0
	return 1.15 if f.arrived < other.arrived else 1.0


func auto_resolve(b: Dictionary) -> Dictionary:
	var x := fleet(b.attacker)
	var y := fleet(b.defender)
	var pa := battle_power(x)
	var pb := battle_power(y)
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
	for f: Dictionary in [win, lose]:
		for d: Dictionary in forts_for(f):
			if f == win:
				hulls[d.id] = maxf(0.0, float(d.hull) - pow(ratio, 1.5) * rng.randf_range(0.15, 0.95))
			else:
				hulls[d.id] = float(d.hull) * rng.randf_range(0.2, 0.6) if rng.randf() < 0.3 else 0.0
	return finish_battle(b, win.id, hulls, _guess_stats(x, y, hulls) if player in [x.owner, y.owner] else {})


## Verteilt Schaden und Abschüsse einer automatischen Schlacht nach Stärke auf die Schiffe. Aufbau wie im Ergebnis von Main.
func _guess_stats(x: Dictionary, y: Dictionary, hulls: Dictionary) -> Dictionary:
	var ships := {}
	var won := {}                       # Kommandant -> Erfahrung
	for pair: Array in [[x, y], [y, x]]:
		var wings := wings_of(pair[0])
		var list := commanders_in(pair[0])
		var weights := {}
		var sum := 0.0
		for s: Dictionary in pair[0].ships:
			weights[s.id] = ship_power(pair[0].owner, s) * rng.randf_range(0.6, 1.4) + 0.01
			sum += weights[s.id]
			ships[s.id] = {"kills": 0, "damage": 0.0, "wing": wings[s.id] if pair[0].owner == player else 0}
		var dealt := 0.0
		for t: Dictionary in pair[1].ships:
			dealt += (float(t.hull) - maxf(0.0, hulls[t.id])) * float(ShipDB.CLASSES[t["class"]].hull)
			if hulls[t.id] > 0.0:
				continue
			var roll := rng.randf() * sum
			var by: int = pair[0].ships[0].id
			for id: int in weights:
				roll -= weights[id]
				if roll <= 0.0:
					by = id
					break
			ships[by].kills += 1
			if pair[0].owner == player and wings[by] > 0:
				var c: String = list[wings[by] - 1].id
				won[c] = int(won.get(c, 0)) + CommanderDB.kill_xp(t["class"])
		for id: int in weights:
			ships[id].damage = dealt * weights[id] / sum
	return {"auto": true, "ships": ships, "xp": won}


## Trägt das Ergebnis ein. hulls: Schiffs-ID -> Rumpf von 0 bis 1, 0 heißt zerstört.
## stats: {auto, time, reason, ships: {id: {kills, damage, wing}}, xp: {Kommandant: Erfahrung durch Abschüsse},
## trust: {Kommandant: Vertrauen}, moved: {Kommandant: Schiffs-ID}, recruits: [neue Kommandanten]}, alles darf fehlen.
## Bei Schlachten des Spielers steht das Ergebnis danach in last_report.
func finish_battle(b: Dictionary, winner_id: int, hulls: Dictionary, stats := {}) -> Dictionary:
	var report := _begin_report(b, winner_id, hulls, stats)
	var damaged := _damage_forts(b.sys, hulls)
	if not report.is_empty():
		# Anlagen je Seite: [{name, class, before, hull, lost}]
		for side: Dictionary in report.sides:
			side.defenses = damaged if side.owner == systems[b.sys].owner or allied(side.owner, systems[b.sys].owner) else []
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
	win.moves = 0.0
	battle = {}
	if lose.owner == GalaxyDB.PIRATES:
		Diplomacy.pirates_beaten(self, win.owner, b.sys)
	_send_home(lose)
	var text := "Schlacht um %s: %s besiegt %s. Verluste %d zu %d." % [systems[b.sys].name, GalaxyDB.empire_name(win.owner), GalaxyDB.empire_name(lose.owner),
		res.lost[win.owner].size(), res.lost[lose.owner].size()]
	if player in [win.owner, lose.owner]:
		_tell(text, "gut" if win.owner == player else "krieg", b.sys)
		if had_flag:
			_new_flagship()
		report.notes = _aftermath(win, lose, had_flag)
		_end_report(report, stats)
	elif GalaxyDB.PIRATES not in [win.owner, lose.owner]:
		_tell(text, "info", b.sys)
	return res


## Was nach der Schlacht noch wichtig ist, als fertige Sätze.
func _aftermath(win: Dictionary, lose: Dictionary, had_flag: bool) -> Array[String]:
	var out: Array[String] = []
	var who := "Deine Flotte" if lose.owner == player else "Die gegnerische Flotte"
	out.append("%s zieht sich nach %s zurück." % [who, systems[lose.at].name] if not fleet(lose.id).is_empty() else "%s ist vollständig vernichtet." % who)
	if win.owner == player and systems[win.at].owner != player:
		out.append("%s ist frei. Bleibt deine Flotte dort, nimmt sie das System ein." % systems[win.at].name)
	if had_flag:
		for f: Dictionary in fleets_of(player):
			for s: Dictionary in f.ships:
				if s.flag:
					out.append("Dein Mutterschiff ist verloren. Du führst jetzt von der %s." % s.name)
	return out


## Hält vor dem Eintragen fest, wer in welchem Zustand dabei war.
## {sys, title, won, auto, time, reason, sides: [eigene, feindliche], commanders, notes}
## Seite: {owner, fleet, damage, lost, ships: [{id, name, class, flag, wing, before, hull, kills, damage, lost}]}
## Kommandant: {id, name, persona, wing, ship_name, xp, level_before, level, dead, new}
func _begin_report(b: Dictionary, winner_id: int, hulls: Dictionary, stats: Dictionary) -> Dictionary:
	var pair := [fleet(b.attacker), fleet(b.defender)]
	if player not in [pair[0].owner, pair[1].owner]:
		return {}
	if pair[1].owner == player:
		pair.reverse()
	var out := {"sys": b.sys, "title": "Schlacht um %s" % systems[b.sys].name, "won": pair[0].id == winner_id, "auto": stats.get("auto", false),
		"time": stats.get("time", 0.0), "reason": stats.get("reason", ""), "sides": [], "commanders": []}
	for id: String in stats.get("moved", {}):
		if not commander(id).is_empty():
			commander(id).ship = stats.moved[id]
	for c: Dictionary in stats.get("recruits", []):
		me().commanders.append(c)
		me().used_captains.append(c.name)
	var wings := wings_of(pair[0])
	for f: Dictionary in pair:
		var side := {"owner": f.owner, "fleet": f.name, "damage": 0.0, "lost": 0, "ships": []}
		for s: Dictionary in f.ships:
			var x: Dictionary = stats.get("ships", {}).get(s.id, {})
			var left := clampf(float(hulls.get(s.id, s.hull)), 0.0, 1.0)
			s.kills += int(x.get("kills", 0))
			side.damage += float(x.get("damage", 0.0))
			side.lost += int(left <= 0.0)
			side.ships.append({"id": s.id, "name": s.name, "class": s["class"], "flag": s.flag, "wing": x.get("wing", wings.get(s.id, 0)), "before": s.hull,
				"hull": left, "kills": int(x.get("kills", 0)), "damage": float(x.get("damage", 0.0)), "lost": left <= 0.0})
		out.sides.append(side)
	var list := commanders_in(pair[0])
	for i in list.size():
		var c: Dictionary = list[i]
		out.commanders.append({"id": c.id, "name": c.name, "persona": c.persona, "wing": stats.get("ships", {}).get(c.ship, {}).get("wing", i + 1), "ship_name": own_ship(c.ship).name, "xp": 0,
			"level_before": c.level, "level": c.level, "dead": false, "new": stats.get("recruits", []).any(func(n: Dictionary) -> bool: return n.id == c.id)})
	return out


## Verluste und Erfahrung der Kommandanten, nachdem die zerstörten Schiffe ausgetragen sind.
func _end_report(report: Dictionary, stats: Dictionary) -> void:
	var dead := _bury_commanders()
	for id: String in stats.get("trust", {}):
		if not commander(id).is_empty():
			commander(id).trust = stats.trust[id]
	for x: Dictionary in report.commanders:
		x.dead = dead.any(func(c: Dictionary) -> bool: return c.id == x.id)
		if x.dead:
			continue
		if stats.has("evaded"):
			continue
		x.xp = int(stats.get("xp", {}).get(x.id, 0)) + CommanderDB.XP_BATTLE + (CommanderDB.XP_WIN if report.won else 0)
		var c := commander(x.id)
		if CommanderDB.gain(c, x.xp) > 0:
			_tell("%s erreicht Stufe %d und hat neue Fertigkeitspunkte." % [c.name, c.level], "gut", -1)
		x.level = c.level
	last_report = report
	if not stats.has("evaded"):
		battle_reported.emit(report)


## Nach Verlust des Flaggschiffs steigt der Spieler auf das stärkste Schiff um.
func _new_flagship() -> void:
	var best := {}
	var bp := -1.0
	for f: Dictionary in fleets_of(player):
		for s: Dictionary in f.ships:
			var p := ship_power(player, s) * (0.2 if not commander_on(s.id).is_empty() else 1.0)      # möglichst keinen Kommandanten verdrängen
			if p > bp:
				bp = p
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
	finish_battle(battle, foe.id, hulls, {"evaded": true})
	last_report = {}
