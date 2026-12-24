class_name DeployView
extends RefCounted
## Aufmarsch vor der Schlacht, nach dem Vorbild klassischer Weltraum-RTS: unten die Befehlsleiste mit Übersichtskarte,
## drei Verbänden aus Schiffskarten und Startknopf, oben die Stärke beider Seiten.
## Karten zieht man zwischen Verbänden, in die Reserve oder direkt auf das Schlachtfeld.

const BAR := 306.0
const CARD := Vector2(72, 80)
const SMALL := Vector2(72, 44)
const MODES := [["Ausgewogen", "ausgewogen", "Alle drei Verbände werden etwa gleich stark"],
	["Große zu mir", "schwer", "Großkampfschiffe, Träger und Kreuzer folgen dem Mutterschiff"],
	["Kleine zu mir", "leicht", "Die kleinen Schiffe folgen dem Mutterschiff, die großen den Kommandanten"]]
const FORMATION_TIP := ["Verbände nebeneinander, volle Feuerkraft nach vorn", "Kommandanten vorn, das Mutterschiff dahinter",
	"Kommandanten weit außen, sie nehmen den Feind in die Zange", "Verbände stehen dicht vor dem Mutterschiff"]
## Lage von Mutterschiff und beiden Verbänden auf den Knöpfen, Maße von -1 bis 1.
const FORMATION_DOTS := [[Vector2(0, 0), Vector2(-0.7, 0), Vector2(0.7, 0)], [Vector2(0, 0.6), Vector2(-0.5, -0.4), Vector2(0.5, -0.4)],
	[Vector2(0, 0.5), Vector2(-1.0, -0.3), Vector2(1.0, -0.3)], [Vector2(0, 0.6), Vector2(-0.32, -0.3), Vector2(0.32, -0.3)]]
const PLAN_SHORT := {"frei": "Frei", "flanke": "Flanke", "nah": "Bei dir", "halten": "Halten"}
const PLAN_TIP := {"frei": "Führt selbst: Er sucht sich Ziele und Wege allein", "flanke": "Über die Flanke: Er umgeht den Feind und greift von der Seite an",
	"nah": "Bleibt bei dir: Sein Verband folgt dem Mutterschiff", "halten": "Hält Stellung: Er bleibt im Aufmarschraum stehen"}
const ROLE_SHORT := {"fregatte": "Fregatte", "torpedo": "Torpedo", "hilfe": "Hilfe", "kreuzer": "Kreuzer", "traeger": "Träger", "schlachtschiff": "Großschiff"}
const GROUND_TIP := {"offen": "Freie Sicht, keine Deckung", "asteroiden": "Felsen decken, Trümmer bremsen große Schiffe", "nebel": "Nebel verbirgt Schiffe, Schilde laden darin nicht",
	"truemmer": "Wracks decken, Trümmer bremsen große Schiffe", "schwarzes_loch": "Der Sog zieht an allen Schiffen"}

var hud: Hud
var main: Main
var cards: Array[Dictionary] = []      # {rect, wing, wait, cls, ships}
var leads: Array[Dictionary] = []      # Karten der Flaggschiffe: {rect, ship}. Sie lassen sich wählen, nicht verschieben.
var zones: Array[Dictionary] = []      # Ablageflächen: {rect, wing, wait, seat}
var plates: Array[Rect2] = []          # Tafeln über dem Schlachtfeld, sie schlucken Klicks
var radar := Rect2()
var note := ""                         # Hinweis, wenn etwas nicht geht
var note_t := 0.0
var held: Ship                         # Schiff, dessen Karte gerade gezogen wird
var held_from := Vector2.ZERO
var held_all: Array = []               # mit Umschalt: alle Schiffe der Karte
var formation := -1                    # zuletzt gewählte Formation, -1 nach einer Änderung von Hand
var _last := {}                        # Karte -> zuletzt gewähltes Schiff
var _tip := {}                         # Hinweis zur Fläche unter der Maus: {rect, text}
var _sheet := {}                       # Klasse unter der Maus: {rect, cls, faction, ship, title, sub, color}
var _share: Array[float] = [0.0, 0.0, 0.0]


func _init(h: Hud) -> void:
	hud = h
	main = h.main


func say(t: String) -> void:
	note = t
	note_t = 4.0


func bar_top() -> float:
	return hud.size.y - BAR


# --- Maus ---------------------------------------------------------------------

## Nimmt den Mausdruck an, wenn er die Leiste oder eine Tafel trifft.
func press(p: Vector2) -> bool:
	if radar.has_point(p):
		look_at_radar(p)
		return true
	for c in leads:
		if (c.rect as Rect2).has_point(p):
			main.deploy_ship = c.ship
			main.deploy_group = ""
			main.click_sound()
			return true
	for c in cards:
		if (c.rect as Rect2).has_point(p):
			var list: Array = c.ships
			var key := "%s%d%s" % [c.cls, c.wing, c.wait]
			var k := (list.find(_last.get(key)) + 1) % list.size()
			held = list[k]
			_last[key] = held
			held_from = p
			held_all = list.duplicate() if Input.is_key_pressed(KEY_SHIFT) else [held]
			main.deploy_ship = held
			main.deploy_group = ""
			main.click_sound()
			return true
	return p.y > bar_top() or plates.any(func(r: Rect2) -> bool: return r.has_point(p))


func look_at_radar(p: Vector2) -> void:
	var v := (p - radar.get_center()) / (radar.size.x * 0.5) * 5200.0
	main.bird.focus = Vector3(v.x, 0, v.y)


func release(p: Vector2) -> void:
	if held == null:
		return
	var s := held
	var all := held_all
	held = null
	if p.distance_to(held_from) < 12.0:
		return
	drop(s, p, all)


## Legt ein Schiff an dieser Stelle ab: Verband, Reserve, Kommandantenplatz oder Schlachtfeld.
func drop(s: Ship, p: Vector2, all: Array = []) -> void:
	var b := main.battle
	var why := ""
	for z in zones:
		if (z.rect as Rect2).has_point(p):
			if z.seat:
				why = b.promote(s, z.wing)
			else:
				for x: Ship in (all if s in all else [s]):
					why = b.assign(x, z.wing, z.wait)
					if why != "":
						break
			if why != "":
				say(why)
			main.click_sound()
			return
	if p.y < bar_top() and s in b.supply[0]:      # aus der Reserve aufs Feld gezogen
		why = b.assign(s, s.wing, false)
		if why != "":
			say(why)
		elif s.group == "":
			main.place_ship(s, main.bird.ground(p))


# --- Bausteine ------------------------------------------------------------------

func _over(r: Rect2) -> bool:
	return r.has_point(hud.get_local_mouse_position())


## Tafel mit abgeschrägten Ecken und Farbverlauf.
func _plate(r: Rect2, c: Color, cut := 12.0) -> void:
	var a := r.position
	var e := r.end
	var pts := PackedVector2Array([a, Vector2(e.x - cut, a.y), Vector2(e.x, a.y + cut), e, Vector2(a.x + cut, e.y), Vector2(a.x, e.y - cut)])
	var top := Color(0.045, 0.09, 0.15, 0.93)
	var low := Color(0.012, 0.028, 0.055, 0.93)
	hud.draw_polygon(pts, PackedColorArray([top, top, top, low, low, low]))
	pts.append(a)
	hud.draw_polyline(pts, Color(c, 0.45), 1.0, true)
	hud.draw_line(a, a + Vector2(minf(56.0, r.size.x * 0.4), 0), c, 3.0)
	hud.draw_line(e, e - Vector2(minf(28.0, r.size.x * 0.2), 0), Color(c, 0.8), 2.0)


func _caption(p: Vector2, t: String, w := 0.0) -> void:
	hud.text(p, t.to_upper(), 12, Hud.DIM, hud.bold)
	if w > 0.0:
		var tw := hud.bold.get_string_size(t.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		hud.draw_line(p + Vector2(tw + 8, -4), p + Vector2(w, -4), Color(Hud.LINE, 0.25), 1.0)


func _hint(r: Rect2, t: String) -> void:
	if held == null and _over(r):
		_tip = {"rect": r, "text": t}


func _picture(r: Rect2, cls: String, faction: String, fade := 1.0) -> void:
	var t := ShipIcons.of(cls, faction)
	if t:
		hud.draw_texture_rect(t, r, false, Color(1, 1, 1, fade))


## Kampfwert eines Schiffs: Gewicht seiner Klasse, Schäden und Boni zählen mit.
static func worth(s: Ship) -> float:
	var w := s.weight() * (1.0 if s.spec.faction == "republik" else 0.5)
	if s.fixed:
		w *= float(s.spec.hull) / 3000.0
	return w * (s.hull / float(s.spec.hull)) * s.damage_mod / float(s.spec.power)


# --- Zeichnen -------------------------------------------------------------------

func draw() -> void:
	cards.clear()
	leads.clear()
	zones.clear()
	plates.clear()
	_tip = {}
	_sheet = {}
	var b := main.battle
	var size := hud.size
	var y := bar_top()
	if main.dragging:
		formation = -1
	var total := 0.0
	for w in 3:
		_share[w] = 0.0
		for s in b.members(w):
			_share[w] += worth(s)
		total += _share[w]
	for w in 3:
		_share[w] /= maxf(total, 0.001)

	var dark := Color(0.008, 0.018, 0.035, 0.97)
	var soft := Color(0.03, 0.06, 0.10, 0.95)
	hud.draw_polygon([Vector2(0, y), Vector2(size.x, y), size, Vector2(0, size.y)], [soft, soft, dark, dark])
	hud.draw_rect(Rect2(0, y - 10, size.x, 10), Color(0.0, 0.0, 0.0, 0.25))
	hud.draw_line(Vector2(0, y), Vector2(size.x, y), Color(Hud.SHIELD, 0.8), 2.0)
	_plate(Rect2(12, y + 12, 254, BAR - 24), Hud.SHIELD)
	_caption(Vector2(24, y + 32), "Übersicht", 230)
	_radar(Rect2(24, y + 42, 230, 230))
	var x := 274.0
	var w := (size.x - x - 306.0) / 3.0 - 8.0
	for i in 3:
		_wing(Rect2(x, y + 12, w, BAR - 24), i)
		x += w + 8.0
	_commands(Rect2(size.x - 306, y + 12, 294, BAR - 24))
	_header()
	_strength(Vector2(16, 16), 0)
	_strength(Vector2(size.x - 416, 16), 1)
	_info(Vector2(size.x - 416, 228))
	_overlays()


## Was über allem liegt: gezogene Karte, Datenblatt, Hinweise.
func _overlays() -> void:
	var size := hud.size
	var y := bar_top()
	var m := hud.get_local_mouse_position()
	if held and m.distance_to(held_from) >= 12.0:
		_picture(Rect2(m - Vector2(64, 36), Vector2(128, 72)), held.cls, held.faction)
		hud.text(m + Vector2(-100, 52), held.ship_name if held_all.size() < 2 else "%d × %s" % [held_all.size(), held.spec.label], 16, Hud.TEXT, hud.bold, HORIZONTAL_ALIGNMENT_CENTER, 200)
	elif held == null and not main.dragging and not _sheet.is_empty():
		var h := ShipSheet.height(_sheet.cls, _sheet.ship)
		var from: Rect2 = _sheet.rect
		var at := Vector2(clampf(from.get_center().x - ShipSheet.W * 0.5, 16.0, size.x - ShipSheet.W - 16.0), y - h - 14.0 if from.position.y > y else 228.0)
		_plate(Rect2(at, Vector2(ShipSheet.W, h)), _sheet.color)
		ShipSheet.draw(hud, at, _sheet.cls, _sheet.faction, _sheet.title, _sheet.sub, _sheet.color, _sheet.ship)
	if not _tip.is_empty():
		var tw := hud.font.get_string_size(_tip.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 28.0
		var at := Vector2(clampf((_tip.rect as Rect2).get_center().x - tw * 0.5, 12.0, size.x - tw - 12.0), y - 44.0)
		_plate(Rect2(at, Vector2(tw, 32)), Hud.SHIELD, 7.0)
		hud.text(at + Vector2(14, 21), _tip.text, 15)
	if note_t > 0.0:
		var r := Rect2(size.x * 0.5 - 400, y - 96, 800, 40)
		_plate(r, Hud.WARN, 8.0)
		hud.text(r.position + Vector2(0, 26), note, 18, Hud.WARN, hud.bold, HORIZONTAL_ALIGNMENT_CENTER, 800)


## Titel, Schlachtfeld und Kräfteverhältnis.
func _header() -> void:
	var b := main.battle
	var w := minf(900.0, hud.size.x - 880.0)
	var r := Rect2((hud.size.x - w) * 0.5, 16, w, 116)
	plates.append(r)
	_plate(r, Hud.SHIELD, 16.0)
	var x := r.position.x
	hud.text_fit(Vector2(x + 20, 53), "AUFMARSCH" if main.campaign.is_empty() else str(main.campaign.title).to_upper(), 32, w * 0.5, Hud.TEXT, hud.bold)
	var kind := b.terrain.kind
	hud.text(Vector2(x, 41), Terrain.LABEL[kind], 17, Hud.WARN, hud.bold, HORIZONTAL_ALIGNMENT_RIGHT, w - 20)
	hud.text(Vector2(x, 60), GROUND_TIP[kind], 14, Hud.DIM, hud.font, HORIZONTAL_ALIGNMENT_RIGHT, w - 20)
	var force: Array[float] = [0.0, 0.0]
	for s in b.ships:
		if s.alive_or_waiting():
			force[s.side] += worth(s)
	var v := force[0] / maxf(force[0] + force[1], 0.001)
	var line := Rect2(x + 20, 88, w - 40, 9)
	var mid := line.position.x + line.size.x * v
	hud.draw_rect(line, Color(1, 1, 1, 0.08))
	hud.draw_rect(Rect2(line.position, Vector2(mid - line.position.x - 1.5, 9)), ShipDB.SIDES[0].ui)
	hud.draw_rect(Rect2(mid + 1.5, 88, line.end.x - mid - 1.5, 9), ShipDB.SIDES[1].ui)
	hud.draw_line(Vector2(r.get_center().x, 84), Vector2(r.get_center().x, 101), Hud.TEXT, 1.0)
	var word := "Ausgeglichen"
	if v > 0.55:
		word = "Du bist im Vorteil" if v < 0.67 else "Du bist weit überlegen"
	elif v < 0.45:
		word = "Der Feind ist im Vorteil" if v > 0.33 else "Der Feind ist weit überlegen"
	hud.text(Vector2(line.position.x, 118), "%d %%" % roundi(v * 100.0), 15, ShipDB.SIDES[0].ui, hud.bold)
	hud.text(Vector2(line.position.x, 118), word, 15, Hud.TEXT, hud.font, HORIZONTAL_ALIGNMENT_CENTER, line.size.x)
	hud.text(Vector2(line.position.x, 118), "%d %%" % (100 - roundi(v * 100.0)), 15, ShipDB.SIDES[1].ui, hud.bold, HORIZONTAL_ALIGNMENT_RIGHT, line.size.x)
	var help := "Karten ziehen: Verband wechseln, in die Reserve oder aufs Feld. Umschalt nimmt alle einer Klasse."
	var tw := hud.font.get_string_size(help, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 28.0
	hud.draw_rect(Rect2((hud.size.x - tw) * 0.5, 137, tw, 24), Color(0.01, 0.025, 0.05, 0.8))
	hud.text(Vector2(0, 154), help, 14, Color(Hud.DIM, 0.9), hud.font, HORIZONTAL_ALIGNMENT_CENTER, hud.size.x)


func _wing(r: Rect2, w: int) -> void:
	var b := main.battle
	var c := hud.wing_color(w)
	var h := b.head(w)
	_plate(r, c)
	var x := r.position.x
	var y := r.position.y
	if h == null:
		if w <= b.slots and w == b.captains.size() + 1:
			zones.append({"rect": r, "wing": w, "wait": false, "seat": true})
			_target(r)
			hud.text(Vector2(x, y + 130), "Ein Kommandant fehlt", 20, Hud.WARN, hud.bold, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			hud.text(Vector2(x, y + 158), "Zieh ein Schiff hierher, um es zu befördern.", 16, Hud.DIM, hud.font, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		else:
			hud.text(Vector2(x, y + 140), "Kein zweiter Kommandant bei dieser Flotte" if w == 2 else "Kein Kommandant bei dieser Flotte", 16, Hud.DIM, hud.font, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		return
	var cap := h.captain
	var head := Rect2(x + 4, y + 4, r.size.x - 8, 62)
	hud.draw_rect(head, Color(c, 0.07))
	if w > 0:
		zones.append({"rect": head, "wing": w, "wait": false, "seat": true})
	var tx := x + 104.0
	if cap:
		hud.portrait(Rect2(x + 8, y + 8, 54, 54), cap.face, cap.data.color)
		tx = x + 72.0
	else:
		_picture(Rect2(x + 6, y + 10, 90, 50.6), h.cls, h.faction)
	var side := 96.0
	hud.text_fit(Vector2(tx, y + 28), cap.data.name if cap else "Dein Verband", 20, r.end.x - tx - side, c, hud.bold)
	hud.text_fit(Vector2(tx, y + 48), h.ship_name if cap else "%s, Mutterschiff" % h.ship_name, 14, r.end.x - tx - side, Hud.DIM)
	if cap:
		hud.bar(Rect2(tx, y + 56, r.end.x - tx - side - 14, 3), CommanderDB.progress(cap.info), Hud.WARN)
		hud.text(Vector2(r.end.x - side, y + 28), "Stufe %d" % cap.info.level, 15, Hud.WARN, hud.bold, HORIZONTAL_ALIGNMENT_RIGHT, side - 14)
	else:
		hud.text(Vector2(r.end.x - side, y + 28), "Admiral", 15, Hud.WARN, hud.bold, HORIZONTAL_ALIGNMENT_RIGHT, side - 14)
	hud.text(Vector2(r.end.x - side, y + 48), "Stärke %d %%" % roundi(_share[w] * 100.0), 13, Hud.DIM, hud.font, HORIZONTAL_ALIGNMENT_RIGHT, side - 14)
	_hint(head, _about(cap) if cap else "Diese Schiffe hören direkt auf dich")
	_target(head, w > 0)

	if cap:
		var bw := (r.size.x - 12.0 - 112.0) / Captain.PLANS.size()
		var i := 0
		for plan: String in Captain.PLANS:
			var q := Rect2(x + 6 + i * bw, y + 71, bw - 3, 27)
			hud.button(q, PLAN_SHORT[plan], func() -> void: cap.plan = plan, cap.plan == plan, 13)
			_hint(q, PLAN_TIP[plan])
			i += 1
		var far := Rect2(r.end.x - 115, y + 71, 109, 27)
		hud.button(far, "Hyperraum", b.set_far.bind(w, h.group == ""), h.group != "", 13)
		_hint(far, "Wartet im Hyperraum. Klick holt den Verband zurück aufs Feld" if h.group != "" else "Verband im Hyperraum warten lassen und später am Sprungpunkt einsetzen")
	else:
		hud.text(Vector2(x + 14, y + 89), "Folgt deinen Befehlen", 14, Hud.DIM)

	var field := Rect2(x + 6, y + 103, r.size.x - 12, CARD.y + 23)
	var wait := Rect2(x + 6, field.end.y + 4, r.size.x - 12, SMALL.y + 21)
	for row: Array in [[field, false, "Im Feld" if h.group == "" else "Im Hyperraum", CARD], [wait, true, "Reserve", SMALL]]:
		var box: Rect2 = row[0]
		hud.draw_rect(box, Color(1, 1, 1, 0.02 if row[1] else 0.045))
		zones.append({"rect": box, "wing": w, "wait": row[1], "seat": false})
		var list := b.members(w).filter(func(s: Ship) -> bool: return s != h and (s in b.supply[0]) == row[1])
		_caption(box.position + Vector2(7, 14), "%s  %d" % [row[2], list.size() + int(not row[1])], box.size.x - 14)
		var classes: Array = ShipDB.FACTIONS[h.faction].classes.duplicate()
		classes.reverse()
		classes = classes.filter(func(cls: String) -> bool: return list.any(func(s: Ship) -> bool: return s.cls == cls))
		var cx := box.position.x + 5.0
		var step := minf(CARD.x + 5.0, (box.size.x - 6.0) / maxf(1.0, classes.size() + int(not row[1])))
		var size := Vector2(step - 5.0, (row[3] as Vector2).y)
		if not row[1]:
			_card(Rect2(Vector2(cx, box.position.y + 19), size), {"wing": w, "wait": false, "cls": h.cls, "ships": [h]}, true)
			cx += step
		for cls: String in classes:
			_card(Rect2(Vector2(cx, box.position.y + 19), size), {"wing": w, "wait": row[1], "cls": cls, "ships": list.filter(func(s: Ship) -> bool: return s.cls == cls)})
			cx += step
		if list.is_empty() and row[1]:
			hud.text(box.position + Vector2(0, 44), "Schiffe hierher ziehen, sie springen später nach", 13, Color(Hud.DIM, 0.55), hud.font, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
		_target(box)


## Was ein Kommandant seinem Verband bringt.
func _about(c: Captain) -> String:
	var out: Array[String] = [str(c.data.trait)]
	for k: String in CommanderDB.SKILLS:
		var n := int(c.info.skills.get(k, 0))
		if n > 0:
			out.append("%s +%d %%" % [CommanderDB.SKILLS[k].label, roundi(n * float(CommanderDB.SKILLS[k].step) * 100.0)])
	out.append("Schiff hierher ziehen: neues Flaggschiff")
	return "   ·   ".join(PackedStringArray(out))


func _card(r: Rect2, c: Dictionary, lead := false) -> void:
	c.rect = r
	if lead:
		leads.append({"rect": r, "ship": c.ships[0]})
	else:
		cards.append(c)
	var s: Ship = c.ships[0]
	var tint := hud.wing_color(c.wing)
	var hover := _over(r)
	var on: bool = main.deploy_ship in c.ships
	var low := Color(0.03, 0.07, 0.12, 0.98)
	var top := Color(0.14, 0.30, 0.44, 0.98) if hover or on else Color(0.08, 0.16, 0.25, 0.98)
	hud.draw_polygon([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], [top, top, low, low])
	var h := (r.size.x - 2.0) * 0.5625
	var fade := 0.6 if c.wait else 1.0
	_picture(Rect2(r.position.x + 1, r.position.y + (4.0 if not c.wait else (r.size.y - h) * 0.5), r.size.x - 2, h), c.cls, s.faction, fade)
	if not c.wait:
		hud.text_fit(Vector2(r.position.x + 5, r.end.y - 11), ROLE_SHORT.get(s.role, s.spec.label), 12, r.size.x - 10, tint if lead else Hud.DIM, hud.bold)
	if lead:                                        # Stern: führt den Verband
		var star := PackedVector2Array()
		for i in 10:
			star.append(r.position + Vector2(12, 13) + Vector2.UP.rotated(i * PI / 5.0) * (8.0 if i % 2 == 0 else 3.4))
		hud.draw_colored_polygon(star, Hud.WARN)
	elif c.ships.size() > 1 or c.wait:
		var badge := Rect2(r.end.x - 25, r.position.y + 1, 24, 18)
		hud.draw_rect(badge, Color(0.01, 0.03, 0.05, 0.85))
		hud.text(badge.position + Vector2(0, 14), str(c.ships.size()), 15, Hud.TEXT, hud.bold, HORIZONTAL_ALIGNMENT_CENTER, 24)
	var worst := 1.0
	for x: Ship in c.ships:
		worst = minf(worst, x.hull / x.max_hull)
	if worst < 0.995:
		hud.bar(Rect2(r.position.x + 4, r.end.y - 6, r.size.x - 8, 3), worst, hud.hull_color(worst))
	hud.draw_rect(r, Hud.GOOD if on else (Color.WHITE if hover else Color(tint, 0.35)), false, 1.5 if on or hover else 1.0)
	if hover and not on:
		var sub := "Führt den Verband" if lead else ("In der Reserve" if c.wait else "Im Feld")
		if worst < 0.95:
			sub += ", Rumpf %d %%" % ceili(worst * 100.0)
		_sheet = {"rect": r, "cls": c.cls, "faction": s.faction, "ship": s, "color": tint, "sub": sub,
			"title": s.ship_name if c.ships.size() == 1 else "%d × %s" % [c.ships.size(), s.spec.label]}


## Hebt eine Ablagefläche hervor, solange ein Schiff gezogen wird, und kräftig, wenn es darüber schwebt.
func _target(r: Rect2, ok := true) -> void:
	if not ok or not (held or main.dragging and main.deploy_ship):
		return
	if _over(r):
		hud.draw_rect(r, Color(Hud.GOOD, 0.14))
		hud.draw_rect(r, Hud.GOOD, false, 2.0)
	else:
		hud.draw_rect(r, Color(Hud.GOOD, 0.35), false, 1.0)


func _radar(r: Rect2) -> void:
	radar = r
	hud.draw_rect(r, Color(0.008, 0.04, 0.07, 1.0))
	var k := r.size.x * 0.5 / 5200.0
	var mid := r.get_center()
	var at := func(p: Vector3) -> Vector2: return (mid + Vector2(p.x, p.z) * k).clamp(r.position, r.end)
	for i in range(1, 6):
		var q := r.size.x * i / 6.0
		hud.draw_line(r.position + Vector2(q, 0), r.position + Vector2(q, r.size.y), Color(Hud.LINE, 0.08), 1.0)
		hud.draw_line(r.position + Vector2(0, q), r.position + Vector2(r.size.x, q), Color(Hud.LINE, 0.08), 1.0)
	for i in 3:
		hud.draw_arc(mid, r.size.x * (0.16 + 0.16 * i), 0, TAU, 48, Color(Hud.LINE, 0.16), 1.0, true)
	var g := main.battle.terrain
	for z in g.zones:
		hud.draw_circle(at.call(z.pos), float(z.r) * k, Color(0.72, 0.6, 1.0, 0.22) if z.kind == "nebel" else Color(0.85, 0.72, 0.5, 0.18), true, -1.0, true)
	for x in g.rocks:
		hud.draw_circle(at.call(x.pos), maxf(2.0, float(x.r) * k), Color(0.62, 0.56, 0.48, 0.75), true, -1.0, true)
	if not g.hole.is_empty():
		hud.draw_circle(at.call(g.hole.pos), Terrain.HOLE_REACH * k, Color(1.0, 0.6, 0.3, 0.2), true, -1.0, true)
	var zone := PackedVector2Array()
	for i in 13:
		var z := lerpf(1480.0, 3650.0, i / 12.0)
		zone.append(at.call(Vector3(Main.zone_width(z), 0, z)))
	for i in range(12, -1, -1):
		var z := lerpf(1480.0, 3650.0, i / 12.0)
		zone.append(at.call(Vector3(-Main.zone_width(z), 0, z)))
	hud.draw_colored_polygon(zone, Color(0.3, 0.9, 0.5, 0.12))
	zone.append(zone[0])
	hud.draw_polyline(zone, Color(0.3, 0.9, 0.5, 0.45), 1.0, true)
	for s in main.battle.ships:
		if not s.visible:
			continue
		var p: Vector2 = at.call(s.position)
		var c := hud.wing_color(s.wing) if s.side == 0 and s.wing >= 0 else s.tint()
		var n := 3.0 + s.length / 320.0
		if s.fixed:
			hud.draw_rect(Rect2(p - Vector2(n, n) * 0.6, Vector2(n, n) * 1.2), c)
		else:                                       # Pfeil in Fahrtrichtung
			var f := Vector2(-sin(s.rotation.y), -cos(s.rotation.y)) * n
			hud.draw_colored_polygon([p + f, p - f * 0.7 + f.orthogonal() * 0.65, p - f * 0.7 - f.orthogonal() * 0.65], c)
		if s == main.deploy_ship:
			hud.draw_arc(p, n + 4.0, 0, TAU, 24, Color.WHITE, 1.5, true)
	var view := PackedVector2Array()
	for corner: Vector2 in [Vector2.ZERO, Vector2(hud.size.x, 0), Vector2(hud.size.x, bar_top()), Vector2(0, bar_top())]:
		view.append(at.call(main.bird.ground(corner)))
	view.append(view[0])
	hud.draw_polyline(view, Color(1, 1, 1, 0.45), 1.0, true)
	hud.draw_rect(r, Color(Hud.LINE, 0.5), false, 1.0)
	_hint(r, "Klick auf die Karte bewegt die Kamera")


func _commands(r: Rect2) -> void:
	var b := main.battle
	_plate(r, Hud.SHIELD)
	var x := r.position.x + 12.0
	var y := r.position.y
	var full_w := r.size.x - 24.0
	_caption(Vector2(x, y + 20), "Formation", full_w)
	var w := (full_w + 4.0) / Battle.FORMATIONS.size()
	for i in Battle.FORMATIONS.size():
		var q := Rect2(x + i * w, y + 28, w - 4.0, 54)
		hud.button(q, "", func() -> void:
			main.apply_formation(i)
			formation = i, formation == i)
		var mid := Vector2(q.get_center().x, q.position.y + 19)
		for k in 3:
			var p: Vector2 = mid + FORMATION_DOTS[i][k] * Vector2(20, 11)
			var n := 6.0 if k == 0 else 4.5
			hud.draw_colored_polygon([p + Vector2(0, -n), p + Vector2(n * 0.75, n * 0.8), p + Vector2(-n * 0.75, n * 0.8)], hud.wing_color(k))
		hud.text(Vector2(q.position.x, q.end.y - 7), Battle.FORMATIONS[i][0], 13, Hud.TEXT, hud.bold, HORIZONTAL_ALIGNMENT_CENTER, q.size.x)
		_hint(q, FORMATION_TIP[i])
	_caption(Vector2(x, y + 102), "Schiffe verteilen", full_w)
	w = (full_w + 4.0) / MODES.size()
	for i in MODES.size():
		var q := Rect2(x + i * w, y + 110, w - 4.0, 30)
		hud.button(q, MODES[i][0], func() -> void:
			main.deploy_ship = null
			formation = -1
			b.deal(MODES[i][1]), false, 13)
		_hint(q, MODES[i][2])
	var top := b.field_max(0)
	var used := b.field_count()
	var wait := b.supply[0].size()
	_caption(Vector2(x, y + 160), "Plätze im Feld", full_w)
	var step := full_w / top
	var n := 0
	for k in 3:
		for s in b.members(k):
			if s not in b.supply[0]:
				hud.draw_rect(Rect2(x + n * step, y + 168, step - 3.0, 9), hud.wing_color(k))
				n += 1
	for i in range(n, top):
		hud.draw_rect(Rect2(x + i * step, y + 168, step - 3.0, 9), Color(1, 1, 1, 0.10))
	hud.text(Vector2(x, y + 195), "%d von %d" % [used, top], 15, Hud.WARN if used >= top and wait > 0 else Hud.TEXT, hud.bold)
	hud.text(Vector2(x, y + 195), "%d in Reserve" % wait if wait > 0 else "Keine Reserve", 14, Hud.DIM, hud.font, HORIZONTAL_ALIGNMENT_RIGHT, full_w)
	_hint(Rect2(x, y + 150, full_w, 50), "Fällt ein Schiff aus, springt das nächste aus der Reserve von selbst nach")
	_start(Rect2(x, y + 206, full_w, r.size.y - 218))


func _start(r: Rect2) -> void:
	var hover := _over(r)
	var a := Color(0.10, 0.42, 0.70) if hover else Color(0.07, 0.31, 0.54)
	var c := Color(0.04, 0.20, 0.38) if hover else Color(0.03, 0.14, 0.27)
	var pts := PackedVector2Array([r.position, Vector2(r.end.x - 12, r.position.y), Vector2(r.end.x, r.position.y + 12), r.end,
		Vector2(r.position.x + 12, r.end.y), Vector2(r.position.x, r.end.y - 12)])
	hud.draw_polygon(pts, [a, a, a, c, c, c])
	pts.append(pts[0])
	hud.draw_polyline(pts, Color.WHITE if hover else Hud.SHIELD, 2.0, true)
	hud.text(Vector2(r.position.x, r.position.y + 33), "Schlacht beginnen", 23, Hud.TEXT, hud.bold, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	hud.text(Vector2(r.position.x, r.position.y + 52), "Eingabetaste", 12, Color(Hud.TEXT, 0.6), hud.font, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	hud.buttons.append({"rect": r, "call": main.start_battle})


## Eine Flotte im Überblick, nach Klassen. Das Datenblatt erscheint unter der Maus.
func _strength(at: Vector2, side: int) -> void:
	var b := main.battle
	var list := b.ships.filter(func(s: Ship) -> bool: return s.side == side and not s.fixed)
	var forts := b.defenses_of(side).size()
	var f: Dictionary = ShipDB.FACTIONS[b.factions[side]]
	var c: Color = ShipDB.SIDES[side].ui
	var r := Rect2(at, Vector2(400, 200))
	plates.append(r)
	_plate(r, c)
	hud.text_fit(at + Vector2(14, 28), f.label, 20, 210, c, hud.bold)
	hud.text(at + Vector2(14, 27), "%d Schiffe" % list.size() + (", %d Anlagen" % forts if forts > 0 else ""), 15, Hud.TEXT, hud.font, HORIZONTAL_ALIGNMENT_RIGHT, 370)
	var classes: Array = f.classes.duplicate()
	classes.reverse()
	for i in classes.size():
		var cls: String = classes[i]
		var n := list.filter(func(s: Ship) -> bool: return s.cls == cls).size()
		var q := Rect2(at + Vector2(10 + (i % 3) * 128.0, 40 + (i / 3) * 77.0), Vector2(124, 73))
		var hover := _over(q)
		hud.draw_rect(q, Color(c, 0.16) if hover else Color(1, 1, 1, 0.03 if n > 0 else 0.012))
		_picture(Rect2(q.position + Vector2(2, 1), Vector2(92, 51.75)), cls, b.factions[side], 1.0 if n > 0 else 0.18)
		hud.text(q.position + Vector2(0, 34), str(n), 21, Hud.TEXT if n > 0 else Color(Hud.DIM, 0.5), hud.bold, HORIZONTAL_ALIGNMENT_RIGHT, 117)
		hud.text_fit(q.position + Vector2(7, 66), ShipDB.CLASSES[cls].label, 13, 112, Hud.TEXT if hover else (Hud.DIM if n > 0 else Color(Hud.DIM, 0.5)))
		if hover:
			_sheet = {"rect": q, "cls": cls, "faction": b.factions[side], "ship": null, "title": ShipDB.CLASSES[cls].label, "color": c,
				"sub": ("%d in deiner Flotte" if side == 0 else "%d beim Feind") % n}


## Das gewählte Schiff mit allem, was man mit ihm tun kann. Feinde zeigen nur ihr Datenblatt.
func _info(at: Vector2) -> void:
	var s := main.deploy_ship
	if s == null or not _sheet.is_empty() and (_sheet.rect as Rect2).position.x > hud.size.x * 0.5 and (_sheet.rect as Rect2).position.y < bar_top():
		return
	var b := main.battle
	var foe := s.side == 1
	var acts := []
	if not foe and s.wing >= 0 and s != b.flagship and s.captain == null:
		for w in b.captains.size() + 1:
			if w != s.wing:
				acts.append(["Zu dir" if w == 0 else "Zu %s" % b.captains[w - 1].data.name, b.assign.bind(s, w, s in b.supply[0])])
		acts.append(["Ins Feld" if s in b.supply[0] else "In die Reserve", b.assign.bind(s, s.wing, s not in b.supply[0])])
		for w in range(1, b.captains.size() + 1):
			acts.append(["Flaggschiff von %s" % b.captains[w - 1].data.name, b.promote.bind(s, w)])
		if b.captains.size() < b.slots:
			acts.append(["Zum Kommandanten befördern", b.promote.bind(s, b.captains.size() + 1)])
	var c: Color = s.tint() if foe or s.wing < 0 else hud.wing_color(s.wing)
	var sub := "Feindliches Schiff"
	if not foe:
		sub = "Verteidigungsanlage" if s.wing < 0 else "Dein Mutterschiff" if s == b.flagship else ("Flaggschiff: %s" % s.captain.data.name if s.captain else \
			("Dein Verband" if s.wing == 0 else "Verband %s" % b.captains[s.wing - 1].data.name))
	elif s == b.enemy_flagship:
		sub = "Feindliches Flaggschiff"
	var h := ShipSheet.height(s.cls, s)
	var r := Rect2(at, Vector2(ShipSheet.W, h + ceili(acts.size() / 2.0) * 34.0 + (8.0 if not acts.is_empty() else 0.0)))
	plates.append(r)
	_plate(r, c)
	ShipSheet.draw(hud, at, s.cls, s.faction, s.ship_name, sub, c, s)
	for i in acts.size():
		var wide := 376.0 if i == acts.size() - 1 and i % 2 == 0 else 186.0
		var q := Rect2(at + Vector2(12 + (i % 2) * 190.0, h + (i / 2) * 34.0), Vector2(wide, 30))
		hud.button(q, "", func() -> void:
			var why: String = acts[i][1].call()
			if why != "":
				say(why))
		hud.text_fit(q.position + Vector2(8, 20), acts[i][0], 14, q.size.x - 16, Hud.TEXT, hud.bold, true)


# --- Auf dem Schlachtfeld ---------------------------------------------------------

## Reichweite des gewählten Schiffs und die Aufträge der Kommandanten.
func field() -> void:
	var b := main.battle
	var s := main.deploy_ship
	if s and s.visible and s.group == "":
		var c: Color = s.tint() if s.side == 1 else hud.wing_color(s.wing)
		hud._ground_circle(s.position, s.spec.range, c, "Reichweite %d km" % roundi(float(s.spec.range) / 100.0))
	for cap in b.captains:
		var h := cap.ship
		if not h.visible or h.group != "" or cap.plan == "frei":
			continue
		var c := hud.wing_color(h.wing)
		var from := h.position
		match cap.plan:
			"flanke":
				var out := signf(from.x) if absf(from.x) > 1.0 else (-1.0 if h.wing == 1 else 1.0)
				_path(from + Vector3(0, 0, -h.length * 0.7), Vector3(out * 4300.0, 0, from.z - 1500.0), Vector3(out * 3500.0, 0, -2500.0), Vector3(out * 1500.0, 0, -2700.0), c)
			"nah":
				var mother := b.flagship
				var out := signf(from.x - mother.position.x)
				var behind := Vector3(0, 0, 1000.0)                # von hinten an die Seite des Mutterschiffs
				from += Vector3(0, 0, h.length * 0.5)
				var to := mother.position + Vector3(out * mother.length * 0.2, 0, mother.length * 0.5)
				_path(from, from + behind, to + behind, to, c)
			"halten":
				var pts := PackedVector2Array()
				for i in 17:
					var a := lerpf(-0.9, 0.9, i / 16.0)
					var p := from + Vector3(sin(a), 0, -cos(a)) * (h.length * 0.5 + 330.0)
					if main.bird.is_position_behind(p):
						return
					pts.append(main.bird.unproject_position(p))
				hud.draw_polyline(pts, Color(c, 0.8), 4.0, true)


## Gestrichelter Pfeil entlang einer Kurve am Boden.
func _path(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 41:
		var p := a.bezier_interpolate(b, c, d, i / 40.0)
		if main.bird.is_position_behind(p):
			return
		pts.append(main.bird.unproject_position(p))
	for i in range(0, 38, 2):
		hud.draw_line(pts[i], pts[i + 1], Color(color, 0.8), 3.0, true)
	var way := (pts[40] - pts[37]).normalized()
	hud.draw_colored_polygon([pts[40], pts[40] - way * 20 + way.orthogonal() * 11, pts[40] - way * 20 - way.orthogonal() * 11], color)
