class_name CareerMenu
extends Node3D
## Dienstakte zwischen den Missionen: Laufbahn, nächster Einsatz, Fertigkeiten. Dahinter liegt das Schiff, auf dem man dient.

signal mission_wanted(setup: Dictionary)
signal left

var career: Career
var news := {}                          # Ergebnis der letzten Mission, siehe Career.finish
var draft := {"faction": "republik", "name": ""}
var space: Space
var cam: Camera3D
var root: Control
var ship: Ship
var _look := ""
var _time := 0.0
var _ask_new := false


func _ready() -> void:
	space = Space.new()
	add_child(space)
	cam = Camera3D.new()
	cam.fov = 42.0
	cam.near = 1.0
	cam.far = 150000.0
	add_child(cam)
	var layer := CanvasLayer.new()
	add_child(layer)
	root = Control.new()
	root.theme = UiKit.theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var sound := Sound.new()
	add_child(sound)
	Settings.apply()
	sound.start_hum()
	space.apply_quality(Settings.value("grafik/stufe"))
	career = Career.load_saved()
	rebuild()


## Nach einer Mission: verbuchen und die Akte zeigen.
func mission_done(result: Dictionary) -> void:
	news = career.finish(result)
	_ask_new = false
	rebuild()


func activate() -> void:
	cam.current = true
	space.apply_quality(Settings.value("grafik/stufe"))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(dt: float) -> void:
	_time += minf(dt, 0.05)
	if ship:
		var a := 0.75 + sin(_time * 0.07) * 0.5
		var d := ship.length * 1.75
		var at := Vector3(sin(a) * d, d * 0.30, -cos(a) * d)
		# Das Schiff sitzt rechts der Bildmitte, links steht die Akte.
		var side := at.normalized().cross(Vector3.UP).normalized() * ship.length * 0.60
		cam.look_at_from_position(at + side, side)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE:
			left.emit()
		elif e.keycode in [KEY_ENTER, KEY_KP_ENTER] and career and not _ask_new and not career.done():
			start()


func start() -> void:
	news = {}
	mission_wanted.emit(career.setup())


# --- Schiff im Hintergrund ---------------------------------------------------------

func _show_ship(faction: String, cls: String, planet: String) -> void:
	var key := faction + cls + planet
	if key == _look:
		return
	_look = key
	if ship:
		ship.queue_free()
	ship = Ship.new()
	add_child(ship)
	ship.setup(null, {"id": 0, "name": "Schiff", "class": cls, "captain": "", "hull": 1.0, "pos": Vector3.ZERO}, 0, faction)
	space.set_planet(planet, 4.2)


# --- Oberfläche ----------------------------------------------------------------------

func rebuild() -> void:
	for c in root.get_children():
		c.queue_free()
	var page := _new_page() if career == null or _ask_new else _file_page()
	var panel := PanelContainer.new()
	panel.position = Vector2(60, 40)
	panel.add_child(page)
	root.add_child(panel)


func _wide_button(label: String, what: Callable, tip := "", problem := "", width := 420.0) -> Button:
	var b := UiKit.button(label, what, tip, problem, false, 20)
	b.custom_minimum_size = Vector2(width, 50)
	return b


func _new_page() -> Control:
	var cards: Array = []
	for id: String in CareerDB.SIDES:
		var f: Dictionary = ShipDB.FACTIONS[id]
		var on: bool = draft.faction == id
		var c := UiKit.column([UiKit.label(f.label, 26, f.ui, true), UiKit.wrap(f.info, 320, 16, UiKit.DIM),
			UiKit.wrap("Dein Mutterschiff: %s unter %s" % [CareerDB.SIDES[id].mutter, CareerDB.SIDES[id].admiral], 320, 16),
			UiKit.button("Gewählt" if on else "Dieser Fraktion beitreten", _pick_side.bind(id), "", "", on)], 10)
		cards.append(UiKit.card(c, f.ui if on else Color(UiKit.LINE, 0.25)))
	_show_ship(draft.faction, ShipDB.class_of(draft.faction, "schlachtschiff"), "terran")
	var field := LineEdit.new()
	field.text = draft.name
	field.placeholder_text = CareerDB.SIDES[draft.faction].hint
	field.max_length = 24
	field.custom_minimum_size = Vector2(300, 44)
	field.text_changed.connect(func(t: String) -> void: draft.name = t)
	var items: Array = [UiKit.label("KAMPAGNE", 46, UiKit.TEXT, true),
		UiKit.wrap("Du beginnst als Kanonier an einem einzelnen Geschütz und arbeitest dich hoch: bessere Geschütze, ein eigener Jäger, ein eigenes Schiff und am Ende das Mutterschiff mit der ganzen Flotte.", 720),
		UiKit.wrap(CareerDB.SIDES[draft.faction].intro, 720, 18, ShipDB.FACTIONS[draft.faction].ui),
		UiKit.row(cards, 14), UiKit.row([UiKit.wide(UiKit.label(CareerDB.SIDES[draft.faction].ask, 18), 180), field], 10)]
	if career:
		items.append(UiKit.label("Deine bisherige Laufbahn wird dabei überschrieben.", 16, UiKit.WARN))
	items.append(UiKit.row([_wide_button("Dienst antreten", _begin, "", "", 350), _wide_button("Zurück", _cancel_new, "", "", 350)], 12))
	return UiKit.column(items, 16)


func _pick_side(id: String) -> void:
	draft.faction = id
	rebuild()


func _begin() -> void:
	career = Career.start(draft.name, draft.faction)
	career.save()
	_ask_new = false
	news = {}
	rebuild()


func _cancel_new() -> void:
	if career:
		_ask_new = false
		rebuild()
	else:
		left.emit()


func _file_page() -> Control:
	var m := career.current()
	var r: Dictionary = CareerDB.RANKS[career.rank()]
	_show_ship(career.faction, ShipDB.class_of(career.faction, r.ship), m.planet)
	var c: Color = ShipDB.FACTIONS[career.faction].ui
	var items: Array = [UiKit.row([UiKit.wide(UiKit.column([
		UiKit.label(("%s %s" % [r.label, career.name]).strip_edges(), 34, UiKit.TEXT, true),
		UiKit.label("%s · %s" % [ShipDB.FACTIONS[career.faction].label, career.fill(r.post, m)], 17, c)], 2)),
		UiKit.column([UiKit.label("Verdienste %d" % career.merits, 18, UiKit.WARN, true), UiKit.label("Abschüsse %d, Teile %d" % [career.kills, career.parts], 15, UiKit.DIM)], 2)], 20)]
	if not news.is_empty():
		items.append(_news())
	items.append(_ladder())
	if career.done():
		items.append(UiKit.card(UiKit.column([UiKit.label("Ende der Kampagne", 24, UiKit.GOOD, true), UiKit.wrap(CareerDB.SIDES[career.faction].ende, 800, 18)], 10), UiKit.GOOD))
	else:
		items.append(UiKit.card(UiKit.column([
			UiKit.label("Mission %d von %d" % [career.mission + 1, CareerDB.MISSIONS.size()], 15, UiKit.DIM),
			UiKit.label(m.title, 28, UiKit.TEXT, true),
			UiKit.wrap(career.text(m), 800, 18),
			UiKit.row([UiKit.label("Deine Aufgabe:", 16, UiKit.DIM), UiKit.label(CareerDB.ROLE_LABEL[career.role(m)], 16, UiKit.BLUE)]),
			UiKit.row([UiKit.label("Besonderheit:", 16, UiKit.DIM), UiKit.label(m.gimmick, 16, UiKit.WARN)]),
			UiKit.row([UiKit.label("Gegner:", 16, UiKit.DIM), UiKit.label(ShipDB.FACTIONS[career.enemy_of(m)].label, 16), UiKit.label("   Gelände:", 16, UiKit.DIM), UiKit.label(Terrain.LABEL[m.terrain], 16)])], 8), Color(c, 0.5)))
	items.append(_skills())
	var hard: Array = [UiKit.wide(UiKit.label("Gegner", 17, UiKit.DIM), 80)]
	for i in ShipDB.DIFFICULTY.size():
		hard.append(UiKit.button(ShipDB.DIFFICULTY[i], _difficulty.bind(i), "", "", int(Settings.value("spiel/gegner")) == i))
	items.append(UiKit.row(hard))
	var last: Array = [] if career.done() else [_wide_button("Einsatz beginnen (Eingabe)", start, "", "", 330)]
	last.append(_wide_button("Neue Laufbahn", func() -> void:
		_ask_new = true
		rebuild(), "", "", 180))
	last.append(_wide_button("Optionen", func() -> void: OptionsWindow.open(root.get_parent()), "", "", 150))
	last.append(_wide_button("Hauptmenü", func() -> void: left.emit(), "", "", 160))
	items.append(UiKit.row(last, 12))
	return UiKit.column(items, 12)


func _difficulty(i: int) -> void:
	Settings.put("spiel/gegner", i)
	rebuild()


func _news() -> Control:
	if news.promoted:
		var r: Dictionary = CareerDB.RANKS[career.rank()]
		return UiKit.card(UiKit.column([UiKit.label("Beförderung zum %s" % r.label, 26, UiKit.WARN, true), UiKit.wrap(r.info, 800, 18)], 4), UiKit.WARN)
	if news.won:
		return UiKit.card(UiKit.label("Mission erfüllt, Auszeichnung in %s. Du hast einen Fertigkeitspunkt mehr." % CareerDB.MEDALS[news.medal] if news.medal < 3
			else "Mission erfüllt, Auszeichnung in Gold. Das gibt zwei Fertigkeitspunkte.", 18, UiKit.GOOD), UiKit.GOOD)
	return UiKit.card(UiKit.label("Der Einsatz ist gescheitert. Du bekommst eine neue Chance.", 18, UiKit.BAD), UiKit.BAD)


## Laufbahn als Reihe von Rängen mit den Auszeichnungen der Missionen.
func _ladder() -> Control:
	var cells: Array = []
	for i in CareerDB.RANKS.size():
		var now := i == career.rank() and not career.done()
		var past := i < career.rank() or career.done()
		var dots := HBoxContainer.new()
		dots.alignment = BoxContainer.ALIGNMENT_CENTER
		for k in CareerDB.MISSIONS.size():
			if CareerDB.MISSIONS[k].rank != i:
				continue
			var dot := Panel.new()
			var medal: int = career.medals[k] if k < career.medals.size() else 0
			var style := UiKit.box([Color(1, 1, 1, 0.08), Color(0.85, 0.55, 0.32), Color(0.82, 0.87, 0.93), Color(1.0, 0.82, 0.42)][medal], UiKit.WARN if k == career.mission else Color.TRANSPARENT, 0.0)
			style.set_corner_radius_all(6)
			dot.add_theme_stylebox_override("panel", style)
			dot.custom_minimum_size = Vector2(12, 12)
			dot.tooltip_text = CareerDB.MISSIONS[k].title
			dots.add_child(dot)
		var l := UiKit.label(CareerDB.RANKS[i].label, 12, UiKit.WARN if now else (UiKit.TEXT if past else UiKit.DIM), now)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.tooltip_text = CareerDB.RANKS[i].info
		cells.append(UiKit.wide(UiKit.column([dots, l], 4)))
	return UiKit.row(cells, 6)


func _skills() -> Control:
	var cells: Array = []
	for id: String in CareerDB.SKILLS:
		var s: Dictionary = CareerDB.SKILLS[id]
		var level: int = career.skills[id]
		var why := "" if career.can_train(id) else ("Höchste Stufe erreicht" if level >= CareerDB.SKILL_MAX else "Keine Punkte übrig")
		cells.append(UiKit.card(UiKit.column([UiKit.row([UiKit.wide(UiKit.label(s.label, 17, UiKit.TEXT, true)), UiKit.label("%d / %d" % [level, CareerDB.SKILL_MAX], 16, UiKit.BLUE),
			UiKit.button("+", _train.bind(id), "", why)]), UiKit.wrap(s.info, 240, 13, UiKit.DIM)], 4)))
	return UiKit.column([UiKit.label("Fertigkeiten, freie Punkte: %d" % career.points, 16, UiKit.WARN if career.points > 0 else UiKit.DIM), UiKit.row(cells, 10)], 6)


func _train(id: String) -> void:
	career.train(id)
	rebuild()
