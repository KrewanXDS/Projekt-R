class_name Diplomacy
## Regeln für kleinere Mächte, Handel und Waffenstillstände. Verhältnisse stehen wie bei den Reichen in Galaxy.relations,
## dazu trade (Handelsabkommen), trade_since, until (Ende des Waffenstillstands) und by_ally (Krieg nur wegen eines Bündnisses).


# --- Gründung -------------------------------------------------------------------

## Setzt kleinere Mächte in herrenlose Systeme. Für alte Spielstände darf dort schon gespielt worden sein.
static func found(g: Galaxy) -> void:
	var size := 0
	for i in GalaxyDB.MAP_SIZES.size():
		if g.systems.size() >= int(GalaxyDB.MAP_SIZES[i][1]):
			size = i
	var ids := PowersDB.POWERS.keys()
	for i in range(ids.size() - 1, 0, -1):
		var k := g.rng.randi_range(0, i)
		var t: String = ids[i]
		ids[i] = ids[k]
		ids[k] = t
	for id: String in ids.slice(0, PowersDB.COUNT[size]):
		var spot := _spot(g)
		if spot < 0:
			return
		_settle(g, id, g.systems[spot])


## Weit weg von Hauptstädten und anderen Mächten.
static func _spot(g: Galaxy) -> int:
	var best := -1
	var bs := -INF
	for s: Dictionary in g.systems:
		if s.owner != "" or s.hub or s.special != "" or not s.occ.is_empty() or g.fleets_at(s.id).any(func(f: Dictionary) -> bool: return f.owner != GalaxyDB.PIRATES):
			continue
		var score := g.rng.randf() * GalaxyGen.SPACING * 0.6
		var near := INF
		for o: Dictionary in g.systems:
			if o.capital or g.powers.has(o.owner):
				near = minf(near, g.distance(s.id, o.id))
		score += minf(near, GalaxyGen.SPACING * 3.0)
		if score > bs:
			bs = score
			best = s.id
	return best


static func _settle(g: Galaxy, id: String, s: Dictionary) -> void:
	var info: Dictionary = PowersDB.POWERS[id]
	for f: Dictionary in g.fleets_at(s.id):
		g.fleets.erase(f)
	s.name = info.home
	s.planet = info.planet
	s.owner = id
	s.level = mini(3, g.level_cap(s))
	s.slots = maxi(3, s.slots)
	s.buildings = {info.building: 2, "festung": 1}
	g.powers[id] = {"id": id, "alive": true, "home": s.id, "named": 0}
	for e: String in g.empires:
		g.relations[_key(e, id)] = {"value": float(info.lean.get(e, 0.0)) + g.rng.randf_range(-4.0, 4.0), "status": "frieden", "since": g.turn, "score": 0.0}
	g.new_fleet(id, s.id, info.guard.map(func(r: String) -> Dictionary: return g.new_ship(id, ShipDB.class_of(id, r)))).name = "Wachflotte"


static func _key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a


# --- Abfragen -------------------------------------------------------------------

static func alive(g: Galaxy, id: String) -> bool:
	return bool((g.powers if g.powers.has(id) else g.empires)[id].alive)


## Hauptstadt eines Reichs oder Heimat einer Macht.
static func home(g: Galaxy, id: String) -> int:
	return int(g.powers[id].home if g.powers.has(id) else g.empires[id].capital)


## Das Reich, mit dem die Macht verbündet ist, oder leer.
static func ally_of(g: Galaxy, power: String) -> String:
	for e: String in g.empires:
		if g.allied(e, power):
			return e
	return ""


static func allies(g: Galaxy, id: String) -> Array:
	return g.powers.keys().filter(func(p: String) -> bool: return g.powers[p].alive and g.allied(id, p))


static func trades(g: Galaxy, a: String, b: String) -> bool:
	return bool(g.rel(a, b).get("trade", false))


## Eigene Systeme und die der verbündeten Mächte. Danach richtet sich der Sieg.
static func realm_size(g: Galaxy, id: String) -> int:
	var n := g.systems_of(id).size()
	for p: String in allies(g, id):
		n += g.systems_of(p).size()
	return n


## Was dieser Handelspartner je Runde bringt.
static func trade_with(g: Galaxy, id: String, partner: String) -> Dictionary:
	if g.powers.has(partner):
		return PowersDB.POWERS[partner].trade
	return {"credits": PowersDB.EMPIRE_TRADE.base + PowersDB.EMPIRE_TRADE.system * mini(g.systems_of(id).size(), g.systems_of(partner).size())}


static func trade_income(g: Galaxy, id: String) -> Dictionary:
	var out := {"credits": 0.0, "metall": 0.0, "forschung": 0.0}
	for o: String in g.powers.keys() + g.empires.keys():
		if o == id or not alive(g, o) or not trades(g, id, o) or not g.systems[home(g, o)].occ.is_empty():
			continue                  # wer belagert wird, handelt nicht
		var t := trade_with(g, id, o)
		for r: String in t:
			out[r] += float(t[r])
	return out


## Vorteile durch verbündete Mächte, gezählt wie die einzigartigen Orte.
static func perk(g: Galaxy, id: String, what: String) -> float:
	var v := 0.0
	for p: String in g.powers:
		var add := float(PowersDB.POWERS[p].perks.get(what, 0.0))
		if add != 0.0 and g.powers[p].alive and g.allied(id, p):
			v += add
	return v


# --- Handeln mit kleineren Mächten ------------------------------------------------

## Wie gern die Macht zustimmt. Ab 0 sagt sie ja.
static func willingness(g: Galaxy, from: String, p: String, type: String) -> float:
	var r := g.rel(from, p)
	match type:
		"handel":
			return float(r.value) - PowersDB.TRADE_VALUE
		"buendnis":
			var rival := -100.0
			for e: String in g.empires:
				if e != from and g.empires[e].alive:
					rival = maxf(rival, float(g.rel(e, p).value))
			return minf(float(r.value) - PowersDB.ALLY_VALUE, float(r.value) - rival)
		"frieden":
			return (g.turn - int(r.since)) * 1.5 - 8.0
	return -1.0


## Leer: möglich. Sonst der Grund, warum nicht.
static func problem(g: Galaxy, from: String, p: String, type: String) -> String:
	var r := g.rel(from, p)
	if not alive(g, p):
		return "Diese Macht gibt es nicht mehr"
	match type:
		"krieg":
			if r.status == "krieg": return "Ihr seid schon im Krieg"
			if r.status == "buendnis": return "Erst das Bündnis auflösen"
			return ""
		"frieden":
			if r.status != "krieg": return "Ihr seid nicht im Krieg"
			if r.get("by_ally", false): return "Sie kämpfen an der Seite ihres Verbündeten"
			if g.turn - int(r.since) < Galaxy.PEACE_AFTER: return "Frühestens %d Runden nach Kriegsbeginn" % Galaxy.PEACE_AFTER
		"kuendigen":
			return "" if r.status == "buendnis" else "Es gibt kein Bündnis"
		"handel_ende":
			return "" if trades(g, from, p) else "Ihr handelt nicht miteinander"
		"verstaerkung":
			if r.status != "buendnis": return "Nur für Verbündete"
			var wait := PowersDB.HELP_EVERY - (g.turn - int(r.get("helped", -99)))
			return "Wieder in %s" % GalaxyDB.turns_text(wait) if wait > 0 else ""
		"geschenk":
			if r.status == "krieg": return "Nicht im Krieg"
			var wait := PowersDB.GIFT_EVERY - (g.turn - int(r.get("gift", -99)))
			if wait > 0: return "Wieder in %s" % GalaxyDB.turns_text(wait)
			if float(g.empires[from].credits) < PowersDB.GIFT: return "Kostet %d Credits" % int(PowersDB.GIFT)
			return ""
		"handel":
			if r.status == "krieg": return "Nicht im Krieg"
			if trades(g, from, p): return "Ihr handelt schon miteinander"
			if willingness(g, from, p, type) < 0.0: return "Braucht Beziehung %+d" % int(PowersDB.TRADE_VALUE)
		"buendnis":
			if r.status == "buendnis": return "Ihr seid schon verbündet"
			if r.status == "krieg": return "Nicht im Krieg"
			var other := ally_of(g, p)
			if other != "": return "Schon verbündet mit: %s" % GalaxyDB.empire_name(other)
			if not trades(g, from, p): return "Erst ein Handelsabkommen schließen"
			var left := PowersDB.ALLY_TRADE_TURNS - (g.turn - int(r.get("trade_since", g.turn)))
			if left > 0: return "Erst noch %s Handel treiben" % GalaxyDB.turns_text(left)
			if float(r.value) < PowersDB.ALLY_VALUE: return "Braucht Beziehung %+d" % int(PowersDB.ALLY_VALUE)
			if willingness(g, from, p, type) < 0.0: return "Sie stehen einem anderen Reich näher"
	if g.turn - int(r.get("asked", -99)) < 2:
		return "Sie haben gerade erst abgelehnt"
	return ""


## Handlung eines Reichs gegenüber einer Macht. Rückgabe: Erfolg.
static func act(g: Galaxy, from: String, p: String, type: String) -> bool:
	if problem(g, from, p, type) != "":
		return false
	var r := g.rel(from, p)
	var mine := from == g.player
	var who := GalaxyDB.empire_name(p)
	match type:
		"krieg":
			return g.declare_war(from, p)
		"geschenk":
			g.empires[from].credits -= PowersDB.GIFT
			r.gift = g.turn
			change(g, from, p, 10.0)
			return true
		"handel_ende":
			r.trade = false
			change(g, from, p, -10.0)
			if mine:
				g._tell("Handel beendet: %s." % who, "info", home(g, p))
			return true
		"kuendigen":
			g._set_status(from, p, "frieden")
			change(g, from, p, -30.0)
			if mine:
				g._tell("Bündnis aufgelöst: %s." % who, "info", home(g, p))
			return true
		"verstaerkung":
			r.helped = g.turn
			change(g, from, p, -6.0)
			reinforce(g, from, PowersDB.HELP_ROLES)
			g._tell("%s schickt %d Schiffe zu deiner Hauptstadt." % [who, PowersDB.HELP_ROLES.size()], "gut", int(g.empires[from].capital))
			return true
	if willingness(g, from, p, type) < 0.0:
		r.asked = g.turn
		if mine:
			g._tell("%s lehnt ab: %s." % [who, Galaxy.STATUS_LABEL[type]], "warnung", home(g, p))
		return false
	if type == "handel":
		open_trade(g, from, p)
	else:
		g._set_status(from, p, type)
	g._tell("%s: %s." % [who, Galaxy.STATUS_LABEL[type]] if mine else "%s und %s: %s." % [GalaxyDB.empire_name(from), who, Galaxy.STATUS_LABEL[type]],
		"gut" if mine else ("warnung" if type == "buendnis" else "info"), home(g, p))
	return true


static func open_trade(g: Galaxy, a: String, b: String) -> void:
	var r := g.rel(a, b)
	r.trade = true
	r.trade_since = g.turn


static func change(g: Galaxy, a: String, b: String, by: float) -> void:
	var r := g.rel(a, b)
	if not r.is_empty():
		r.value = clampf(float(r.value) + by, -100.0, 100.0)


## Neue Schiffe für ein Reich, sie sammeln sich an der Hauptstadt.
static func reinforce(g: Galaxy, id: String, roles: Array) -> Array:
	var out: Array = []
	for role: String in roles:
		var ship := g.new_ship(id, ShipDB.class_of(id, role))
		g._garrison(g.systems[g.empires[id].capital], ship)
		out.append(ship)
	return out


## Verbündete Mächte teilen Krieg und Frieden ihres Reichs.
static func sync(g: Galaxy) -> void:
	for p: String in g.powers:
		if not g.powers[p].alive:
			continue
		var ally := ally_of(g, p)
		for e: String in g.empires:
			if e == ally or not g.empires[e].alive:
				continue
			var r := g.rel(e, p)
			if ally != "" and g.at_war(ally, e):
				if r.status != "krieg":
					g._start_war(e, p)
					r.by_ally = true
			elif r.get("by_ally", false):
				r.by_ally = false
				if r.status == "krieg":
					g._set_status(e, p, "frieden")


## Wer Piraten in der Nähe einer Macht vertreibt, macht sich dort Freunde.
static func pirates_beaten(g: Galaxy, by: String, sys: int) -> void:
	if not g.empires.has(by):
		return
	for p: String in g.powers:
		var at := home(g, p)
		if not g.powers[p].alive or g.at_war(by, p):
			continue
		if at == sys or at in g.systems[sys].lanes or g.systems[sys].lanes.any(func(n: int) -> bool: return at in g.systems[n].lanes):
			change(g, by, p, 8.0)
			if by == g.player:
				g._tell("%s dankt dir für die Vertreibung der Piraten. Beziehung +8." % GalaxyDB.empire_name(p), "gut", at)


# --- Jede Runde -------------------------------------------------------------------

static func step(g: Galaxy) -> void:
	_truces(g)
	for p: String in g.powers:
		if not g.powers[p].alive:
			continue
		if g.systems_of(p).is_empty():
			_fall(g, p)
			continue
		_guard(g, p)
		for e: String in g.empires:
			if g.empires[e].alive:
				_drift(g, e, p)


static func _truces(g: Galaxy) -> void:
	var ids := g.empires.keys()
	for a: String in ids:
		for b: String in ids:
			if a >= b or g.rel(a, b).status != "waffenruhe" or not alive(g, a) or not alive(g, b):
				continue
			var left := int(g.rel(a, b).until) - g.turn
			var text := "%s und %s" % [GalaxyDB.empire_name(a), GalaxyDB.empire_name(b)]
			if left <= 0:
				g._start_war(a, b)
				sync(g)
				g._tell("Der Waffenstillstand ist vorbei: %s sind wieder im Krieg." % text, "krieg", -1)
			elif left == 1 and g.player in [a, b]:
				g._tell("Der Waffenstillstand endet nächste Runde.", "warnung", -1)


static func _fall(g: Galaxy, p: String) -> void:
	g.powers[p].alive = false
	for f: Dictionary in g.fleets_of(p):
		g.fleets.erase(f)
	for e: String in g.empires:
		g.rel(e, p).trade = false
		g.rel(e, p).by_ally = false
		g.rel(e, p).status = "frieden"
	g._tell("%s ist untergegangen." % GalaxyDB.empire_name(p), "krieg", home(g, p))


static func _guard(g: Galaxy, p: String) -> void:
	var s: Dictionary = g.systems[home(g, p)]
	if g.turn % PowersDB.GUARD_EVERY != 0 or not s.occ.is_empty():
		return
	var info: Dictionary = PowersDB.POWERS[p]
	var have := 0
	for f: Dictionary in g.fleets_of(p):
		have += f.ships.size()
	if have < mini(int(info.guard.size() * (1.0 + g.turn / 60.0)), GalaxyDB.max_ships(p) / 2):
		var ship := g.new_ship(p, ShipDB.class_of(p, info.guard[g.rng.randi() % info.guard.size()]))
		var fleets := g.fleets_of(p)
		if fleets.is_empty():
			g.new_fleet(p, s.id, [ship]).name = "Wachflotte"
		else:
			fleets[0].ships.append(ship)


static func _drift(g: Galaxy, e: String, p: String) -> void:
	var r := g.rel(e, p)
	var d := g.rng.randf_range(-0.6, 0.6)
	match r.status:
		"krieg": d -= 0.6
		"buendnis": d += 0.6
		"frieden":
			if ally_of(g, p) != "":
				d -= 0.4
	if trades(g, e, p) and float(r.value) < 75.0:
		d += 1.2
	change(g, e, p, d)
	if r.status == "buendnis" and float(r.value) < PowersDB.ALLY_LEAVE:
		g._set_status(e, p, "frieden")
		g._tell("%s verlässt das Bündnis mit %s." % [GalaxyDB.empire_name(p), GalaxyDB.empire_name(e)], "warnung" if e == g.player else "info", home(g, p))
	var every := int(PowersDB.POWERS[p].get("recruit", 0))
	if r.status == "buendnis" and every > 0 and (g.turn - int(r.since)) % every == 0 and g.turn > int(r.since):
		var ship: Dictionary = reinforce(g, e, ["fregatte"])[0]
		if e == g.player:
			g._tell("Freiwillige von %s bringen ein Schiff: %s %s." % [GalaxyDB.empire_name(p), ShipDB.CLASSES[ship["class"]].label, ship.name], "gut", int(g.empires[e].capital))


## So umwirbt ein Reich der KI die kleineren Mächte, höchstens eine Handlung je Runde.
static func court(g: Galaxy, id: String) -> void:
	var e: Dictionary = g.empires[id]
	var ids := g.powers.keys()
	if ids.is_empty() or g.rng.randf() > 0.4:
		return
	var p: String = ids[g.rng.randi() % ids.size()]
	var r := g.rel(id, p)
	if not g.powers[p].alive or r.status == "buendnis":
		return
	if r.status == "krieg":
		if problem(g, id, p, "frieden") == "":
			act(g, id, p, "frieden")
		return
	for type: String in ["buendnis", "handel"]:
		if problem(g, id, p, type) == "":
			act(g, id, p, type)
			return
	var aggression := float(GalaxyDB.EMPIRES[id].aggression)
	var near: bool = g.systems[home(g, p)].lanes.any(func(n: int) -> bool: return g.systems[n].owner == id)
	var guard := 0.0
	for f: Dictionary in g.fleets_of(p):
		guard += g.power(f)
	if near and not trades(g, id, p) and float(r.value) < 0.0 and g.turn > 12 and g.empire_power(id) > guard * 3.0 and g.rng.randf() < 0.15 * aggression:
		act(g, id, p, "krieg")
	elif float(e.credits) > 450.0 and float(r.value) > -30.0:
		act(g, id, p, "geschenk")
