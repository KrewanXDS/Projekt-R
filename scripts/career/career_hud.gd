class_name CareerHud
extends Hud
## Anzeigen der Kampagne: Missionsziel, Befehle des Mutterschiffs, Zieloptik für Geschütz und Jäger.

const GOLD := Color(1.0, 0.82, 0.42)


func career() -> CareerBattle:
	return main.battle as CareerBattle


## Kanonier und Pilot haben die Hände voll, deshalb nur die letzten Meldungen.
func add_log(who: String, line: String, color: Color) -> void:
	super(who, line, color)
	while (main as CareerMain).hands_on() and log_lines.size() > 3:
		log_lines.pop_front()


func crew_label(n: int) -> String:
	return "9 Mutter" if n == 9 and career().role != "admiral" else super(n)


func leave_label() -> String:
	return "Mission abbrechen"



func _battle() -> void:
	var m := main as CareerMain
	if m.ion > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.55, 0.62, 1.0, m.ion * 0.35))
	if not m.hands_on() or main.bird_view:
		super()
		_goal(Vector2(size.x * 0.5, 66))
		if career().role == "kapitaen":
			_task_box(Vector2(size.x * 0.5, 112))
		_bonus(Vector2(size.x * 0.5, 210))
		_mine_marks()
		return
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.15, 0.05, flash * 0.10))
	_mine_marks()
	_contacts()
	if main.bridge is GunView:
		_gunner(main.bridge as GunView)
	else:
		_pilot(main.bridge as FighterView)
	_goal(Vector2(size.x * 0.5, 66))
	_task_box(Vector2(size.x * 0.5, 112))
	_bonus(Vector2(size.x * 0.5, size.y * 0.5 + 150))
	_radio()
	_top_line()


## Hinweise zu Beginn, passend zur Aufgabe.
func start_hints() -> Array:
	match career().role:
		"kanonier":
			return ["Maus: zielen, links halten: feuern", "Rechts halten: Zieloptik", "E: Geschütz wechseln", "Q: Spezialschuss, H: Tasten"]
		"pilot":
			return ["Maus: steuern, links: feuern, rechts: Rakete", "W, S: Schub, A, D: ausweichen, Umschalt: Nachbrenner", "E: Ziel unter dem Fadenkreuz", "Q: Staffel angreifen lassen, H: Tasten"]
	return super()


# --- Ziel, Befehl, Verdienste -----------------------------------------------------

func _goal(at: Vector2) -> void:
	var g := career().goal_state()
	var w := maxf(360.0, bold.get_string_size(g[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 44.0)
	var r := Rect2(at.x - w * 0.5, at.y, w, 34)
	draw_rect(r, Color(BG, 0.7))
	text(Vector2(r.position.x, at.y + 23), g[0], 18, GOLD, bold, HORIZONTAL_ALIGNMENT_CENTER, w)
	if float(g[1]) >= 0.0:
		bar(Rect2(r.position + Vector2(0, 32), Vector2(w, 3)), g[1], GOLD)


func _task_box(at: Vector2) -> void:
	var t := career().task
	if t.is_empty():
		return
	var w := 700.0
	var th := font.get_multiline_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, w - 200.0, 18).y
	var r := Rect2(at.x - w * 0.5, at.y, w, maxf(58.0, th + 40.0))
	var c: Color = career().data.color
	draw_rect(r, Color(BG, 0.72))
	draw_rect(Rect2(r.position, Vector2(3, r.size.y)), c)
	text(r.position + Vector2(18, 22), "BEFEHL VOM MUTTERSCHIFF", 13, c, bold)
	draw_multiline_string(font, r.position + Vector2(18, 44), t.text, HORIZONTAL_ALIGNMENT_LEFT, w - 200.0, 18, -1, TEXT)
	var s: Ship = t.ship
	var v := 0.0
	var label := ""
	if t.type == "schutz":
		label = "In der Nähe bleiben"
		v = float(t.near) / 25.0
	elif t.type == "teil":
		label = ShipDB.PARTS[t.kind].label
		var st := part_state(s, [t.kind])
		v = st[2]
	else:
		label = "Rumpf"
		v = s.hull / s.max_hull
	text(Vector2(r.end.x - 176, r.position.y + 24), label, 14, DIM)
	bar(Rect2(r.end.x - 176, r.position.y + 34, 158, 6), v, GOOD if t.type == "schutz" else hull_color(v))
	draw_rect(Rect2(r.position.x, r.end.y - 2, w * clampf(float(t.t) / float(t.max), 0.0, 1.0), 2), Color(c, 0.8))


func _bonus(at: Vector2) -> void:
	var y := at.y
	for b: Array in career().bonus:
		var a := clampf((4.0 - float(b[2])) * 1.5, 0.0, 1.0)
		var s: String = b[0] if int(b[1]) == 0 else "%s  %+d" % [b[0], b[1]]
		text(Vector2(at.x - 300, y), s, 19, Color(GOLD if int(b[1]) >= 0 else BAD, a), bold, HORIZONTAL_ALIGNMENT_CENTER, 600)
		y += 26.0


func _mine_marks() -> void:
	var cam := main.camera()
	for p in career().mines.list:
		var d := cam.global_position.distance_to(p)
		if d > (1500.0 if not main.bird_view else 1e6) or cam.is_position_behind(p):
			continue
		if not (main as CareerMain).hands_on() and not main.bird_view and _behind_wall(p):
			continue
		var q := cam.unproject_position(p)
		if Rect2(Vector2.ZERO, size).has_point(q):
			var a := clampf(1.4 - d / 1500.0, 0.25, 0.9) if not main.bird_view else 0.8
			var k := 7.0 if not main.bird_view else 4.0
			draw_polyline(PackedVector2Array([q + Vector2(0, -k), q + Vector2(k, 0), q + Vector2(0, k), q + Vector2(-k, 0), q + Vector2(0, -k)]), Color(1.0, 0.35, 0.2, a), 1.5, true)


# --- Gemeinsames für Geschütz und Jäger ----------------------------------------------

func _on_screen(p: Vector3) -> Vector2:
	var cam := main.camera()
	if cam.is_position_behind(p):
		return Vector2.INF
	var q := cam.unproject_position(p)
	return q if Rect2(Vector2.ZERO, size).has_point(q) else Vector2.INF


## Schiffe und feindliche Staffeln im Blickfeld, das Ziel mit seinen Teilen.
func _contacts() -> void:
	var b := career()
	var cam := main.camera()
	for s in b.ships:
		if not s.alive() or not s.visible or (s.hidden and s.side == 1) or s == b.focus:
			continue
		if s.is_flagship and main.bridge is GunView:
			continue
		var p := _on_screen(s.position + Vector3(0, s.half_size.y * 1.6, 0))
		if p == Vector2.INF:
			continue
		var c: Color = ShipDB.FACTIONS[s.faction].ui
		var d := cam.global_position.distance_to(s.position)
		var a := 0.9 if s.side == 1 else 0.6
		text(p + Vector2(-120, -14), s.ship_name if s.side == 0 or d < 2600.0 else "%.1f km" % (d / 100.0), 14, Color(c, a), bold, HORIZONTAL_ALIGNMENT_CENTER, 240)
		if s.side == 1 or s == b.mother or s == b.lame or s in b.freighters:
			bar(Rect2(p + Vector2(-26, -9), Vector2(52, 2.5)), s.shield_ratio(), SHIELD)
			bar(Rect2(p + Vector2(-26, -5), Vector2(52, 2.5)), s.hull / s.max_hull, hull_color(s.hull / s.max_hull))
	for q in b.squadrons:
		for c in q.crafts:
			if c.delay > 0.0 or cam.global_position.distance_to(c.pos) > 1900.0 or (q is PlayerSquadron and c == (q as PlayerSquadron).me):
				continue
			var p := _on_screen(c.pos)
			if p == Vector2.INF:
				continue
			if q.side == 0:
				draw_circle(p + Vector2(0, -10), 2.0, Color(GOOD, 0.7), true, -1.0, true)
			else:
				var k := clampf(1500.0 / cam.global_position.distance_to(c.pos), 5.0, 26.0)
				draw_arc(p, k + 3.0, 0, TAU, 20, Color(BAD, 0.75), 1.4, true)
	_focus()


func _focus() -> void:
	var b := career()
	var s := b.focus
	if s == null or not s.alive():
		return
	var cam := main.camera()
	var c := BAD
	var q := cam.unproject_position(s.position)
	if cam.is_position_behind(s.position):
		q = size - q
	if cam.is_position_behind(s.position) or not Rect2(Vector2.ZERO, size).grow(-30).has_point(q):
		_edge_arrow(q if q.distance_to(size * 0.5) > 5.0 else size * 0.5 + Vector2(10, 0), c)
		if cam.is_position_behind(s.position):
			return
	var px := s.length * size.y / (cam.global_position.distance_to(s.position) * 2.0 * tan(deg_to_rad(cam.fov) * 0.5))
	var ids: Array[String] = []
	var spots := []
	for id: String in s.parts:
		if s.parts[id].hp > 0.0 and (px >= 130.0 or id == b.focus_part):
			var p := _on_screen(s.global_transform * (s.parts[id].pos as Vector3))
			if p != Vector2.INF:
				ids.append(id)
				spots.append(p)
	var places := PartIcons.spread(spots)
	for i in ids.size():
		var part: Dictionary = s.parts[ids[i]]
		var on := ids[i] == b.focus_part
		# Gezielt wird auf die Stelle selbst, dort bleibt der Ring. Das Symbol steht daneben.
		var p: Vector2 = places[i] if not on else spots[i] + Vector2(0, -46)
		if on:
			draw_arc(spots[i], 13.0, 0.0, TAU, 28, WARN, 2.0, true)
			text(p + Vector2(26, 6), part.label, 16, WARN, bold)
		PartIcons.badge(self, p, spots[i], part.kind, float(part.hp) / float(part.max), WARN if on else Color(0.8, 0.88, 1.0, 0.7), on)
	# Tafel zum Ziel, rechts oben
	var x := size.x - 334.0
	panel(Rect2(x, 24, 310, 122), Color(c, 0.5))
	text(Vector2(x + 16, 52), s.ship_name, 21, c, bold)
	text(Vector2(x + 16, 74), "%s · %.1f km" % [s.spec.label, cam.global_position.distance_to(s.position) / 100.0], 15, DIM)
	_shield_cross(Vector2(x + 262, 66), s, 27.0)
	bar(Rect2(x + 16, 90, 200, 6), s.shield_ratio(), SHIELD)
	bar(Rect2(x + 16, 101, 200, 6), s.hull / s.max_hull, hull_color(s.hull / s.max_hull))
	text(Vector2(x + 16, 132), "Ziel: %s" % s.part_label(b.focus_part) if b.focus_part != "" else "Ziel: ganzes Schiff", 15, WARN, bold)


## Vorhaltepunkt: Dorthin zielen, damit der Schuss trifft.
func _lead(from: Vector3, speed: float, own_vel: Vector3) -> void:
	var b := career()
	var cam := main.camera()
	var dir := -cam.global_basis.z
	var best := Vector3.INF
	var ba := 0.30
	for q in b.squadrons:                       # Jäger in der Nähe des Fadenkreuzes haben Vorrang
		if q.side == 0:
			continue
		for c in q.crafts:
			var d := c.pos.distance_to(from)
			if c.delay > 0.0 or d > 1700.0:
				continue
			var a := dir.angle_to(c.pos - from)
			if a < ba:
				ba = a
				best = c.pos + (c.vel - own_vel * 0.0) * (d / speed)
	if best == Vector3.INF and b.focus and b.focus.alive():
		var at := b.focus.global_transform * b.focus.sub_pos(b.focus_part)
		best = at + b.focus.forward() * b.focus.speed * (at.distance_to(from) / speed)
	if best == Vector3.INF:
		return
	var p := _on_screen(best)
	if p != Vector2.INF:
		draw_arc(p, 9.0, 0, TAU, 28, GOLD, 1.8, true)
		draw_circle(p, 2.0, GOLD, true, -1.0, true)


func _hit_mark(at: Vector2, f: float, kind: String) -> void:
	if f <= 0.0:
		return
	var c: Color = {"schild": SHIELD, "teil": GOLD, "jaeger": GOLD, "mine": GOLD}.get(kind, Color.WHITE)
	for d: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		draw_line(at + d * 9.0, at + d * (17.0 if kind != "teil" else 24.0), Color(c, f), 2.4, true)


## Gebogene Anzeige neben dem Fadenkreuz.
func _arc_bar(at: Vector2, r: float, right: bool, v: float, c: Color) -> void:
	var a0 := -0.55 if right else PI + 0.55
	var a1 := 0.55 if right else PI - 0.55
	draw_arc(at, r, a0, a1, 32, Color(1, 1, 1, 0.13), 5.0, true)
	if v > 0.005:
		draw_arc(at, r, a1, lerpf(a1, a0, clampf(v, 0, 1)), 32, c, 5.0, true)


# --- Kanonier ---------------------------------------------------------------------

func _gunner(g: GunView) -> void:
	var b := career()
	var c := size * 0.5
	var from := g.cam.global_position
	_lead(from, float(g.gun.speed), Vector3.ZERO)
	var ready := not g.overheated and g.all_dead <= 0.0
	var col := Color(0.8, 0.95, 1.0, 0.95) if ready else BAD
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(c + d * 9.0, c + d * 24.0, col, 1.8, true)
	draw_circle(c, 1.6, col, true, -1.0, true)
	draw_arc(c, 62.0, 0, TAU, 64, Color(col, 0.22), 1.2, true)
	if g.zoomed:
		for i in range(1, 6):
			draw_line(c + Vector2(-5, 24 + i * 16), c + Vector2(5, 24 + i * 16), Color(col, 0.5), 1.0, true)
	_hit_mark(c, g.flash, g.flash_kind)
	_arc_bar(c, 80.0, true, g.heat, BAD if g.overheated else (WARN if g.heat > 0.65 else SHIELD))
	if g.gun.mount == "kanone":
		_arc_bar(c, 80.0, false, 1.0 - clampf(g.cd / float(g.gun.reload), 0.0, 1.0), GOOD if g.cd <= 0.0 else DIM)
	if g.all_dead > 0.0:
		text(Vector2(0, c.y + 110), "Geschütz zerstört, Reparatur %d s" % int(ceilf(g.all_dead)), 20, BAD, bold, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	elif g.overheated:
		text(Vector2(0, c.y + 110), "Überhitzt", 20, BAD, bold, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	elif b.focus and b.focus.alive() and not g.covers(b.focus.position):
		text(Vector2(0, c.y + 110), "Ziel auf der anderen Seite, E wechselt das Geschütz", 18, WARN, bold, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	# Zustand des Schiffs und Spezialschuss
	var s := b.flagship
	var r := Rect2(c.x - 330, size.y - 112, 660, 92)
	panel(r)
	_shield_cross(r.position + Vector2(48, 46), s, 32.0)
	text(r.position + Vector2(98, 30), s.ship_name, 19, TEXT, bold)
	text(r.position + Vector2(98, 52), "%s, %d von %d bereit" % [g.gun.label, g.turrets.filter(func(i: int) -> bool: return not s.mounts[i].has("dead")).size(), g.turrets.size()], 15, DIM)
	bar(Rect2(r.position + Vector2(98, 64), Vector2(190, 6)), s.shield_ratio(), SHIELD)
	bar(Rect2(r.position + Vector2(98, 75), Vector2(190, 6)), s.hull / s.max_hull, hull_color(s.hull / s.max_hull))
	var on := g.burst > 0.0 or g.pierce > 0
	var note := "bereit" if g.special_cd <= 0.0 else "%d s" % int(ceilf(g.special_cd))
	if g.burst > 0.0:
		note = "aktiv, %d s" % int(ceilf(g.burst))
	elif g.pierce > 0:
		note = "noch %d Schuss" % g.pierce
	_key_box(Rect2(r.end.x - 336, r.position.y + 8, 206, 76), "Q", g.gun.special, note, g.special_cd <= 0.0, on)
	_key_box(Rect2(r.end.x - 124, r.position.y + 8, 116, 76), "E", "Turm", "%d / %d" % [g.at + 1, g.turrets.size()], true, false)


func _key_box(r: Rect2, key: String, label: String, note: String, ready: bool, active: bool) -> void:
	draw_rect(r, Color(0.10, 0.22, 0.34, 0.9) if ready else Color(0.03, 0.05, 0.08, 0.9))
	draw_rect(r, GOOD if active else (WARN if ready else Color(LINE, 0.4)), false, 1.5)
	text(r.position + Vector2(10, 32), key, 26, WARN if ready else DIM, bold)
	text(r.position + Vector2(38, 31), label, 16, TEXT, bold)
	text(r.position + Vector2(10, 60), note, 14, GOOD if active else DIM)


# --- Pilot -----------------------------------------------------------------------

func _pilot(v: FighterView) -> void:
	var b := career()
	var c := size * 0.5
	if v.down > 0.0:
		text(Vector2(0, c.y - 40), "ABGESCHOSSEN", 44, BAD, bold, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		if v.lives > 0:
			text(Vector2(0, c.y), "Neue Maschine startet in %d s, noch %d übrig" % [int(ceilf(v.down)), v.lives], 20, DIM, font, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		return
	_lead(v.pos, float(CareerDB.FIGHTER.speed) + v.speed, Vector3.ZERO)
	var nose := _on_screen(v.pos + v.aim_dir() * 1500.0)
	if nose == Vector2.INF:
		nose = c
	var col := BAD if v.overheated else Color(0.8, 0.95, 1.0, 0.95)
	draw_arc(nose, 15.0, 0, TAU, 40, col, 1.6, true)
	draw_circle(nose, 1.7, col, true, -1.0, true)
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
		draw_line(nose + d * 15.0, nose + d * 25.0, col, 1.6, true)
	var want := _on_screen(v.pos + v.wanted_dir() * 1500.0)      # dorthin dreht der Jäger
	if want != Vector2.INF and want.distance_to(nose) > 12.0:
		draw_line(nose + (want - nose).normalized() * 16.0, want, Color(1, 1, 1, 0.18), 1.0, true)
		draw_circle(want, 4.0, Color(1, 1, 1, 0.6), false, 1.4, true)
	_hit_mark(nose, v.flash, v.flash_kind)
	_arc_bar(nose, 74.0, true, v.heat, BAD if v.overheated else (WARN if v.heat > 0.65 else SHIELD))
	_arc_bar(nose, 74.0, false, v.hp / v.max_hp, hull_color(v.hp / v.max_hp))
	if v.warn != "":
		text(Vector2(0, c.y + 110), v.warn, 22, BAD, bold, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	elif v.hp < v.max_hp * 0.35:
		text(Vector2(0, c.y + 110), "Schwer beschädigt! Zurück zum Mutterschiff oder kurz Abstand halten", 18, BAD, bold, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	var home := _on_screen(v.home.position)
	if home != Vector2.INF:
		draw_arc(home, 17.0, 0, TAU, 32, Color(GOOD, 0.5), 1.4, true)
	var r := Rect2(c.x - 500, size.y - 96, 1000, 76)
	panel(r)
	var x := r.position.x + 20
	var y := r.position.y
	for d: Array in [["Hülle", v.hp / v.max_hp, hull_color(v.hp / v.max_hp)], ["Nachbrenner", v.energy, SHIELD]]:
		text(Vector2(x, y + 28), d[0], 14, DIM)
		bar(Rect2(x, y + 40, 130, 7), d[1], d[2])
		x += 154
	text(Vector2(x, y + 28), "Tempo", 14, DIM)
	text(Vector2(x, y + 54), str(int(v.speed)), 22, TEXT, bold)
	x += 76
	text(Vector2(x, y + 28), "Raketen", 14, DIM)
	for i in int(CareerDB.FIGHTER.rockets):
		draw_rect(Rect2(x + i * 13, y + 38, 8, 18), GOLD if i < v.rockets else Color(1, 1, 1, 0.12))
	x += 100
	text(Vector2(x, y + 28), "Maschinen", 14, DIM)
	text(Vector2(x, y + 54), str(v.lives), 22, TEXT, bold)
	_key_box(Rect2(r.end.x - 370, y + 5, 236, 66), "Q", "Staffel (%d)" % maxi(0, v.squad.crafts.size() - 1), "bleibt bei dir" if v.squad.with_me else "greift dein Ziel an", true, not v.squad.with_me)
	_key_box(Rect2(r.end.x - 126, y + 5, 118, 66), "E", "Ziel", "erfassen", true, false)


# --- Ergebnis und Hilfe --------------------------------------------------------------

func _end() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0.01, 0.03, 0.72))
	var b := career()
	var c := size.x * 0.5
	text(Vector2(0, 220), "MISSION ERFÜLLT" if main.victory else "MISSION GESCHEITERT", 68, GOOD if main.victory else BAD, bold, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	text(Vector2(0, 268), "%s  Dauer %s" % [main.end_reason, CareerBattle.clock(b.time)], 22, DIM, font, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	panel(Rect2(c - 330, 320, 660, 230))
	var rows := [["Verdienste", str(b.merits)], ["Abschüsse", str(b.own_kills)], ["Zerstörte Teile", str(b.own_parts)], ["Ausgeführte Befehle", str(b.orders_done)]]
	if b.role == "admiral":
		rows = [["Verdienste", str(b.merits)], ["Zerstörte Feindschiffe", str(b.own_kills)], ["Eigene Schiffe übrig", str(b.enemies_of(1).size())]]
	for i in rows.size():
		text(Vector2(c - 300, 366 + i * 46), rows[i][0], 21, DIM)
		text(Vector2(c, 366 + i * 46), rows[i][1], 24, TEXT, bold, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	if main.victory:
		var medal := Career.medal_for(b.merits)
		var mc: Color = [DIM, Color(0.85, 0.55, 0.32), Color(0.82, 0.87, 0.93), GOLD][medal]
		draw_circle(Vector2(c, 606), 24.0, mc, true, -1.0, true)
		draw_circle(Vector2(c, 606), 17.0, mc.darkened(0.35), false, 2.0, true)
		text(Vector2(0, 662), "Auszeichnung in %s" % CareerDB.MEDALS[medal], 22, mc, bold, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	button(Rect2(c - 330, 700, 660, 60), "Weiter (Eingabe)", main.quit, false, 24)


func _help() -> void:
	var m := main as CareerMain
	if not m.hands_on():
		super()
		return
	var keys := [["Maus", "zielen"], ["Links halten", "feuern, auf die Hitze achten"], ["Rechts halten", "Zieloptik"], ["E", "zum nächsten Geschütz, zuerst auf der anderen Bordseite"]]
	if m.role() == "pilot":
		keys = [["Maus", "Richtung vorgeben, der Jäger dreht nach"], ["W / S", "schneller / langsamer"], ["A / D", "seitlich ausweichen"], ["Umschalt", "Nachbrenner"],
			["Links halten", "feuern"], ["Rechts", "Rakete auf das markierte Ziel"], ["E", "Schiff oder Teil unter dem Fadenkreuz markieren"], ["Q", "Staffel: Geleit oder Angriff auf dein Ziel"],
			["Hangar", "Nah am Mutterschiff wird repariert und nachgeladen"], ["Schilde", "Dicht am Feind fliegst du unter seinem Schild und triffst den Rumpf direkt"]]
	else:
		keys.append(["Q", "Spezialschuss: %s" % (main.bridge as GunView).gun.special_info])
	keys += [["Leertaste", "Pause"], ["Esc", "Menü"], ["H", "diese Übersicht"]]
	var w := 1040.0
	var h := 130.0 + keys.size() * 38.0
	var o := (size - Vector2(w, h)) * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0.01, 0.03, 0.55))
	draw_rect(Rect2(o, Vector2(w, h)), Color(0.015, 0.035, 0.07, 0.97))
	draw_rect(Rect2(o, Vector2(w, h)), LINE, false, 1.0)
	text(o + Vector2(40, 56), "Tasten im Cockpit" if m.role() == "pilot" else "Tasten am Geschütz", 30, TEXT, bold)
	for i in keys.size():
		text(o + Vector2(40, 108 + i * 38), keys[i][0], 18, WARN, bold)
		text(o + Vector2(200, 108 + i * 38), keys[i][1], 18, TEXT)
