class_name Captain
extends RefCounted
## Verhalten eines Kommandanten: Er führt seinen Verband selbst, nimmt Befehle an, meldet sich und bittet um Erlaubnis.

var id := ""
var face := ""            # Porträt, bei doppelter Persönlichkeit ein eigenes
var data: Dictionary
var ship: Ship
var battle: Battle
var trust := 0.5          # steigt und fällt mit deinen Entscheidungen
var said := {}            # einmalige Meldungen
var idle_time := 0.0
var retreat_cd := 0.0
var scan_time := 0.0
var talk_cd := 0.0
var refused_retreat := false
var protect_asked := false
var denied_retreat := 0
var info: Dictionary      # Stufe, Fertigkeiten und Name, siehe CommanderDB
var earned := 0           # Erfahrung durch Abschüsse seines Verbands
var plan := "frei"        # Auftrag aus dem Aufmarsch: frei, flanke, nah, halten
var mandate := ""         # Befehl des Admirals, solange er gilt. Leer: Er führt selbst.
var think_cd := 0.0
var goal: Ship            # Ziel seines Verbands
const PLANS := {"frei": "Führt selbst", "flanke": "Über die Flanke", "nah": "Bleibt bei dir", "halten": "Hält Stellung"}


## c: Eintrag aus CommanderDB.
func _init(c: Dictionary, s: Ship, b: Battle) -> void:
	info = c
	id = c.persona
	data = CaptainDB.CAPTAINS[id].duplicate()
	face = id if data.name == c.name else str(c.name)
	data.name = c.name
	ship = s
	battle = b
	trust = c.trust
	scan_time = randf_range(-12.0, 6.0)


func line(key: String, args: Array = []) -> String:
	var lines: Dictionary = data.lines
	if not lines.has(key):
		return ""
	var options: Array = lines[key]
	var text: String = options[randi() % options.size()]
	text = text.replace(data.home, ship.ship_name)
	return text % args if "%s" in text else text


func say(key: String, args: Array = [], urgent := false) -> void:
	if not urgent and (talk_cd > 0.0 or not battle.may_chat()):
		return
	var text := line(key, args)
	if text == "":
		return
	talk_cd = 45.0
	battle.radio.emit(speaker(), text, data.color)


func speaker() -> String:
	return "%s · %s" % [data.name, ship.ship_name]


func ask(key: String, args: Array, yes_label: String, no_label: String, yes: Callable, no: Callable) -> bool:
	return battle.ask(self, line(key, args), yes_label, no_label, yes, no, key == "retreat")


func step(dt: float) -> void:
	talk_cd -= dt
	retreat_cd -= dt
	if ship.state != Ship.St.ACTIVE or ship.order.type == "rueckzug":
		return
	_check_hull()
	think_cd -= dt
	if think_cd <= 0.0 and self in battle.captains:
		think_cd = randf_range(2.5, 4.5)
		_think()
	_check_scan(dt)
	_check_idle(dt)
	_check_protect()


## Setzt den Auftrag aus dem Aufmarsch um.
func begin() -> void:
	mandate = {"nah": "folgen", "halten": "halten"}.get(plan, "")
	if mandate != "" and ship.state == Ship.St.ACTIVE:
		battle.order_wing(ship, mandate)


## Eigene Führung: Ziel wählen, Schiffe nach ihrer Rolle einsetzen, Angeschlagene aus dem Feuer nehmen.
func _think() -> void:
	var list := battle.wing(ship).filter(func(s: Ship) -> bool: return s.state == Ship.St.ACTIVE)
	if mandate in ["angriff", "flanke"]:
		if ship.target and ship.target.alive() and ship.order.type in ["angriff", "flanke"]:
			_save_wounded(list)
			return
		mandate = ""                   # Ziel erledigt, ab jetzt wieder nach eigenem Ermessen
	if mandate != "":
		return
	var e := battle.nearest_enemy(ship)
	if e == null:
		return
	if not battle.engaged and battle.time < 45.0 and ship.distance_to(e) > 3000.0 and plan != "flanke" and ship.group == "":
		if ship.order.type != "folgen":
			battle.order_wing(ship, "folgen")          # gemeinsam anrücken
		return
	var fresh := goal == null or not goal.alive() or goal.hidden
	if fresh:
		var idea := suggest()
		goal = idea.target if idea.target else e
		var type: String = "flanke" if plan == "flanke" else idea.type
		plan = "frei"
		if type in ["rueckzug", "folgen"]:             # um Rückzug bittet er, er nimmt ihn sich nicht
			type = "angriff"
		ship.give_order(type, goal if type != "decken" else null)
	elif ship.order.type in ["folgen", "halten"]:
		ship.give_order("angriff", goal)
	for s: Ship in list:
		if not fresh and s.order.type in ["angriff", "flanke", "deckung"] and s.target and s.target.alive():
			continue
		var t := goal
		if s.role != "torpedo" and s.distance_to(goal) > 3200.0:
			t = battle.nearest_enemy(s)
		s.give_order("flanke" if s.role == "fregatte" and randf() < 0.1 + 0.3 * float(data.mut) else "angriff", t)
		if goal.weak_known and t == goal:
			s.give_part_order(goal.parts[goal.weak_sub].kind, goal.weak_sub)
	_save_wounded(list)


func _save_wounded(list: Array) -> void:
	for s: Ship in list:
		if s.order.type != "deckung" and s.hull < s.max_hull * (0.15 + 0.25 * float(data.vorsicht)) and s.shield_ratio() < 0.15 and s.working("schild") > 0.0 \
				and battle.time - s.order_since > 20.0 and battle.time < 700.0:
			s.give_order("deckung")


## Was er gerade tut, für die Anzeige.
func doing() -> String:
	if ship.order.type in ["angriff", "flanke"] and ship.target and ship.target.alive():
		return "%s %s" % ["Umgeht" if ship.order.type == "flanke" else "Greift an:", ship.target.ship_name]
	return Hud.ORDER_LABEL.get(ship.order.type, "")


## Vorschlag des Kapitäns, je nach Persönlichkeit: {text, type, target}
func suggest() -> Dictionary:
	var weakest: Ship = null
	var big: Ship = null
	for e in battle.enemies_of(0):
		if weakest == null or e.hull / e.max_hull + ship.distance_to(e) / 9000.0 < weakest.hull / weakest.max_hull + ship.distance_to(weakest) / 9000.0:
			weakest = e
		if e.role in ["traeger", "torpedo", "schlachtschiff"] and (big == null or ship.distance_to(e) < ship.distance_to(big)):
			big = e
	if weakest == null:
		return {"text": "Hier ist nichts mehr zu tun.", "type": "folgen", "target": null}
	if ship.hull < ship.max_hull * (0.15 + 0.35 * float(data.vorsicht)):
		return {"text": "Ich würde mich zurückziehen.", "type": "rueckzug", "target": null}
	if ship.role == "hilfe":
		return {"text": "Ich bleibe am besten dicht bei Ihnen und halte alle am Laufen.", "type": "decken", "target": null}
	if float(data.mut) > 0.7 and big:
		return {"text": "Lassen Sie mich der %s in die Flanke fallen." % big.ship_name, "type": "flanke", "target": big}
	if float(data.vorsicht) > 0.7:
		return {"text": "Ich würde bei Ihnen bleiben und Sie decken.", "type": "decken", "target": null}
	return {"text": "Die %s ist am leichtesten zu knacken. Ich würde sie übernehmen." % weakest.ship_name, "type": "angriff", "target": weakest}


func _check_hull() -> void:
	var h := ship.hull / ship.max_hull
	if h < 0.6 and not said.has("hull60"):
		said["hull60"] = true
		say("hull60")
	if h < 0.3 and not said.has("hull30"):
		said["hull30"] = true
		say("hull30", [], true)
	# Vorsichtige bitten früh um Rückzug, Draufgänger erst im letzten Moment.
	var limit: float = 0.15 + 0.4 * float(data.vorsicht)
	if h < limit and retreat_cd <= 0.0:
		retreat_cd = 100.0
		if denied_retreat > 0 and trust < 0.4 and data.lines.has("flee"):
			say("flee", [], true)
			battle.order_wing(ship, "rueckzug")
			return
		if not ask("retreat", [], "Rückzug erlaubt", "Position halten", _retreat_yes, _retreat_no):
			retreat_cd = 10.0


func _retreat_yes() -> void:
	trust = minf(1.0, trust + 0.15)
	say("ack", [], true)
	mandate = "rueckzug"
	battle.order_wing(ship, "rueckzug")


func _retreat_no() -> void:
	denied_retreat += 1
	if float(data.mut) < 0.9:
		trust = maxf(0.0, trust - 0.3 + 0.15 * float(data.loyal))
	say("retreat_no", [], true)


func _check_scan(dt: float) -> void:
	var t := ship.target
	if t == null or not t.alive() or t.weak_known or t.weak_sub == "" or ship.distance_to(t) > 2300.0:
		return
	scan_time += dt * (1.5 if id == "okafor" else 1.0)
	if scan_time < 48.0:
		return
	scan_time = randf_range(-14.0, 0.0)
	t.weak_known = true
	var sub := t.part_label(t.weak_sub)
	if not ask("weak", [sub, t.ship_name], "Alle Schiffe: Feuer bündeln", "Ziele beibehalten",
			battle.focus_all.bind(t), Callable()):
		say("weak", [sub, t.ship_name])


func _check_idle(dt: float) -> void:
	if mandate not in ["folgen", "halten", "bewegen"] or ship.order.type not in ["folgen", "halten"] or said.has("idle"):
		idle_time = 0.0
		return
	var e := battle.nearest_enemy(ship)
	if e == null or ship.distance_to(e) > 2100.0:
		return
	idle_time += dt
	var patience: float = 34.0 - 24.0 * float(data.mut)
	if idle_time < patience:
		return
	idle_time = -40.0
	if ask("idle", [], "Angriff freigegeben", "In Formation bleiben", _idle_yes, _idle_no):
		said["idle"] = true


func _idle_yes() -> void:
	trust = minf(1.0, trust + 0.05)
	say("ack", [], true)
	_go_free()


## Wieder auf eigene Faust, sofort.
func _go_free() -> void:
	mandate = ""
	goal = null
	think_cd = 0.0


func _idle_no() -> void:
	say("idle_no", [], true)
	if data.lines.has("disobey") and randf() > trust:
		battle.after(9.0, _disobey)


func _disobey() -> void:
	if ship.state == Ship.St.ACTIVE and ship.order.type in ["folgen", "halten"]:
		say("disobey", [], true)
		_go_free()


func _check_protect() -> void:
	var f := battle.flagship
	if protect_asked or f.state != Ship.St.ACTIVE or ship.hull < ship.max_hull * 0.6:
		return
	if f.hull > f.max_hull * 0.6 or randf() > 0.004 * (float(data.loyal) + float(data.mut)):
		return
	if ask("protect", [], "Ja, gib mir Deckung", "Nein, bleib auf Position",
			func() -> void:
				say("ack", [], true)
				mandate = "decken"
				battle.order_wing(ship, "decken"),
			Callable()):
		for c: Captain in battle.captains:
			c.protect_asked = true


## Gibt false zurück, wenn der Kapitän den Befehl (noch) verweigert.
func accept_order(type: String) -> bool:
	if type == "rueckzug" and data.lines.has("refuse") and not refused_retreat and ship.hull > ship.max_hull * 0.12:
		refused_retreat = true
		say("refuse", [], true)
		battle.after(12.0, func() -> void:
			if ship.state == Ship.St.ACTIVE:
				battle.order_wing(ship, "rueckzug"))
		return false
	idle_time = 0.0
	if type == "frei":
		_go_free()
	else:
		mandate = type
	return true


func on_shield_down(facing: int) -> void:
	say("shield", [ShipDB.FACING_LABEL[facing]])


func on_sub_down(sub: String) -> void:
	if ship.parts[sub].kind not in ["laser", "kanone"]:
		say("sub", [ship.part_label(sub)])
