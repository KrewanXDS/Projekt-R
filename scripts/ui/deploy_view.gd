class_name DeployView
extends RefCounted
## Aufmarsch vor der Schlacht, nach dem Vorbild klassischer Weltraum-RTS: unten die Befehlsleiste mit Übersichtskarte,
## drei Verbänden aus Schiffskarten und Startknopf, oben die Stärke beider Seiten.
## Karten zieht man zwischen Verbänden, in die Reserve oder direkt auf das Schlachtfeld.

const BAR := 262.0
const CARD := Vector2(66, 72)
const SMALL := Vector2(66, 44)
const MODES := [["Ausgewogen", "ausgewogen"], ["Große zu mir", "schwer"], ["Kleine zu mir", "leicht"]]

var hud: Hud
var main: Main
var cards: Array[Dictionary] = []      # {rect, wing, wait, cls, ships}
var zones: Array[Dictionary] = []      # Ablageflächen: {rect, wing, wait, seat}
var radar := Rect2()
var note := ""                         # Hinweis, wenn etwas nicht geht
var note_t := 0.0
var held: Ship                         # Schiff, dessen Karte gerade gezogen wird
var held_from := Vector2.ZERO
var held_all: Array = []               # mit Umschalt: alle Schiffe der Karte
var _last := {}                        # Karte -> zuletzt gewähltes Schiff


func _init(h: Hud) -> void:
	hud = h
	main = h.main


func say(t: String) -> void:
	note = t
	note_t = 4.0


func bar_top() -> float:
	return hud.size.y - BAR


# --- Maus ---------------------------------------------------------------------

## Nimmt den Mausdruck an, wenn er die Leiste trifft.
func press(p: Vector2) -> bool:
	if radar.has_point(p):
		look_at_radar(p)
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
	return p.y > bar_top()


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


# --- Zeichnen -------------------------------------------------------------------

func draw() -> void:
	cards.clear()
	zones.clear()
	var b := main.battle
	var size := hud.size
	var y := bar_top()
	hud.draw_rect(Rect2(0, y, size.x, BAR), Color(0.015, 0.03, 0.06, 0.94))
	hud.draw_line(Vector2(0, y), Vector2(size.x, y), Hud.SHIELD, 2.0)
	_radar(Rect2(16, y + 20, 226, 226))
	var x := 256.0
	var w := (size.x - x - 296.0) / 3.0 - 8.0
	for i in 3:
		_wing(Rect2(x, y + 10, w, BAR - 18), i)
		x += w + 8.0
	_commands(Rect2(size.x - 282, y + 10, 266, BAR - 18))
	_strength(Vector2(24, 24), 0)
	_strength(Vector2(size.x - 364, 24), 1)
	_info(Rect2(size.x - 364, 190, 340, 0))
	if held and hud.get_local_mouse_position().distance_to(held_from) >= 12.0:
		var m := hud.get_local_mouse_position()
		_picture(Rect2(m - Vector2(64, 36), Vector2(128, 72)), held.cls, held.faction)
		hud.text(m + Vector2(-100, 52), held.ship_name if held_all.size() < 2 else "%d × %s" % [held_all.size(), held.spec.label], 16, Hud.TEXT, hud.bold, HORIZONTAL_ALIGNMENT_CENTER, 200)
	if note_t > 0.0:
		hud.draw_rect(Rect2(size.x * 0.5 - 400, y - 56, 800, 38), Color(0.2, 0.06, 0.03, 0.9))
		hud.text(Vector2(size.x * 0.5 - 400, y - 31), note, 18, Hud.WARN, hud.bold, HORIZONTAL_ALIGNMENT_CENTER, 800)


func _picture(r: Rect2, cls: String, faction: String, fade := 1.0) -> void:
	var t := ShipIcons.of(cls, faction)
	if t:
		hud.draw_texture_rect(t, r, false, Color(1, 1, 1, fade))


func _wing(r: Rect2, w: int) -> void:
	var b := main.battle
	var c := hud.wing_color(w)
	var h := b.head(w)
	hud.panel(r, Color(c, 0.55))
	var x := r.position.x
	var y := r.position.y
	if h == null:
		if w <= b.slots and w == b.captains.size() + 1:
			zones.append({"rect": r, "wing": w, "wait": false, "seat": true})
			_target(r)
			hud.text(Vector2(x, y + 100), "Ein Kommandant fehlt", 20, Hud.WARN, hud.bold, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			hud.text(Vector2(x, y + 128), "Zieh ein Schiff hierher, um es zu befördern.", 16, Hud.DIM, hud.font, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		else:
			hud.text(Vector2(x, y + 110), "Kein zweiter Kommandant bei dieser Flotte" if w == 2 else "Kein Kommandant bei dieser Flotte", 16, Hud.DIM, hud.font, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		return
	var cap := h.captain
	var head := Rect2(x, y, r.size.x, 64)
	if w > 0:
		zones.append({"rect": head, "wing": w, "wait": false, "seat": true})
	var tx := x + 12.0
	if cap:
		hud.portrait(Rect2(x + 5, y + 5, 54, 54), cap.face, cap.data.color)
		tx = x + 68.0
	else:
		_picture(Rect2(x + 4, y + 8, 84, 47), h.cls, h.faction)
		tx = x + 94.0
	hud.text(Vector2(tx, y + 25), cap.data.name if cap else "Dein Verband", 19, c, hud.bold)
	hud.text(Vector2(tx, y + 47), ("Stufe %d, %s" % [cap.info.level, h.ship_name]) if cap else h.ship_name, 15, Hud.DIM)
	if cap:
		var bx := r.end.x - 142.0
		var plans := Captain.PLANS.keys()
		hud.button(Rect2(bx, y + 5, 136, 26), Captain.PLANS[cap.plan], func() -> void:
			cap.plan = plans[(plans.find(cap.plan) + 1) % plans.size()], cap.plan != "frei", 13)
		hud.button(Rect2(bx, y + 34, 136, 26), "Im Hyperraum" if h.group != "" else "Auf dem Feld", b.set_far.bind(w, h.group == ""), h.group != "", 13)
	_target(head, w > 0)
	var field := Rect2(x + 4, y + 66, r.size.x - 8, CARD.y + 20)
	var wait := Rect2(x + 4, field.end.y + 4, r.size.x - 8, SMALL.y + 20)
	for row: Array in [[field, false, "Im Feld", CARD], [wait, true, "Reserve", SMALL]]:
		var box: Rect2 = row[0]
		hud.draw_rect(box, Color(1, 1, 1, 0.025 if row[1] else 0.05))
		zones.append({"rect": box, "wing": w, "wait": row[1], "seat": false})
		var list := b.members(w).filter(func(s: Ship) -> bool: return s != h and (s in b.supply[0]) == row[1])
		hud.text(box.position + Vector2(6, 13), "%s: %d" % [row[2], list.size() + int(not row[1])], 12, Hud.DIM)
		var cx := box.position.x + 4.0
		var step := minf(CARD.x + 4.0, (box.size.x - 6.0) / 6.0)
		var classes: Array = ShipDB.FACTIONS[h.faction].classes.duplicate()
		classes.reverse()
		for cls: String in classes:
			var ships := list.filter(func(s: Ship) -> bool: return s.cls == cls)
			if not ships.is_empty():
				_card(Rect2(cx, box.position.y + 17, step - 4.0, (row[3] as Vector2).y), {"wing": w, "wait": row[1], "cls": cls, "ships": ships})
				cx += step
		_target(box)


func _card(r: Rect2, c: Dictionary) -> void:
	c.rect = r
	cards.append(c)
	var s: Ship = c.ships[0]
	var hover := r.has_point(hud.get_local_mouse_position())
	var on: bool = main.deploy_ship in c.ships
	hud.draw_rect(r, Color(0.10, 0.24, 0.38, 0.95) if hover or on else Color(0.05, 0.11, 0.19, 0.95))
	hud.draw_rect(r, Hud.GOOD if on else (Hud.SHIELD if hover else Hud.LINE), false, 1.5 if on or hover else 1.0)
	var h := minf(r.size.y, r.size.x * 0.5625)
	_picture(Rect2(r.position.x + 1, r.position.y + (3.0 if not c.wait else (r.size.y - h) * 0.5), r.size.x - 2, h), c.cls, s.faction, 0.55 if c.wait else 1.0)
	if c.ships.size() > 1 or not c.wait:
		hud.text(Vector2(r.position.x, r.end.y - 6), str(c.ships.size()), 18 if not c.wait else 15, Hud.TEXT, hud.bold, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 6)
	var worst := 1.0
	for x: Ship in c.ships:
		worst = minf(worst, x.hull / x.max_hull)
	if worst < 0.95:
		hud.bar(Rect2(r.position.x + 5, r.end.y - 9, 30, 4), worst, hud.hull_color(worst))
	if hover and held == null:
		var t := "%s: %s" % [s.spec.label, ", ".join(PackedStringArray((s.spec.abilities as Array).map(func(a: String) -> String: return ShipDB.ABILITIES[a].label)))]
		var tw := hud.font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 24.0
		var at := Vector2(minf(r.position.x, hud.size.x - tw - 10.0), bar_top() - 34.0)
		hud.draw_rect(Rect2(at, Vector2(tw, 28)), Color(0.02, 0.05, 0.10, 0.96))
		hud.text(at + Vector2(12, 20), t, 15)


## Hebt eine Ablagefläche hervor, während eine Karte darüber schwebt.
func _target(r: Rect2, ok := true) -> void:
	if ok and (held or main.dragging and main.deploy_ship) and r.has_point(hud.get_local_mouse_position()):
		hud.draw_rect(r, Color(Hud.GOOD, 0.12))
		hud.draw_rect(r, Hud.GOOD, false, 2.0)


func _radar(r: Rect2) -> void:
	radar = r
	hud.draw_rect(r, Color(0.01, 0.05, 0.09, 1.0))
	var k := r.size.x * 0.5 / 5200.0
	var at := func(p: Vector3) -> Vector2: return (r.get_center() + Vector2(p.x, p.z) * k).clamp(r.position, r.end)
	for i in 3:
		hud.draw_arc(r.get_center(), r.size.x * (0.16 + 0.16 * i), 0, TAU, 48, Color(Hud.LINE, 0.18), 1.0, true)
	var g := main.battle.terrain
	for z in g.zones:
		hud.draw_circle(at.call(z.pos), float(z.r) * k, Color(0.72, 0.6, 1.0, 0.22) if z.kind == "nebel" else Color(0.85, 0.72, 0.5, 0.18), true, -1.0, true)
	if not g.hole.is_empty():
		hud.draw_circle(at.call(g.hole.pos), Terrain.HOLE_REACH * k, Color(1.0, 0.6, 0.3, 0.2), true, -1.0, true)
	var zone := PackedVector2Array()
	for i in 13:
		var z := lerpf(1480.0, 3650.0, i / 12.0)
		zone.append(at.call(Vector3(Main.zone_width(z), 0, z)))
	for i in range(12, -1, -1):
		var z := lerpf(1480.0, 3650.0, i / 12.0)
		zone.append(at.call(Vector3(-Main.zone_width(z), 0, z)))
	hud.draw_colored_polygon(zone, Color(0.3, 0.9, 0.5, 0.14))
	for s in main.battle.ships:
		if s.visible:
			hud.draw_circle(at.call(s.position), 2.0 + s.length / 500.0, hud.wing_color(s.wing) if s.side == 0 and s.wing >= 0 else s.tint(), true, -1.0, true)
	var cam := main.bird
	var view := PackedVector2Array()
	for corner: Vector2 in [Vector2.ZERO, Vector2(hud.size.x, 0), Vector2(hud.size.x, bar_top()), Vector2(0, bar_top())]:
		view.append(at.call(cam.ground(corner)))
	view.append(view[0])
	hud.draw_polyline(view, Color(1, 1, 1, 0.5), 1.0, true)
	hud.draw_rect(r, Hud.LINE, false, 1.0)


func _commands(r: Rect2) -> void:
	var b := main.battle
	var x := r.position.x
	var y := r.position.y
	hud.text(Vector2(x, y + 13), "Formation", 14, Hud.DIM)
	var w := (r.size.x - 6.0) / 4.0
	for i in Battle.FORMATIONS.size():
		hud.button(Rect2(x + i * (w + 2.0), y + 19, w, 30), Battle.FORMATIONS[i][0], main.apply_formation.bind(i), false, 14)
	hud.text(Vector2(x, y + 69), "Schiffe verteilen", 14, Hud.DIM)
	w = (r.size.x - 4.0) / 3.0
	for i in MODES.size():
		hud.button(Rect2(x + i * (w + 2.0), y + 75, w, 30), MODES[i][0], func() -> void:
			main.deploy_ship = null
			b.deal(MODES[i][1]), false, 13)
	var full := b.field_count() >= b.field_max(0)
	hud.text(Vector2(x, y + 129), "Im Feld %d von %d" % [b.field_count(), b.field_max(0)], 17, Hud.WARN if full and not b.supply[0].is_empty() else Hud.TEXT, hud.bold)
	hud.text(Vector2(x, y + 150), "Reserve springt von selbst nach: %d" % b.supply[0].size() if not b.supply[0].is_empty() else "Alle Schiffe sind im Feld", 14, Hud.DIM)
	hud.button(Rect2(x, y + 164, r.size.x, 76), "Schlacht beginnen", main.start_battle, true, 25)


## Beide Flotten im Überblick, nach Klassen.
func _strength(at: Vector2, side: int) -> void:
	var b := main.battle
	var list := b.ships.filter(func(s: Ship) -> bool: return s.side == side and not s.fixed)
	var forts := b.defenses_of(side).size()
	var f: Dictionary = ShipDB.FACTIONS[b.factions[side]]
	hud.panel(Rect2(at, Vector2(340, 154)), Color(ShipDB.SIDES[side].ui, 0.6))
	hud.text(at + Vector2(14, 27), f.label, 19, ShipDB.SIDES[side].ui, hud.bold)
	hud.text(at + Vector2(14, 27), "%d Schiffe" % list.size() + (", %d Anlagen" % forts if forts > 0 else ""), 17, Hud.TEXT, hud.font, HORIZONTAL_ALIGNMENT_RIGHT, 312)
	var classes: Array = f.classes.duplicate()
	classes.reverse()
	for i in classes.size():
		var n := list.filter(func(s: Ship) -> bool: return s.cls == classes[i]).size()
		var p := at + Vector2(10 + (i % 3) * 108.0, 38 + (i / 3) * 57.0)
		_picture(Rect2(p, Vector2(78, 44)), classes[i], b.factions[side], 1.0 if n > 0 else 0.2)
		hud.text(p + Vector2(76, 32), str(n), 19, Hud.TEXT if n > 0 else Hud.DIM, hud.bold)


## Das gewählte Schiff mit allem, was man mit ihm tun kann.
func _info(r: Rect2) -> void:
	var s := main.deploy_ship
	if s == null:
		return
	var b := main.battle
	var led := s != b.flagship and s.captain == null
	var acts := []
	if led:
		for w in b.captains.size() + 1:
			if w != s.wing:
				acts.append(["Zu dir" if w == 0 else "Zu %s" % b.captains[w - 1].data.name, b.assign.bind(s, w, s in b.supply[0])])
		acts.append(["Ins Feld" if s in b.supply[0] else "In die Reserve", b.assign.bind(s, s.wing, s not in b.supply[0])])
		for w in range(1, b.captains.size() + 1):
			acts.append(["Flaggschiff von %s" % b.captains[w - 1].data.name, b.promote.bind(s, w)])
		if b.captains.size() < b.slots:
			acts.append(["Zum Kommandanten befördern", b.promote.bind(s, b.captains.size() + 1)])
	r.size.y = 112.0 + acts.size() * 34.0
	hud.panel(r, hud.wing_color(s.wing))
	_picture(Rect2(r.position + Vector2(212, 8), Vector2(120, 68)), s.cls, s.faction)
	hud.text(r.position + Vector2(14, 29), s.ship_name, 21, Hud.TEXT, hud.bold)
	hud.text(r.position + Vector2(14, 51), s.spec.label, 15, Hud.DIM)
	hud.text(r.position + Vector2(14, 73), "Dein Mutterschiff" if s == b.flagship else ("Flaggschiff: %s" % s.captain.data.name if s.captain else ("Dein Verband" if s.wing == 0 else "Verband %s" % b.captains[s.wing - 1].data.name)), 15, hud.wing_color(s.wing))
	hud.text(r.position + Vector2(14, 96), ", ".join(PackedStringArray((s.spec.abilities as Array).map(func(a: String) -> String: return ShipDB.ABILITIES[a].label))), 14, Hud.DIM)
	for i in acts.size():
		hud.button(Rect2(r.position + Vector2(10, 106 + i * 34.0), Vector2(320, 30)), acts[i][0], func() -> void:
			var why: String = acts[i][1].call()
			if why != "":
				say(why), false, 15)
