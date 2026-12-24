class_name DiplomacyUi
## Diplomatiefenster und Ereignisfenster der Brücke. ui ist die Oberfläche, in der sie erscheinen.

const WIDTH := 860.0


static func panel(ui: HubUi) -> Control:
	var g := ui.hub.galaxy
	var list: Array = []
	for id: String in g.empires:
		if id != g.player:
			list.append(_empire(ui, id))
	if not g.powers.is_empty():
		list.append(UiKit.label("Kleinere Mächte", 21, UiKit.BLUE, true))
		list.append(UiKit.wrap("Geschenke und Handel verbessern die Beziehung. Nach %s Handel und ab Beziehung %+d verbünden sie sich mit dir: Dann gelten ihre Vorteile für dein Reich, sie ziehen mit dir in den Krieg und ihre Systeme zählen für deinen Sieg." % [
			GalaxyDB.turns_text(PowersDB.ALLY_TRADE_TURNS), int(PowersDB.ALLY_VALUE)], WIDTH, 15, UiKit.DIM))
		for id: String in g.powers:
			list.append(_power(ui, id))
	return UiKit.column(list, 8)


static func _gone(id: String) -> Control:
	return UiKit.card(UiKit.label(GalaxyDB.empire_name(id) + ": untergegangen", 17, UiKit.DIM))


static func _actions(ui: HubUi, id: String, acts: Array, width: float) -> Control:
	var box := HFlowContainer.new()
	box.custom_minimum_size.x = width
	for a: Array in acts:
		box.add_child(UiKit.button(a[1], func() -> void:
			ui.hub.galaxy.propose(id, a[0])
			ui.rebuild(), a[2], ui.hub.galaxy.proposal_problem(ui.hub.galaxy.player, id, a[0]), false, 14))
	return box


static func _mood(state: String, color: Color, value: float, extra: Array) -> Control:
	var c := UiKit.level_color((value + 100.0) / 200.0)
	return UiKit.wide(UiKit.column([UiKit.label(state, 17, color, true), UiKit.label("Beziehung %+d" % int(value), 15, c), UiKit.bar((value + 100.0) / 200.0, c, 200)] + extra, 4), 220)


static func _trade_text(t: Dictionary) -> String:
	var parts: Array[String] = []
	for r: String in t:
		parts.append("%+d %s" % [int(t[r]), GalaxyDB.RES_LABEL[r]])
	return ", ".join(parts)


static func _empire(ui: HubUi, id: String) -> Control:
	var g := ui.hub.galaxy
	if not g.empires[id].alive:
		return _gone(id)
	var c := GalaxyDB.empire_color(id)
	var r := g.rel(g.player, id)
	var war: bool = r.status == "krieg"
	var truce: bool = r.status == "waffenruhe"
	var trade := Diplomacy.trades(g, g.player, id)
	var ratio := g.empire_power(id) / maxf(1.0, g.empire_power(g.player))
	var strength := "viel schwächer" if ratio < 0.5 else ("schwächer" if ratio < 0.85 else ("etwa gleich stark" if ratio < 1.2 else ("stärker" if ratio < 2.0 else "viel stärker")))
	var friends: Array = Diplomacy.allies(g, id).map(func(o: String) -> String: return ShipDB.FACTIONS[o].short)
	var state: String = Galaxy.STATUS_LABEL[r.status]
	if war:
		state += ", %s" % ("du liegst vorn" if g.war_score(g.player, id) > 8.0 else ("du liegst zurück" if g.war_score(g.player, id) < -8.0 else "ausgeglichen"))
	var info := UiKit.wide(UiKit.column([UiKit.label(GalaxyDB.empire_name(id), 20, c, true),
		UiKit.label("%d Systeme, Flotte %s" % [g.systems_of(id).size(), strength], 15, UiKit.DIM),
		UiKit.wrap("Verbündet mit: " + ", ".join(friends) if not friends.is_empty() else "Hat keine Verbündeten", 290, 15, UiKit.DIM)], 3), 300)
	var extra: Array = []
	if truce:
		extra.append(UiKit.label("Noch %s" % GalaxyDB.turns_text(maxi(1, int(r.until) - g.turn)), 15, UiKit.WARN))
	if trade:
		extra.append(UiKit.label("Handel: %s" % _trade_text(Diplomacy.trade_with(g, g.player, id)), 15, UiKit.GOOD))
	var mood := _mood(state, UiKit.BAD if war else (UiKit.WARN if truce else (UiKit.GOOD if r.status != "frieden" else UiKit.TEXT)), float(r.value), extra)
	var acts: Array = []
	if war:
		acts = [["waffenruhe", "Waffenstillstand", "%s ohne Kämpfe. Danach geht der Krieg weiter, wenn ihr keinen Frieden schließt." % GalaxyDB.turns_text(PowersDB.TRUCE_TURNS)],
			["frieden", "Frieden anbieten", "Eroberte Systeme behält, wer sie hält."]]
	elif truce:
		acts = [["frieden", "Frieden anbieten", "Eroberte Systeme behält, wer sie hält."], ["krieg", "Waffenstillstand brechen", "Vertragsbruch schadet deinem Ruf bei allen."],
			["geschenk", "Geschenk", "100 Credits für bessere Beziehungen."]]
	else:
		acts = [["krieg", "Krieg erklären", "Verbündete des Gegners treten bei. Vertragsbruch schadet deinem Ruf."],
			["handel_ende", "Handel beenden", ""] if trade else ["handel", "Handelsabkommen", "Bringt euch beiden Credits: %s je Runde." % _trade_text(Diplomacy.trade_with(g, g.player, id))],
			["pakt", "Nichtangriffspakt", "Verbessert die Beziehung mit der Zeit."], ["geschenk", "Geschenk", "100 Credits für bessere Beziehungen."]]
		if g.empires.size() > 2:          # zu zweit gäbe es mit einem Bündnis keinen Gegner mehr
			acts.append(["buendnis", "Bündnis", "Ihr steht euch bei und dürft durch beide Gebiete fliegen."])
		if r.status in ["pakt", "buendnis"]:
			acts.append(["kuendigen", "Vertrag kündigen", ""])
	return UiKit.card(UiKit.column([ui._ruler(id, GalaxyDB.ruler(id).lines[r.status], WIDTH), UiKit.row([info, mood, _actions(ui, id, acts, 330)], 14)], 12), Color(c, 0.5 if war else 0.25))


static func _power(ui: HubUi, id: String) -> Control:
	var g := ui.hub.galaxy
	if not g.powers[id].alive:
		return _gone(id)
	var c := GalaxyDB.empire_color(id)
	var data: Dictionary = PowersDB.POWERS[id]
	var r := g.rel(g.player, id)
	var trade := Diplomacy.trades(g, g.player, id)
	var ally := Diplomacy.ally_of(g, id)
	var war: bool = r.status == "krieg"
	var allied := ally == g.player
	var words: String = data.ruler.lines["krieg" if war else ("buendnis" if allied else ("fremd" if ally != "" else ("handel" if trade else "frieden")))]
	var info: Array = [UiKit.row([UiKit.label(GalaxyDB.empire_name(id), 19, c, true), UiKit.button("Zeigen", ui.hub.show_system.bind(Diplomacy.home(g, id)), "", "", false, 13)], 10),
		UiKit.wrap(data.text, 295, 14, UiKit.DIM),
		UiKit.label("Handel: %s" % _trade_text(data.trade), 14, UiKit.GOOD if trade else UiKit.TEXT),
		UiKit.wrap("Bündnis: %s" % data.perk_text, 295, 14, UiKit.GOOD if allied else UiKit.TEXT)]
	var state := "Krieg" if war else ("Verbündet" if allied else ("Handelspartner" if trade else "Neutral"))
	var extra: Array = []
	for e: String in g.empires:
		if e == g.player or not g.empires[e].alive:
			continue
		var q := g.rel(e, id)
		var how := "verbündet" if q.status == "buendnis" else ("Krieg" if q.status == "krieg" else ("Handel" if Diplomacy.trades(g, e, id) else "neutral"))
		extra.append(UiKit.label("%s: %s, %+d" % [ShipDB.FACTIONS[e].short, how, int(q.value)], 14, Color(GalaxyDB.empire_color(e), 0.9)))
	var acts: Array = []
	if war:
		acts = [["frieden", "Frieden anbieten", "Danach seid ihr wieder neutral."]]
	else:
		acts = [["geschenk", "Geschenk", "%d Credits, Beziehung +10." % int(PowersDB.GIFT)],
			["handel_ende", "Handel beenden", "Beziehung -10."] if trade else ["handel", "Handelsabkommen", "%s je Runde, und die Beziehung wächst." % _trade_text(data.trade)]]
		if allied:
			acts.append_array([["verstaerkung", "Verstärkung anfordern", "Zwei Schiffe für dich an der Hauptstadt. Beziehung -6."], ["kuendigen", "Bündnis auflösen", "Beziehung -30."]])
		else:
			acts.append_array([["buendnis", "Bündnis", data.perk_text + ". Sie ziehen mit dir in den Krieg."], ["krieg", "Krieg erklären", "Danach kannst du ihr System erobern. Die anderen kleineren Mächte nehmen es dir übel."]])
	return UiKit.card(UiKit.column([ui._ruler(id, words, WIDTH, 72.0), UiKit.row([UiKit.wide(UiKit.column(info, 3), 300),
		_mood(state, UiKit.BAD if war else (UiKit.GOOD if allied or trade else UiKit.TEXT), float(r.value), extra), _actions(ui, id, acts, 330)], 14)], 10), Color(c, 0.5 if war or allied else 0.25))


## Befristete Folgen für die Übersicht des Reichs, leer ohne laufende.
static func effects(ui: HubUi) -> Array:
	var g := ui.hub.galaxy
	var list: Array = []
	for e: Dictionary in g.effects:
		if e.owner != g.player:
			continue
		var what := "Alle Flotten sichtbar"
		if e.what == "ertrag":
			what = "Ertrag von %s %+d %%" % [g.systems[e.sys].name, roundi(float(e.value) * 100.0)]
		elif e.what != "sicht":
			what = "%s %+d %%" % [GalaxyEvents.BONUS_LABEL[e.what], roundi(float(e.value) * 100.0)]
		list.append(UiKit.label("%s, noch %s (%s)" % [what, GalaxyDB.turns_text(int(e.until) - g.turn), e.label], 15, UiKit.GOOD if float(e.value) > 0.0 else UiKit.WARN))
	return [UiKit.card(UiKit.column(list, 2))] if not list.is_empty() else []


# --- Ereignisse ---------------------------------------------------------------------

const SPEAKERS := {"funk": "Funkoffizier", "sensorik": "Sensoroffizier", "technik": "Chefingenieur", "waffen": "Waffenoffizier"}


static func event(ui: HubUi) -> Control:
	var g := ui.hub.galaxy
	if g.event.is_empty():
		return UiKit.label("")
	var width := 640.0
	var info := GalaxyEvents.info(g)
	var done := GalaxyEvents.answered(g)
	var words: String = g.event.text if done else GalaxyEvents.fill(g, info.text)
	var items: Array = []
	var who: String = {"macht": g.event.macht, "reich": g.event.reich, "reich_selbst": g.player}.get(info.speaker, "")
	if who != "":
		items.append(ui._ruler(who, words, width, 120.0))
	else:
		Portrait.crew_faction = g.player
		items.append(UiKit.row([ui._face(info.speaker, 120.0, GalaxyDB.empire_color(g.player)),
			UiKit.column([UiKit.label(SPEAKERS[info.speaker], 16, UiKit.DIM), UiKit.wrap(words, width - 132.0, 17)], 4)], 12))
	if done:
		for line: String in g.event.lines:
			items.append(UiKit.label(line, 17, UiKit.WARN))
		items.append(ui._big("Weiter (Eingabe)", ui.event_close))
	else:
		for i in info.choices.size():
			items.append(_choice(ui, i, info.choices[i], width))
	return ui._window(GalaxyEvents.fill(g, info.title), UiKit.column(items, 12), Callable(), 760.0)


static func _choice(ui: HubUi, i: int, c: Dictionary, width: float) -> Control:
	var g := ui.hub.galaxy
	var problem := GalaxyEvents.problem(g, i)
	var price := GalaxyEvents.cost(g, i)
	var b := UiKit.button("%d   %s" % [i + 1, GalaxyEvents.fill(g, c.label)], ui.event_choose.bind(i), "", problem, false, 18)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(width, 42)
	var line: Array = [UiKit.wide(UiKit.wrap(GalaxyEvents.fill(g, c.info), width - 230.0, 15, UiKit.DIM))]
	if not price.is_empty():
		line.append(UiKit.label("Kostet %s" % GalaxyDB.cost_text(price), 15, UiKit.BAD if problem != "" else UiKit.WARN))
	return UiKit.column([b, UiKit.row(line, 10)], 3)
