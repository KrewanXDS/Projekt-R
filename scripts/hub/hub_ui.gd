class_name HubUi
extends Control
## Oberfläche auf der Brücke: Kopfzeile, Stationen, Auswahl, Meldungen und Fenster.
## Fenster werden neu gebaut, wenn sich ihr Inhalt ändert (siehe _signature), sonst laufen nur
## die mit live() angemeldeten Werte weiter.

const PANELS := [["forschung", "Forschung"], ["schiffbau", "Schiffbau"], ["flotten", "Flotten"], ["kommandanten", "Kommandanten"], ["diplomatie", "Diplomatie"],
	["reich", "Reich"], ["logbuch", "Logbuch"]]

const MENU_WIDTH := 520.0

var hub: Hub
var panel := ""
var popup := ""
var _popup_back: Array[String] = []
var _top: PanelContainer
var _nav: VBoxContainer
var _main: PanelContainer
var _side: PanelContainer
var _end: PanelContainer               # Runde beenden
var _toasts: VBoxContainer
var _hint: Label
var _shade: ColorRect
var _veil: TextureRect                # dunkler Verlauf links hinter dem Hauptmenü
var _modal: PanelContainer
var _live := {}                      # Bereich -> Array[Callable]
var _signs := {}
var _tick := 0.0
var _scrolls: Array[Dictionary] = []  # Rollbereiche, deren Höhe dem Inhalt folgt
var _open_class := ""                 # ausgeklappte Klasse in der Flottenansicht
var _setup := {"faction": "republik", "size": 1, "difficulty": 1}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiKit.theme()
	_top = PanelContainer.new()
	_top.add_theme_stylebox_override("panel", UiKit.box(UiKit.BG, UiKit.LINE, 8.0))
	_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	add_child(_top)
	_nav = UiKit.column([], 6)
	_nav.position = Vector2(16, 72)
	add_child(_nav)
	_main = PanelContainer.new()
	_main.position = Vector2(208, 72)
	add_child(_main)
	_side = PanelContainer.new()
	add_child(_side)
	_end = PanelContainer.new()
	add_child(_end)
	_toasts = UiKit.column([], 4)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toasts)
	_hint = UiKit.label("", 15, UiKit.DIM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_color_override("font_outline_color", Color(0, 0.01, 0.03, 0.9))
	_hint.add_theme_constant_override("outline_size", 6)
	add_child(_hint)
	_shade = ColorRect.new()
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.set_color(0, Color(0.0, 0.012, 0.03, 0.94))
	fade.gradient.set_color(1, Color(0.0, 0.012, 0.03, 0.0))
	fade.gradient.add_point(0.55, Color(0.0, 0.012, 0.03, 0.82))
	_veil = TextureRect.new()
	_veil.texture = fade
	_veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.anchor_bottom = 1.0
	_veil.offset_right = 940.0
	add_child(_veil)
	_modal = PanelContainer.new()
	add_child(_modal)
	_shade.visible = false
	_modal.visible = false


# --- Zustand --------------------------------------------------------------------

func wants_mouse() -> bool:
	return panel != "" or popup != ""



func toggle_panel(id: String) -> void:
	panel = "" if panel == id else id
	rebuild()


func close_panel() -> void:
	panel = ""
	rebuild()


## Öffnet ein Fenster. Ein schon offenes kommt danach wieder.
func show_popup(id: String) -> void:
	if popup == id:
		return
	if popup != "" and id != "haupt":
		_popup_back.append(popup)
	if id == "haupt":
		_popup_back.clear()
		panel = ""
	popup = id
	rebuild()


func close_popup() -> void:
	popup = _popup_back.pop_back() if not _popup_back.is_empty() else ""
	if popup == "" and hub.galaxy and hub.playing and not hub.galaxy.offers.is_empty():
		popup = "angebot"
	rebuild()


func close_all() -> void:
	_popup_back.clear()
	popup = ""
	panel = ""
	rebuild()


func toggle_popup(id: String) -> void:
	if popup == id:
		close_popup()
	else:
		show_popup(id)


func escape_popup() -> void:
	match popup:
		"haupt", "schlacht":
			pass                      # hier muss man sich entscheiden
		"angebot":
			_answer(false)
		"ergebnis":
			hub.report_read()
		_:
			close_popup()


func popup_key(a: String) -> void:
	match popup:
		"schlacht":
			match a:
				"ja": hub.battle_lead()
				"automatisch": hub.battle_auto()
				"nein": hub.battle_evade()
		"angebot":
			if a in ["ja", "nein"]:
				_answer(a == "ja")
		"ergebnis":
			if a == "ja":
				hub.report_read()
		"willkommen", "ende", "pause":
			if a == "ja":
				close_popup()
		"haupt":
			if a == "ja":
				_continue()
			elif a == "optionen":
				show_popup("optionen")
		"neu":
			if a == "ja":
				_start()
		"optionen":
			if a == "optionen":
				close_popup()


func clear_toasts() -> void:
	for t in _toasts.get_children():
		t.queue_free()


func toast(text: String, kind := "info") -> void:
	var p := PanelContainer.new()
	var s := UiKit.box(Color(UiKit.BG, 0.86), UiKit.kind_color(kind), 7.0, 0)
	s.border_width_left = 3
	s.content_margin_left = 12.0
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(UiKit.wrap(text, 420, 16))
	_toasts.add_child(p)
	while _toasts.get_child_count() > 6:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var t := p.create_tween()
	t.tween_interval(9.0 if kind != "krieg" else 14.0)
	t.tween_property(p, "modulate:a", 0.0, 1.2)
	t.tween_callback(p.queue_free)


# --- Aufbau und Auffrischen --------------------------------------------------------

func rebuild() -> void:
	_signs.clear()


## Meldet einen Wert an, der ohne Neubau aktualisiert wird.
func live(area: String, what: Callable) -> void:
	_live[area].append(what)
	what.call()


func live_label(area: String, text: Callable, size := 17, c := UiKit.TEXT, strong := false) -> Label:
	var l := UiKit.label("", size, c, strong)
	live(area, func() -> void: l.text = text.call())
	return l


func live_bar(area: String, v: Callable, c: Color, width := 120.0, height := 6.0) -> ProgressBar:
	var b := UiKit.bar(0.0, c, width, height)
	live(area, func() -> void: b.value = v.call())
	return b


func step(dt: float) -> void:
	_tick -= dt
	if _tick > 0.0 and not _signs.is_empty():
		_layout()
		return
	_tick = 0.15
	for area: Array in [["top", _build_top], ["nav", _build_nav], ["main", _build_main], ["side", _build_side], ["end", _build_end], ["modal", _build_modal]]:
		var sign := _signature(area[0])
		if _signs.get(area[0]) != sign:
			# Während ein Knopf gedrückt ist, nicht unter der Maus wegbauen.
			if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _signs.has(area[0]):
				continue
			_signs[area[0]] = sign
			_live[area[0]] = []
			(area[1] as Callable).call()
		else:
			for f: Callable in _live[area[0]]:
				f.call()
	_layout()


func _fit_scrolls() -> void:
	_scrolls = _scrolls.filter(func(s: Dictionary) -> bool: return is_instance_valid(s.box) and (s.box as Control).is_inside_tree())
	for s in _scrolls:
		var want: Vector2 = s.content.get_combined_minimum_size()
		var box: Vector2 = Vector2(want.x + (14.0 if want.y > s.max else 0.0), minf(want.y, s.max))
		if s.box.custom_minimum_size != box:
			s.box.custom_minimum_size = box
	for p: Control in [_main, _side, _end, _modal]:
		if p.size != p.get_combined_minimum_size():
			p.reset_size()


func _layout() -> void:
	_fit_scrolls()
	_top.visible = hub.playing
	_nav.visible = hub.playing and hub.view == Hub.View.TABLE and popup == ""
	_main.visible = panel != "" and hub.playing
	_side.visible = _side.get_child_count() > 0 and hub.view == Hub.View.TABLE and hub.playing
	if hub.view == Hub.View.BRIDGE:
		_main.position.x = (size.x - _main.size.x) * 0.5
	else:
		_main.position.x = 208
	_side.position = Vector2(size.x - _side.size.x - 16, 72)
	_end.visible = hub.playing and popup == ""
	_end.position = size - _end.size - Vector2(16, 16)
	_toasts.reset_size()
	_toasts.position = Vector2(16, size.y - _toasts.size.y - 16)
	_modal.position = ((size - _modal.size) * Vector2(0.5 if popup != "haupt" else 0.055, 0.5)).round()
	_shade.color = Color(0, 0.01, 0.03, 0.62 if popup != "haupt" else 0.0)
	_veil.visible = popup == "haupt"
	var h := ""
	if hub.playing and popup == "":
		if hub.view == Hub.View.TABLE:
			h = "Linksklick wählen, Rechtsklick schicken, Umschalt hängt Ziele an    V Brücke    H alle Tasten"
			if hub.selected.is_empty():
				h = "Mausrad Zoom, WASD schieben    Tab nächste Flotte    V Brücke    H alle Tasten"
		elif panel == "":
			h = "Q aufstehen, Maus umsehen, E benutzen" if hub.bridge.seated else "WASD gehen, Maus umsehen, E benutzen, Q hinsetzen"
			h += "    V Galaxiekarte    Leertaste Runde beenden    H alle Tasten"
	_hint.text = h
	_hint.size.x = size.x
	_hint.position = Vector2(0, size.y - 34)


func _signature(area: String) -> String:
	var g := hub.galaxy
	var me := g.me()
	match area:
		"top": return "%s %s" % [g.player, hub.playing]
		"end": return str([hub.playing, g.ending, hub.open_points() if hub.playing else []])
		"nav": return panel
		"main":
			match panel:
				"forschung": return str(["f", me.tech, me.research.get("line"), me.queue])
				"schiffbau": return str(["s", g.systems_of(g.player).map(func(s: Dictionary) -> Array:
					return [s.id, s.buildings.get("werft"), s.yard.size(), s.occ.is_empty()]), _afford()])
				"flotten": return str(["l", g.fleets_of(g.player).map(func(f: Dictionary) -> Array:
					return [f.id, f.ships.size(), f.at, f.path, f.retreat, f.moves]), hub.selected])
				"diplomatie": return str(["d", g.relations.values().map(func(r: Dictionary) -> Array: return [r.status, int(r.value)]),
					g.empires.values().map(func(e: Dictionary) -> bool: return e.alive), g.turn, me.credits >= 100.0])
				"reich": return str(["r", g.systems_of(g.player).map(func(s: Dictionary) -> Array:
					return [s.id, s.buildings, s.level, s.build.get("what"), s.occ.is_empty()])])
				"logbuch": return "b" + str(g.log_lines.slice(-1)) + str(g.log_lines.size())
			return ""
		"side":
			if not hub.selected.is_empty():
				return str(["f", hub.selected, hub.marked, _open_class, hub.selected.map(func(id: int) -> Array:
					var f := g.fleet(id)
					return [f.get("at"), f.get("path"), f.get("retreat"), f.get("moves"), f.get("ships", []).map(func(s: Dictionary) -> Array: return [s.id, s.flag])])])
			if hub.selected_system >= 0:
				var s: Dictionary = g.systems[hub.selected_system]
				return str(["s", s.id, s.owner, s.level, s.buildings, s.build.get("what"), s.yard.size(), s.occ.get("by"), _afford(),
					g.fleets_at(s.id).map(func(f: Dictionary) -> int: return f.id), hub.map.is_seen({"owner": "", "at": s.id})])
			return ""
		"modal":
			var extra := ""
			if popup == "laden":
				extra = str(SaveGames.list().size())
			elif popup == "neu":
				extra = str(_setup)
			elif popup == "angebot":
				extra = str(g.offers)
			return popup + extra
	return ""


## Ändert sich, sobald etwas bezahlbar wird oder nicht mehr ist.
func _afford() -> String:
	var g := hub.galaxy
	var out := ""
	for c: String in ShipDB.FACTIONS[g.player].classes:
		out += "1" if g.can_pay(g.player, GalaxyDB.SHIPS[c].cost) else "0"
	for b: String in GalaxyDB.BUILDINGS:
		for l in range(1, GalaxyDB.MAX_LEVEL + 1):
			out += "1" if g.can_pay(g.player, GalaxyDB.building_cost(b, l)) else "0"
	return out + str(g.me().tech)


func _fill(p: Container, content: Control) -> void:
	for c in p.get_children():
		p.remove_child(c)
		c.queue_free()
	if content:
		p.add_child(content)
	p.reset_size()


# --- Kopfzeile ------------------------------------------------------------------

func _build_top() -> void:
	var g := hub.galaxy
	var items: Array = [UiKit.label("  " + GalaxyDB.empire_name(g.player), 20, GalaxyDB.empire_color(g.player), true)]
	for r in GalaxyDB.RESOURCES:
		var l := live_label("top", func() -> String:
			var inc := g.income(g.player)
			if r == "forschung":
				return "%s %d" % [GalaxyDB.RES_LABEL[r], int(inc[r])]
			return "%s %d (%+d)" % [GalaxyDB.RES_LABEL[r], int(g.me()[r]), int(inc[r])], 17, GalaxyDB.RES_COLOR[r])
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		live("top", func() -> void: l.tooltip_text = _income_tip(r))
		items.append(l)
	items.append(live_label("top", func() -> String: return "Systeme %d / %d" % [g.systems_of(g.player).size(), ceili(g.systems.size() * GalaxyDB.VICTORY_SHARE)], 17, UiKit.DIM))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	items.append(gap)
	items.append(live_label("top", func() -> String: return "Runde %d" % g.turn, 20, UiKit.TEXT, true))
	items.append(live_label("top", func() -> String: return GalaxyDB.date_text(g.turn), 17, UiKit.DIM))
	items.append(UiKit.button("Menü", func() -> void: show_popup("pause"), "Esc"))
	_fill(_top, UiKit.row(items, 14))
	_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)


func _income_tip(r: String) -> String:
	var g := hub.galaxy
	var inc := g.income(g.player)
	match r:
		"credits": return "Steuern und Handel %+d je Runde\nUnterhalt der Flotte %d je Runde\nBei leerer Kasse verfallen die Schiffe." % [inc.credits + inc.unterhalt, inc.unterhalt]
		"metall": return "Für Schiffe und Gebäude."
	return "Punkte je Runde für die laufende Forschung."


## Knopf unten rechts mit allem, was noch offen ist.
func _build_end() -> void:
	if not hub.playing:
		_fill(_end, null)
		return
	var items: Array = []
	if hub.galaxy.ending:
		items.append(UiKit.label("Die anderen ziehen …", 17, UiKit.WARN))
	else:
		for t in hub.open_points():
			items.append(UiKit.label(t, 15, UiKit.WARN))
	var b := UiKit.button("Runde beenden  (Leertaste)", hub.end_turn, "Danach ziehen die anderen, dann wird gebaut, geforscht und erobert.",
		"Warte, bis alle gezogen haben" if hub.galaxy.ending else "", not hub.galaxy.ending, 19)
	b.custom_minimum_size = Vector2(300, 46)
	items.append(b)
	_fill(_end, UiKit.column(items, 4))


func _build_nav() -> void:
	for c in _nav.get_children():
		_nav.remove_child(c)
		c.queue_free()
	for p: Array in PANELS:
		var b := UiKit.button("%s   %s" % [MapHotkeys.label(p[0]), p[1]], toggle_panel.bind(p[0]), "", "", panel == p[0], 17)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(176, 42)
		_nav.add_child(b)
	var back := UiKit.button("V   Brücke", hub.toggle_view, "", "", false, 17)
	back.alignment = HORIZONTAL_ALIGNMENT_LEFT
	back.custom_minimum_size = Vector2(176, 42)
	_nav.add_child(back)


# --- Stationen --------------------------------------------------------------------

func _build_main() -> void:
	if panel == "" or not hub.playing:
		_fill(_main, null)
		return
	var content: Control = {"forschung": _research, "schiffbau": _yards, "flotten": _fleets, "kommandanten": CommanderView.build.bind(hub), "diplomatie": _diplomacy, "reich": _empire, "logbuch": _log}[panel].call()
	var title := ""
	for p: Array in PANELS:
		if p[0] == panel:
			title = p[1]
	_fill(_main, _window(title, content, close_panel, minf(size.y - 230.0, 780.0)))


## Fenster mit Titel, Schließen-Knopf und Rollbereich, falls der Inhalt zu hoch ist.
func _window(title: String, content: Control, close: Callable, max_h: float) -> Control:
	var head: Array = [UiKit.wide(UiKit.label(title, 24, UiKit.TEXT, true))]
	if close.is_valid():
		head.append(UiKit.button("Schließen", close, "Esc", "", false, 14))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	_scrolls.append({"box": sc, "content": content, "max": max_h})
	return UiKit.column([UiKit.row(head), HSeparator.new(), sc], 10)


func _research() -> Control:
	var g := hub.galaxy
	var me := g.me()
	var cols: Array = []
	for groups: Array in [["Schiffe"], ["Militär", "Wirtschaft"]]:
		var list: Array = []
		var lines := []
		for group: String in groups:
			lines.append_array(GalaxyDB.tech_lines(g.player).filter(func(l: String) -> bool: return GalaxyDB.TECHS[l].group == group))
		var shown := ""
		for line: String in lines:
			var t: Dictionary = GalaxyDB.TECHS[line]
			if t.group != shown:
				shown = t.group
				list.append(UiKit.label(shown, 19, UiKit.BLUE, true))
			var level: int = me.tech[line]
			var active: bool = me.research.get("line", "") == line
			var queued: int = me.queue.count(line)
			var pips: Array = []
			for i in 4:
				var pip := UiKit.bar(1.0, UiKit.GOOD if i < level else (UiKit.WARN if active and i == level else Color(1, 1, 1, 0.15)), 24, 8)
				pip.tooltip_text = "%d. %s" % [i + 1, t.names[i]]
				pips.append(pip)
			var next: String = t.names[level] if level < 4 else "Vollständig erforscht"
			var special := "Schaltet die Klasse für deine Werften frei" if t.has("ship") and level == 0 else ""
			var info := UiKit.column([
				UiKit.row([UiKit.wide(UiKit.label(t.label, 18, UiKit.TEXT, true))] + pips, 5),
				UiKit.label(next, 16, UiKit.TEXT if level < 4 else UiKit.GOOD),
				UiKit.label(special if special != "" else t.text, 14, UiKit.WARN if special != "" else UiKit.DIM)], 2)
			UiKit.wide(info, 330)
			var action: Array = []
			if active:
				var cost := GalaxyDB.tech_cost(line, level)
				action = [live_bar("main", func() -> float: return float(me.research.get("points", 0.0)) / cost, UiKit.WARN, 150, 8),
					live_label("main", func() -> String: return "noch %s" % GalaxyDB.turns_text(maxi(1, ceili((cost - float(me.research.get("points", 0.0))) / maxf(0.1, g.income(g.player).forschung)))), 14, UiKit.WARN),
					UiKit.button("Abbrechen", g.cancel_research.bind(g.player, line), "Der Fortschritt geht verloren.", "", false, 14)]
			elif level < 4:
				action = [UiKit.label("%d Punkte" % int(GalaxyDB.tech_cost(line, level)), 14, UiKit.DIM),
					UiKit.button(("Freischalten" if special != "" else "Erforschen") if me.research.is_empty() else "Einreihen", g.research.bind(g.player, line), "", g.research_problem(g.player, line), false, 15)]
				if queued > 0:
					action = [UiKit.label("Eingereiht: %d" % queued, 14, UiKit.BLUE), UiKit.button("Austragen", g.cancel_research.bind(g.player, line), "", "", false, 14)]
			list.append(UiKit.card(UiKit.row([info, UiKit.wide(UiKit.column(action, 3), 150)], 14), UiKit.WARN if active else Color(UiKit.LINE, 0.25)))
		cols.append(UiKit.column(list, 7))
	return UiKit.row(cols, 18)


func _ship_tip(cls: String, s: Dictionary) -> String:
	var i: Dictionary = GalaxyDB.SHIPS[cls]
	var g := hub.galaxy
	return "%s\n%s\n%s\nFertig in %s, Unterhalt %d Credits je Runde\nReichweite %d je Runde\nUmschalt + Klick bestellt fünf" % [ShipDB.CLASSES[cls].label, ShipDB.CLASSES[cls].get("info", ""),
		GalaxyDB.cost_text(g.ship_cost(s, cls)), GalaxyDB.turns_text(g.yard_turns(s, s.yard.size(), i.work)), int(i.upkeep), int(i.range)]


func _order_ship(sys: int, cls: String) -> void:
	for i in (5 if Input.is_key_pressed(KEY_SHIFT) else 1):
		hub.galaxy.order_ship(sys, cls)


func _yard_rows(area: String, s: Dictionary) -> Array:
	var g := hub.galaxy
	var buttons := HFlowContainer.new()
	buttons.custom_minimum_size.x = 400
	for cls: String in ShipDB.FACTIONS[g.player].classes:
		buttons.add_child(UiKit.button(ShipDB.CLASSES[cls].label, _order_ship.bind(s.id, cls), _ship_tip(cls, s), g.ship_problem(s.id, cls), false, 15))
	var out: Array = [buttons]
	for i in mini(5, s.yard.size()):
		var q: Dictionary = s.yard[i]
		out.append(UiKit.row([UiKit.wide(UiKit.label(ShipDB.CLASSES[q["class"]].label, 15), 130),
			live_bar(area, func() -> float: return 1.0 - float(q.left) / float(q.total), UiKit.BLUE, 130),
			UiKit.wide(live_label(area, func() -> String: return GalaxyDB.turns_text(g.yard_turns(s, i)), 14, UiKit.DIM), 72),
			UiKit.button("Abbrechen", g.cancel_ship.bind(s.id, i), "Die Kosten kommen zurück.", "", false, 13)]))
	if s.yard.size() > 5:
		out.append(UiKit.label("und %d weitere Schiffe" % (s.yard.size() - 5), 14, UiKit.DIM))
	return out


func _yards() -> Control:
	var g := hub.galaxy
	var list: Array = [UiKit.wrap("Jede Werft schafft je Runde eine bestimmte Menge Arbeit, kleine Schiffe werden mehrere in einer Runde fertig. Neue Schiffe schließen sich der Flotte im System an.", 640, 15, UiKit.DIM)]
	for s: Dictionary in g.systems_of(g.player):
		var level := int(s.buildings.get("werft", 0))
		if level == 0:
			continue
		var head := UiKit.column([UiKit.label(s.name, 19, UiKit.TEXT, true), UiKit.label("Werft Stufe %d" % level, 15, UiKit.DIM), UiKit.label(GalaxyDB.SPECIALS[s.special].label if s.special != "" else "", 14, UiKit.WARN),
			UiKit.button("Auf Karte zeigen", hub.show_system.bind(s.id), "", "", false, 13)])
		UiKit.wide(head, 200)
		list.append(UiKit.card(UiKit.row([head, UiKit.column(_yard_rows("main", s))], 16)))
	if list.size() == 1:
		list.append(UiKit.label("Du hast keine Werft. Baue eine in einem deiner Systeme.", 17, UiKit.WARN))
	return UiKit.column(list, 8)


func _place_text(f: Dictionary) -> String:
	var g := hub.galaxy
	if g.fleet(f.id).is_empty():
		return ""
	var here := "Bei %s" % g.systems[f.at].name
	if f.owner != g.player:
		return here
	var d := g.destination(f)
	if d >= 0:
		var n := g.eta(f)
		return "%s, nach %s %s" % [here, g.systems[d].name, "in " + GalaxyDB.turns_text(n) if n > 0 else "noch diese Runde"]
	if f.retreat:
		return here + ", nach Rückzug erschöpft"
	return "%s, Reichweite %d %%" % [here, roundi(float(f.moves) * 100.0)]


func _fleets() -> Control:
	var g := hub.galaxy
	var list: Array = []
	for f: Dictionary in g.fleets_of(g.player):
		var flag: bool = f.ships.any(func(s: Dictionary) -> bool: return s.flag)
		list.append(UiKit.card(UiKit.row([
			UiKit.wide(UiKit.label(("★ " if flag else "") + f.name, 18, UiKit.TEXT, true), 140),
			UiKit.wide(live_label("main", _place_text.bind(f), 16), 270),
			UiKit.wide(UiKit.label("%d Schiffe" % f.ships.size(), 16), 90),
			UiKit.wide(live_label("main", func() -> String: return "Stärke %d" % roundi(g.power(f)), 16, UiKit.DIM), 100),
			live_bar("main", g.fleet_hull.bind(f), UiKit.level_color(g.fleet_hull(f)), 90),
			UiKit.button("Zeigen", hub.show_fleet.bind(f), "", "", f.id in hub.selected, 15)], 10)))
	if list.is_empty():
		list.append(UiKit.label("Du hast keine Flotte. Baue Schiffe in einer Werft.", 17, UiKit.WARN))
	return UiKit.column(list, 6)


## Hologramm des Oberhaupts.
func _ruler_face(id: String, side: float) -> Control:
	var face := ColorRect.new()
	face.custom_minimum_size = Vector2(side, side)
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/portrait.gdshader")
	m.set_shader_parameter("fade", 1.0)
	Portrait.apply(m, "herrscher_" + id, GalaxyDB.empire_color(id))
	face.material = m
	return face


## Bild, Name und Amt des Oberhaupts, dazu seine Worte.
func _ruler(id: String, words: String, width: float, side := 96.0) -> Control:
	var r: Dictionary = GalaxyDB.EMPIRES[id].ruler
	var inner := width - side - 12.0
	var text: Array = [UiKit.label(r.name, 17, UiKit.TEXT, true), UiKit.wrap(r.title, inner, 15, UiKit.DIM)]
	if words != "":
		text.append(UiKit.wrap("„%s“" % words, inner, 16))
	return UiKit.row([_ruler_face(id, side), UiKit.column(text, 3)], 12)


func _diplomacy() -> Control:
	var g := hub.galaxy
	var list: Array = []
	for id: String in g.empires:
		if id == g.player:
			continue
		var e: Dictionary = g.empires[id]
		var c := GalaxyDB.empire_color(id)
		if not e.alive:
			list.append(UiKit.card(UiKit.label(GalaxyDB.empire_name(id) + ": untergegangen", 17, UiKit.DIM)))
			continue
		var r := g.rel(g.player, id)
		var war: bool = r.status == "krieg"
		var ratio := g.empire_power(id) / maxf(1.0, g.empire_power(g.player))
		var strength := "viel schwächer" if ratio < 0.5 else ("schwächer" if ratio < 0.85 else ("etwa gleich stark" if ratio < 1.2 else ("stärker" if ratio < 2.0 else "viel stärker")))
		var foes: Array = g.enemies_of(id).map(func(o: String) -> String: return ShipDB.FACTIONS[o].short)
		var state: String = Galaxy.STATUS_LABEL[r.status]
		if war:
			state += ", %s" % ("du liegst vorn" if g.war_score(g.player, id) > 8.0 else ("du liegst zurück" if g.war_score(g.player, id) < -8.0 else "ausgeglichen"))
		var info := UiKit.column([UiKit.label(GalaxyDB.empire_name(id), 20, c, true),
			UiKit.label("%d Systeme, Flotte %s" % [g.systems_of(id).size(), strength], 15, UiKit.DIM),
			UiKit.label("Im Krieg mit: " + ", ".join(foes) if not foes.is_empty() else "Führt keinen Krieg", 15, UiKit.DIM)], 3)
		UiKit.wide(info, 300)
		var value := float(r.value)
		var mood := UiKit.column([UiKit.label(state, 17, UiKit.BAD if war else (UiKit.GOOD if r.status != "frieden" else UiKit.TEXT), true),
			UiKit.label("Beziehung %+d" % int(value), 15, UiKit.level_color((value + 100.0) / 200.0)),
			UiKit.bar((value + 100.0) / 200.0, UiKit.level_color((value + 100.0) / 200.0), 200)], 4)
		UiKit.wide(mood, 220)
		var acts := HFlowContainer.new()
		acts.custom_minimum_size.x = 330
		for a: Array in ([["frieden", "Frieden anbieten", "Eroberte Systeme behält, wer sie hält."]] if war else [["krieg", "Krieg erklären", "Verbündete des Gegners treten bei. Vertragsbruch schadet deinem Ruf."],
				["pakt", "Nichtangriffspakt", "Verbessert die Beziehung mit der Zeit."], ["buendnis", "Bündnis", "Ihr steht euch bei und dürft durch beide Gebiete fliegen."],
				["geschenk", "Geschenk", "100 Credits für bessere Beziehungen."], ["kuendigen", "Vertrag kündigen", ""]]):
			var problem := g.proposal_problem(g.player, id, a[0])
			if a[0] == "kuendigen" and problem != "" or a[0] == "buendnis" and g.empires.size() < 3:
				continue          # zu zweit gäbe es mit einem Bündnis keinen Gegner mehr
			acts.add_child(UiKit.button(a[1], func() -> void:
				g.propose(id, a[0])
				rebuild(), a[2], problem, false, 14))
		list.append(UiKit.card(UiKit.column([_ruler(id, GalaxyDB.EMPIRES[id].ruler.lines[r.status], 860), UiKit.row([info, mood, acts], 14)], 12), Color(c, 0.5 if war else 0.25)))
	return UiKit.column(list, 8)


## Was einen Ort über andere hebt, leer bei gewöhnlichen.
func _rank(s: Dictionary) -> String:
	return GalaxyDB.SPECIALS[s.special].label if s.special != "" else ("Knotenpunkt" if s.hub else "")


func _out_text(s: Dictionary) -> Array:
	var o := hub.galaxy.system_output(s)
	return GalaxyDB.RESOURCES.map(func(r: String) -> Control:
		return UiKit.label("%s %d" % [GalaxyDB.RES_LABEL[r], int(o[r])], 14, GalaxyDB.RES_COLOR[r]))


func _empire() -> Control:
	var g := hub.galaxy
	var list: Array = []
	for s: Dictionary in g.systems_of(g.player):
		var built: Array = s.buildings.keys().map(func(b: String) -> String: return "%s %d" % [GalaxyDB.BUILDINGS[b].label, int(s.buildings[b])])
		var state := "Wird belagert!" if not s.occ.is_empty() else ("Baut: %s" % GalaxyDB.BUILDINGS[s.build.what].label if not s.build.is_empty() else "Kein Bauauftrag")
		list.append(UiKit.card(UiKit.row([
			UiKit.wide(UiKit.column([UiKit.label(("★ " if s.capital else "") + s.name, 18, UiKit.TEXT, true), UiKit.label("%s, Stufe %d" % [GalaxyDB.PLANETS[s.planet].label, int(s.level)], 14, UiKit.DIM),
				UiKit.label(_rank(s), 14, UiKit.WARN)], 1), 190),
			UiKit.wide(UiKit.column([UiKit.row(_out_text(s), 12), UiKit.wrap(", ".join(built) if not built.is_empty() else "Noch nichts gebaut", 420, 14, UiKit.DIM)], 3), 420),
			UiKit.wide(UiKit.label(state, 15, UiKit.BAD if not s.occ.is_empty() else (UiKit.BLUE if not s.build.is_empty() else UiKit.WARN)), 190),
			UiKit.button("Zeigen", hub.show_system.bind(s.id), "", "", false, 15)], 12)))
	return UiKit.column(list, 6)


func _log() -> Control:
	var g := hub.galaxy
	var list: Array = []
	for i in range(g.log_lines.size() - 1, -1, -1):
		var l: Dictionary = g.log_lines[i]
		var items: Array = [UiKit.wide(UiKit.label("Runde %d" % l.turn, 15, UiKit.DIM), 90), UiKit.wrap(l.text, 560, 16, UiKit.kind_color(l.kind).lerp(UiKit.TEXT, 0.45))]
		if l.sys >= 0:
			items.append(UiKit.button("Zeigen", hub.show_system.bind(l.sys), "", "", false, 13))
		list.append(UiKit.row(items, 10))
	if list.is_empty():
		list.append(UiKit.label("Noch keine Einträge.", 17, UiKit.DIM))
	return UiKit.column(list, 5)


# --- Auswahl rechts -----------------------------------------------------------------

func _build_side() -> void:
	var content: Control = null
	if hub.playing:
		if not hub.selected.is_empty():
			content = _fleet_side()
		elif hub.selected_system >= 0:
			content = _system_side(hub.galaxy.systems[hub.selected_system])
	_fill(_side, content)


func _planet_view(s: Dictionary) -> Control:
	var vc := SubViewportContainer.new()
	vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vc.stretch = true
	vc.custom_minimum_size = Vector2(130, 130)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vc.add_child(vp)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0, 0, 2.05)
	vp.add_child(cam)
	var sun := Vector3(0.6, 0.45, 0.65).normalized()
	if not GalaxyDB.is_planet(s.planet):
		var b := BodyLook.make(s.planet, s.seed, sun, 0.12)
		b.rotation = Vector3(0.45, 0.3, 0.15)
		b.scale *= 0.42
		vp.add_child(b)
		live("side", func() -> void: b.rotate_object_local(Vector3.UP, 0.008))
		return vc
	var m := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radial_segments = 64
	sp.rings = 32
	m.mesh = sp
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/planet.gdshader")
	PlanetLook.apply(mat, s.planet, s.seed)
	mat.set_shader_parameter("sun_dir", sun)
	m.material_override = mat
	m.rotation = Vector3(0.4, 0.5, 0.2)
	vp.add_child(m)
	live("side", func() -> void: m.rotate_object_local(Vector3.UP, 0.012))
	return vc


func _system_side(s: Dictionary) -> Control:
	var g := hub.galaxy
	var mine: bool = s.owner == g.player
	var c := GalaxyDB.empire_color(s.owner)
	var who := GalaxyDB.empire_name(s.owner) if s.owner != "" else "Herrenlos"
	var head := UiKit.column([UiKit.label(s.name, 26, UiKit.TEXT, true), UiKit.label(GalaxyDB.PLANETS[s.planet].label + (", Hauptstadt" if s.capital else ""), 16, UiKit.DIM),
		UiKit.label(who, 17, c, true), UiKit.label("Stufe %d von %d" % [int(s.level), g.level_cap(s)], 16, UiKit.TEXT)], 3)
	if mine and int(s.level) < g.level_cap(s):
		var need: float = GalaxyDB.LEVEL_COST[int(s.level) - 1]
		var dev := UiKit.column([live_bar("side", func() -> float: return float(s.dev) / need, UiKit.GOOD, 230, 6),
			live_label("side", func() -> String: return "Stufe %d in %s" % [int(s.level) + 1, GalaxyDB.turns_text(maxi(1, ceili((need - float(s.dev)) / maxf(0.1, g.development(s)))))] if s.occ.is_empty() else "Belagert, keine Entwicklung", 14, UiKit.DIM)], 2)
		dev.tooltip_text = "Der Ort entwickelt sich von selbst, mit Gebäuden und vor allem Siedlungen schneller."
		head.add_child(dev)
	var items: Array = [UiKit.row([_planet_view(s), head], 14), UiKit.row(_out_text(s), 12)]
	if s.special != "":
		var sp: Dictionary = GalaxyDB.SPECIALS[s.special]
		items.append(UiKit.card(UiKit.column([UiKit.label("Einzigartig: " + sp.label, 17, UiKit.WARN, true), UiKit.wrap(sp.text, 395, 15)], 3), Color(UiKit.WARN, 0.6)))
	if s.hub:
		items.append(UiKit.wrap("Knotenpunkt: auf Routen von und nach hier kommst du 50 % weiter, +90 Credits je Runde, Sicht zwei Sprünge weit.", 420, 15, UiKit.BLUE))
	if GalaxyDB.PLANETS[s.planet].info != "":
		items.append(UiKit.wrap(GalaxyDB.PLANETS[s.planet].info, 420, 15, UiKit.DIM))
	if not s.occ.is_empty():
		items.append(UiKit.label("%s nimmt das System ein, noch %s" % [GalaxyDB.empire_name(s.occ.by), GalaxyDB.turns_text(maxi(1, ceili((1.0 - float(s.occ.progress)) / maxf(0.01, g.siege_rate(s, s.occ.by)) - 0.001)))], 15, GalaxyDB.empire_color(s.occ.by), true))
		items.append(live_bar("side", func() -> float: return s.occ.get("progress", 0.0), GalaxyDB.empire_color(s.occ.by), 420, 8))
	elif not mine:
		var hint := "Schicke eine Flotte hierher. Steht sie am Ende der Runde allein da, nimmt sie das System ein, bei etwa %s." % GalaxyDB.turns_text(ceili(g.occupation_turns(s) - 0.001)) if s.owner == "" or g.at_war(g.player, s.owner) else (
			"Verbündetes Gebiet. Deine Flotten dürfen passieren." if g.allied(g.player, s.owner) else "Fremdes Gebiet. Nur im Krieg oder mit Bündnis zugänglich.")
		items.append(UiKit.wrap(hint, 420, 15, UiKit.DIM))
	items.append(HSeparator.new())
	items.append(UiKit.label("Gebäude  %d von %d Bauplätzen, bis Stufe %d" % [s.buildings.size(), g.slots(s), int(s.level)], 17, UiKit.BLUE, true))
	for b: String in GalaxyDB.BUILDING_ORDER:
		var level := int(s.buildings.get(b, 0))
		if not mine and level == 0:
			continue
		var info: Dictionary = GalaxyDB.BUILDINGS[b]
		if b == "festung" and level > 0:
			items.append(UiKit.wrap("Im Feld: " + DefenseDB.summary(s.owner, level), 420, 14, UiKit.DIM))
			if g.forts_state(s.id) < 0.995:
				items.append(UiKit.label("Anlagen beschädigt, %d von %d einsatzbereit" % [g.forts_ready(s.id).size(), g.forts(s.id).size()], 14, UiKit.WARN))
		var line: Array = [UiKit.wide(UiKit.label(info.label, 16, UiKit.TEXT if level > 0 else UiKit.DIM), 150),
			UiKit.wide(UiKit.label("Stufe %d" % level if level > 0 else "", 15, UiKit.DIM), 62)]
		if mine and s.build.get("what", "") == b:
			line.append(live_bar("side", func() -> float: return 1.0 - float(s.build.get("left", 0.0)) / float(s.build.get("total", 1.0)), UiKit.BLUE, 76))
			line.append(live_label("side", func() -> String: return GalaxyDB.turns_text(int(s.build.get("left", 0))), 14, UiKit.BLUE))
			line.append(UiKit.button("Abbrechen", g.cancel_build.bind(s.id), "Die Kosten kommen zurück.", "", false, 13))
		elif mine and level < g.level_cap(s):
			var tip := "%s\n%s\nBauzeit %s" % [info.text, GalaxyDB.cost_text(GalaxyDB.building_cost(b, level + 1)),
				GalaxyDB.turns_text(GalaxyDB.building_turns(b, level + 1))]
			line.append(UiKit.wide(UiKit.button("Bauen" if level == 0 else "Ausbauen auf %d" % (level + 1), g.build.bind(s.id, b), tip, g.building_problem(s.id, b), false, 14), 170))
		items.append(UiKit.row(line, 8))
	if mine and s.buildings.has("werft"):
		items.append(HSeparator.new())
		items.append(UiKit.label("Werft", 17, UiKit.BLUE, true))
		items.append_array(_yard_rows("side", s))
	if hub.map.is_seen({"owner": "", "at": s.id}):
		var here := g.fleets_at(s.id)
		if not here.is_empty():
			items.append(HSeparator.new())
			items.append(UiKit.label("Flotten", 17, UiKit.BLUE, true))
		for f: Dictionary in here:
			items.append(UiKit.row([UiKit.wide(UiKit.label("%s, %s" % [ShipDB.FACTIONS[f.owner].short, f.name] if f.owner != g.player else f.name, 16, GalaxyDB.empire_color(f.owner))),
				UiKit.label("%d Schiffe, Stärke %d" % [f.ships.size(), roundi(g.power(f))], 15, UiKit.DIM),
				UiKit.button("Wählen", hub.select_fleet.bind(f.id), "", "", false, 13)], 10))
	else:
		items.append(UiKit.label("Außer Reichweite der Sensoren", 15, UiKit.DIM))
	return _window("System", UiKit.column(items, 7), hub.select_system.bind(-1), size.y - 340.0)


func _toggle_mark(id: int) -> void:
	if id in hub.marked:
		hub.marked.erase(id)
	else:
		hub.marked.append(id)


## Klassen einer Flotte, große zuerst.
func _classes(f: Dictionary) -> Array:
	var out: Array = ShipDB.FACTIONS[f.owner].classes.duplicate()
	out.reverse()
	return out.filter(func(c: String) -> bool: return f.ships.any(func(s: Dictionary) -> bool: return s["class"] == c))


func _average_hull(ships: Array) -> float:
	var h := 0.0
	for s: Dictionary in ships:
		h += float(s.hull)
	return h / maxf(1.0, ships.size())


func _class_card(cls: String, ships: Array, may_mark: bool) -> Control:
	var open := _open_class == cls
	var marked := ships.filter(func(s: Dictionary) -> bool: return s.id in hub.marked).size()
	var flag := ships.any(func(s: Dictionary) -> bool: return s.flag)
	var line: Array = [UiKit.button("▾" if open else "▸", func() -> void: _open_class = "" if open else cls, "Einzelne Schiffe zeigen", "", open, 14),
		UiKit.wide(UiKit.label("%s%d × %s" % ["★ " if flag else "", ships.size(), ShipDB.CLASSES[cls].label], 16, UiKit.TEXT, true)),
		live_bar("side", _average_hull.bind(ships), UiKit.level_color(_average_hull(ships)), 60)]
	if may_mark:
		line.append(UiKit.button("−", _mark_class.bind(ships, -1), "Eins weniger markieren", "" if marked > 0 else "Keins markiert", false, 14))
		line.append(UiKit.wide(UiKit.label(str(marked), 16, UiKit.WARN if marked > 0 else UiKit.DIM), 20))
		line.append(UiKit.button("+", _mark_class.bind(ships, 1), "Eins mehr markieren, mit Umschalt alle. Markierte Schiffe teilst du mit T ab.", "", false, 14))
	return UiKit.card(UiKit.row(line, 8), Color(UiKit.BLUE, 0.5) if open else Color(UiKit.LINE, 0.25))


func _mark_class(ships: Array, step_by: int) -> void:
	var all := Input.is_key_pressed(KEY_SHIFT)
	for s: Dictionary in ships:
		if (step_by > 0) != (s.id in hub.marked):
			_toggle_mark(s.id)
			if not all:
				return


## Wer die Flotte in die Schlacht führt und wie viele Schiffe jeder hat.
func _command(f: Dictionary) -> Control:
	var g := hub.galaxy
	var wings := g.wings_of(f).values()
	var mother: bool = f.ships.any(func(s: Dictionary) -> bool: return s.flag)
	var parts: Array[String] = []
	if mother:
		parts.append("Mutterschiff %d" % wings.count(0))
	var leads := g.commanders_in(f)
	for i in leads.size():
		parts.append("%s %d" % [leads[i].name, wings.count(i + 1)])
	return UiKit.column([UiKit.label("Du führst diese Flotte in der Schlacht selbst." if mother else "Ohne Mutterschiff kämpft dieser Verband automatisch.", 15, UiKit.BLUE if mother else UiKit.WARN),
		UiKit.wrap("Schiffe je Verband: " + ", ".join(parts), 420, 15, UiKit.DIM) if not leads.is_empty() else UiKit.label("Kein Kommandant an Bord (Y)", 15, UiKit.DIM)], 2)


## Gibt das Schiff an den nächsten Verband der Flotte weiter.
func _next_wing(f: Dictionary, s: Dictionary) -> void:
	var g := hub.galaxy
	var order: Array = [""] if f.ships.any(func(x: Dictionary) -> bool: return x.flag) else []
	order.append_array(g.commanders_in(f).map(func(c: Dictionary) -> String: return c.id))
	var now: int = g.wings_of(f)[s.id]
	var at := order.find("" if now == 0 else g.commanders_in(f)[now - 1].id)
	g.assign_ship(s.id, order[(at + 1) % order.size()])


func _wing_button(s: Dictionary) -> Control:
	var g := hub.galaxy
	var f := CommanderView.fleet_of(g, s.id)
	var leads := g.commanders_in(f)
	if s.flag or leads.is_empty() or not g.commander_on(s.id).is_empty():
		return null
	var now: int = g.wings_of(f)[s.id]
	return UiKit.button("Mutterschiff" if now == 0 else String(leads[now - 1].name).get_slice(" ", 0), _next_wing.bind(f, s), "Verband wechseln: Mutterschiff oder ein Kommandant", "", false, 13)


func _ship_card(s: Dictionary, own: bool, alone: bool) -> Control:
	var on: bool = s.id in hub.marked
	var name_text := "%s%s" % ["★ " if s.flag else "", s.name]
	var who: String = "Du" if s.flag else hub.galaxy.commander_on(s.id).get("name", "")
	var left := UiKit.column([UiKit.label(name_text, 16, UiKit.TEXT, true), UiKit.label(ShipDB.CLASSES[s["class"]].label + (", " + who if who != "" else ""), 14, UiKit.DIM)], 0)
	UiKit.wide(left)
	var line: Array = [left, live_bar("side", func() -> float: return s.hull, UiKit.level_color(s.hull), 70)]
	if own and alone:
		var wing := _wing_button(s)
		if wing:
			line.append(wing)
		line.append(UiKit.button("Markiert" if on else "Markieren", _toggle_mark.bind(s.id), "Markierte Schiffe lassen sich mit T abteilen.", "", on, 13))
		if not s.flag:
			line.append(UiKit.button("★", hub.galaxy.set_flagship.bind(s.id), "Zum Flaggschiff machen. Du ziehst auf dieses Schiff um.", "", false, 13))
	return UiKit.card(UiKit.row(line, 8))


func _fleet_side() -> Control:
	var g := hub.galaxy
	var items: Array = []
	var list: Array = hub.selected.map(func(id: int) -> Dictionary: return g.fleet(id)).filter(func(f: Dictionary) -> bool: return not f.is_empty())
	var mine := not hub.own_selected().is_empty()
	if mine:
		var acts := HFlowContainer.new()
		acts.custom_minimum_size.x = 420
		for a: Array in [["vereinen", "Vereinen"], ["teilen", "Teilen"], ["werft", "Zur Werft"], ["stopp", "Weg löschen"]]:
			acts.add_child(UiKit.button("%s  %s" % [MapHotkeys.label(a[0]), a[1]], hub.action.bind(a[0]), "", "", false, 15))
		items.append(acts)
		if list.size() == 1 and not hub.marked.is_empty() and list[0].ships.size() > hub.marked.size():
			items.append(UiKit.button("Markierte Schiffe verschrotten", func() -> void:
				for id: int in hub.marked.duplicate():
					g.scrap(list[0], id)
				hub.marked.clear(), "Bringt bis zu 40 % der Kosten zurück.", "", false, 14))
	for f: Dictionary in list:
		var own: bool = f.owner == g.player
		items.append(UiKit.row([UiKit.wide(UiKit.label(f.name if own else "%s, %s" % [ShipDB.FACTIONS[f.owner].short, f.name], 20, GalaxyDB.empire_color(f.owner), true)),
			live_label("side", func() -> String: return "Stärke %d" % roundi(g.power(f)), 16, UiKit.DIM)]))
		items.append(live_label("side", _place_text.bind(f), 16, UiKit.TEXT))
		if own and list.size() == 1:
			items.append(_command(f))
		if list.size() > 3:
			continue
		if f.ships.size() <= 8:
			for s: Dictionary in f.ships:
				items.append(_ship_card(s, own, list.size() == 1))
			continue
		# Große Flotten nach Klassen gebündelt, ein Klick klappt die Schiffe aus.
		for cls: String in _classes(f):
			var ships: Array = f.ships.filter(func(s: Dictionary) -> bool: return s["class"] == cls)
			items.append(_class_card(cls, ships, own and list.size() == 1))
			if _open_class == cls:
				for s: Dictionary in ships:
					items.append(_ship_card(s, own, list.size() == 1))
	return _window("Flotte" if list.size() == 1 else "%d Flotten" % list.size(), UiKit.column(items, 7), hub.select_system.bind(-1), size.y - 340.0)


# --- Fenster ----------------------------------------------------------------------

func _build_modal() -> void:
	_shade.visible = popup != ""
	_modal.visible = popup != ""
	if popup == "":
		_fill(_modal, null)
		return
	_fill(_modal, {"haupt": _p_main, "neu": _p_new, "willkommen": _p_welcome, "pause": _p_pause, "optionen": _p_options, "laden": _p_load,
		"hilfe": _p_help, "schlacht": _p_battle, "angebot": _p_offer, "ende": _p_end, "ergebnis": _p_report}[popup].call())
	# Im Hauptmenü liegt der Text ohne Rahmen auf der Brücke.
	if popup == "haupt":
		_modal.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	else:
		_modal.remove_theme_stylebox_override("panel")
	for b: Button in _modal.find_children("*", "Button", true, false):
		if b.focus_mode == Control.FOCUS_ALL and not b.disabled and popup != "optionen":
			b.grab_focus()
			break


func _big(text: String, what: Callable, tip := "", problem := "") -> Button:
	var b := UiKit.button(text, what, tip, problem, false, 20)
	b.custom_minimum_size = Vector2(420, 50)
	b.focus_mode = Control.FOCUS_ALL
	return b


func _continue() -> void:
	var last := _last_played(SaveGames.list(), Career.load_saved())
	if last.is_empty():
		return
	if last.path != "":
		hub.load_game(last.path)
	else:
		hub.career_wanted.emit()


func _p_main() -> Control:
	var saves := SaveGames.list()
	var career := Career.load_saved()
	var items: Array = [UiKit.label("PROJEKT R", 84, UiKit.TEXT, true), UiKit.label(Updater.version_text(), 16, UiKit.DIM)]
	if Updater.note != "":
		items.append_array([UiKit.wrap(Updater.note, MENU_WIDTH, 16, UiKit.WARN), _big("Download-Seite öffnen", Updater.open_download)])
	items.append(UiKit.wide(HSeparator.new(), MENU_WIDTH))
	var last := _last_played(saves, career)
	if not last.is_empty():
		items.append(_mode("Fortsetzen", last.text, _continue, true))
	items.append_array([
		_mode("Kampagne", "%s, Mission %d von %d" % [("%s %s" % [career.rank_label(), career.name]).strip_edges(), mini(career.mission + 1, CareerDB.MISSIONS.size()), CareerDB.MISSIONS.size()] if career
			else "Vom Kanonier an einem einzelnen Geschütz bis zum Admiral", func() -> void: hub.career_wanted.emit()),
		_mode("Galaxie erobern", "Rundenbasiert: Flotten, Forschung, Schiffbau und Kriege", show_popup.bind("neu")),
		_mode("Einzelne Schlacht", "Sofort in den Kampf, mit Seite, Flotte und Gelände nach Wahl", func() -> void: hub.single_battle_wanted.emit()),
		HSeparator.new(),
		UiKit.row([_small("Spiel laden", show_popup.bind("laden"), "" if not saves.is_empty() else "Noch kein Spielstand"), _small("Optionen", show_popup.bind("optionen"))], 10),
		UiKit.row([_small("Tasten", show_popup.bind("hilfe")), _small("Beenden", get_tree().quit)], 10),
		UiKit.label("Pfeiltasten und Eingabe gehen auch.    O Optionen    H Tasten", 14, UiKit.DIM)])
	return UiKit.column(items, 10)


## Der jüngere von beiden: Spielstand der Galaxie oder Laufbahn der Kampagne. Leer, wenn es nichts gibt.
func _last_played(saves: Array[Dictionary], career: Career) -> Dictionary:
	var at := FileAccess.get_modified_time(Career.path) if career and not career.done() else 0
	if not saves.is_empty() and int(saves[0].time) >= at:
		return {"path": saves[0].path, "text": "Galaxie erobern: %s, Runde %d" % [GalaxyDB.empire_name(saves[0].player), saves[0].turn]}
	if at > 0:
		return {"path": "", "text": "Kampagne: %s" % career.current().title}
	return {}


## Schaltfläche mit einer Zeile Erklärung darunter.
func _mode(title: String, text: String, what: Callable, active := false) -> Button:
	var b := UiKit.button("", what, "", "", active)
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(MENU_WIDTH, 76)
	var c := UiKit.column([UiKit.label(title, 23, UiKit.TEXT, true), UiKit.label(text, 15, UiKit.DIM)], 0)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.offset_left = 20.0
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for l: Control in c.get_children():
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(c)
	return b


func _small(text: String, what: Callable, problem := "") -> Button:
	var b := UiKit.button(text, what, "", problem, false, 18)
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size.y = 46.0
	return UiKit.wide(b) as Button


func _pick(key: String, v: Variant) -> void:
	_setup[key] = v


func _start() -> void:
	hub.new_game(_setup.faction, _setup.size, _setup.difficulty)


func _p_new() -> Control:
	var cards: Array = []
	for id: String in GalaxyDB.EMPIRES:
		var e: Dictionary = GalaxyDB.EMPIRES[id]
		var on: bool = _setup.faction == id
		var c := UiKit.column([UiKit.label(GalaxyDB.empire_name(id), 20, GalaxyDB.empire_color(id), true), _ruler(id, e.motto, 380),
			UiKit.wrap(e.style, 380, 17), UiKit.wrap("Schiffe: " + ", ".join(ShipDB.FACTIONS[id].classes.map(func(k: String) -> String: return ShipDB.CLASSES[k].label)), 380, 15, UiKit.DIM),
			UiKit.label("Bis zu %d Schiffe je Flotte" % GalaxyDB.max_ships(id), 16, UiKit.BLUE), UiKit.label(e.bonus_text, 16, UiKit.GOOD), UiKit.button("Gewählt" if on else "Wählen", _pick.bind("faction", id), "", "", on)], 8)
		cards.append(UiKit.card(c, GalaxyDB.empire_color(id) if on else Color(UiKit.LINE, 0.25)))
	var sizes: Array = [UiKit.wide(UiKit.label("Größe der Galaxie", 17), 190)]
	for i in GalaxyDB.MAP_SIZES.size():
		sizes.append(UiKit.button("%s, %d Systeme" % GalaxyDB.MAP_SIZES[i], _pick.bind("size", i), "", "", _setup.size == i))
	var hard: Array = [UiKit.wide(UiKit.label("Gegner", 17), 190)]
	for i in ShipDB.DIFFICULTY.size():
		hard.append(UiKit.button(ShipDB.DIFFICULTY[i], _pick.bind("difficulty", i), "Einkommen der Gegner: %d %%" % int(100.0 * GalaxyDB.DIFFICULTY_INCOME[i]), "", _setup.difficulty == i))
	return _window("Galaxie erobern", UiKit.column([UiKit.row(cards, 10), UiKit.row(sizes), UiKit.row(hard), _big("Beginnen (Eingabe)", _start)], 16), close_popup, 800.0)


func _p_welcome() -> Control:
	var g := hub.galaxy
	var ship: String = hub.flag_ship().get("name", "")
	return _window("Willkommen auf der Brücke der %s" % ship, UiKit.column([
		UiKit.wrap("Von hier aus führst du die Fraktion %s%s. Der Holotisch vor dir zeigt die Galaxie, die Konsolen öffnen Forschung, Schiffbau und Diplomatie." % [GalaxyDB.empire_name(g.player), ". Deine Besatzungen sind Roboter, du gehörst zu den Menschen, die sie gebaut haben" if g.player == "konfoederation" else ""], 640),
		UiKit.wrap("Du gewinnst, wenn dir %d Prozent aller Systeme gehören. Herrenlose Systeme nimmst du ein, indem du eine Flotte hinschickst. Manche werden von Piraten bewacht, vor allem Knotenpunkte und einzigartige Orte (golden)." % int(GalaxyDB.VICTORY_SHARE * 100.0), 640),
		UiKit.wrap("Gespielt wird in Runden: Flotten ziehen sofort, so weit ihre Reichweite geht. Mit der Leertaste beendest du die Runde, dann ziehen die anderen. V öffnet die Karte.", 640, 17, UiKit.WARN),
		_big("Los geht's (Eingabe)", close_popup)], 14), Callable(), 700.0)


func _p_pause() -> Control:
	return _window("Menü", UiKit.column([_big("Weiter (Esc)", close_popup),
		_big("Speichern", func() -> void: hub.save_game(SaveGames.next_title()), "Legt einen neuen Spielstand an. F5 überschreibt den Schnellstand."),
		_big("Laden", show_popup.bind("laden")), _big("Optionen", show_popup.bind("optionen")), _big("Tastenübersicht", show_popup.bind("hilfe")),
		_big("Speichern und zum Hauptmenü", func() -> void:
			SaveGames.save(hub.galaxy, SaveGames.AUTO)
			hub.to_main_menu()),
		_big("Speichern und beenden", func() -> void:
			SaveGames.save(hub.galaxy, SaveGames.AUTO)
			get_tree().quit())], 10), Callable(), 700.0)


func _p_load() -> Control:
	var list: Array = []
	for s: Dictionary in SaveGames.list():
		list.append(UiKit.card(UiKit.row([UiKit.wide(UiKit.label(s.title, 18, UiKit.TEXT, true), 200),
			UiKit.wide(UiKit.label(GalaxyDB.empire_name(s.player), 16, GalaxyDB.empire_color(s.player)), 210),
			UiKit.wide(UiKit.label("%s, %d Systeme" % ["Runde %d" % s.turn, int(s.systems)], 16, UiKit.DIM), 200),
			UiKit.wide(UiKit.label(s.saved, 15, UiKit.DIM), 170),
			UiKit.button("Laden", hub.load_game.bind(s.path)), UiKit.button("Löschen", func() -> void:
				SaveGames.remove(s.path)
				rebuild(), "", "", false, 14)], 10)))
	if list.is_empty():
		list.append(UiKit.label("Es gibt noch keinen Spielstand.", 17, UiKit.DIM))
	return _window("Spiel laden", UiKit.column(list, 6), close_popup, 640.0)


func _p_options() -> Control:
	return _window("Optionen", OptionsView.new(), close_popup, 860.0)


func _p_help() -> Control:
	var cols: Array = []
	for group: Array in [[0, 4], [1, 3], [2]]:
		var list: Array = []
		for i: int in group:
			list.append(UiKit.label(MapHotkeys.LIST[i][0], 19, UiKit.BLUE, true))
			for h: Array in MapHotkeys.LIST[i][1]:
				if h[2] != "":
					list.append(UiKit.row([UiKit.wide(UiKit.label(h[2], 16, UiKit.WARN, true), 96), UiKit.label(h[3], 16)]))
		if group[0] == 2:
			list.append(UiKit.label("Maus auf der Karte", 19, UiKit.BLUE, true))
			for t: String in ["Linksklick: Flotte oder System wählen", "Links ziehen: mehrere Flotten wählen", "Rechtsklick: Flotte hinschicken", "Umschalt + Rechtsklick: Ziel anhängen",
					"Mausrad: Zoom, Mitte ziehen: schieben"]:
				list.append(UiKit.label(t, 16))
		cols.append(UiKit.wide(UiKit.column(list, 4), 370))
	return _window("Tasten auf Brücke und Karte", UiKit.column([UiKit.row(cols, 20), UiKit.label("In der Schlacht zeigt H die Tasten der Schlacht.", 15, UiKit.DIM)], 12), close_popup, 820.0)


func _p_battle() -> Control:
	var g := hub.galaxy
	if g.battle.is_empty():
		return UiKit.label("")
	var pair := g.battle_fleets()
	var cols: Array = []
	for f: Dictionary in pair:
		var list: Array = [UiKit.label(GalaxyDB.empire_name(f.owner), 20, GalaxyDB.empire_color(f.owner), true), UiKit.label("%s, Stärke %d" % [f.name, roundi(g.battle_power(f))], 16, UiKit.DIM)]
		var forts := g.forts_for(f)
		if not forts.is_empty():
			var state := _average_hull(forts)
			list.append(UiKit.row([UiKit.wide(UiKit.label("%d Verteidigungsanlagen" % forts.size() if forts.size() > 1 else "1 Verteidigungsanlage", 16, UiKit.WARN), 300), UiKit.bar(state, UiKit.level_color(state), 70)]))
		if f.ships.size() > 8:
			for cls: String in _classes(f):
				var group: Array = f.ships.filter(func(s: Dictionary) -> bool: return s["class"] == cls)
				list.append(UiKit.row([UiKit.wide(UiKit.label("%d × %s" % [group.size(), ShipDB.CLASSES[cls].label], 16), 300), UiKit.bar(_average_hull(group), UiKit.level_color(_average_hull(group)), 70)]))
			cols.append(UiKit.card(UiKit.column(list, 5), Color(GalaxyDB.empire_color(f.owner), 0.5)))
			continue
		for s: Dictionary in f.ships:
			list.append(UiKit.row([UiKit.wide(UiKit.label(("★ " if s.flag else "") + s.name, 16), 160), UiKit.wide(UiKit.label(ShipDB.CLASSES[s["class"]].label, 15, UiKit.DIM), 140), UiKit.bar(s.hull, UiKit.level_color(s.hull), 70)]))
		cols.append(UiKit.card(UiKit.column(list, 5), Color(GalaxyDB.empire_color(f.owner), 0.5)))
	var chance := g.win_chance(pair[0], pair[1])
	var lead := "Du führst die Flotte von deinem Mutterschiff aus."
	return _window("Schlacht um %s" % g.systems[g.battle.sys].name, UiKit.column([UiKit.row(cols, 14),
		UiKit.label("Aussicht bei automatischer Auswertung: %d %% Sieg" % int(chance * 100.0), 17, UiKit.level_color(chance)), UiKit.label(lead, 15, UiKit.DIM),
		UiKit.row([UiKit.button("Selbst führen (Eingabe)", hub.battle_lead, "", "", true, 18), UiKit.button("Automatisch (A)", hub.battle_auto, "", "", false, 18),
			UiKit.button("Ausweichen (Rücktaste)", hub.battle_evade, "Die Flotte flieht ins nächste eigene System und nimmt dabei Schaden.", "", false, 18)], 10)], 14), Callable(), 800.0)


func _p_report() -> Control:
	if hub.reports.is_empty():
		return UiKit.label("")
	var more := hub.reports.size() - 1
	var foot: Array = [UiKit.button("Weiter (Eingabe)", hub.report_read, "", "", true, 18)]
	if more > 0:
		foot.append(UiKit.button("Alle schließen", hub.reports_skip, "", "", false, 18))
		foot.append(UiKit.label("Noch %d %s" % [more, "Bericht" if more == 1 else "Berichte"], 16, UiKit.DIM))
	return UiKit.column([_window("Schlachtbericht", ReportView.build(hub.galaxy, hub.reports[0]), Callable(), 680.0), UiKit.row(foot, 10)], 12)


func _answer(yes: bool) -> void:
	if not hub.galaxy.offers.is_empty():
		hub.galaxy.answer_offer(hub.galaxy.offers[0], yes)
	if hub.galaxy.offers.is_empty():
		close_popup()


func _p_offer() -> Control:
	var g := hub.galaxy
	if g.offers.is_empty():
		return UiKit.label("")
	var o: Dictionary = g.offers[0]
	return _window("Nachricht: " + GalaxyDB.empire_name(o.from), UiKit.column([UiKit.label("Vorschlag: " + Galaxy.STATUS_LABEL[o.type], 18, GalaxyDB.empire_color(o.from), true),
		_ruler(o.from, GalaxyDB.EMPIRES[o.from].ruler.lines["angebot_" + o.type], 560, 120.0), UiKit.row([UiKit.button("Annehmen (Eingabe)", _answer.bind(true), "", "", false, 18), UiKit.button("Ablehnen (Rücktaste)", _answer.bind(false), "", "", false, 18)], 10)], 14), Callable(), 600.0)


func _p_end() -> Control:
	var g := hub.galaxy
	var won: bool = g.me().alive
	return _window("Sieg!" if won else "Dein Reich ist gefallen", UiKit.column([
		UiKit.wrap("%s beherrscht die Galaxie. In Runde %d gehören dir %d von %d Systemen." % [GalaxyDB.empire_name(g.player), g.turn, g.systems_of(g.player).size(), g.systems.size()] if won
			else "In Runde %d ist dein letztes System verloren gegangen." % g.turn, 560, 18),
		_big("Weiterspielen" if won else "Galaxie ansehen", close_popup), _big("Zum Hauptmenü", hub.to_main_menu)], 14), Callable(), 600.0)
