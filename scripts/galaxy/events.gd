class_name GalaxyEvents
## Wählt Zufallsereignisse aus, setzt Entscheidungen um und führt ihre befristeten Folgen. Inhalte stehen in EventsDB.
## Ereignisse treffen nur den Spieler. Das laufende steht in Galaxy.event: {id, sys, fleet, macht, macht2, reich},
## nach der Entscheidung dazu text und lines, bis der Spieler das Fenster schließt.


## Höchstens ein Ereignis je Runde, dazwischen ein paar Runden Ruhe.
static func step(g: Galaxy) -> void:
	for e: Dictionary in g.effects.duplicate():
		if g.turn >= int(e.until):
			g.effects.erase(e)
	if g.over or not g.event.is_empty() or g.turn < g.event_next:
		return
	var pool := {}
	var sum := 0.0
	for id: String in EventsDB.EVENTS:
		var info: Dictionary = EventsDB.EVENTS[id]
		if id in g.events_seen or g.turn < int(info.from) or info.get("faction", g.player) != g.player:
			continue
		var c := _context(g, info)
		if not c.is_empty():
			c.id = id
			pool[id] = c
			sum += float(info.get("weight", 1.0))
	if pool.is_empty():
		return
	var pick := g.rng.randf() * sum
	for id: String in pool:
		pick -= float(EventsDB.EVENTS[id].get("weight", 1.0))
		if pick <= 0.0 or id == pool.keys().back():
			start(g, pool[id])
			return


static func start(g: Galaxy, context: Dictionary) -> void:
	g.event = context
	g.events_seen.append(context.id)
	if g.events_seen.size() > EventsDB.MEMORY:
		g.events_seen.pop_front()
	g.event_next = g.turn + g.rng.randi_range(EventsDB.EVERY[0], EventsDB.EVERY[1])
	g.event_started.emit()


static func _any(g: Galaxy, list: Array) -> Variant:
	return list[g.rng.randi() % list.size()] if not list.is_empty() else null


## Worum es geht. Leer, wenn die Voraussetzungen fehlen.
static func _context(g: Galaxy, info: Dictionary) -> Dictionary:
	var c := {"sys": -1, "fleet": -1, "macht": "", "macht2": "", "reich": ""}
	match info.need:
		"system", "unruhig":
			# Unruhig: weder Hauptstadt noch Ort mit eigener Flotte, sonst gäbe es keinen Aufstand.
			var s: Variant = _any(g, g.systems_of(g.player).filter(func(s: Dictionary) -> bool:
				return s.occ.is_empty() and not s.capital and (info.need == "system" or not g.fleets_at(s.id).any(func(f: Dictionary) -> bool: return f.owner == g.player))))
			if s == null or (info.need == "unruhig" and g.systems_of(g.player).size() < 4):
				return {}
			c.sys = s.id
		"flotte":
			var f: Variant = _any(g, g.fleets_of(g.player).filter(func(f: Dictionary) -> bool:
				return not info.has("planets") or g.systems[f.at].planet in info.planets))
			if f == null:
				return {}
			c.fleet = f.id
			c.sys = f.at
		"macht", "macht2":
			var list := g.powers.keys().filter(func(p: String) -> bool: return g.powers[p].alive and not g.at_war(g.player, p))
			if list.size() < (2 if info.need == "macht2" else 1):
				return {}
			c.macht = _any(g, list)
			c.sys = Diplomacy.home(g, c.macht)
			list.erase(c.macht)
			c.macht2 = _any(g, list) if info.need == "macht2" else ""
		"reich_krieg", "reich_frieden":
			var e: Variant = _any(g, g.empires.keys().filter(func(o: String) -> bool:
				return o != g.player and g.empires[o].alive and g.at_war(g.player, o) == (info.need == "reich_krieg")))
			if e == null:
				return {}
			c.reich = e
	return c


# --- Fragen der Oberfläche --------------------------------------------------------

static func info(g: Galaxy) -> Dictionary:
	return EventsDB.EVENTS[g.event.id]


## Setzt Namen in einen Text ein.
static func fill(g: Galaxy, text: String) -> String:
	var e := g.event
	return text.format({
		"system": g.systems[e.sys].name if e.sys >= 0 else "", "flotte": g.fleet(e.fleet).get("name", "die Flotte"),
		"macht": GalaxyDB.empire_name(e.macht) if e.macht != "" else "", "macht2": GalaxyDB.empire_name(e.macht2) if e.macht2 != "" else "",
		"reich": GalaxyDB.empire_name(e.reich) if e.reich != "" else ""})


## Beträge wachsen mit der Spielzeit, damit sie auch später zählen.
static func scaled(g: Galaxy, amount: float) -> float:
	return roundf(amount * (1.0 + minf(2.0, g.turn / 40.0)) / 10.0) * 10.0


static func cost(g: Galaxy, index: int) -> Dictionary:
	var out := {}
	var c: Dictionary = info(g).choices[index].get("cost", {})
	for r: String in c:
		out[r] = scaled(g, c[r])
	return out


static func problem(g: Galaxy, index: int) -> String:
	return "" if g.can_pay(g.player, cost(g, index)) else "Zu wenig Rohstoffe"


# --- Entscheidung -------------------------------------------------------------------

static func answered(g: Galaxy) -> bool:
	return g.event.has("text")


static func choose(g: Galaxy, index: int) -> bool:
	if g.event.is_empty() or answered(g) or index < 0 or index >= info(g).choices.size() or problem(g, index) != "":
		return false
	g._pay(g.player, cost(g, index))
	var results: Array = info(g).choices[index].results
	var pick := g.rng.randf()
	var res: Dictionary = results.back()
	for r: Dictionary in results:
		pick -= float(r.get("p", 1.0))
		if pick <= 0.0:
			res = r
			break
	var title := fill(g, info(g).title)
	var text := fill(g, res.text)
	var lines: Array = []
	for op: Array in res.do:
		var line := _apply(g, op)
		if line != "":
			lines.append(line)
	g.event.text = text
	g.event.lines = lines
	g._tell(title + ": " + ("; ".join(lines) if not lines.is_empty() else "keine Folgen") + ".", "info", g.event.sys)
	return true


## Schließt das Ereignis ab, nachdem der Spieler das Ergebnis gelesen hat.
static func finish(g: Galaxy) -> void:
	g.event = {}


const BONUS_LABEL := {"credits": "Credits", "metall": "Metall", "forschung": "Forschung", "werft": "Tempo im Schiffbau",
	"waffen": "Waffenschaden", "schilde": "Schilde"}


## Setzt eine Folge um und beschreibt sie in ein paar Worten.
static func _apply(g: Galaxy, op: Array) -> String:
	var e := g.event
	var s: Dictionary = g.systems[e.sys] if e.sys >= 0 else {}
	match op[0]:
		"credits", "metall":
			var v := scaled(g, op[1])
			g.me()[op[0]] = maxf(0.0, float(g.me()[op[0]]) + v)
			return "%+d %s" % [int(v), GalaxyDB.RES_LABEL[op[0]]]
		"forschung":
			var v := scaled(g, op[1])
			if g.me().research.is_empty() and g.me().queue.is_empty():      # ohne Auftrag ginge sie verloren
				g.me().credits += v
				return "%+d Credits, weil die Labore keinen Auftrag haben" % int(v)
			g._study(g.me(), v)
			return "%+d Forschung" % int(v)
		"beziehung":
			if op[1] == "maechte":
				for p: String in g.powers:
					if g.powers[p].alive:
						Diplomacy.change(g, g.player, p, op[2])
				return "Beziehung zu allen kleineren Mächten %+d" % op[2]
			Diplomacy.change(g, g.player, e[op[1]], op[2])
			return "Beziehung zu %s %+d" % [GalaxyDB.empire_name(e[op[1]]), op[2]]
		"ruf_reich":
			for p: String in g.powers:
				if g.powers[p].alive:
					Diplomacy.change(g, e.reich, p, op[1])
			return "%s verliert Ansehen bei den kleineren Mächten" % GalaxyDB.empire_name(e.reich)
		"ertrag":
			g.effects.append({"owner": g.player, "sys": s.id, "what": "ertrag", "value": op[1], "until": g.turn + op[2], "label": fill(g, info(g).title)})
			return "Ertrag von %s %+d %% für %s" % [s.name, roundi(op[1] * 100.0), GalaxyDB.turns_text(op[2])]
		"bonus":
			g.effects.append({"owner": g.player, "sys": -1, "what": op[1], "value": op[2], "until": g.turn + op[3], "label": fill(g, info(g).title)})
			if op[1] == "sicht":
				return "Alle Flotten sichtbar für %s" % GalaxyDB.turns_text(op[3])
			return "%s %+d %% für %s" % [BONUS_LABEL[op[1]], roundi(op[2] * 100.0), GalaxyDB.turns_text(op[3])]
		"stufe":
			if int(s.level) <= 1:
				return ""
			s.level -= 1
			s.dev = 0.0
			for b: String in s.buildings:
				s.buildings[b] = mini(int(s.buildings[b]), int(s.level))
			if not s.build.is_empty() and int(s.build.level) > int(s.level):
				g.cancel_build(s.id)
			while s.buildings.size() > g.slots(s):
				s.buildings.erase(s.buildings.keys().back())
			return "%s fällt auf Stufe %d" % [s.name, s.level]
		"entwicklung":
			if int(s.level) >= g.level_cap(s):
				return ""
			s.dev += op[1]
			return "%s entwickelt sich weiter" % s.name
		"schiff":
			var f := g.fleet(e.fleet)
			var ship := g.new_ship(g.player, ShipDB.class_of(g.player, op[1]))
			ship.hull = 0.5
			if f.is_empty() or f.ships.size() >= GalaxyDB.max_ships(g.player):
				g.new_fleet(g.player, e.sys, [ship])
			else:
				f.ships.append(ship)
			return "Neues Schiff: %s %s" % [ShipDB.CLASSES[ship["class"]].label, ship.name]
		"verstaerkung":
			var names := Diplomacy.reinforce(g, g.player, op[1]).map(func(x: Dictionary) -> String: return "%s %s" % [ShipDB.CLASSES[x["class"]].label, x.name])
			return "Neu an der Hauptstadt: " + ", ".join(names)
		"schaden":
			for x: Dictionary in g.fleet(e.fleet).get("ships", []):
				x.hull = maxf(0.1, float(x.hull) - g.rng.randf_range(0.5, 1.2) * op[1])
			return "Schiffe beschädigt"
		"piraten":
			return _pirates(g, s, op[1])
		"abfall":
			s.owner = ""
			s.occ = {}
			s.build = {}
			s.yard = []
			_spawn(g, s.id, op[1])
			g.borders_changed.emit()
			return "%s ist verloren" % s.name
	return ""


## Piraten sammeln sich in einem Nachbarsystem ohne Flotten, am liebsten in einem herrenlosen.
static func _pirates(g: Galaxy, s: Dictionary, count: int) -> String:
	var spots: Array = s.lanes.filter(func(n: int) -> bool:
		return g.fleets_at(n).is_empty() and g.systems[n].owner in ["", g.player] and not g.systems[n].capital)
	if spots.is_empty():
		return ""
	var free := spots.filter(func(n: int) -> bool: return g.systems[n].owner == "")
	var at: int = _any(g, free if not free.is_empty() else spots)
	_spawn(g, at, count)
	return "Piraten bei %s" % g.systems[at].name


static func _spawn(g: Galaxy, sys: int, count: int) -> void:
	var ships: Array = []
	for i in count:
		ships.append(g.new_ship(GalaxyDB.PIRATES, ShipDB.class_of(GalaxyDB.PIRATES, "torpedo" if i % 3 == 2 else "fregatte")))
	g.new_fleet(GalaxyDB.PIRATES, sys, ships)


# --- Befristete Folgen ----------------------------------------------------------------

static func perk(g: Galaxy, id: String, what: String) -> float:
	var v := 0.0
	for e: Dictionary in g.effects:
		if e.what == what and e.owner == id:
			v += float(e.value)
	return v


## Faktor auf den Ertrag eines Systems. Folgen für den alten Besitzer enden mit der Eroberung.
static func output(g: Galaxy, sys: int) -> float:
	var k := 1.0
	for e: Dictionary in g.effects:
		if e.sys == sys and e.what == "ertrag" and e.owner == g.systems[sys].owner:
			k += float(e.value)
	return maxf(0.1, k)
