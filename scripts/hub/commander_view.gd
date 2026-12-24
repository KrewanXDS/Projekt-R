class_name CommanderView
## Fenster der Kommandanten: auswählen, Fertigkeiten vergeben, Flaggschiff wechseln, Schiffe befördern.

const WIDTH := 860.0

static var picking := ""          # Kommandant, der ein Schiff bekommt, oder NEW
const NEW := "+"


## Hologramm eines Kommandanten. Es ist dasselbe Gesicht wie in der Schlacht.
static func face(c: Dictionary, side: float) -> Control:
	var rect := ColorRect.new()
	rect.custom_minimum_size = Vector2(side, side)
	rect.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var who: Dictionary = CaptainDB.CAPTAINS[c.persona]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/portrait.gdshader")
	m.set_shader_parameter("fade", 1.0)
	Portrait.crew_faction = who.faction
	Portrait.apply(m, c.persona if who.name == c.name else c.name, who.color)
	rect.material = m
	return rect


static func build(hub: Hub) -> Control:
	var g := hub.galaxy
	if picking != "" and picking != NEW and g.commander(picking).is_empty():
		picking = ""
	if picking != "":
		return _picker(hub)
	var active := g.active_commanders()
	var list: Array = [UiKit.wrap("Neben deinem Mutterschiff führen bis zu %d Kommandanten eigene Verbände. Sie steigen durch Schlachten auf. Geht ihr Flaggschiff verloren, sterben sie." % CommanderDB.ACTIVE, WIDTH, 16, UiKit.DIM),
		UiKit.label("Im Einsatz: %d von %d" % [active.size(), CommanderDB.ACTIVE], 18, UiKit.BLUE, true)]
	for c: Dictionary in active:
		list.append(_card(hub, c))
	for i in CommanderDB.ACTIVE - active.size():
		list.append(UiKit.card(UiKit.row([UiKit.wide(UiKit.label("Freier Platz", 18, UiKit.WARN, true)),
			UiKit.button("Schiff befördern", _pick.bind(hub, NEW), "Der Offizier des gewählten Schiffs wird Kommandant.", "", false, 16)], 10), Color(UiKit.WARN, 0.4)))
	var reserve: Array = g.me().commanders.filter(func(c: Dictionary) -> bool: return c.ship < 0)
	if not reserve.is_empty():
		list.append(UiKit.label("Reserve", 18, UiKit.BLUE, true))
		for c: Dictionary in reserve:
			list.append(_card(hub, c))
	return UiKit.column(list, 9)


static func _pick(hub: Hub, what: String) -> void:
	picking = what
	hub.ui.rebuild()


static func _card(hub: Hub, c: Dictionary) -> Control:
	var g := hub.galaxy
	var who: Dictionary = CaptainDB.CAPTAINS[c.persona]
	var xp := "Höchste Stufe erreicht"
	if int(c.level) < CommanderDB.MAX_LEVEL:
		xp = "%d von %d Erfahrung" % [int(c.xp), CommanderDB.xp_for(int(c.level) + 1)]
	var info := UiKit.column([UiKit.label(c.name, 20, UiKit.TEXT, true), UiKit.label(who.trait, 15, UiKit.DIM),
		UiKit.label("Stufe %d" % int(c.level), 17, UiKit.WARN, true), UiKit.bar(CommanderDB.progress(c), UiKit.WARN, 200, 7), UiKit.label(xp, 14, UiKit.DIM),
		UiKit.label("Haltung: %s" % ("loyal" if c.trust > 0.7 else ("verlässlich" if c.trust > 0.3 else "verstimmt")), 14, UiKit.DIM)], 3)
	UiKit.wide(info, 215)
	var skills: Array = [UiKit.label("%d %s zu vergeben" % [int(c.points), "Punkt" if int(c.points) == 1 else "Punkte"] if int(c.points) > 0 else "Fertigkeiten", 15, UiKit.GOOD if int(c.points) > 0 else UiKit.DIM)]
	for k: String in CommanderDB.SKILLS:
		var s: Dictionary = CommanderDB.SKILLS[k]
		var n := int(c.skills.get(k, 0))
		var tip := "%s: +%d %% je Punkt" % [s.info, roundi(float(s.step) * 100.0)]
		var line: Array = [UiKit.wide(UiKit.label(s.label, 16), 82), UiKit.wide(UiKit.label("●".repeat(n) + "○".repeat(int(s.max) - n), 17, UiKit.WARN if n > 0 else UiKit.DIM), 62),
			UiKit.wide(UiKit.label("+%d %%" % roundi(float(s.step) * n * 100.0), 15, UiKit.GOOD if n > 0 else UiKit.DIM), 52),
			UiKit.button("+", func() -> void:
				CommanderDB.learn(c, k)
				hub.ui.rebuild(), tip, "" if CommanderDB.can_learn(c, k) else ("Voll ausgebaut" if n >= int(s.max) else "Punkte gibt es mit jeder neuen Stufe. " + tip), false, 14)]
		skills.append(UiKit.row(line, 6))
	var ship := g.own_ship(int(c.ship))
	var right: Array = []
	if ship.is_empty():
		var full := g.active_commanders().size() >= CommanderDB.ACTIVE
		right = [UiKit.label("Ohne Schiff", 16, UiKit.DIM),
			UiKit.button("Flaggschiff geben", _pick.bind(hub, c.id), "", "Es sind schon %d Kommandanten im Einsatz" % CommanderDB.ACTIVE if full else "", false, 15)]
	else:
		var f := fleet_of(g, ship.id)
		var i := g.commanders_in(f).find(c) + 1
		var led := g.wings_of(f).values().count(i)
		right = [UiKit.label(ship.name, 17, UiKit.TEXT, true), UiKit.label(ShipDB.CLASSES[ship["class"]].label, 15, UiKit.DIM), UiKit.bar(ship.hull, UiKit.level_color(ship.hull), 180),
			UiKit.label("%s, führt %d Schiffe" % [f.name, led], 15, UiKit.DIM),
			UiKit.row([UiKit.button("Wechseln", _pick.bind(hub, c.id), "Anderes Flaggschiff wählen", "", false, 14),
				UiKit.button("Reserve", func() -> void:
					g.move_commander(c.id, -1)
					hub.ui.rebuild(), "Macht den Platz für einen anderen Kommandanten frei.", "", false, 14),
				UiKit.button("Zeigen", func() -> void:
					hub.ui.close_panel()
					hub.show_fleet(f), "", "", false, 14)], 6)]
	return UiKit.card(UiKit.row([face(c, 112.0), info, UiKit.wide(UiKit.column(skills, 4), 245), UiKit.column(right, 4)], 14), Color(UiKit.BLUE, 0.4 if not ship.is_empty() else 0.15))


static func fleet_of(g: Galaxy, ship_id: int) -> Dictionary:
	for f: Dictionary in g.fleets_of(g.player):
		if f.ships.any(func(s: Dictionary) -> bool: return s.id == ship_id):
			return f
	return {}


static func _take(hub: Hub, ship_id: int) -> void:
	var g := hub.galaxy
	if picking == NEW:
		var c := g.promote(ship_id)
		if not c.is_empty():
			hub.ui.toast("%s führt jetzt einen eigenen Verband." % c.name, "gut")
	else:
		g.move_commander(picking, ship_id)
	hub.sound.ui("order")
	_pick(hub, "")


## Liste der Schiffe, die Flaggschiff eines Kommandanten werden können, das stärkste zuerst.
static func _picker(hub: Hub) -> Control:
	var g := hub.galaxy
	var rows := []
	for f: Dictionary in g.fleets_of(g.player):
		for s: Dictionary in f.ships:
			if g.promote_problem(s.id) == "":
				rows.append([s, f, g.ship_power(g.player, s)])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	var title: String = "Welches Schiff soll befördert werden?" if picking == NEW else "Neues Flaggschiff für %s" % g.commander(picking).name
	var list: Array = [UiKit.row([UiKit.wide(UiKit.label(title, 18, UiKit.BLUE, true), WIDTH - 110.0), UiKit.button("Zurück", _pick.bind(hub, ""), "", "", false, 15)])]
	for r: Array in rows.slice(0, 40):
		var s: Dictionary = r[0]
		list.append(UiKit.card(UiKit.row([UiKit.wide(UiKit.label(s.name, 17, UiKit.TEXT, true), 200), UiKit.wide(UiKit.label(ShipDB.CLASSES[s["class"]].label, 15, UiKit.DIM), 170),
			UiKit.wide(UiKit.label("%s bei %s" % [r[1].name, g.systems[r[1].at].name], 15, UiKit.DIM), 190), UiKit.bar(s.hull, UiKit.level_color(s.hull), 70),
			UiKit.wide(UiKit.label("%d %s" % [int(s.kills), "Abschuss" if int(s.kills) == 1 else "Abschüsse"], 15, UiKit.DIM), 100),
			UiKit.button("Befördern" if picking == NEW else "Wählen", _take.bind(hub, s.id), "", "", false, 15)], 8)))
	if rows.is_empty():
		list.append(UiKit.label("Du hast kein freies Schiff. Baue eines in einer Werft.", 16, UiKit.WARN))
	return UiKit.column(list, 6)
