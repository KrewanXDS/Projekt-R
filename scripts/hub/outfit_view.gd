class_name OutfitView
extends HBoxContainer
## Fenster "Ausrüstung": Baupläne je Klasse, dazu Bauteile, Farben und Name des Mutterschiffs.

const PREVIEW := Vector2(600, 330)

static var target := ""               # "" ist das Mutterschiff, sonst eine Klasse
static var draft := {}                # gewählte Teile für das Mutterschiff, eingebaut werden sie erst in der Werft
static var _draft_for := -1           # Schiff, zu dem draft gehört
static var _angle := 0.6
static var _paints := 0               # zählt Farbwechsel per Knopf, damit sich das Fenster neu aufbaut

var hub: Hub
var galaxy: Galaxy
var ship: Ship
var _flag := {}
var _cls := ""
var _pivot: Node3D


func _init(h: Hub) -> void:
	hub = h
	galaxy = h.galaxy
	_flag = h.flag_ship()
	if target != "" and target not in ShipDB.FACTIONS[galaxy.player].classes:
		target = ""
	if target == "" and _flag.is_empty():
		target = ShipDB.FACTIONS[galaxy.player].classes[0]
	_cls = target if target != "" else _flag["class"]
	if target == "" and _draft_for != _flag.id:
		_draft_for = _flag.id
		draft = OutfitDB.clean(_flag.get("outfit", {}))
	add_theme_constant_override("separation", 18)
	add_child(_list())
	add_child(UiKit.column([_preview(), _values()], 10))
	add_child(_mother() if target == "" else _plan())


## Ändert sich, wenn das Fenster neu gebaut werden muss. Farbregler und Name laufen ohne Neubau.
static func signature(g: Galaxy) -> String:
	var ships := []
	for f: Dictionary in g.fleets_of(g.player):
		for s: Dictionary in f.ships:
			ships.append([s.id, s.flag, s.get("outfit"), g.at_yard(f)])
	return str(["a", target, draft, _paints, g.me().get("designs"), g.me().tech, int(g.me().credits), int(g.me().metall), g.ending, ships])


func _outfit() -> Dictionary:
	return draft if target == "" else galaxy.design(galaxy.player, _cls)


func _process(dt: float) -> void:
	_angle += dt * 0.16
	_pivot.rotation.y = _angle


# --- Links: was ausgerüstet wird ---------------------------------------------------

func _list() -> Control:
	var items: Array = []
	if not _flag.is_empty():
		items.append(_entry("★ Mutterschiff", ShipDB.CLASSES[_flag["class"]].label, ""))
	items.append(UiKit.label("Baupläne", 17, UiKit.BLUE, true))
	for cls: String in ShipDB.FACTIONS[galaxy.player].classes:
		var n := 0
		for f: Dictionary in galaxy.fleets_of(galaxy.player):
			n += f.ships.filter(func(s: Dictionary) -> bool: return s["class"] == cls and not s.flag).size()
		items.append(_entry(ShipDB.CLASSES[cls].label, ("1 Schiff" if n == 1 else "%d Schiffe" % n) if galaxy.ship_level(galaxy.player, cls) > 0 or n > 0 else "Noch nicht erforscht", cls))
	return UiKit.column(items, 6)


func _entry(title: String, text: String, id: String) -> Button:
	var b := UiKit.button("%s\n%s" % [title, text], func() -> void: target = id, "", "", target == id, 16)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(196, 56)
	return b


# --- Mitte: Vorschau und Werte -----------------------------------------------------

func _preview() -> Control:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.custom_minimum_size = PREVIEW
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	box.add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.055, 0.095)
	env.sky = hub.space.env.sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.65, 0.8)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	for l: Array in [[Vector3(-42, 35, 0), 3.2, Color(1.0, 0.95, 0.88)], [Vector3(-15, -140, 0), 1.3, Color(0.55, 0.72, 1.0)]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = l[0]
		sun.light_energy = l[1]
		sun.light_color = l[2]
		view.add_child(sun)
	_pivot = Node3D.new()
	_pivot.rotation.y = _angle
	view.add_child(_pivot)
	ship = Ship.new()
	_pivot.add_child(ship)
	ship.setup(null, {"name": "Vorschau", "class": _cls, "outfit": _outfit(), "paint": hub.livery() if target == "" else {}}, 0, galaxy.player)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.near = ship.length * 0.05
	cam.far = ship.length * 10.0
	cam.position = Vector3(0, 0.5, 1.15) * ship.length
	view.add_child(cam)
	cam.basis = Basis.looking_at(-cam.position)
	return box


func _values() -> Control:
	var now := OutfitDB.spec(_cls, _outfit())
	var base := OutfitDB.spec(_cls)
	var fire := func(s: Dictionary, side: String) -> float:
		var per := 0.0
		for kind: String in ["laser", "kanone"]:
			per += float(s[kind]) * float(ShipDB.WEAPONS[kind].dmg) / float(ShipDB.WEAPONS[kind].reload)
		return per * float(s.power) * float(s.fit.dmg) / float(s.fit.reload) * float(s.fit[side])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 3)
	for v: Array in [["Rumpf", now.hull, base.hull], ["Schilde je Seite", now.shield, base.shield], ["Aufladung je Sekunde", now.regen, base.regen],
			["Geschütze gegen Schilde", fire.call(now, "vs_shield"), fire.call(base, "vs_shield")], ["Geschütze gegen Rumpf", fire.call(now, "vs_hull"), fire.call(base, "vs_hull")],
			["Torpedos je Salve", now.torpedo, base.torpedo], ["Reichweite der Geschütze", now.fit.reach, base.fit.reach], ["Flugabwehr", now.pd, base.pd],
			["Tempo", now.speed, base.speed], ["Wendigkeit", now.turn, base.turn], ["Reichweite auf der Karte", float(GalaxyDB.SHIPS[_cls].range) * float(now.fit.jump), GalaxyDB.SHIPS[_cls].range]]:
		if float(v[2]) <= 0.0:
			continue
		var change := roundi((float(v[1]) / float(v[2]) - 1.0) * 100.0)
		var shown := "" if v[0] == "Reichweite der Geschütze" else str(roundi(v[1]))
		grid.add_child(UiKit.row([UiKit.wide(UiKit.label(v[0], 15, UiKit.DIM), 180), UiKit.wide(UiKit.label(shown, 15), 48),
			UiKit.wide(UiKit.label("%+d %%" % change if change != 0 else "Serie", 15, UiKit.DIM if change == 0 else (UiKit.GOOD if change > 0 else UiKit.BAD), change != 0), 48)], 4))
	return UiKit.column([grid, UiKit.label("Prozent gegenüber der Serie, ohne Forschung.", 13, UiKit.DIM)], 6)


# --- Rechts: Bauteile, Farben, Name -------------------------------------------------

func _slots(choose: Callable) -> Array:
	var out: Array = []
	var on := _outfit()
	for slot: String in OutfitDB.SLOTS:
		var chosen: String = on.get(slot, OutfitDB.SERIES)
		var flow := HFlowContainer.new()
		flow.custom_minimum_size.x = 440
		for id: String in OutfitDB.ITEMS[slot]:
			if not OutfitDB.fits(_cls, slot, id):
				continue
			var i := OutfitDB.item(slot, id)
			var tip: String = i.text
			if id != OutfitDB.SERIES:
				tip += "\n%s je Schiff" % GalaxyDB.cost_text(OutfitDB.cost(_cls, slot, id))
			flow.add_child(UiKit.button(i.label, choose.bind(slot, id), tip, galaxy.item_problem(galaxy.player, _cls, slot, id), id == chosen, 14))
		out.append(UiKit.column([UiKit.label(OutfitDB.SLOTS[slot], 17, UiKit.BLUE, true), flow, UiKit.wrap(OutfitDB.item(slot, chosen).text, 440, 14, UiKit.DIM)], 4))
	return out


func _plan() -> Control:
	var items := _slots(func(slot: String, id: String) -> void: galaxy.set_design(_cls, slot, id))
	var plan := galaxy.design(galaxy.player, _cls)
	var extra := OutfitDB.change_cost(_cls, {}, plan)
	items.append(HSeparator.new())
	items.append(UiKit.wrap("Neue Schiffe dieser Klasse entstehen nach diesem Bauplan" + (", Aufpreis %s." % GalaxyDB.cost_text(extra) if not plan.is_empty() else "."), 440, 15))
	var old := galaxy.outdated(_cls)
	if not old.here.is_empty():
		var cost := galaxy.refit_cost(old.here, plan)
		items.append(UiKit.button("%s umrüsten" % ("1 Schiff" if old.here.size() == 1 else "%d Schiffe" % old.here.size()), func() -> void:
			if galaxy.refit(old.here, plan):
				hub.refresh_map(), "Rüstet alle Schiffe dieser Klasse um, die an einer deiner Werften liegen. Ihre Flotten fliegen in dieser Runde nicht mehr.",
			galaxy.refit_problem(old.here, plan), true, 17))
		items.append(UiKit.label("Kosten: %s" % _price(cost), 15, UiKit.DIM))
	if not old.away.is_empty():
		items.append(UiKit.wrap("%s mit anderer Ausrüstung %s nicht an einer Werft." % (["1 Schiff", "liegt"] if old.away.size() == 1 else ["%d Schiffe" % old.away.size(), "liegen"]), 440, 15, UiKit.WARN))
	return UiKit.column(items, 9)


func _price(cost: Dictionary) -> String:
	return GalaxyDB.cost_text(cost) if int(cost.credits) + int(cost.metall) > 0 else "keine"


func _mother() -> Control:
	var edit := LineEdit.new()
	edit.text = _flag.name
	edit.max_length = 24
	edit.custom_minimum_size = Vector2(300, 38)
	edit.tooltip_text = "Name deines Mutterschiffs"
	edit.text_changed.connect(func(t: String) -> void:
		if t.strip_edges() != "":
			_flag.name = t.strip_edges())
	edit.text_submitted.connect(func(_t: String) -> void: edit.release_focus())
	var items: Array = [UiKit.row([UiKit.wide(UiKit.label("Name", 17, UiKit.BLUE, true), 90), edit])]
	items.append_array(_slots(func(slot: String, id: String) -> void:
		var next := draft.duplicate()
		next[slot] = id
		draft = OutfitDB.clean(next)))
	if draft != OutfitDB.clean(_flag.get("outfit", {})):
		items.append(UiKit.row([UiKit.button("Umrüsten", func() -> void:
			if galaxy.refit([_flag], draft):
				hub.refresh_map(), "Deine Flotte fliegt in dieser Runde nicht mehr.", galaxy.refit_problem([_flag], draft), true, 17),
			UiKit.button("Verwerfen", func() -> void: _draft_for = -1; draft = {"neu": true}, "", "", false, 15),
			UiKit.label("Kosten: %s" % _price(galaxy.refit_cost([_flag], draft)), 15, UiKit.DIM)], 10))
		if galaxy.refit_problem([_flag], draft) != "":
			items.append(UiKit.wrap(galaxy.refit_problem([_flag], draft) + ".", 440, 14, UiKit.WARN))
	items.append(HSeparator.new())
	items.append(UiKit.label("Farben", 17, UiKit.BLUE, true))
	var presets := HFlowContainer.new()
	presets.custom_minimum_size.x = 440
	presets.add_child(UiKit.button("Fraktion", _set_livery.bind({}), "Die Farben deiner Flotte", "", hub.livery().is_empty(), 14))
	for p: Array in OutfitDB.PRESETS:
		presets.add_child(UiKit.button(p[0], _set_livery.bind(p[1]), "", "", hub.livery() == p[1], 14))
	items.append(presets)
	var paint := OutfitDB.paint(galaxy.player, hub.livery())
	var colors: Array = []
	for part: String in OutfitDB.PAINT_PARTS:
		var pick := ColorPickerButton.new()
		pick.color = paint[part]
		pick.edit_alpha = false
		pick.custom_minimum_size = Vector2(134, 34)
		pick.focus_mode = Control.FOCUS_NONE
		pick.color_changed.connect(_change_paint.bind(part))
		colors.append(UiKit.column([UiKit.label(OutfitDB.PAINT_PARTS[part], 14, UiKit.DIM), pick], 2))
	items.append(UiKit.row(colors, 12))
	var patterns := HFlowContainer.new()
	patterns.custom_minimum_size.x = 440
	for i in OutfitDB.PATTERNS.size():
		patterns.add_child(UiKit.button(OutfitDB.PATTERNS[i], func() -> void:
			_change_paint(i, "pattern")
			_paints += 1, "", "", int(paint.pattern) == i, 14))
	items.append(patterns)
	return UiKit.column(items, 9)


func _set_livery(livery: Dictionary) -> void:
	galaxy.me()["livery"] = livery.duplicate()
	_repaint()
	_paints += 1


func _change_paint(value: Variant, part: String) -> void:
	var livery := OutfitDB.paint(galaxy.player, hub.livery())
	livery[part] = value
	galaxy.me()["livery"] = livery
	_repaint()


func _repaint() -> void:
	ship.visual.repaint(hub.livery())
	hub.flagship.visual.repaint(hub.livery())
