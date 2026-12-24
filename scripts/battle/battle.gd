class_name Battle
extends Node3D
## Die Schlacht: Flotten, Befehle, Funk, Eingriffsgruppen und Siegbedingungen.
## Läuft auch ohne Fenster, damit sie automatisch getestet werden kann.

signal radio(speaker: String, text: String, color: Color)
signal flagship_hit(amount: float)
signal flagship_changed               # du übernimmst ein anderes Schiff
signal finished(victory: bool, reason: String)

const CREWS := {
	"republik": {
		"steuer": ["Steuer · Ltn. Haas", Color(0.75, 0.88, 1.0)],
		"waffen": ["Waffen · Ltn. Moreau", Color(0.75, 0.88, 1.0)],
		"technik": ["Technik · Chief Drogaan", Color(0.75, 0.88, 1.0)],
		"sensorik": ["Sensorik · Fhr. Ilyaan", Color(0.75, 0.88, 1.0)],
		"funk": ["Funk · Fhr. Weiss", Color(0.75, 0.88, 1.0)],
	},
	"konfoederation": {
		"steuer": ["Steuer · Lenk-204", Color(0.75, 0.88, 1.0)],
		"waffen": ["Waffen · Ziel-118", Color(0.75, 0.88, 1.0)],
		"technik": ["Technik · Flick-077", Color(0.75, 0.88, 1.0)],
		"sensorik": ["Sensorik · Horch-360", Color(0.75, 0.88, 1.0)],
		"funk": ["Funk · Echo-512", Color(0.75, 0.88, 1.0)],
	},
}
static var CREW: Dictionary = CREWS.republik     # Crew der eigenen Seite, siehe create_fleets
const GROUP_LABEL := {"alpha": "Alpha", "beta": "Beta"}
const JUMP_CHARGE := 6.0
const FAR_GROUP := ["", "alpha", "beta"]    # Eingriffsgruppe je Verband, solange er im Hyperraum wartet
const CHAT_GAP := 22.0          # Abstand zwischen Sprüchen, die niemand verlangt hat
const ASK_GAP := 70.0           # Abstand zwischen Rückfragen der Kapitäne
## Plätze der Führungsschiffe des Feindes neben dem Flaggschiff
const STATIONS: Array[Vector3] = [Vector3(-950, 0, -50), Vector3(900, 0, -50), Vector3(-1500, 0, -100), Vector3(-620, 0, 700), Vector3(800, 0, 650)]
const STATIONS_BIG: Array[Vector3] = [Vector3(-1150, 0, -100), Vector3(1150, 0, -100), Vector3(-2150, 0, 0), Vector3(2150, 0, 0), Vector3(0, 0, -1150)]

var ships: Array[Ship] = []
## Die beiden Kommandanten, ihr Platz bleibt auch nach ihrem Tod bestehen. Verband 1 gehört captains[0], Verband 2 captains[1].
var captains: Array[Captain] = []
var slots := 0                  # so viele Kommandanten dürfen neben dem Mutterschiff führen
var fallen: Array[Captain] = [] # Gefallene, deren Platz schon neu besetzt ist
var _names := []                # vergebene Namen, damit Beförderte neue bekommen
var flagship: Ship
var enemy_flagship: Ship
var projectiles: Projectiles
var fx: Fx
var sound: Sound
var difficulty := 1
var running := false
var over := false
var time := 0.0
## Gesetzt, wenn die Schlacht von der Galaxiekarte kommt: {title, planet, seed, player, enemy}.
## player und enemy: {faction, mods, ships}.
var campaign := {}
var fleet_size := 6             # freie Schlacht: Schiffe der Republik, die Konföderation hat doppelt so viele
var forts: Array = [0, 0]       # freie Schlacht: Stufe der Verteidigungsanlagen je Seite
var terrain := Terrain.new()
var terrain_kind := ""          # leer: aus der Kampagne oder zufällig
var supply: Array[Array] = [[], []]   # Verstärkung je Seite, springt nach, sobald Platz ist
var _supply_cd: Array[float] = [6.0, 6.0]
var _supply_said := -99.0
var _losses := 0
var wing_names: Array[int] = [0, 0]
var last_chat := -99.0          # letzter Funkspruch eines Kapitäns ohne Anlass vom Spieler
var last_ask := -99.0           # letzte Rückfrage
var _noted := {}
var _living: Array[Array] = [[], []]
var _living_at := -1.0
var factions: Array[String] = ["republik", "konfoederation"]
var groups := {
	"alpha": {"pos": Vector3(-2300, 0, -2000), "yaw": -PI * 0.5, "state": "bereit", "t": 0.0},
	"beta": {"pos": Vector3(2300, 0, -2000), "yaw": PI * 0.5, "state": "bereit", "t": 0.0},
}
var requests: Array[Dictionary] = []   # {ship, face, who, sub, color, text, yes_label, no_label, yes, no, t, max}
var comms: Comms
var squadrons: Array[Squadron] = []
var fighters: Fighters
var autopilot := false          # im Selbsttest führt der Rechner auch das Flaggschiff
var outfit := {}                # Ausrüstung der eigenen Seite im Selbsttest
var _timers: Array[Dictionary] = []
var engaged := false            # Feindberührung
var _scan := 0.0
var _said_hull := {}


func _init() -> void:
	projectiles = Projectiles.new()
	projectiles.battle = self
	fx = Fx.new()
	fx.battle = self
	sound = Sound.new()
	fighters = Fighters.new()
	fighters.battle = self
	add_child(fighters)
	add_child(terrain)
	comms = Comms.new(self)
	add_child(projectiles)
	add_child(fx)
	add_child(sound)


func create_fleets() -> void:
	var own: Array
	var enemies: Array
	if campaign.is_empty():
		for i in 2:
			var n := fleet_size * (1 if factions[i] == "republik" else 2)
			if i == 0:
				own = ShipDB.lineup(factions[i], n, CaptainDB.of(factions[i]))
				for e: Dictionary in own:
					e["outfit"] = OutfitDB.fitting(e["class"], outfit)
			else:
				enemies = ShipDB.lineup(factions[i], roundi(n * ShipDB.ENEMY_SHARE[difficulty]))
	else:
		own = campaign.player.ships
		enemies = campaign.enemy.ships
		factions.assign([campaign.player.faction, campaign.enemy.faction])
	CREW = CREWS.get(factions[0], CREWS.republik)
	Portrait.crew_faction = factions[0]
	var ground: String = terrain_kind if terrain_kind != "" else campaign.get("terrain", "")
	if ground == "":
		ground = ["asteroiden", "nebel", "truemmer", "offen", "schwarzes_loch"][randi() % 5]
	terrain.build(ground, int(float(campaign.get("seed", randf() * 9999.0)) * 13.0) + 7)
	if DisplayServer.get_name() != "headless":
		terrain.show_all()
	_create_own(own)
	flagship.is_flagship = true
	var first_enemy := ships.size()
	_create_side(enemies, 1)
	enemy_flagship = ships[first_enemy]
	for side in 2:
		_create_defenses(side)


## Die eigene Flotte: Mutterschiff, zwei Kommandanten und ihre Verbände. Wer nicht ins Feld passt, wartet in der Reserve.
func _create_own(list: Array) -> void:
	for i in list.size():
		var s := _spawn(list[i], 0, factions[0], i)
		s.wing = 0 if i == 0 else int(list[i].get("wing", -1))
	_put(ships[0], Vector3(0, 0, 2700))
	flagship = ships[0]
	if campaign.get("player", {}).has("commanders"):
		_names = campaign.player.used_names.duplicate()
		slots = campaign.player.slots
		for c: Dictionary in campaign.player.commanders:
			for s in ships:
				if s.info.id == c.ship:
					_seat(c, s)
	else:
		_pick_commanders(list)
	share_out()
	fill_field()
	set_formation(0)


## Freie Schlacht und Kampagne: Die beiden stärksten Schiffe mit Kapitän bekommen die Kommandanten.
func _pick_commanders(list: Array) -> void:
	var able := range(1, list.size()).filter(func(i: int) -> bool: return list[i].get("captain", "") != "")
	able.sort_custom(func(a: int, b: int) -> bool: return ships[a].weight() > ships[b].weight() or (ships[a].weight() == ships[b].weight() and a < b))
	slots = mini(CommanderDB.ACTIVE, able.size())
	var crew_ids := CaptainDB.of(factions[0])
	for k in slots:
		var s := ships[able[k]]
		var id: String = s.info.captain
		while CaptainDB.CAPTAINS[id].name in _names:
			id = crew_ids[(crew_ids.find(id) + 1) % crew_ids.size()]
		var c := CommanderDB.create(id)
		c.trust = s.info.get("trust", c.trust)
		_names.append(c.name)
		_seat(c, s)


## Setzt einen Kommandanten auf ein Schiff, er übernimmt den nächsten freien Verband.
func _seat(c: Dictionary, s: Ship) -> void:
	s.captain = Captain.new(c, s, self)
	captains.append(s.captain)
	s.wing = captains.size()


## Führungsschiff eines Verbands, null wenn es fehlt.
func head(w: int) -> Ship:
	if w == 0:
		return flagship
	return captains[w - 1].ship if w > 0 and w <= captains.size() and captains[w - 1].ship.alive_or_waiting() else null


## Alle Schiffe eines Verbands samt Reserve, das Führungsschiff zuerst.
func members(w: int) -> Array[Ship]:
	var out: Array[Ship] = []
	var h := head(w)
	if h:
		out.append(h)
	for s in ships:
		if s.side == 0 and s.wing == w and s != h and s.alive_or_waiting():
			out.append(s)
	return out


## Verteilt alle eigenen Schiffe ohne Verband gleichmäßig nach Gewicht.
func share_out() -> void:
	var entries := []
	for s in ships:
		if s.side == 0:
			entries.append({"class": s.cls, "wing": s.wing, "ship": s})
	CommanderDB.distribute(entries, captains.size())
	for e: Dictionary in entries:
		e.ship.wing = e.wing
	_link()


func _link() -> void:
	for w in captains.size() + 1:
		var h := head(w)
		for s in members(w):
			s.lead = h if s != h else null


## Wählt aus, wer im Feld beginnt: alle Führungsschiffe, danach reihum die schwersten Schiffe jedes Verbands.
func fill_field() -> void:
	supply[0].clear()
	var queues := []
	for w in captains.size() + 1:
		var q := members(w).filter(func(s: Ship) -> bool: return s != head(w))
		q.sort_custom(func(a: Ship, b: Ship) -> bool: return a.weight() > b.weight())
		queues.append(q)
	var used := queues.size()
	while queues.any(func(q: Array) -> bool: return not q.is_empty()):
		for q: Array in queues:
			if not q.is_empty():
				bench(q.pop_front(), used >= field_max(0))
				used += 1


## Reserve oder Feld. Die Reserve springt in ihrer Reihenfolge nach, sobald Platz ist.
func bench(s: Ship, wait: bool) -> void:
	supply[0].erase(s)
	if wait:
		supply[0].append(s)
	s.state = Ship.St.RESERVE if wait else Ship.St.ACTIVE
	s.visible = not wait
	s.group = "" if wait or s.lead == null else s.lead.group


func field_count() -> int:
	return ships.filter(func(s: Ship) -> bool: return s.side == 0 and s.wing >= 0 and s not in supply[0]).size()


## Aufmarsch: Schiff einem anderen Verband geben, im Feld oder in der Reserve. Gibt "" zurück oder den Grund dagegen.
func assign(s: Ship, w: int, wait: bool) -> String:
	if s == flagship:
		return "Das Mutterschiff führt deinen eigenen Verband"
	if s.captain:
		return "%s führt seinen Verband von der %s aus" % [s.captain.data.name, s.ship_name] if factions[0] == "konfoederation" else \
			"Die %s ist das Flaggschiff von %s" % [s.ship_name, s.captain.data.name]
	if not wait and s in supply[0] and field_count() >= field_max(0):
		return "Das Feld ist voll, höchstens %d Schiffe. Schick erst eines in die Reserve." % field_max(0)
	var moved := s.wing != w or s in supply[0]
	s.wing = w
	s.lead = head(w)
	bench(s, wait)
	if moved and not wait:
		line_up(s.lead)
	return ""


## Aufmarsch: Der Kommandant des Verbands w steigt auf dieses Schiff um. Ohne Kommandanten wird sein Offizier befördert.
func promote(s: Ship, w: int) -> String:
	if s == flagship or s.captain:
		return "Dieses Schiff führt schon einen Verband"
	if s in supply[0]:
		if field_count() >= field_max(0):
			return "Das Feld ist voll, höchstens %d Schiffe. Schick erst eines in die Reserve." % field_max(0)
		s.lead = null
		bench(s, false)
	if w > captains.size():
		_seat(_recruit(s), s)
	else:
		var c := captains[w - 1]
		var old := c.ship
		s.position = old.position
		s.rotation.y = old.rotation.y
		s.group = old.group
		s.wing = w
		s.captain = c
		c.ship = s
		old.captain = null
	_link()
	place_wing(s)
	return ""


func _recruit(s: Ship) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = randi()
	var c := CommanderDB.recruit(factions[0], _names, rng)
	_names.append(c.name)
	c.ship = s.info.id
	c.recruit = true
	return c


## Neuer Anteil aller Schiffe. mode: "ausgewogen", "schwer" gibt dir die großen Schiffe, "leicht" den Kommandanten.
func deal(mode: String) -> void:
	for s in ships:
		if s.side == 0 and s.wing >= 0 and s != flagship and s.captain == null:
			s.wing = -1
			if mode != "ausgewogen" and s.role in ["schlachtschiff", "kreuzer", "traeger"] and mode == "schwer":
				s.wing = 0
			elif mode == "leicht" and s.role not in ["schlachtschiff", "kreuzer", "traeger"]:
				s.wing = 0
	share_out()
	fill_field()
	for w in captains.size() + 1:
		place_wing(head(w))


## Verbände wartend im Hyperraum oder zurück in den Aufmarschraum.
func set_far(w: int, on: bool) -> void:
	for s in members(w):
		if s not in supply[0]:
			s.group = FAR_GROUP[w] if on else ""
	if not on:
		_put(head(w), head(w).home_pos)
		place_wing(head(w))


## Lage der drei Verbände zueinander, versetzt nach ihrer Breite.
const FORMATIONS := [["Linie", Vector2(1.0, 0.0)], ["Keil", Vector2(0.62, -950.0)], ["Zange", Vector2(1.75, -450.0)], ["Schutz", Vector2(0.55, -650.0)]]

func set_formation(i: int) -> void:
	var f: Vector2 = FORMATIONS[i][1]
	for w in captains.size() + 1:
		var h := head(w)
		if h == null:
			continue
		var at := Vector3(0, 0, 2550.0 + (500.0 if i in [1, 3] else 0.0))
		if w > 0:
			at += Vector3((1550.0 if field_count() > 7 else 1200.0) * f.x * (-1.0 if w == 1 else 1.0), 0, f.y)
		_put(h, at)
		h.home_pos = h.position
		if h.group == "":
			h.rotation.y = 0.0
			place_wing(h)


## Der Feind: erstes Schiff führt, bis zu fünf weitere führen Verbände, alle übrigen begleiten sie.
func _create_side(list: Array, side: int) -> void:
	var leads: Array[int] = []
	var classes := {}
	for round_no in 2:            # erst von jeder Klasse eines, dann der Reihe nach
		for i in range(1, list.size()):
			if leads.size() < 5 and i not in leads and (round_no == 1 or not classes.has(list[i]["class"])):
				classes[list[i]["class"]] = true
				leads.append(i)
	var made: Array[Ship] = []
	for i in list.size():
		made.append(_spawn(list[i], side, factions[side], i))
	var big := list.size() > leads.size() + 1
	var base := Vector3(0, 0, -2900.0)
	var heads: Array[Ship] = [made[0]]
	_put(made[0], base)
	for k in leads.size():
		var s := made[leads[k]]
		_put(s, base - (STATIONS_BIG if big else STATIONS)[k])
		heads.append(s)
	var n := 0
	for i in range(1, list.size()):
		if i in leads:
			continue
		var s := made[i]
		s.lead = heads[n % heads.size()]
		n += 1
		if heads.size() + n > field_max(side):
			s.state = Ship.St.RESERVE
			s.visible = false
			supply[side].append(s)
	for h in heads:
		place_wing(h)


## Verteidigungsanlagen von der Galaxiekarte. Sie stehen fest, gehören keinem Verband an und zählen nicht zur Feldgrenze.
func _create_defenses(side: int) -> void:
	var list: Array
	if campaign.is_empty():
		list = DefenseDB.list(factions[side], forts[side])
	else:
		list = (campaign.player if side == 0 else campaign.enemy).get("defenses", [])
	var spots := DefenseDB.places(list.map(func(d: Dictionary) -> String: return d["class"]), side)
	for i in list.size():
		var s := Ship.new()
		add_child(s)
		s.setup(self, list[i], side, list[i].get("faction", factions[side]))
		s.apply_mods(list[i].get("mods", {"dmg": 1.0, "hull": 1.0, "shield": 1.0, "speed": 1.0}), list[i].get("hull", 1.0))
		s.base_y = spots[i].y
		_put(s, spots[i])
		ships.append(s)


## Lebende Schiffe einer Seite ohne ihre Anlagen.
func mobile_of(side: int) -> int:
	return enemies_of(1 - side).size() - defenses_of(side).size()


## Lebende Anlagen einer Seite.
func defenses_of(side: int) -> Array[Ship]:
	return enemies_of(1 - side).filter(func(s: Ship) -> bool: return s.fixed)


func field_max(side: int) -> int:
	return ShipDB.FACTIONS[factions[side]].field


func _put(s: Ship, p: Vector3) -> void:
	p = terrain.clear_of(p, s.length * 0.5)
	s.position = Vector3(p.x, s.base_y, p.z)
	s.home_pos = s.position


func wing(lead_ship: Ship) -> Array[Ship]:
	var out: Array[Ship] = []
	for s in ships:
		if s.lead == lead_ship and s not in supply[s.side] and s.state not in [Ship.St.DEAD, Ship.St.GONE]:
			out.append(s)
	return out


## Platz eines Begleiters neben und hinter seinem Führungsschiff. Kleine Verbände stehen zu zweit, große zu viert je Reihe.
func _slot(h: Ship, i: int, count := 4) -> Vector3:
	var cols := 2 if count <= 4 else 4
	var row := i / cols
	var k := i % cols
	var x := 170.0 + h.half_size.x + h.length * 0.2 + (k / 2) * 420.0
	return Vector3(x * (-1.0 if k % 2 == 0 else 1.0), 0, 60.0 + (k / 2) * 160.0 + (260.0 + h.length * 0.25) * row)


func place_wing(h: Ship) -> void:
	var list := wing(h)
	for i in list.size():
		list[i].formation = _slot(h, i, list.size())
	line_up(h)


## Stellt alle Begleiter an ihren Platz in der Formation.
func line_up(h: Ship) -> void:
	var list := wing(h)
	for i in list.size():
		if list[i].formation == Vector3.ZERO:
			list[i].formation = _slot(h, i, list.size())
		list[i].rotation.y = h.rotation.y
		_put(list[i], h.position + Basis(Vector3.UP, h.rotation.y) * list[i].formation)
		list[i].position = Main.zone_clamp(list[i].position) if list[i].side == 0 and h.group == "" else list[i].position
		list[i].position.y = list[i].base_y


func _spawn(info: Dictionary, side: int, faction: String, idx: int) -> Ship:
	var s := Ship.new()
	add_child(s)
	s.setup(self, info, side, faction)
	if not campaign.is_empty():
		s.apply_mods(info.get("mods", (campaign.player if side == 0 else campaign.enemy).get("mods", {})), info.hull)
	# Leichte Höhenstaffelung gegen Kollisionen und für mehr Tiefe im Bild.
	s.base_y = 0.0 if idx == 0 else (float((idx * 37) % 5) - 2.0) * 55.0
	s.position.y = s.base_y
	s.home_pos = s.position
	ships.append(s)
	return s


func start() -> void:
	running = true
	for c in captains:              # Fertigkeiten der Kommandanten gelten für ihren ganzen Verband
		var m := CommanderDB.mods(c.info)
		for s in members(c.ship.wing):
			s.boost(m)
	for s in ships:                 # so aufgestellt fliegen sie auch in Formation
		if s.side == 0 and s.lead and s not in supply[0] and s.group == "":
			s.formation = s.lead.basis.inverse() * (s.position - s.lead.position)
			s.formation.y = 0.0
	for s in ships:
		if s.group != "":
			s.state = Ship.St.RESERVE
			s.visible = false
		if s in supply[s.side] or s.fixed:
			continue
		if s.lead:
			s.give_order("folgen")
			continue
		var lead := leader(s.side)
		s.formation = lead.basis.inverse() * (s.position - lead.position)
		s.formation.y = 0
		if s != lead:
			s.give_order("folgen")
		else:
			# Mit Verteidigungsanlagen im Rücken wartet der Feind, bis wir in Reichweite sind.
			s.give_order("halten" if s.side == 1 and not defenses_of(1).is_empty() else "angriff")
	flagship.helm = "auto"
	for s in ships:
		s.target = null
	for c in captains:
		c.begin()
	_living_at = -1.0
	var hint: String = {"asteroiden": "Asteroiden voraus. Sie stoppen Schüsse, wir können dahinter in Deckung gehen.",
		"nebel": "Nebel voraus. Wer darin steht, ist kaum zu orten, aber die Schilde laden nicht.",
		"truemmer": "Trümmerfeld voraus. Große Schiffe kommen darin nur langsam voran.",
		"schwarzes_loch": "Schwarzes Loch in der Mitte. Bleiben Sie auf Abstand, es zieht uns an.",
		"offen": "Wenig Deckung hier. Packen wir sie von der Seite."}[terrain.kind]
	crew("sensorik", "Feindverband voraus, %d Schiffe%s. %s" % [mobile_of(1) + supply[1].size(),
		"" if defenses_of(1).is_empty() else " und %d Verteidigungsanlagen" % defenses_of(1).size(), hint])
	if not defenses_of(0).is_empty():
		crew("funk", "Unsere Verteidigungsanlagen sind gefechtsbereit. In ihrer Nähe haben wir Feuerschutz.")


func after(seconds: float, what: Callable) -> void:
	_timers.append({"t": seconds, "call": what})


func crew(post: String, text: String) -> void:
	if factions[0] == "konfoederation":        # Roboter bestätigen, statt "Aye" zu sagen
		text = text.replace("Aye,", "Bestätigt,")
	radio.emit(CREW[post][0], text, CREW[post][1])


# --- Ablauf -----------------------------------------------------------------

func step(dt: float) -> void:
	if not running:
		return
	time += dt
	for t in _timers.duplicate():
		t.t -= dt
		if t.t <= 0.0:
			_timers.erase(t)
			t.call.call()
	terrain.step(dt)
	for s in ships:
		if s.state != Ship.St.RESERVE and s.state != Ship.St.GONE:
			s.step(dt)
	for c in captains.duplicate():
		c.step(dt)
	for q in squadrons:
		q.step(dt)
	for q in squadrons:
		if q.crafts.is_empty() and q.home.alive() and (not q.returning or q.home.hangar[q.kind].t < 6.0):
			q.home.hangar[q.kind].t = 45.0        # verloren, auch auf dem Heimweg: die Reserve wird montiert
			if q.side == 0:
				note("funk", "%s ist verloren. Ersatz braucht Zeit." % q.call_sign, "staffel", 10.0)
	squadrons = squadrons.filter(func(q: Squadron) -> bool: return not q.crafts.is_empty())
	projectiles.step(dt)
	fx.step(dt)
	_step_groups(dt)
	_step_supply(dt)
	_step_enemy()
	_step_requests(dt)
	comms.step(dt)
	_step_crew(dt)


func _step_groups(dt: float) -> void:
	for id: String in groups:
		var g: Dictionary = groups[id]
		if g.state != "laedt":
			continue
		g.t -= dt
		if g.t <= 0.0:
			g.state = "da"
			var list := group_ships(id)
			for i in list.size():
				var s := list[i]
				var b := Basis(Vector3.UP, g.yaw)
				var p: Vector3 = terrain.clear_of(g.pos + b * jump_spot(i, list.size()), s.length * 0.5)
				p.y = s.base_y
				after(0.35 * i, _arrive.bind(s, p, float(g.yaw)))
			after(1.5, _alarm_enemy.bind(g.pos))


## Platz am Sprungpunkt: Reihen zu fünf.
static func jump_spot(i: int, count: int) -> Vector3:
	var row := i / 5
	return Vector3((i % 5 - (mini(5, count - row * 5) - 1) * 0.5) * 430.0, 0, row * 480.0)


func _arrive(s: Ship, p: Vector3, yaw: float) -> void:
	s.jump_in(p, yaw)
	fx.hyper_flash(p, s.length)
	sound.play_at("hyper", p, 6.0)
	after(0.8, func() -> void:
		if s.state != Ship.St.ACTIVE:
			return
		if s.captain and s.captain in captains:
			s.captain.think_cd = 0.0
		elif s.lead == null or not s.lead.alive():
			s.give_order("angriff", pick_target(s))
		else:
			s.give_order(s.lead.order.type, s.lead.order.target)
		if s.captain:
			s.captain.say("jump", [], true))


## Große Flotten: Verstärkung springt ein, sobald im Feld Platz ist.
func _step_supply(dt: float) -> void:
	for side in 2:
		if supply[side].is_empty() or over:
			continue
		_supply_cd[side] -= dt
		if _supply_cd[side] > 0.0 or mobile_of(side) >= field_max(side):
			continue
		_supply_cd[side] = 3.0
		var s: Ship = supply[side].pop_front()
		var h := s.lead if s.lead and s.lead.alive() else leader(side)
		var home := Vector3(0, 0, 1.0 if side == 0 else -1.0)
		s.lead = h                  # ohne Verband kämpft es allein weiter
		if h:
			s.formation = _slot(h, wing(h).size() - 1, 9)
		var p := (h.position if h else home * 2400.0) + home * randf_range(900, 1500) + Vector3(randf_range(-700, 700), 0, 0)
		p = terrain.clear_of(p, s.length * 0.5)
		p.y = s.base_y
		_arrive(s, p, 0.0 if side == 0 else PI)
		if time - _supply_said > 50.0:
			_supply_said = time
			crew("funk", "Verstärkung springt ein. Noch %d Schiffe in Reserve." % supply[0].size() if side == 0 else "Der Feind bekommt Verstärkung!")


## Der Feind reagiert auf eine Flanke, aber nur mit den nächsten Schiffen.
func _alarm_enemy(pos: Vector3) -> void:
	crew("funk", "Eingriffsgruppe ist eingetroffen!")
	for s in enemies_of(0):
		if s != enemy_flagship and s.position.distance_to(pos) < 1400.0 and randf() < 0.6:
			s.target = nearest_enemy(s)
			s.retarget_cd = 12.0


func _step_enemy() -> void:
	if engaged:
		# Nach langer Schlacht gibt der letzte Feind auf, statt sich endlos zu duellieren.
		if time > 900.0 and supply[1].is_empty() and not over:
			if mobile_of(1) == 1:
				for s in enemies_of(0):
					s.start_retreat()             # Anlagen bleiben stehen
			elif mobile_of(1) == 0:
				_surrender()
		if enemy_flagship.state == Ship.St.ACTIVE and enemy_flagship.order.type == "halten":
			enemy_flagship.give_order("angriff")
		# Angeschlagene Feinde suchen Deckung, bis ihre Schilde wieder stehen.
		for s in enemies_of(0):
			if s.order.type == "angriff" and s.shield_ratio() < 0.18 and s.hull < s.max_hull * 0.6 and s.working("schild") > 0.0 and time < 700.0 and randf() < 0.002:
				s.give_order("deckung")
		return
	for s in enemies_of(0):
		var e := nearest_enemy(s)
		if e and s.distance_to(e) < 2500.0:
			engaged = true
	if engaged:
		var t := best_target()
		if not autopilot and flagship.alive() and t:
			last_ask = time
			ask_crew("sensorik", "Feind kommt in Reichweite. Ich habe einen Plan für den Angriff auf die %s." % t.ship_name, "Lassen Sie hören", "Nicht nötig",
				func() -> void:
					comms.open(8)
					comms.choose(0))
		for s in enemies_of(0):
			if s != enemy_flagship:
				s.give_order("angriff", pick_target(s))
				if s.role in ["fregatte", "torpedo", "kreuzer"] and randf() < 0.45:
					s.give_order("flanke", s.target)


## Stehen nach langer Schlacht nur noch Anlagen, geben ihre Besatzungen auf.
func _surrender() -> void:
	over = true
	for s in defenses_of(1):
		s.hull = minf(s.hull, s.max_hull * DefenseDB.REPAIR)
	crew("funk", "Die übrigen Verteidigungsanlagen ergeben sich!")
	after(4.0, func() -> void: finished.emit(true, "Die letzten Verteidigungsanlagen haben sich ergeben."))


func _step_requests(dt: float) -> void:
	if requests.is_empty():
		return
	var r: Dictionary = requests[0]
	var s: Ship = r.ship
	if s and s.state != Ship.St.ACTIVE:
		requests.pop_front()
		return
	if comms.contact != 0:
		return                      # wartet, solange du mit jemandem sprichst
	r.t -= dt
	if r.t <= 0.0:
		requests.pop_front()
		if s and (r.no as Callable).is_valid():
			(r.no as Callable).call()


func _step_crew(dt: float) -> void:
	# Die eigene Sensorik sucht ebenfalls nach der Schwachstelle des Ziels.
	var t := flagship.target
	if t and t.alive() and not t.weak_known and t.weak_sub != "" and flagship.distance_to(t) < 2600.0:
		_scan += dt
		if _scan > 38.0:
			_scan = 0.0
			reveal_weakness(t)
	for limit: float in [0.7, 0.45, 0.2]:
		if flagship.hull < flagship.max_hull * limit and not _said_hull.has(limit):
			_said_hull[limit] = true
			crew("technik", "Rumpf bei %d Prozent! %s" % [int(100.0 * flagship.hull / flagship.max_hull),
				"Ein Reparaturschiff in der Nähe würde helfen." if limit > 0.3 else "Lange hält sie das nicht mehr aus!"])


func reveal_weakness(t: Ship) -> void:
	if t.alive() and not t.weak_known and t.weak_sub != "":
		t.weak_known = true
		crew("sensorik", "Schwachstelle der %s gefunden: %s! Wer auf sie feuert, zielt jetzt darauf." % [t.ship_name, t.part_label(t.weak_sub)])


# --- Abfragen ---------------------------------------------------------------

## Alle lebenden Gegner einer Seite. Die Liste gilt für den laufenden Schritt, nicht verändern.
func enemies_of(side: int) -> Array[Ship]:
	if _living_at != time or not running:
		_living_at = time
		for k in 2:
			var list: Array[Ship] = []
			for s in ships:
				if s.side != k and s.alive():
					list.append(s)
			_living[k] = list
	return _living[side]


func leader(side: int) -> Ship:
	var l := flagship if side == 0 else enemy_flagship
	return l if l and l.alive() else null


func nearest_enemy(s: Ship) -> Ship:
	return nearest_enemy_at(s.position, s.side)


func nearest_enemy_at(pos: Vector3, side: int) -> Ship:
	var best: Ship = null
	var bd := INF
	for e in enemies_of(side):
		if not e.alive():
			continue
		var d := pos.distance_to(e.position) + (6000.0 if e.hidden else 0.0)
		if d < bd:
			bd = d
			best = e
	return best


func pick_target(s: Ship) -> Ship:
	var best: Ship = null
	var bs := INF
	for e in enemies_of(s.side):
		if not e.alive():
			continue
		var score := (s.distance_to(e) + (3000.0 if e.hidden else 0.0)) * randf_range(0.8, 1.25)
		score *= 0.65 + 0.35 * e.hull / e.max_hull
		if s.role == "fregatte" and e.role == "schlachtschiff":
			score *= 1.35
		if s.side == 1 and e.is_flagship:
			score *= 0.92
		if score < bs:
			bs = score
			best = e
	return best


## Lohnendstes Ziel für das Flaggschiff: nah, angeschlagen oder gefährlich.
func best_target() -> Ship:
	var best: Ship = null
	var bs := INF
	for e in enemies_of(0):
		if not e.alive():
			continue
		var score := flagship.distance_to(e) / 1000.0 + (3.0 if e.hidden else 0.0) + 2.2 * e.hull / e.max_hull
		score -= {"traeger": 0.7, "torpedo": 0.8, "hilfe": 0.9}.get(e.role, 0.0)
		if e.weak_known:
			score -= 0.6
		if score < bs:
			bs = score
			best = e
	return best


func avoidance(s: Ship) -> Vector3:
	var out := Vector3.ZERO
	for o in ships:
		if o == s or o.state in [Ship.St.RESERVE, Ship.St.GONE, Ship.St.JUMP_IN]:
			continue
		var d := s.position - o.position
		d.y = 0
		var r := (s.length + o.length) * 0.54
		var l := d.length()
		if l < r and l > 1.0:
			out += d / l * (1.0 - l / r) * 2.6
	return out


## Hält Rümpfe auseinander, die sich trotz des Ausweichens berühren. Das kleinere Schiff weicht mehr.
func squeeze(s: Ship) -> Vector3:
	var out := Vector3.ZERO
	var nose := s.forward() * maxf(0.0, s.length * 0.5 - s.half_size.x)
	var at := Vector3(s.position.x, 0, s.position.z)
	for o in ships:
		if o == s or o.state != Ship.St.ACTIVE:
			continue
		var p := Vector3(o.position.x, 0, o.position.z)
		var reach := (s.length + o.length) * 0.5
		if at.distance_squared_to(p) > reach * reach:
			continue
		var n := o.forward() * maxf(0.0, o.length * 0.5 - o.half_size.x)
		var near := Geometry3D.get_closest_points_between_segments(at - nose, at + nose, p - n, p + n)
		var d := near[0] - near[1]
		var gap := s.half_size.x + o.half_size.x + 12.0 - d.length()
		if gap > 0.0:
			var away := d.normalized() if d.length() > 1.0 else (at - p + Vector3(1, 0, 0)).normalized()
			out += away * gap * o.length / (s.length + o.length)
	return out


func group_ships(id: String) -> Array[Ship]:
	var out: Array[Ship] = []
	for s in ships:
		if s.group == id:
			out.append(s)
	return out


# --- Befehle des Spielers -----------------------------------------------------

func call_group(id: String) -> void:
	var g: Dictionary = groups[id]
	var label: String = GROUP_LABEL[id]
	if group_ships(id).is_empty():
		crew("funk", "Eingriffsgruppe %s hat keine Schiffe." % label)
	elif g.state == "bereit":
		g.state = "laedt"
		g.t = JUMP_CHARGE
		crew("funk", "Eingriffsgruppe %s bestätigt. Sprung in %d Sekunden." % [label, int(JUMP_CHARGE)])
		sound.ui("order")


## Schiffe, die Befehle vom Spieler annehmen: Kommandanten für ihren Verband, dazu jedes Schiff des eigenen Verbands.
func subordinates() -> Array[Ship]:
	var out: Array[Ship] = []
	for c in captains:
		if c.ship.state == Ship.St.ACTIVE:
			out.append(c.ship)
	out.append_array(own_wing())
	return out


## Schiffe unter direktem Kommando, ohne das Mutterschiff.
func own_wing() -> Array[Ship]:
	return wing(flagship).filter(func(s: Ship) -> bool: return s.state == Ship.St.ACTIVE)


## type "frei": Kommandanten führen wieder selbst, eigene Schiffe suchen sich ihr Ziel.
func order_ships(list: Array[Ship], type: String, tgt: Ship = null, pos := Vector3.ZERO, talk := true, yaw := INF) -> void:
	var spoken := not talk
	var mid := Vector3.ZERO
	for s in list:
		mid += s.position / list.size()
	var ahead := pos - mid
	ahead.y = 0.0
	ahead = ahead.normalized() if ahead.length() > 1.0 else Vector3.FORWARD
	if yaw != INF:
		ahead = Basis(Vector3.UP, yaw) * Vector3.FORWARD
	for i in list.size():
		var s := list[i]
		if s.state != Ship.St.ACTIVE or s.is_flagship:
			continue
		var led: bool = s.captain != null and s.captain in captains
		if led and not s.captain.accept_order(type):
			continue
		var p := pos
		if type == "bewegen" and list.size() > 1:
			var in_row := mini(6, list.size() - i / 6 * 6)
			p += ahead.cross(Vector3.UP) * (i % 6 - (in_row - 1) * 0.5) * 460.0 - ahead * (i / 6) * 500.0
		if type != "frei":
			order_wing(s, type, tgt, p, yaw)
		elif not led:
			s.give_order("angriff", pick_target(s))
		if not led:
			s.direct = type != "folgen"
		if led and not spoken:
			spoken = true
			s.captain.say("ack", [], true)
	sound.ui("order")


## Befehl an ein Schiff und seine Begleiter.
func order_wing(s: Ship, type: String, tgt: Ship = null, pos := Vector3.ZERO, yaw := INF) -> void:
	s.give_order(type, tgt, pos, yaw)
	order_escorts(s, type, tgt, pos, yaw)


func order_escorts(h: Ship, type: String, tgt: Ship = null, pos := Vector3.ZERO, yaw := INF) -> void:
	for e in wing(h):
		if h == flagship and e.direct and e.side == 0:
			continue                      # hat einen eigenen Befehl
		var t := tgt
		if type == "angriff" and tgt and randf() < 0.5:
			t = nearest_enemy(e)          # die Hälfte hält dem Verband den Rücken frei
		if type in ["bewegen", "halten", "decken"]:
			e.give_order("folgen")        # Begleiter fahren in Formation mit
		else:
			e.give_order(type, t, pos, yaw)


## Alle eigenen Schiffe zielen auf eine Art von Teil des Ziels.
func order_parts(list: Array[Ship], t: Ship, kind: String, sub := "") -> void:
	for s in list:
		for x: Ship in [s] + wing(s):
			if x.state == Ship.St.ACTIVE:
				x.target = t
				x.retarget_cd = 45.0
				x.give_part_order(kind, sub)


func set_target(t: Ship, talk := true) -> void:
	if flagship.target != t:
		flagship.give_part_order("")
	flagship.target = t
	if talk:
		crew("waffen", "Ziel erfasst: %s." % t.ship_name)
	sound.ui("order")


## Fähigkeit auslösen und das Ergebnis melden.
func use_ability(s: Ship, i: int, talk := true) -> void:
	if i >= s.abilities.size():
		return
	var id: String = s.abilities[i].id
	var err := s.use_ability(i)
	var label: String = ShipDB.ABILITIES[id].label
	if not talk:
		return
	if err != "":
		if s.captain:
			radio.emit(s.captain.speaker(), "%s: %s." % [label, err], s.captain.data.color)
		else:
			crew("waffen", "%s: %s." % [label, err])
		return
	sound.ui("order")
	var q := squadron_of(s, id)
	if q:
		radio.emit(q.call_sign, "Verstanden, wir kehren in den Hangar zurück." if q.returning else
			("Wir sind draußen und greifen die %s an." % q.target.ship_name if q.target else "Wir sind draußen und geben Geleit."), q.color)
	elif s.captain:
		s.captain.say("ack", [], true)
	else:
		crew("waffen", {
			"torpedos": "Torpedos unterwegs!",
			"schildschub": "Schilde sind wieder voll da!", "feuersturm": "Alle Rohre, Dauerfeuer!"}.get(id, label + "!"))


func focus_all(t: Ship) -> void:
	if not t.alive():
		return
	for s in ships:
		if s.side == 0 and s.state == Ship.St.ACTIVE:
			s.target = t
			s.give_part_order(t.parts[t.weak_sub].kind, t.weak_sub)
			s.retarget_cd = 40.0
			if s.captain:
				s.captain.mandate = "angriff"
			if not s.is_flagship and s.order.type != "decken":
				s.give_order("angriff", t)
				s.give_part_order(t.parts[t.weak_sub].kind, t.weak_sub)
				s.retarget_cd = 40.0
	crew("waffen", "Alle Schiffe feuern auf %s der %s!" % [t.part_label(t.weak_sub), t.ship_name])


func ask(c: Captain, text: String, yes_label: String, no_label: String, yes: Callable, no: Callable, urgent := false) -> bool:
	if time - last_ask < (25.0 if urgent else ASK_GAP) or requests.size() > (1 if urgent else 0):
		return false
	last_ask = time
	var r := {"ship": c.ship, "face": c.face, "who": c.speaker(), "sub": c.data["trait"], "color": c.data.color, "text": text, "yes_label": yes_label, "no_label": no_label,
		"yes": yes, "no": no, "t": 20.0, "max": 20.0}
	if urgent and requests.size() > 1:
		requests.insert(1, r)         # nie die Bitte austauschen, die gerade zu sehen ist
	else:
		requests.append(r)
	if urgent:
		requests[0].t = minf(requests[0].t, 8.0) if requests[0] != r else r.t
	radio.emit(c.speaker(), text, c.data.color)
	sound.ui("call")
	return true


## Kapitäne reden nur mit Abstand von sich aus, damit der Funk nicht überläuft.
func may_chat() -> bool:
	if time - last_chat < CHAT_GAP or not requests.is_empty() or comms.contact != 0:
		return false
	last_chat = time
	return true


## Meldung der Crew, dieselbe Art höchstens alle gap Sekunden.
func note(post: String, text: String, key: String, gap: float) -> void:
	if time - float(_noted.get(key, -999.0)) < gap:
		return
	_noted[key] = time
	crew(post, text)


## Rückfrage der eigenen Crew.
func ask_crew(post: String, text: String, yes_label: String, no_label: String, yes: Callable, no := Callable()) -> void:
	requests.append({"ship": null, "face": post, "who": CREW[post][0], "sub": "", "color": CREW[post][1], "text": text,
		"yes_label": yes_label, "no_label": no_label, "yes": yes, "no": no, "t": 14.0, "max": 14.0})
	radio.emit(CREW[post][0], text, CREW[post][1])
	sound.ui("call")


## Porträt zu einem Sprecher im Funk.
func face_of(speaker: String) -> String:
	for post: String in CREW:
		if CREW[post][0] == speaker:
			return post
	for c in captains:
		if c.speaker() == speaker:
			return c.face
	return speaker


func answer(yes: bool) -> void:
	if requests.is_empty():
		return
	var r: Dictionary = requests.pop_front()
	var what: Callable = r.yes if yes else r.no
	if what.is_valid():
		what.call()


func squadron_of(s: Ship, kind: String) -> Squadron:
	for q in squadrons:
		if q.home == s and q.kind == kind and not q.crafts.is_empty():
			return q
	return null


## Startet die Staffel. Ist sie schon draußen, ruft der Befehl sie zurück.
func toggle_squadron(s: Ship, kind: String) -> String:
	var q := squadron_of(s, kind)
	if s.working("hangar") <= 0.0:
		return "Hangar zerstört"
	if q:
		if q.returning:
			return "Kehrt schon zurück"
		q.recall()
		return ""
	var h: Dictionary = s.hangar[kind]
	if h.t > 0.0 or h.count < 1:
		return "Wird repariert, noch %d Sekunden" % int(ceilf(h.t))
	var t := s.target if s.target and s.target.alive() else nearest_enemy(s)
	squadrons.append(Squadron.new(self, s, kind, h.count, t))
	h.count = 0
	return ""


func own_squadrons() -> Array[Squadron]:
	var out: Array[Squadron] = []
	for q in squadrons:
		if q.side == 0 and not q.crafts.is_empty():
			out.append(q)
	return out


## Befehl an eine Staffel, mit kurzer Antwort über Funk.
func order_squadron(q: Squadron, mode: String, t: Ship = null, p := Vector3.ZERO) -> void:
	if mode == "zurueck":
		radio.emit(q.call_sign, "Verstanden, wir kehren zurück." if q.recall() else "Es gibt keinen Hangar mehr für uns!", q.color)
	else:
		q.order(mode, t, p)
		radio.emit(q.call_sign, {"angriff": "Wir gehen auf die %s los." % (t.ship_name if t else ""), "jagd": "Wir holen ihre Jäger runter.",
			"schutz": "Wir bleiben bei der %s." % (t.ship_name if t else ""), "punkt": "Patrouille läuft."}[mode], q.color)
	sound.ui("order")


func crafts_out(s: Ship, kind: String) -> int:
	var n := 0
	for q in squadrons:
		if q.home == s and q.kind == kind:
			n += q.crafts.size()
	return n


func repair_field(by: Ship, dt: float) -> void:
	for s in enemies_of(1 - by.side):
		if s.state != Ship.St.ACTIVE or s.distance_to(by) > ShipDB.REPAIR_RANGE:
			continue
		s.hull = minf(s.max_hull, s.hull + (30.0 + s.max_hull * 0.008) * dt)
		for f in 4:
			s.shields[f] = minf(s.shield_cap(), s.shields[f] + s.max_shield * 0.025 * dt)
		s.mend_parts(dt)
		if s != by and randf() < dt * 5.0:
			var a := by.global_transform * (Vector3(randf_range(-1, 1), 0.5, randf_range(-1, 1)) * by.half_size * 0.6)
			var b := s.global_transform * (Vector3(randf_range(-1, 1), 0.6, randf_range(-1, 1)) * s.half_size * 0.7)
			fx.repair_spark(a, b)


# --- Ereignisse -------------------------------------------------------------

func on_shield_down(s: Ship, f: int) -> void:
	if s.captain:
		s.captain.on_shield_down(f)
	elif s.is_flagship:
		note("technik", "%s-Schild ausgefallen! Drehen Sie die Seite weg!" % ShipDB.FACING_LABEL[f], "eigener_schild", 25.0)
		sound.ui("alarm")
	elif s == flagship.target:
		note("sensorik", "%s-Schild der %s ist unten!" % [ShipDB.FACING_LABEL[f], s.ship_name], "schild", 60.0)


func on_sub_down(s: Ship, sub: String) -> void:
	var small: bool = s.parts[sub].kind in ["laser", "kanone"]
	if small and s.captain == null and flagship.target_kind != s.parts[sub].kind and not (s.is_flagship and s.parts[sub].kind == "kanone"):
		return                      # einzelne Türme meldet die Crew nur, wenn du auf sie zielst
	if s.captain:
		s.captain.on_sub_down(sub)
	elif s.is_flagship:
		note("technik", "%s ausgefallen!" % s.part_label(sub), "teil_" + str(s.parts[sub].kind), 30.0 if small else 5.0)
		if not small:
			sound.ui("alarm")
	elif s == flagship.target and s.side == 1:
		note("sensorik", "%s der %s zerstört!" % [s.part_label(sub), s.ship_name], "ziel_" + str(small), 25.0 if small else 6.0)


func on_ship_killed(s: Ship, by: Ship) -> void:
	fx.ship_death(s)
	if s.side == 1 and by and by.side == 0:
		var c := by.captain if by.captain else (by.lead.captain if by.lead else null)
		if c:
			c.earned += CommanderDB.kill_xp(s.cls)
	if s.side == 1:
		if by and by.captain:
			by.captain.say("kill", [s.ship_name])
		elif by and by.is_flagship:
			crew("waffen", "Treffer im Kern! Die %s ist zerstört!" % s.ship_name)
		if s == enemy_flagship:
			crew("sensorik", "Das feindliche Flaggschiff ist vernichtet! Ihr Verband löst sich auf!")
			for e in enemies_of(0):
				if randf() < (0.65 if ships.size() < 20 else 0.25):
					after(randf_range(3.0, 12.0), e.give_order.bind("rueckzug"))
				elif e.order.type == "folgen":
					e.give_order("angriff")
			if supply[1].size() > 4:
				supply[1] = supply[1].slice(0, supply[1].size() / 2)
	elif s.captain:
		var friends := captains.filter(func(c: Captain) -> bool: return c.ship.state == Ship.St.ACTIVE)
		if not friends.is_empty():
			var c: Captain = friends[randi() % friends.size()]
			c.say("loss", [s.ship_name], true)
		for c: Captain in friends:
			c.trust = maxf(0.0, c.trust - 0.05)
	_living_at = -1.0
	var orphans: Array[Ship] = []
	for e in ships:
		if e.lead == s:
			e.lead = null if s == leader(s.side) else leader(s.side)
			if e.alive_or_waiting():
				orphans.append(e)
	if s.captain and s.captain in captains and s != flagship:
		_commander_lost(s.captain, orphans)
	if s == flagship:
		_change_flagship()
	if s == flagship.target and not enemies_of(0).is_empty():
		after(1.5, _suggest_next)
	_check_end()


## Ein Kommandant ist gefallen. Das stärkste Schiff seines Verbands kann ihn ersetzen, sonst führst du den Rest selbst.
func _commander_lost(c: Captain, rest: Array[Ship]) -> void:
	var next: Ship = null
	for s in rest:
		s.direct = false
		if s.state == Ship.St.ACTIVE:
			s.give_order("angriff", pick_target(s))
			if next == null or s.weight() * s.hull / s.max_hull > next.weight() * next.hull / next.max_hull:
				next = s
	if next == null or over:
		crew("funk", "%s ist mit der %s gefallen!" % [c.data.name, c.ship.ship_name])
		return
	if autopilot:
		succeed(c, next)
		return
	last_ask = time
	requests.push_front({"ship": null, "face": "funk", "who": CREW.funk[0], "sub": "", "color": CREW.funk[1],
		"text": "%s ist mit der %s gefallen! Soll der Kapitän der %s aufsteigen und den Verband übernehmen? Sonst hören die Schiffe auf Sie." % [c.data.name, c.ship.ship_name, next.ship_name],
		"yes_label": "Befördern", "no_label": "Unter mein Kommando", "yes": succeed.bind(c, next), "no": Callable(), "t": 20.0, "max": 20.0})
	sound.ui("alarm")


## Im Gefecht befördert: s übernimmt den Platz des Gefallenen und alles, was von seinem Verband übrig ist.
func succeed(c: Captain, s: Ship) -> void:
	if s == flagship or s.captain or not s.alive() or c not in captains:
		crew("funk", "Zu spät, das Schiff kann nicht mehr übernehmen.")
		return
	var w := captains.find(c)
	fallen.append(c)
	s.captain = Captain.new(_recruit(s), s, self)
	s.wing = w + 1
	s.lead = null
	s.direct = false
	captains[w] = s.captain
	for x in ships:
		if x.side == 0 and x.wing == w + 1 and x != s and x.lead == flagship and x.alive_or_waiting():
			x.lead = s
			x.formation = Vector3.ZERO
	var list := wing(s)
	for i in list.size():
		list[i].formation = _slot(s, i, list.size())
	s.captain.say("ack", [], true)


## Leerer Kommandantenplatz, auf den ein Schiff befördert werden kann, sonst null.
func open_slot() -> Captain:
	for c in captains:
		if not c.ship.alive_or_waiting():
			return c
	return null


## Nach einem Abschuss schlägt die Waffenstation das nächste Ziel vor.
func _suggest_next() -> void:
	var t := best_target()
	if t == null or not flagship.alive() or autopilot:
		return
	if time - last_ask < ASK_GAP:
		set_target(t, false)
		return
	last_ask = time
	ask_crew("waffen", "Ziel vernichtet. Ich empfehle als Nächstes die %s (%s)." % [t.ship_name, t.spec.label], "Einverstanden", "Anderes Ziel ...",
		set_target.bind(t, false), comms.open.bind(7))


## Das Flaggschiff ist verloren: Du übernimmst das stärkste Schiff, das noch kämpft.
func _change_flagship() -> void:
	var best: Ship = null
	for s in ships:
		var worth := s.hull * (0.2 if s.captain else 1.0)            # möglichst keinen Kommandanten verdrängen
		if s.side == 0 and s.wing >= 0 and s.state == Ship.St.ACTIVE and (best == null or worth > best.hull * (0.2 if best.captain else 1.0)):
			best = s
	if best == null:
		return
	var old := flagship
	comms.close()
	old.is_flagship = false
	flagship = best
	best.is_flagship = true
	best.lead = null
	best.helm = "auto"
	best.wing = 0
	if best.captain:
		fallen.append(best.captain)           # er übergibt dir sein Schiff und bleibt am Leben
		captains.erase(best.captain)
		best.captain = null
		for s in ships:
			if s.lead == best:
				s.wing = 0
			elif s.side == 0 and s.wing == 2 and captains.size() == 1:
				s.wing = 1
	requests = requests.filter(func(r: Dictionary) -> bool: return r.ship != best)
	for s in ships:
		if s.side == 0 and s != best and s.wing >= 0 and s.captain == null and (s.lead == null or s.lead == old):
			s.lead = best
	flagship_changed.emit()
	crew("funk", "Die %s ist verloren! Wir haben auf die %s übergesetzt. Sie haben das Kommando, Admiral." % [old.ship_name, best.ship_name])


func on_ship_gone(s: Ship) -> void:
	_living_at = -1.0
	if s.side == 1:
		note("sensorik", "Die %s flieht in den Hyperraum." % s.ship_name, "flucht", 15.0)
	_check_end()


func _check_end() -> void:
	if over:
		return
	if flagship.state == Ship.St.DEAD:
		over = true
		after(5.0, func() -> void: finished.emit(false, "Die %s wurde zerstört." % flagship.ship_name))
	elif mobile_of(1) == 0 and supply[1].is_empty() and not enemies_of(0).is_empty():
		note("sensorik", "Der Feindverband ist geschlagen. Jetzt stehen nur noch seine Verteidigungsanlagen.", "anlagen", 9999.0)
	elif enemies_of(0).is_empty() and supply[1].is_empty():
		over = true
		after(5.0, func() -> void: finished.emit(true, "Der Feindverband ist geschlagen."))
