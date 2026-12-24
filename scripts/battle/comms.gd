class_name Comms
extends RefCounted
## Gespräche von der Brücke aus. Man ruft jemanden (Ziffer), bekommt eine Antwort und
## wählt, was man sagt. Alle Befehle der Brücke laufen hier durch.
##
## Kontakte: Die Kommandanten sind 1 und 2, 3 ist der eigene Verband, ab 6 folgen Steuer, Waffen, Sensorik und "alle Schiffe".
## Ab 10 folgen die eigenen Staffeln im Flug.

const CREW_CONTACTS := {6: "steuer", 7: "waffen", 8: "sensorik", 9: "alle"}

const OWN := 3

var battle: Battle
var one_ship: Ship              # einzelnes Schiff des eigenen Verbands, mit dem gerade gesprochen wird
var contact := 0               # 0: kein Gespräch
var who := ""                  # Name des Gegenübers
var face := ""                 # Porträt
var color := Color.WHITE
var text := ""                 # was das Gegenüber sagt
var options: Array[Dictionary] = []   # {label, call}
var squad: Squadron             # Staffel, mit der gerade gesprochen wird
var talk := 0.0                # Restzeit, in der sich der Mund bewegt


func _init(b: Battle) -> void:
	battle = b


func open(n: int) -> void:
	if n >= 1 and n <= 2:
		if n > battle.captains.size():
			return
		_captain(n)
	elif n == OWN:
		if battle.own_wing().is_empty():
			return
		_own()
	elif CREW_CONTACTS.has(n):
		_crew(n)
	elif n >= 10 and n - 10 < battle.own_squadrons().size():
		_wing(n)
	else:
		return
	battle.sound.ui("call")


func close() -> void:
	contact = 0
	one_ship = null
	options.clear()


func choose(i: int) -> void:
	if i < 0 or i >= options.size():
		return
	var what: Callable = options[i].call
	battle.sound.ui("order")
	what.call()


func step(dt: float) -> void:
	talk = maxf(0.0, talk - dt)
	if contact == OWN and one_ship and one_ship.state != Ship.St.ACTIVE:
		close()
	elif contact >= 1 and contact <= 2:
		var s := battle.captains[contact - 1].ship
		if s.state in [Ship.St.DEAD, Ship.St.GONE, Ship.St.JUMP_OUT]:
			close()
	elif contact >= 10 and squad.crafts.is_empty():
		close()


func _say(t: String) -> void:
	text = t
	talk = clampf(t.length() * 0.045, 1.0, 5.0)


func _add(label: String, what: Callable) -> void:
	options.append({"label": label, "call": what})


## Befehl erteilt: Bestätigung läuft über den Funk, das Gespräch endet.
func _order(ships: Array[Ship], type: String, t: Ship = null) -> void:
	close()
	battle.order_ships(ships, type, t)


func _enemy_name(e: Ship) -> String:
	return "%s (%s)" % [e.ship_name, e.spec.label]


## Feinde, nächste zuerst.
func _enemies() -> Array[Ship]:
	var list := battle.enemies_of(0).filter(func(e: Ship) -> bool: return e.alive() and not e.hidden)
	var f := battle.flagship
	list.sort_custom(func(a: Ship, b: Ship) -> bool: return f.distance_to(a) < f.distance_to(b))
	return list.slice(0, 8)


## Zeigt eine Liste der Feinde. then bekommt das gewählte Schiff.
func _pick_enemy(question: String, then: Callable, back: Callable) -> void:
	_say(question)
	options.clear()
	for e in _enemies():
		var hint := ""
		if e.weak_known:
			hint = ", Schwachstelle bekannt"
		elif e.hull < e.max_hull * 0.5:
			hint = ", schwer beschädigt"
		_add("%s, %.0f km%s" % [_enemy_name(e), battle.flagship.distance_to(e) / 100.0, hint], then.bind(e))
	_add("Zurück", back)


# --- Kommandanten und eigener Verband -----------------------------------------------------------------

func _captain(n: int) -> void:
	contact = n
	var c := battle.captains[n - 1]
	var s := c.ship
	who = c.speaker()
	face = c.face
	color = c.data.color
	options.clear()
	if s.state == Ship.St.RESERVE:
		_say(c.line("reserve"))
		_add("Springt jetzt!", func() -> void:
			close()
			battle.call_group(s.group))
		_add("Wartet noch.", close)
		return
	if s.state != Ship.St.ACTIVE:
		close()
		return
	_say(c.line("hello"))
	var one: Array[Ship] = [s]
	if c.mandate != "":
		_add("Freie Hand. Führen Sie selbst.", _order.bind(one, "frei"))
	var t := battle.flagship.target
	var has := t != null and t.alive()
	if has:
		_add("Greif mit mir die %s an." % t.ship_name, _order.bind(one, "angriff", t))
		_add("Flankiere die %s." % t.ship_name, _order.bind(one, "flanke", t))
	_add("Übernimm ein anderes Ziel ...", _pick_enemy.bind("Welches Schiff?", func(e: Ship) -> void: _order(one, "angriff", e), _captain.bind(n)))
	for i in s.abilities.size():
		var a := s.abilities[i]
		if a.cd <= 0.0:
			_add(("%s zurückrufen!" if battle.squadron_of(s, a.id) else "%s einsetzen!") % ShipDB.ABILITIES[a.id].label, _ability.bind(s, i))
	if has and not t.parts.is_empty():
		_add("Ziel auf einzelne Teile der %s ..." % t.ship_name, _pick_part.bind(t, _order_part.bind(one, t), _captain.bind(n)))
	_add("Position und Kurs ...", _positions.bind(one, _captain.bind(n)))
	_add("Wie ist die Lage? Was schlägst du vor?", _captain_report.bind(n))


## Der eigene Verband hört direkt auf den Admiral, im Ganzen oder einzeln.
func _own() -> void:
	contact = OWN
	one_ship = null
	who = Battle.CREW.funk[0]
	face = "funk"
	color = Battle.CREW.funk[1]
	options.clear()
	var list := battle.own_wing()
	_say("Ihr Verband hört, %s." % ("ein Schiff" if list.size() == 1 else "%d Schiffe" % list.size()))
	var t := battle.flagship.target
	if t and t.alive():
		_add("Greift mit mir die %s an." % t.ship_name, _order.bind(list, "angriff", t))
		_add("Flankiert die %s." % t.ship_name, _order.bind(list, "flanke", t))
		if not t.parts.is_empty():
			_add("Zielt auf einzelne Teile der %s ..." % t.ship_name, _pick_part.bind(t, _order_part.bind(list, t), _own))
	_add("Freie Zielwahl, Angriff!", _order.bind(list, "frei"))
	_add("Position und Kurs ...", _positions.bind(list, _own))
	_add("Ein einzelnes Schiff rufen ...", _pick_own.bind(0))


func _pick_own(from: int) -> void:
	var list := battle.own_wing()
	list.sort_custom(func(a: Ship, b: Ship) -> bool: return a.weight() > b.weight())
	_say("Welches Schiff?")
	options.clear()
	for s: Ship in list.slice(from, from + 7):
		_add("%s, Rumpf %d %%" % [_enemy_name(s), int(100.0 * s.hull / s.max_hull)], call_ship.bind(s))
	if list.size() > from + 7:
		_add("Weitere ...", _pick_own.bind(from + 7))
	_add("Zurück", _own)


func call_ship(s: Ship) -> void:
	if s.state != Ship.St.ACTIVE:
		return
	contact = OWN
	one_ship = s
	who = "%s · %s" % [s.ship_name, s.spec.label]
	face = "funk"
	color = Battle.CREW.funk[1]
	options.clear()
	_say("Hier %s. Rumpf %d %%, Schilde %d %%. Ihr Befehl?" % [s.ship_name, int(100.0 * s.hull / s.max_hull), int(100.0 * s.shield_ratio())])
	var one: Array[Ship] = [s]
	var t := battle.flagship.target
	if t and t.alive():
		_add("Greif mit mir die %s an." % t.ship_name, _order.bind(one, "angriff", t))
		_add("Flankiere die %s." % t.ship_name, _order.bind(one, "flanke", t))
	_add("Übernimm ein anderes Ziel ...", _pick_enemy.bind("Welches Schiff?", func(e: Ship) -> void: _order(one, "angriff", e), call_ship.bind(s)))
	for i in s.abilities.size():
		if s.abilities[i].cd <= 0.0:
			_add(("%s zurückrufen!" if battle.squadron_of(s, s.abilities[i].id) else "%s einsetzen!") % ShipDB.ABILITIES[s.abilities[i].id].label, _ability.bind(s, i))
	_add("Position und Kurs ...", _positions.bind(one, call_ship.bind(s)))
	var c := battle.open_slot()
	if c:
		_add("Du wirst befördert und übernimmst den Verband.", func() -> void:
			close()
			battle.succeed(c, s))
	_add("Zurück", _own)


func _positions(list: Array[Ship], back: Callable) -> void:
	_say("Wohin?")
	options.clear()
	_add("Bleibt in Formation.", _order.bind(list, "folgen"))
	_add("Gebt mir Deckung.", _order.bind(list, "decken"))
	_add("Geht in Deckung und ladet die Schilde.", _order.bind(list, "deckung"))
	_add("Haltet die Position.", _order.bind(list, "halten"))
	_add("Zieht euch zurück.", _order.bind(list, "rueckzug"))
	_add("Zurück", back)


## Auswahl eines Teils: ganze Arten wie "Geschütztürme", dazu die Schwachstelle. then bekommt Art und Teil.
func _pick_part(t: Ship, then: Callable, back: Callable) -> void:
	_say("Worauf genau?")
	options.clear()
	if t.weak_known and t.part_up(t.weak_sub):
		_add("%s, ihre Schwachstelle" % t.part_label(t.weak_sub), then.bind(t.parts[t.weak_sub].kind, t.weak_sub))
	for kind: String in ShipDB.PARTS:
		if not options.is_empty() and t.weak_known and t.part_up(t.weak_sub) and t.parts[t.weak_sub].kind == kind:
			continue              # steht als Schwachstelle schon oben
		var n := 0
		var up := 0
		for id: String in t.parts:
			if t.parts[id].kind == kind:
				n += 1
				up += int(t.part_up(id))
		if up > 0:
			_add("%s%s" % [ShipDB.PARTS[kind].many, ", %d von %d intakt" % [up, n] if n > 1 else ""], then.bind(kind, ""))
	if options.size() < 8:
		_add("Nur auf den Rumpf", then.bind("rumpf", ""))
	_add("Zurück", back)


# bind() hängt an: erst die gewählte Art und das Teil, dann Schiffe und Ziel
func _order_part(kind: String, sub: String, list: Array[Ship], t: Ship) -> void:
	close()
	battle.order_ships(list, "angriff", t)
	battle.order_parts(list, t, kind, sub)


func _ability(s: Ship, i: int) -> void:
	close()
	battle.use_ability(s, i)


func _captain_report(n: int) -> void:
	var c := battle.captains[n - 1]
	var s := c.ship
	var bad := s.hull < s.max_hull * 0.5
	var state := c.line("status_bad" if bad else "status_good", [])
	var plan := c.suggest()
	_say("%s Rumpf %d %%, Schilde %d %%. %s" % [state, int(100.0 * s.hull / s.max_hull), int(100.0 * s.shield_ratio()), plan.text])
	options.clear()
	_add("Einverstanden, mach das.", func() -> void:
		c.trust = minf(1.0, c.trust + 0.05)
		_order([s] as Array[Ship], plan.type, plan.target))
	_add("Nein, mach weiter wie bisher.", close)
	_add("Zurück", _captain.bind(n))


# --- Brückencrew ----------------------------------------------------------------

func _crew(n: int) -> void:
	contact = n
	var post: String = CREW_CONTACTS[n]
	options.clear()
	if post == "alle":
		_all()
		return
	face = post
	who = Battle.CREW[post][0]
	color = Battle.CREW[post][1]
	match post:
		"steuer": _helm()
		"waffen": _gunner()
		"sensorik": _sensors()


func _helm() -> void:
	var f := battle.flagship
	_say("Welcher Kurs, Admiral?")
	var t := f.target
	var goal := "die %s" % t.ship_name if t and t.alive() else "den Feind"
	_add("Ran an %s und Breitseite zeigen." % goal, _set_helm.bind("auto", "Aye, Angriffskurs liegt an."))
	if t and t.alive():
		_add("Bringen Sie uns hinter die %s." % t.ship_name, _set_helm.bind("heck", "Aye, wir setzen uns an ihr Heck."))
	_add("Halten Sie Abstand, außer Reichweite ihrer Blaster.", _set_helm.bind("abstand", "Aye, wir gehen auf Abstand."))
	_add("Drehen Sie die stärksten Schilde zum Feind.", _set_helm.bind("schilde", "Aye, frische Seite zum Feind."))
	_add("In Deckung, hinter das nächste Hindernis.", _helm_cover)
	_add("Maschinen stopp.", _set_helm.bind("halt", "Maschinen stehen."))


func _set_helm(mode: String, reply: String) -> void:
	battle.flagship.helm = mode
	close()
	battle.crew("steuer", reply)


func _helm_cover() -> void:
	var f := battle.flagship
	var e := battle.nearest_enemy(f)
	var p := battle.terrain.cover(f.position, e.position if e else f.position + f.forward() * 3000.0, f.length * 0.5)
	if p == Vector3.INF:
		close()
		battle.crew("steuer", "Hier gibt es keine Deckung, Admiral.")
		return
	f.helm_pos = p
	_set_helm("deckung", "Aye, wir gehen in Deckung.")


func _gunner() -> void:
	var f := battle.flagship
	var t := f.target
	_say("Wir feuern auf die %s. Neues Ziel?" % t.ship_name if t and t.alive() else "Geschütze bereit. Auf wen feuern wir?")
	var best := battle.best_target()
	if best and best != t:
		_add("Ihre Empfehlung? Die %s? Feuer frei!" % best.ship_name, _target.bind(best))
	_add("Ein bestimmtes Ziel ...", _pick_enemy.bind("Auf wen?", _target, _crew.bind(7)))
	for i in f.abilities.size():
		var id: String = f.abilities[i].id
		var label: String = ShipDB.ABILITIES[id].label
		if battle.squadron_of(f, id):
			label += " zurückrufen"
		if f.abilities[i].cd <= 0.0:
			_add("%s!" % label, _ability.bind(f, i))
	if t and t.alive() and not t.parts.is_empty():
		_add("Zielen Sie auf einzelne Teile ...", _pick_part.bind(t, _target_part, _crew.bind(7)))


func _target(e: Ship) -> void:
	close()
	battle.set_target(e)


func _target_part(kind: String, sub: String) -> void:
	close()
	battle.flagship.give_part_order(kind, sub)
	battle.crew("waffen", "Verstanden, wir zielen auf: %s." % ("Rumpf" if kind == "rumpf" else ShipDB.PARTS[kind].many))


func _sensors() -> void:
	var foes := battle.enemies_of(0)
	var hurt := foes.filter(func(e: Ship) -> bool: return e.hull < e.max_hull * 0.5)
	var wings := 0
	for q in battle.squadrons:
		if q.side == 1:
			wings += 1
	var t := "%d Feindschiffe" % foes.size() if foes.size() != 1 else "Ein Feindschiff"
	t += ", %s schwer beschädigt." % ("keines" if hurt.is_empty() else ("eines" if hurt.size() == 1 else str(hurt.size())))
	if wings > 0:
		t += " %s in der Luft." % ("Eine Feindstaffel" if wings == 1 else "%d Feindstaffeln" % wings)
	_say(t + " Was brauchen Sie?")
	_add("Was schlagen Sie vor?", _plan)
	_add("Suchen Sie eine Schwachstelle ...", _pick_enemy.bind("Welches Schiff soll ich abtasten?", _scan, _crew.bind(8)))


func _scan(e: Ship) -> void:
	close()
	if e.weak_known:
		battle.crew("sensorik", "Ist schon bekannt: %s der %s." % [e.part_label(e.weak_sub), e.ship_name])
		return
	battle.crew("sensorik", "Ich taste die %s ab. Geben Sie mir acht Sekunden." % e.ship_name)
	battle.after(8.0, battle.reveal_weakness.bind(e))


## Die Sensorik schlägt einen Plan für den ganzen Verband vor.
func _plan() -> void:
	var t := battle.best_target()
	if t == null:
		_say("Keine Feinde mehr auf dem Schirm.")
		return
	var flankers: Array[Ship] = []
	var line: Array[Ship] = []
	for s in battle.subordinates():
		if s.role == "fregatte":
			flankers.append(s)
		else:
			line.append(s)
	var why := "ist schon angeschlagen" if t.hull < t.max_hull * 0.7 else ("versorgt die anderen" if t.role == "hilfe" else
		("schickt uns Jäger auf den Hals" if t.role == "traeger" else "steht am günstigsten"))
	var s := "Die %s %s. Alle bündeln das Feuer auf sie" % [t.ship_name, why]
	if not flankers.is_empty():
		s += ", %s" % ("%s flankiert" % flankers[0].ship_name if flankers.size() == 1 else "%d Fregatten flankieren" % flankers.size())
	_say(s + ". Ausführen?")
	options.clear()
	_add("Guter Plan. Ausführen!", func() -> void:
		close()
		battle.set_target(t, false)
		battle.flagship.helm = "auto"
		battle.order_ships(line, "angriff", t)
		battle.order_ships(flankers, "flanke", t, Vector3.ZERO, line.is_empty()))
	_add("Nein, noch nicht.", close)
	_add("Zurück", _crew.bind(8))


func _all() -> void:
	face = "funk"
	who = Battle.CREW.funk[0]
	color = Battle.CREW.funk[1]
	_say("Kanal an alle Schiffe ist offen.")
	var all := battle.subordinates()
	var t := battle.flagship.target
	if not all.is_empty():
		if t and t.alive():
			_add("Alle Schiffe: Greift die %s an!" % t.ship_name, _order.bind(all, "angriff", t))
			if not t.parts.is_empty():
				_add("Alle Schiffe: Zielt auf einzelne Teile ...", _pick_part.bind(t, _all_part.bind(all, t), _crew.bind(9)))
		_add("Alle Schiffe: Freie Hand, Angriff!", _order.bind(all, "frei"))
		_add("Alle Schiffe: In Formation zu mir.", _order.bind(all, "folgen"))
		_add("Alle Schiffe: Position und Kurs ...", _positions.bind(all, _crew.bind(9)))
	for id: String in battle.groups:
		if battle.groups[id].state == "bereit" and not battle.group_ships(id).is_empty():
			_add("Eingriffsgruppe %s: Sprung jetzt!" % Battle.GROUP_LABEL[id], func() -> void:
				close()
				battle.call_group(id))
	if options.is_empty():
		_say("Es antwortet niemand mehr, Admiral.")
		_add("Verstanden.", close)


func _all_part(kind: String, sub: String, all: Array[Ship], t: Ship) -> void:
	_order_part(kind, sub, all, t)
	battle.flagship.give_part_order(kind, sub)


# --- Staffeln -------------------------------------------------------------------

func _wing(n: int) -> void:
	contact = n
	squad = battle.own_squadrons()[n - 10]
	var q := squad
	who = "%s · %s" % [q.call_sign, ShipDB.SQUADRON_LABEL[q.kind]]
	face = q.call_sign
	color = q.color
	options.clear()
	_say("Hier %s, %d Maschinen. Was liegt an?" % [q.call_sign, q.crafts.size()])
	var t := battle.flagship.target
	if t and t.alive():
		_add("Greift die %s an." % t.ship_name, _wing_order.bind("angriff", t))
	_add("Greift ein anderes Schiff an ...", _pick_enemy.bind("Welches?", func(e: Ship) -> void: _wing_order("angriff", e), _wing.bind(n)))
	if q.kind != "bomber":
		_add("Jagt ihre Staffeln.", _wing_order.bind("jagd", null))
	_add("Schützt mein Schiff.", _wing_order.bind("schutz", battle.flagship))
	_add("Zurück in den Hangar, reparieren.", _wing_order.bind("zurueck", null))


func _wing_order(mode: String, t: Ship) -> void:
	close()
	battle.order_squadron(squad, mode, t)
