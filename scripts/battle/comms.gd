class_name Comms
extends RefCounted
## Gespräche von der Brücke aus. Man ruft jemanden (Ziffer), bekommt eine Antwort und
## wählt, was man sagt. Alle Befehle der Brücke laufen hier durch.
##
## Kontakte: Kapitäne sind 1 bis 5, danach folgen Steuer, Waffen, Sensorik und "alle Schiffe".

const CREW_CONTACTS := {6: "steuer", 7: "waffen", 8: "sensorik", 9: "alle"}

var battle: Battle
var contact := 0               # 0: kein Gespräch
var who := ""                  # Name des Gegenübers
var face := ""                 # Porträt
var color := Color.WHITE
var text := ""                 # was das Gegenüber sagt
var options: Array[Dictionary] = []   # {label, call}
var talk := 0.0                # Restzeit, in der sich der Mund bewegt


func _init(b: Battle) -> void:
	battle = b


func open(n: int) -> void:
	if n >= 1 and n <= 5:
		if n > battle.captains.size():
			return
		_captain(n)
	elif CREW_CONTACTS.has(n):
		_crew(n)
	battle.sound.ui("call")


func close() -> void:
	contact = 0
	options.clear()


func choose(i: int) -> void:
	if i < 0 or i >= options.size():
		return
	var what: Callable = options[i].call
	battle.sound.ui("order")
	what.call()


func step(dt: float) -> void:
	talk = maxf(0.0, talk - dt)
	if contact >= 1 and contact <= 5:
		var s := battle.captains[contact - 1].ship
		if s.state in [Ship.St.DEAD, Ship.St.GONE, Ship.St.JUMP_OUT]:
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
	var list := battle.enemies_of(0)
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


# --- Kapitäne -----------------------------------------------------------------

func _captain(n: int) -> void:
	contact = n
	var c := battle.captains[n - 1]
	var s := c.ship
	who = c.speaker()
	face = c.id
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
	var t := battle.flagship.target
	var has := t != null and t.alive()
	if has:
		_add("Greif mit mir die %s an." % t.ship_name, _order.bind(one, "angriff", t))
		_add("Flankiere die %s." % t.ship_name, _order.bind(one, "flanke", t))
	_add("Übernimm ein anderes Ziel ...", _pick_enemy.bind("Welches Schiff?", func(e: Ship) -> void: _order(one, "angriff", e), _captain.bind(n)))
	for i in s.abilities.size():
		var a := s.abilities[i]
		if a.cd <= 0.0:
			_add("%s einsetzen!" % ShipDB.ABILITIES[a.id].label, _ability.bind(s, i))
	_add("Bleib in Formation.", _order.bind(one, "folgen"))
	_add("Gib mir Deckung.", _order.bind(one, "decken"))
	_add("Wie ist die Lage? Was schlägst du vor?", _captain_report.bind(n))
	_add("Zieh dich zurück.", _order.bind(one, "rueckzug"))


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
	_add("Halten Sie Abstand, außer Reichweite ihrer Blaster.", _set_helm.bind("abstand", "Aye, wir gehen auf Abstand."))
	_add("Drehen Sie die stärksten Schilde zum Feind.", _set_helm.bind("schilde", "Aye, frische Seite zum Feind."))
	_add("Maschinen stopp.", _set_helm.bind("halt", "Maschinen stehen."))


func _set_helm(mode: String, reply: String) -> void:
	battle.flagship.helm = mode
	close()
	battle.crew("steuer", reply)


func _gunner() -> void:
	var f := battle.flagship
	var t := f.target
	_say("Wir feuern auf die %s. Neues Ziel?" % t.ship_name if t and t.alive() else "Geschütze bereit. Auf wen feuern wir?")
	var best := battle.best_target()
	if best and best != t:
		_add("Ihre Empfehlung? Die %s? Feuer frei!" % best.ship_name, _target.bind(best))
	_add("Ein bestimmtes Ziel ...", _pick_enemy.bind("Auf wen?", _target, _crew.bind(7)))
	for i in f.abilities.size():
		if f.abilities[i].cd <= 0.0:
			_add("%s!" % ShipDB.ABILITIES[f.abilities[i].id].label, _ability.bind(f, i))
	if t and t.alive():
		_add("Zielen Sie auf ein bestimmtes System ...", _pick_sub.bind(t))


func _target(e: Ship) -> void:
	close()
	battle.set_target(e)


func _pick_sub(t: Ship) -> void:
	_say("Worauf genau?")
	options.clear()
	for sub: String in [""] + ShipDB.SUBS:
		var label: String = ShipDB.SUB_LABEL[sub]
		if t.weak_known and sub == t.weak_sub:
			label += ", ihre Schwachstelle"
		_add(label, func() -> void:
			battle.flagship.target_sub = sub
			battle.flagship.sub_fixed = true
			close()
			battle.crew("waffen", "Verstanden, wir zielen auf: %s." % ShipDB.SUB_LABEL[sub]))
	_add("Zurück", _crew.bind(7))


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
		battle.crew("sensorik", "Ist schon bekannt: %s der %s." % [ShipDB.SUB_LABEL[e.weak_sub], e.ship_name])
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
	for c in battle.captains:
		if c.ship.state != Ship.St.ACTIVE:
			continue
		if c.ship.cls == "fregatte":
			flankers.append(c.ship)
		else:
			line.append(c.ship)
	var why := "ist schon angeschlagen" if t.hull < t.max_hull * 0.7 else ("versorgt die anderen" if t.cls == "reparaturschiff" else
		("schickt uns Jäger auf den Hals" if t.cls == "traeger" else "steht am günstigsten"))
	var s := "Die %s %s. Alle bündeln das Feuer auf sie" % [t.ship_name, why]
	if not flankers.is_empty():
		s += ", %s flankiert" % " und ".join(PackedStringArray(flankers.map(func(x: Ship) -> String: return x.ship_name)))
	_say(s + ". Ausführen?")
	options.clear()
	_add("Guter Plan. Ausführen!", func() -> void:
		close()
		battle.set_target(t, false)
		battle.flagship.helm = "auto"
		battle.order_ships(line, "angriff", t)
		battle.order_ships(flankers, "flanke", t)
		battle.crew("sensorik", "Plan ist an alle Schiffe übermittelt."))
	_add("Nein, noch nicht.", close)
	_add("Zurück", _crew.bind(8))


func _all() -> void:
	face = "funk"
	who = Battle.CREW.funk[0]
	color = Battle.CREW.funk[1]
	_say("Kanal an alle Schiffe ist offen.")
	var all: Array[Ship] = []
	for c in battle.captains:
		if c.ship.state == Ship.St.ACTIVE:
			all.append(c.ship)
	var t := battle.flagship.target
	if not all.is_empty():
		if t and t.alive():
			_add("Alle Schiffe: Greift die %s an!" % t.ship_name, _order.bind(all, "angriff", t))
		_add("Alle Schiffe: Freie Zielwahl, Angriff!", _free_attack.bind(all))
		_add("Alle Schiffe: In Formation zu mir.", _order.bind(all, "folgen"))
		_add("Alle Schiffe: Gebt mir Deckung.", _order.bind(all, "decken"))
	for id: String in battle.groups:
		if battle.groups[id].state == "bereit" and not battle.group_ships(id).is_empty():
			_add("Eingriffsgruppe %s: Sprung jetzt!" % Battle.GROUP_LABEL[id], func() -> void:
				close()
				battle.call_group(id))
	if options.is_empty():
		_say("Es antwortet niemand mehr, Admiral.")
		_add("Verstanden.", close)


func _free_attack(all: Array[Ship]) -> void:
	close()
	for s in all:
		var one: Array[Ship] = [s]
		battle.order_ships(one, "angriff", battle.pick_target(s), Vector3.ZERO, s == all[0])
