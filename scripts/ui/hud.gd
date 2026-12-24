class_name Hud
extends Control
## Zeichnet alle Anzeigen. Schaltflächen werden jedes Bild neu gemeldet (siehe button()).

const BG := Color(0.02, 0.045, 0.085, 0.78)
const LINE := Color(0.35, 0.62, 0.9, 0.55)
const TEXT := Color(0.86, 0.93, 1.0)
const DIM := Color(0.56, 0.68, 0.80)
const GOOD := Color(0.45, 0.92, 0.62)
const WARN := Color(1.0, 0.74, 0.30)
const BAD := Color(1.0, 0.36, 0.28)
const SHIELD := Color(0.38, 0.72, 1.0)

const ORDER_LABEL := {"angriff": "Greift an", "flanke": "Flankiert", "folgen": "In Formation", "halten": "Hält Position",
	"decken": "Schützt Flaggschiff", "deckung": "In Deckung", "bewegen": "Verlegt", "rueckzug": "Zieht sich zurück"}
const HELM_LABEL := {"auto": "Angriffskurs", "heck": "Setzt sich ans Heck", "deckung": "In Deckung", "abstand": "Hält Abstand", "schilde": "Stärkste Seite zum Feind", "halt": "Maschinen stopp", "position": "Kurs auf Punkt"}
const CREW_SHORT := {6: "Steuer", 7: "Waffen", 8: "Sensorik", 9: "Alle Schiffe"}

var main: Main
var font: Font
var bold: Font
var log_lines: Array[Dictionary] = []
var buttons: Array[Dictionary] = []
var flash := 0.0
var last_speaker := {}                 # {face, color, t} für das Hologramm auf der Brücke
var faces: Array[ColorRect] = []       # wiederverwendete Porträtflächen
var faces_used := 0
var deploy: DeployView
var icons: ShipIcons
var fleet_end := 0.0                   # Unterkante der Flottenleiste, darunter beginnt der Funk


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = preload("res://fonts/Exo2.ttf")
	var v := FontVariation.new()
	v.base_font = font
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 650}
	bold = v
	icons = ShipIcons.new()
	add_child(icons)


func add_log(who: String, text: String, color: Color) -> void:
	var face := main.battle.face_of(who)
	var talk := clampf(text.length() * 0.045, 1.0, 5.0)
	log_lines.append({"who": who, "text": text, "color": color, "t": 0.0, "face": face, "talk": talk})
	last_speaker = {"face": face, "color": color, "t": talk + 1.5, "talk": talk}
	if log_lines.size() > 7:
		log_lines.pop_front()


func step(dt: float) -> void:
	for l in log_lines:
		l.t += dt
	while not log_lines.is_empty() and log_lines[0].t > 24.0:
		log_lines.pop_front()
	if not last_speaker.is_empty():
		last_speaker.t -= dt
		last_speaker.talk -= dt
		if last_speaker.t <= 0.0:
			last_speaker = {}
	if deploy:
		deploy.note_t -= dt
	flash = maxf(0.0, flash - dt * 2.0)
	queue_redraw()


func click(pos: Vector2) -> bool:
	for b in buttons:
		if (b.rect as Rect2).has_point(pos):
			if not b.has("silent"):
				main.click_sound()
			(b.call as Callable).call()
			return true
	return false


# --- Bausteine ----------------------------------------------------------------

func text(p: Vector2, s: String, size := 18, c := TEXT, f: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(f if f else font, p, s, align, w, size, c)


func panel(r: Rect2, border := LINE) -> void:
	draw_rect(r, BG)
	draw_rect(r, border, false, 1.0)


func bar(r: Rect2, v: float, c: Color) -> void:
	draw_rect(r, Color(1, 1, 1, 0.10))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y)), c)


## Hologramm-Porträt an dieser Stelle. Die Flächen liegen über der Zeichnung und werden reihum neu vergeben.
func portrait(r: Rect2, id: String, color: Color, talking := false, fade := 1.0) -> void:
	if main.show_help or main.menu_open:
		return
	if faces_used >= faces.size():
		var n := ColorRect.new()
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/portrait.gdshader")
		n.material = m
		n.set_meta("id", "")
		add_child(n)
		faces.append(n)
	var f := faces[faces_used]
	faces_used += 1
	f.visible = true
	f.position = r.position
	f.size = r.size
	var mat: ShaderMaterial = f.material
	var key := Portrait.crew_faction + id       # nach einem Seitenwechsel sitzen andere auf den Posten
	if f.get_meta("id") != key:
		f.set_meta("id", key)
		Portrait.apply(mat, id, color)
	mat.set_shader_parameter("talk", 1.0 if talking else 0.0)
	mat.set_shader_parameter("fade", fade)
	draw_rect(r.grow(1.0), Color(color, 0.6 * fade), false, 1.0)


func hull_color(v: float) -> Color:
	return GOOD if v > 0.6 else (WARN if v > 0.3 else BAD)


## Farbe eines eigenen Verbands: deiner blau, die anderen in der Farbe ihres Kommandanten.
func wing_color(w: int) -> Color:
	return ShipDB.WING_COLORS[clampi(w, 0, 2)]


func button(r: Rect2, label: String, what: Callable, active := false, size := 20) -> void:
	var hover := r.has_point(get_local_mouse_position()) and main.mouse_free()
	draw_rect(r, Color(0.10, 0.26, 0.42, 0.95) if active else (Color(0.08, 0.18, 0.30, 0.95) if hover else BG))
	draw_rect(r, SHIELD if active or hover else LINE, false, 1.5 if active or hover else 1.0)
	text(Vector2(r.position.x, r.get_center().y + size * 0.36), label, size, TEXT, bold, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	buttons.append({"rect": r, "call": what})


func _draw() -> void:
	buttons.clear()
	faces_used = 0
	if main == null:
		return
	match main.mode:
		Main.Mode.MENU:
			_menu()
		Main.Mode.DEPLOY:
			_deploy()
		Main.Mode.BATTLE:
			_battle()
		Main.Mode.END:
			_end()
	for i in range(faces_used, faces.size()):
		faces[i].visible = false
	if main.show_help:
		_help()


# --- Menü und Aufstellung -------------------------------------------------------

func _menu() -> void:
	draw_rect(Rect2(0, 0, 700, size.y), Color(0.0, 0.01, 0.03, 0.62))
	text(Vector2(90, 250), "PROJEKT R", 86, TEXT, bold)
	text(Vector2(94, 300), "Einzelne Schlacht", 24, DIM)
	var y := 360.0
	button(Rect2(90, y, 420, 62), "Schlacht beginnen", main.start_deploy, false, 26)
	var lines := [
		["Du führst: %s" % ShipDB.FACTIONS[main.battle.factions[0]].label, main.cycle_side],
		["Flotten: %s" % ShipDB.FLEET_SIZE[main.fleet][0], main.cycle_fleet],
		["Schlachtfeld: %s" % ("Zufällig" if main.ground == 0 else Terrain.LABEL.values()[main.ground - 1]), main.cycle_ground],
		["Verteidigung: %s" % DefenseDB.CHOICES[main.forts][0], main.cycle_forts],
		["Gegner: %s" % ShipDB.DIFFICULTY[main.difficulty], main.cycle_difficulty],
		["Optionen", main.open_options],
		["Tastenübersicht (H)", main.toggle_help],
		["Hauptmenü", main.quit],
	]
	for i in lines.size():
		button(Rect2(90, y + 80 + 60 * i, 420, 50), lines[i][0], lines[i][1])
	text(Vector2(94, y + 590), ShipDB.FACTIONS[main.battle.factions[0]].info, 18, DIM)
	text(Vector2(90, size.y - 60), RenderingServer.get_video_adapter_name(), 16, DIM)


func _deploy() -> void:
	var b := main.battle
	if deploy == null:
		deploy = DeployView.new(self)
	for k in 2:
		icons.want(b.factions[k], ShipDB.FACTIONS[b.factions[k]].classes)
	var cam := main.bird
	# Aufstellungszone
	var poly := PackedVector2Array()
	var edge: Array[Vector3] = []
	for k in 25:
		var z := lerpf(1480.0, 3650.0, k / 24.0)
		edge.append(Vector3(Main.zone_width(z), 0, z))
	for k in range(24, -1, -1):
		edge.append(Vector3(-edge[k].x, 0, edge[k].z))
	for c in edge:
		if cam.is_position_behind(c):
			return
		poly.append(cam.unproject_position(c))
	draw_colored_polygon(poly, Color(0.25, 0.9, 0.5, 0.06))
	poly.append(poly[0])
	draw_polyline(poly, Color(0.35, 0.95, 0.55, 0.7), 2.0, true)
	text(poly[25] + Vector2(14, -14), "Aufmarschraum", 18, GOOD)
	_ground_marks()
	for id: String in b.groups:
		_jump_marker(id, main.deploy_group == id)
	for s in b.ships:
		if s.visible:
			_ship_marker(s, s == main.deploy_ship)

	draw_rect(Rect2(size.x * 0.5 - 500, 14, 1000, 92), Color(BG, 0.82))
	text(Vector2(0, 62), "AUFMARSCH" if main.campaign.is_empty() else str(main.campaign.title).to_upper(), 38, TEXT, bold, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	text(Vector2(0, 92), "Zieh Schiffskarten zwischen den Verbänden, in die Reserve oder auf das Feld. Mit Umschalt ziehst du alle einer Klasse.",
		17, DIM, font, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	deploy.draw()


func _jump_marker(id: String, active: bool) -> void:
	var g: Dictionary = main.battle.groups[id]
	var n := main.battle.group_ships(id).size()
	if n == 0:
		return
	var cam := main.bird
	var pos: Vector3 = g.pos
	if cam.is_position_behind(pos):
		return
	var p := cam.unproject_position(pos)
	var dir := Basis(Vector3.UP, g.yaw) * Vector3.FORWARD
	var tip := cam.unproject_position(pos + dir * 750.0)
	var c := Color(0.75, 0.55, 1.0, 1.0 if n > 0 else 0.45)
	draw_arc(p, 26.0, 0, TAU, 40, c, 3.0 if active else 1.5, true)
	draw_arc(p, 18.0, 0, TAU, 32, Color(c, c.a * 0.5), 1.0, true)
	draw_line(p, tip, c, 2.5, true)
	var d := (tip - p).normalized()
	draw_colored_polygon([tip + d * 12, tip + d.orthogonal() * 9, tip - d.orthogonal() * 9], c)
	text(p + Vector2(-160, 52), "Sprungpunkt %s, %d %s" % [Battle.GROUP_LABEL[id], n, "Schiff" if n == 1 else "Schiffe"], 17, c, bold, HORIZONTAL_ALIGNMENT_CENTER, 320)


# --- Schlacht ----------------------------------------------------------------

func _battle() -> void:
	var b := main.battle
	var bird := main.bird_view
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.15, 0.05, flash * 0.10))
	if bird:
		for id: String in b.groups:
			if b.groups[id].state != "da":
				_jump_marker(id, false)
		_ground_marks()
		_order_lines()
	for s in b.ships:
		if s.alive() and s.visible and not (s.hidden and s.side == 1):
			_ship_marker(s, bird and s.side == 0 and (s in main.selection or (s.lead and s.lead != b.flagship and s.lead in main.selection) or (s == b.flagship and main.flag_selected)))
	for q in b.squadrons:
		_squad_marker(q)
	if main.box_from != Vector2.INF:
		var r := Rect2(main.box_from, get_local_mouse_position() - main.box_from).abs()
		draw_rect(r, Color(0.4, 0.8, 1.0, 0.10))
		draw_rect(r, SHIELD, false, 1.0)
	_part_marks()
	_fleet_panel()
	_target_panel()
	_own_panel()
	_radio()
	if not bird and b.comms.contact != 0:
		_dialog()
	else:
		_request()
	_group_panel()
	_top_line()
	if main.walking() and b.comms.contact == 0:
		var near := main.bridge.near_chair()
		draw_rect(Rect2(size.x * 0.5 - 190, size.y * 0.6 - 24, 380, 34), Color(BG, 0.7))
		text(Vector2(0, size.y * 0.6), "F: In den Kommandosessel setzen", 20 if near else 17, WARN if near else DIM, bold, HORIZONTAL_ALIGNMENT_CENTER, size.x)


## Gelände in der Vogelperspektive: Ränder der Zonen und was sie bewirken.
func _ground_marks() -> void:
	var g := main.battle.terrain
	for z in g.zones:
		var fog: bool = z.kind == "nebel"
		_ground_circle(z.pos, z.r, Color(0.72, 0.6, 1.0) if fog else Color(0.85, 0.72, 0.5),
			"Nebel: verbirgt, Schilde laden nicht" if fog else "Trümmer: bremst große Schiffe")
	if not g.hole.is_empty():
		_ground_circle(g.hole.pos, Terrain.HOLE_REACH, Color(1.0, 0.6, 0.3), "Sog des Schwarzen Lochs")


func _ground_circle(pos: Vector3, r: float, c: Color, label: String) -> void:
	var cam := main.bird
	var pts := PackedVector2Array()
	for i in 49:
		var a := TAU * i / 48.0
		var p := pos + Vector3(cos(a), 0, sin(a)) * r
		if cam.is_position_behind(p):
			return
		pts.append(cam.unproject_position(p))
	draw_polyline(pts, Color(c, 0.35), 1.5, true)
	text(pts[12] + Vector2(-200, 20), label, 14, Color(c, 0.8), font, HORIZONTAL_ALIGNMENT_CENTER, 400)


## Einzelne Teile des Ziels, sobald es groß genug im Bild ist. Ein Klick nimmt sie aufs Korn.
func _part_marks() -> void:
	var f := main.battle.flagship
	var t := f.target
	var cam := main.camera()
	if t == null or not t.alive() or t.hidden or t.parts.is_empty() or cam.is_position_behind(t.position):
		return
	if not main.bird_view and _behind_wall(t.position):
		return
	var px := t.length * size.y / (cam.global_position.distance_to(t.position) * 2.0 * tan(deg_to_rad(cam.fov) * 0.5))
	if px < 90.0:
		return
	var ids: Array[String] = []
	var spots := []
	for id: String in t.parts:
		var at: Vector3 = t.global_transform * (t.parts[id].pos as Vector3)
		if cam.is_position_behind(at):
			continue
		var q := cam.unproject_position(at)
		if t.parts[id].hp <= 0.0:
			PartIcons.broken(self, q)
			continue
		ids.append(id)
		spots.append(q)
	var places := PartIcons.spread(spots)
	var mouse := get_local_mouse_position()
	for i in ids.size():
		var part: Dictionary = t.parts[ids[i]]
		var p: Vector2 = places[i]
		var on := f.target_sub == ids[i]
		var weak := t.weak_known and t.weak_sub == ids[i]
		var ratio: float = part.hp / part.max
		var c := WARN if on else (BAD if weak else hull_color(ratio))
		var near := p.distance_to(mouse) < PartIcons.R + 3.0 and main.mouse_free()
		PartIcons.badge(self, p, spots[i], part.kind, ratio, c, on or near)
		if near or on:
			text(p + Vector2(28, 6), "%s %d %%%s" % [part.label, ceili(ratio * 100.0), ", Schwachstelle" if weak else ""], 16, c, bold)
		buttons.append({"rect": Rect2(p, Vector2.ZERO).grow(PartIcons.R + 3.0), "call": main.aim_part.bind(part.kind, ids[i])})


func _squad_marker(q: Squadron) -> void:
	var cam := main.camera()
	if q.crafts.is_empty() or cam == null or cam.is_position_behind(q.center):
		return
	if not main.bird_view and _behind_wall(q.center):
		return
	var p := cam.unproject_position(q.center)
	if not Rect2(Vector2.ZERO, size).has_point(p):
		return
	var c: Color = ShipDB.SIDES[q.side].ui
	if q in main.wings and main.bird_view:
		draw_arc(p + Vector2(0, -28), 21.0, 0, TAU, 32, GOOD, 2.0, true)
	for i in 3:
		var o := p + Vector2((i - 1) * 9.0, -30.0 + absf(i - 1) * 5.0)
		var up := 1.0 if q.side == 0 else -1.0        # Freund zeigt nach oben, Feind nach unten
		draw_colored_polygon([o + Vector2(0, -6 * up), o + Vector2(5, 4 * up), o + Vector2(-5, 4 * up)], c)
	text(p + Vector2(18, -24), str(q.crafts.size()), 13, c, bold)


func _ship_marker(s: Ship, selected: bool) -> void:
	var cam := main.camera()
	if cam == null or cam.is_position_behind(s.position):
		return
	if s.is_flagship and not main.bird_view and main.mode == Main.Mode.BATTLE:
		return
	var p := cam.unproject_position(s.position)
	var c: Color = wing_color(s.wing) if s.side == 0 else s.tint()
	var dist := cam.global_position.distance_to(s.position)
	var px := s.length * 0.55 * size.y / (dist * 2.0 * tan(deg_to_rad(cam.fov) * 0.5))
	var r := clampf(px, 16.0, 190.0)
	var b := main.battle
	var is_target := main.mode == Main.Mode.BATTLE and s == b.flagship.target
	if not main.bird_view and main.mode == Main.Mode.BATTLE:
		if _behind_wall(s.position):
			return
		r = minf(r, 70.0)
		if p.x < 460.0 and p.y < 560.0:        # verdeckt von der Leiste links
			return
	if not Rect2(Vector2.ZERO, size).grow(60).has_point(p):
		if is_target:
			_edge_arrow(p, c)
		return
	if is_target or selected:
		var col := BAD if is_target else GOOD
		var k := r * 0.35
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var corner := p + q * r
			draw_line(corner, corner - Vector2(q.x * k, 0), col, 2.0)
			draw_line(corner, corner - Vector2(0, q.y * k), col, 2.0)
	var label := s.ship_name
	var top := p + Vector2(0, -r - 12)
	if s.hidden:
		label += " (verborgen)"
	if s.lead == null and (not s.fixed or s.length > 500.0) or is_target or selected or b.ships.size() < 14:
		text(top + Vector2(-120, -10), label, 16, c, bold, HORIZONTAL_ALIGNMENT_CENTER, 240)
	if main.mode == Main.Mode.BATTLE:
		var foe := s.side == 1
		bar(Rect2(top + Vector2(-32, -6), Vector2(64, 4)), s.shield_ratio(), Color(1.0, 0.70, 0.62) if foe else SHIELD)
		bar(Rect2(top + Vector2(-32, 0), Vector2(64, 4)), s.hull / s.max_hull, c if foe else hull_color(s.hull / s.max_hull))
		_side_badge(top + Vector2(-44, -1), s, c)
	elif s.lead == null and (not s.fixed or s.length > 500.0) or b.ships.size() < 14:
		text(top + Vector2(-120, 6), s.spec.label, 13, DIM, font, HORIZONTAL_ALIGNMENT_CENTER, 240)


## Feinde tragen eine rote Raute, eigene Schiffe einen Kreis mit der Nummer ihres Verbands.
func _side_badge(p: Vector2, s: Ship, c: Color) -> void:
	if s.side == 1:
		draw_colored_polygon([p + Vector2(0, -8), p + Vector2(8, 0), p + Vector2(0, 8), p + Vector2(-8, 0)], c)
		draw_polyline([p + Vector2(0, -8), p + Vector2(8, 0), p + Vector2(0, 8), p + Vector2(-8, 0), p + Vector2(0, -8)], Color(0.15, 0.0, 0.0), 1.5, true)
		return
	draw_circle(p, 8.0, Color(BG, 0.9))
	draw_arc(p, 8.0, 0.0, TAU, 24, c, 2.0, true)
	if s.wing >= 0:
		text(p + Vector2(-8, 5), str([3, 1, 2][s.wing]), 12, c, bold, HORIZONTAL_ALIGNMENT_CENTER, 16)


## Auf der Brücke sieht man nur nach vorn und zur Seite hinaus, hinten ist Wand.
func _behind_wall(pos: Vector3) -> bool:
	var f := main.battle.flagship
	var d := (pos - main.camera().global_position).normalized()
	return f.forward().angle_to(d) > deg_to_rad(105) or d.dot(f.global_basis.y.normalized()) < -0.2   # Boden


func _edge_arrow(p: Vector2, c: Color) -> void:
	var m := size * 0.5
	var d := (p - m).normalized()
	var k := minf((m.x - 60.0) / maxf(absf(d.x), 0.001), (m.y - 60.0) / maxf(absf(d.y), 0.001))
	var e := m + d * k
	draw_colored_polygon([e + d * 16, e + d.orthogonal() * 11, e - d.orthogonal() * 11], c)


func _order_lines() -> void:
	var cam := main.bird
	for s in main.selection:
		if not s.alive() or cam.is_position_behind(s.position):
			continue
		var goal := Vector3.INF
		var c := GOOD
		if s.order.type == "bewegen":
			goal = s.order.pos
		elif s.order.type in ["angriff", "flanke"] and s.target and s.target.alive():
			goal = s.target.position
			c = BAD
		if goal != Vector3.INF and not cam.is_position_behind(goal):
			draw_dashed_line(cam.unproject_position(s.position), cam.unproject_position(goal), Color(c, 0.6), 1.5, 9.0)


func _fleet_panel() -> void:
	var b := main.battle
	var bird := main.bird_view
	var y := 24.0
	for i in b.captains.size():
		_commander_card(Rect2(24, y, 364, 92), i)
		y += 98
	y = _own_wing_panel(y)
	if bird:
		fleet_end = y + 6.0
		if main.selection.is_empty() and not main.flag_selected:
			return
		var orders := [["Freie Hand", "frei"], ["Flanke", "flanke"], ["Formation", "folgen"], ["Schützen", "decken"], ["Deckung", "deckung"], ["Halten", "halten"], ["Rückzug", "rueckzug"]]
		if b.open_slot() and main.selection.size() == 1 and main.selection[0].captain == null:
			orders.append(["Befördern", "befoerdern"])
		for i in orders.size():
			button(Rect2(24 + (i % 4) * 91.5, y + (i / 4) * 34, 89, 31), orders[i][0], main.order_selection.bind(orders[i][1]), false, 14)
		fleet_end = y + 74.0
		return
	fleet_end = y + 114.0
	var x := 24.0
	for n: int in CREW_SHORT:
		var post: String = Comms.CREW_CONTACTS[n]
		var face := "funk" if post == "alle" else post
		var r := Rect2(x, y, 86, 104)
		panel(r, GOOD if b.comms.contact == n else Color(LINE, 0.3))
		var speaks: bool = not last_speaker.is_empty() and last_speaker.face == face and last_speaker.talk > 0.0
		portrait(Rect2(x + 9, y + 5, 68, 68), face, Battle.CREW[face][1], speaks)
		text(Vector2(x, y + 93), crew_label(n), 14, TEXT, bold, HORIZONTAL_ALIGNMENT_CENTER, 86)
		buttons.append({"rect": r, "call": main.contact.bind(n)})
		x += 92.6


## Ein Kommandant mit seinem Verband: Zustand seines Flaggschiffs, was er tut und wie viele Schiffe er noch hat.
func _commander_card(r: Rect2, i: int) -> void:
	var b := main.battle
	var c := b.captains[i]
	var s := c.ship
	var y := r.position.y
	var active := s in main.selection if main.bird_view else b.comms.contact == i + 1
	panel(r, GOOD if active else Color(wing_color(i + 1), 0.4))
	var gone := s.state in [Ship.St.DEAD, Ship.St.GONE]
	if not gone:
		var speaks: bool = not last_speaker.is_empty() and last_speaker.face == c.face and last_speaker.talk > 0.0
		portrait(Rect2(28, y + 4, 84, 84), c.face, c.data.color, speaks)
	text(Vector2(122, y + 23), "%d  %s" % [i + 1, c.data.name], 18, DIM if gone else wing_color(i + 1), bold)
	text(Vector2(300, y + 22), "Stufe %d" % c.info.level, 13, DIM, font, HORIZONTAL_ALIGNMENT_RIGHT, 78)
	var all := b.members(i + 1)
	var active_n := all.filter(func(x: Ship) -> bool: return x.alive() or x.group != "").size()
	text(Vector2(122, y + 43), "%s, %d %s%s" % [s.ship_name, active_n, "Schiff" if active_n == 1 else "Schiffe", " (+%d)" % (all.size() - active_n) if all.size() > active_n else ""], 14, DIM)
	var st := ""
	match s.state:
		Ship.St.DEAD: st = "Gefallen"
		Ship.St.GONE: st = "Entkommen"
		Ship.St.RESERVE: st = "Wartet im Hyperraum" if s.group != "" else "Reserve"
		Ship.St.JUMP_IN: st = "Springt ein"
		Ship.St.JUMP_OUT: st = "Sprung in %d s" % maxi(0, int(ceilf(7.0 - s.state_time)))
		_: st = c.doing()
	text(Vector2(122, y + 64), st, 15, BAD if s.state == Ship.St.DEAD else TEXT)
	if gone:
		return
	if s.state == Ship.St.ACTIVE:
		text(Vector2(278, y + 64), "auf Befehl" if c.mandate != "" else "führt selbst", 13, WARN if c.mandate != "" else GOOD, font, HORIZONTAL_ALIGNMENT_RIGHT, 100)
	bar(Rect2(122, y + 74, 256, 4), s.shield_ratio(), SHIELD)
	bar(Rect2(122, y + 81, 256, 4), s.hull / s.max_hull, hull_color(s.hull / s.max_hull))
	buttons.append({"rect": r, "call": main.contact.bind(i + 1)})


## Schiffe unter direktem Kommando, jedes einzeln anklickbar. Gibt die Unterkante zurück.
func _own_wing_panel(y: float) -> float:
	var b := main.battle
	var list := b.own_wing()
	if list.is_empty():
		return y
	list.sort_custom(func(a: Ship, c: Ship) -> bool: return a.weight() > c.weight())
	var cols := 2 if list.size() <= 8 else 3
	var w := (364.0 - 12.0) / cols
	var rows := ceili(list.size() / float(cols))
	var r := Rect2(24, y, 364, 32 + rows * 34)
	var all := Rect2(24, y, 364, 27)
	panel(r, GOOD if (b.comms.contact == Comms.OWN and not main.bird_view) else Color(SHIELD, 0.35))
	text(Vector2(36, y + 20), "3  Dein Verband", 16, SHIELD, bold)
	text(Vector2(200, y + 20), "%d Schiffe" % list.size() if list.size() > 1 else "1 Schiff", 14, DIM, font, HORIZONTAL_ALIGNMENT_RIGHT, 178)
	buttons.append({"rect": all, "call": main.contact.bind(Comms.OWN)})
	for i in list.size():
		var s := list[i]
		var c := Rect2(30 + (i % cols) * w, y + 29 + (i / cols) * 34, w - 3, 31)
		var on := s in main.selection if main.bird_view else b.comms.one_ship == s
		var hover := c.has_point(get_local_mouse_position()) and main.mouse_free()
		draw_rect(c, Color(0.12, 0.3, 0.42, 0.9) if on or hover else Color(1, 1, 1, 0.05))
		if on:
			draw_rect(c, GOOD, false, 1.0)
		text(c.position + Vector2(6, 16), s.ship_name, 13, TEXT, bold, HORIZONTAL_ALIGNMENT_LEFT, w - 34)
		var dx := c.end.x - 6.0
		for k in range(s.abilities.size() - 1, -1, -1):        # Punkte: Fähigkeit bereit oder nicht
			draw_circle(Vector2(dx, c.position.y + 11), 3.0, WARN if s.abilities[k].cd <= 0.0 else Color(1, 1, 1, 0.15), true, -1.0, true)
			dx -= 9
		bar(Rect2(c.position + Vector2(6, 21), Vector2(w - 15, 3)), s.shield_ratio(), SHIELD)
		bar(Rect2(c.position + Vector2(6, 26), Vector2(w - 15, 3)), s.hull / s.max_hull, hull_color(s.hull / s.max_hull))
		buttons.append({"rect": c, "call": main.pick_own.bind(s)})
	return r.end.y + 6.0


func _target_panel() -> void:
	var f := main.battle.flagship
	var t := f.target
	var x := size.x - 364.0
	if t == null or not t.alive():
		panel(Rect2(x, 24, 340, 50))
		text(Vector2(x + 16, 56), "Kein Ziel erfasst", 18, DIM)
		return
	var c: Color = t.tint()
	panel(Rect2(x, 24, 340, 304), Color(c, 0.5))
	text(Vector2(x + 16, 52), t.ship_name, 23, c, bold)
	text(Vector2(x + 16, 74), "%s · %.1f km" % [t.spec.label, f.distance_to(t) / 100.0], 16, DIM)
	_shield_cross(Vector2(x + 284, 72), t, 30.0)
	bar(Rect2(x + 16, 112, 308, 6), t.shield_ratio(), SHIELD)
	bar(Rect2(x + 16, 123, 308, 6), t.hull / t.max_hull, hull_color(t.hull / t.max_hull))
	if t.hidden:
		text(Vector2(x + 16, 156), "Kontakt im Nebel verloren", 17, WARN, bold)
		return
	var y := 137.0
	for kind: String in ShipDB.PARTS:
		var st := part_state(t, [kind])
		if st[1] == 0:
			continue
		var on: bool = f.target_kind == kind or (f.target_sub != "" and t.parts[f.target_sub].kind == kind)
		var r := Rect2(x + 6, y, 328, 22)
		if on or (r.has_point(get_local_mouse_position()) and main.mouse_free()):
			draw_rect(r, Color(0.12, 0.28, 0.44, 0.8))
		var down: bool = st[0] == 0
		PartIcons.icon(self, Vector2(x + 20, y + 11), 9.0, kind, DIM if down else (WARN if on else TEXT))
		text(Vector2(x + 36, y + 16), ShipDB.PARTS[kind].many, 15, DIM if down else (WARN if on else TEXT), bold if on else font)
		if t.weak_known and t.parts[t.weak_sub].kind == kind and not down:
			text(Vector2(x + 172, y + 16), "SCHWACH", 12, BAD, bold)
		text(Vector2(x + 200, y + 16), "zerstört" if down else ("%d / %d" % [st[0], st[1]] if st[1] > 1 else ""), 14, BAD if down else DIM, font, HORIZONTAL_ALIGNMENT_RIGHT, 56)
		bar(Rect2(x + 264, y + 9, 60, 5), st[2], hull_color(st[2]))
		if not down:
			buttons.append({"rect": r, "call": main.aim_part.bind(kind)})
		y += 23


## Heile Teile, alle Teile und Zustand von 0 bis 1 für diese Arten.
func part_state(s: Ship, kinds: Array) -> Array:
	var n := 0
	var up := 0
	var hp := 0.0
	var full := 0.0
	for id: String in s.parts:
		var p: Dictionary = s.parts[id]
		if p.kind in kinds:
			n += 1
			up += int(p.hp > 0.0)
			hp += p.hp
			full += p.max
	return [up, n, hp / full if full > 0.0 else 1.0]


## Vier Schildseiten als Kreisbögen, Bug oben.
func _shield_cross(p: Vector2, s: Ship, r: float) -> void:
	for i in 4:
		var a := -PI * 0.5 + i * PI * 0.5
		var v: float = s.shields[i] / s.max_shield
		var c := Color(SHIELD, 0.25 + 0.75 * v) if not s.shield_down[i] else BAD
		draw_arc(p, r, a - 0.68, a + 0.68, 16, c, 3.0 + 4.0 * v, true)
	draw_colored_polygon([p + Vector2(0, -r * 0.55), p + Vector2(r * 0.26, r * 0.45), p + Vector2(-r * 0.26, r * 0.45)], hull_color(s.hull / s.max_hull))


func _own_panel() -> void:
	var f := main.battle.flagship
	var a := main.ability_ship()
	var n := a.abilities.size()
	var w := 560.0 + 136.0 * maxi(n, 1)
	var r := Rect2((size.x - w) * 0.5, size.y - 142, w, 122)
	panel(r)
	var x := r.position.x
	var y := r.position.y
	_shield_cross(Vector2(x + 66, y + 61), f, 43.0)
	text(Vector2(x + 132, y + 30), f.ship_name, 21, TEXT, bold)
	text(Vector2(x + 132, y + 52), HELM_LABEL.get(f.helm, ""), 16, SHIELD)
	text(Vector2(x + 132, y + 78), "Schilde", 14, DIM)
	bar(Rect2(x + 192, y + 69, 130, 8), f.shield_ratio(), SHIELD)
	text(Vector2(x + 132, y + 100), "Rumpf", 14, DIM)
	bar(Rect2(x + 192, y + 91, 130, 8), f.hull / f.max_hull, hull_color(f.hull / f.max_hull))
	var rows := [["Geschütze", ["kanone"]], ["Schilde", ["schild"]], ["Triebwerke", ["triebwerk"]], ["Brücke", ["bruecke"]]]
	for i in rows.size():
		var st := part_state(f, rows[i][1])
		text(Vector2(x + 346, y + 28 + i * 24), rows[i][0], 15, TEXT if st[1] == 0 or st[0] > 0 else BAD)
		if st[1] > 1:
			text(Vector2(x + 420, y + 28 + i * 24), "%d/%d" % [st[0], st[1]], 13, DIM, font, HORIZONTAL_ALIGNMENT_RIGHT, 46)
		bar(Rect2(x + 474, y + 20 + i * 24, 50, 6), st[2], hull_color(st[2]))
	var bx := x + 546
	if a != f:
		text(Vector2(bx, y - 8), "Fähigkeiten: %s" % a.ship_name, 15, WARN, bold)
	for i in n:
		_ability_box(Rect2(bx, y + 10, 128, 102), a, i)
		bx += 136


func _ability_box(r: Rect2, s: Ship, i: int) -> void:
	var a := s.abilities[i]
	var info: Dictionary = ShipDB.ABILITIES[a.id]
	var ready: bool = a.cd <= 0.0
	var active: bool = s.effects.has(a.id)
	var note := ""
	if s.hangar.has(a.id):
		var q := main.battle.squadron_of(s, a.id)
		var h: Dictionary = s.hangar[a.id]
		if q:
			note = "kehrt zurück" if q.returning else "zurückrufen (%d)" % q.crafts.size()
			active = not q.returning
		elif s.working("hangar") <= 0.0:
			note = "Hangar zerstört"
			ready = false
		elif h.t > 0.0:
			note = "Reparatur %d s" % int(ceilf(h.t))
			ready = false
		else:
			note = "%d bereit" % int(h.count)
	elif active:
		note = "aktiv, %d s" % int(ceilf(s.effects[a.id]))
	elif not ready:
		note = "%d s" % int(ceilf(a.cd))
	else:
		note = "bereit"
	draw_rect(r, Color(0.10, 0.22, 0.34, 0.9) if ready else Color(0.03, 0.05, 0.08, 0.9))
	if not ready:
		var k: float = clampf(a.cd / float(info.cd), 0.0, 1.0)
		draw_rect(Rect2(r.position.x, r.end.y - r.size.y * (1.0 - k), r.size.x, r.size.y * (1.0 - k)), Color(0.12, 0.24, 0.36, 0.55))
	draw_rect(r, GOOD if active else (WARN if ready else Color(LINE, 0.4)), false, 1.5)
	text(r.position + Vector2(10, 34), ["Q", "E", "R"][i], 28, WARN if ready else DIM, bold)
	text(r.position + Vector2(8, 64), info.label, 15, TEXT if ready or active else DIM, bold, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 16)
	text(r.position + Vector2(8, 88), note, 14, GOOD if active else DIM, font, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 16)
	buttons.append({"rect": r, "call": main.battle.use_ability.bind(s, i)})


func _radio() -> void:
	var y := size.y - 24.0
	var stop := fleet_end if fleet_end > 0.0 else 24.0
	for i in range(log_lines.size() - 1, -1, -1):
		var l := log_lines[i]
		var a := clampf((24.0 - float(l.t)) / 3.0, 0.0, 1.0) * clampf(float(l.t) * 5.0, 0.0, 1.0)
		var th := font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, 346, 16).y
		var h := maxf(72.0, th + 36.0)
		var top := y - h
		if top < stop:
			break
		draw_rect(Rect2(24, top, 440, h), Color(BG, 0.68 * a))
		portrait(Rect2(28, top + 4, 64, 64), l.face, l.color, l.t < l.talk, a)
		text(Vector2(104, top + 21), l.who, 14, Color(l.color, a), bold)
		draw_multiline_string(font, Vector2(104, top + 42), l.text, HORIZONTAL_ALIGNMENT_LEFT, 346, 16, -1, Color(TEXT, a))
		y = top - 6.0


func _request() -> void:
	var b := main.battle
	if b.requests.is_empty():
		return
	var r: Dictionary = b.requests[0]
	var w := 780.0
	var th := font.get_multiline_string_size(r.text, HORIZONTAL_ALIGNMENT_LEFT, w - 176, 20).y
	var h := maxf(148.0, 104.0 + th)
	var box := Rect2((size.x - w) * 0.5, size.y - 172 - h, w, h)
	panel(box, r.color)
	portrait(Rect2(box.position + Vector2(10, 12), Vector2(126, 126)), r.face, r.color, r.max - r.t < 3.5)
	var x := box.position.x + 152
	text(Vector2(x, box.position.y + 30), r.who + ("  ·  " + r.sub if r.sub != "" else ""), 17, r.color, bold)
	draw_multiline_string(font, Vector2(x, box.position.y + 58), r.text, HORIZONTAL_ALIGNMENT_LEFT, w - 176, 20, -1, TEXT)
	var by := box.end.y - 48
	button(Rect2(x, by, 306, 38), "J: " + str(r.yes_label), b.answer.bind(true), false, 16)
	button(Rect2(x + 314, by, 296, 38), "N: " + str(r.no_label), b.answer.bind(false), false, 16)
	draw_rect(Rect2(box.position, Vector2(w * float(r.t) / float(r.max), 3)), r.color)


## Gespräch auf der Brücke: Gegenüber links, Antworten mit Ziffern rechts.
func _dialog() -> void:
	var c := main.battle.comms
	var w := 860.0
	var th := font.get_multiline_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, w - 226, 20).y
	var h := maxf(196.0, 58.0 + th + c.options.size() * 34.0)
	var box := Rect2((size.x - w) * 0.5, size.y - 176 - h, w, h)
	panel(box, c.color)
	portrait(Rect2(box.position + Vector2(12, 12), Vector2(172, 172)), c.face, c.color, c.talk > 0.0)
	var x := box.position.x + 202
	text(Vector2(x, box.position.y + 28), c.who, 17, c.color, bold)
	text(Vector2(x, box.position.y + 28), "Esc: auflegen", 14, DIM, font, HORIZONTAL_ALIGNMENT_RIGHT, w - 218)
	draw_multiline_string(font, Vector2(x, box.position.y + 56), c.text, HORIZONTAL_ALIGNMENT_LEFT, w - 226, 20, -1, TEXT)
	var y := box.position.y + 44 + th
	for i in c.options.size():
		var r := Rect2(x - 6, y, w - 210, 31)
		if r.has_point(get_local_mouse_position()):
			draw_rect(r, Color(0.12, 0.28, 0.44, 0.9))
		text(Vector2(x + 2, y + 22), str(i + 1), 18, WARN, bold)
		text(Vector2(x + 28, y + 22), c.options[i].label, 18)
		buttons.append({"rect": r, "call": c.choose.bind(i), "silent": true})
		y += 34


func _group_panel() -> void:
	var b := main.battle
	var y := 340.0
	var x := size.x - 364.0
	for id: String in b.groups:
		var n := b.group_ships(id).size()
		if n == 0:
			continue
		var g: Dictionary = b.groups[id]
		var c := Color(0.78, 0.6, 1.0)
		var r := Rect2(x, y, 340, 48)
		panel(r, Color(c, 0.6 if g.state != "da" else 0.2))
		text(Vector2(x + 16, y + 31), "G  Eingriffsgruppe %s" % Battle.GROUP_LABEL[id], 17, c, bold)
		var st := "bereit" if g.state == "bereit" else ("eingetroffen" if g.state == "da" else "%d s" % int(ceilf(g.t)))
		text(Vector2(x + 200, y + 31), st, 16, TEXT, font, HORIZONTAL_ALIGNMENT_RIGHT, 124)
		if g.state == "bereit":
			buttons.append({"rect": r, "call": b.call_group.bind(id)})
		y += 55
	var list := b.own_squadrons()
	for i in mini(list.size(), 8):
		var q := list[i]
		var on: bool = q in main.wings if main.bird_view else b.comms.contact == 10 + i
		var r := Rect2(x, y, 340, 34)
		panel(r, GOOD if on else Color(q.color, 0.45))
		text(Vector2(x + 14, y + 23), "%s  %s" % ["0" if i == 0 else " ", q.call_sign], 15, q.color, bold)
		text(Vector2(x + 146, y + 23), "%d %s" % [q.crafts.size(), ShipDB.SQUADRON_LABEL[q.kind]], 14)
		text(Vector2(x + 204, y + 23), "Kehrt zurück" if q.returning else Squadron.MODE_LABEL[q.mode], 14, DIM, font, HORIZONTAL_ALIGNMENT_RIGHT, 122)
		buttons.append({"rect": r, "call": main.contact.bind(10 + i)})
		y += 39


func _top_line() -> void:
	var b := main.battle
	var own := b.mobile_of(0)
	var foe := b.mobile_of(1)
	var c := size.x * 0.5
	var more: Array[String] = []
	for k in 2:
		var forts := b.defenses_of(k).size()
		more.append((" (+%d)" % b.supply[k].size() if not b.supply[k].is_empty() else "") + (", %d Anlagen" % forts if forts > 0 else ""))
	draw_rect(Rect2(c - 260, 14, 520, 44), Color(BG, 0.6))
	text(Vector2(c - 330, 44), "%s  %d%s" % [ShipDB.FACTIONS[b.factions[0]].short, own, more[0]], 22, ShipDB.SIDES[0].ui, bold, HORIZONTAL_ALIGNMENT_RIGHT, 260)
	text(Vector2(c + 70, 44), "%d%s  %s" % [foe, more[1], ShipDB.FACTIONS[b.factions[1]].short], 22, ShipDB.SIDES[1].ui, bold)
	text(Vector2(c - 60, 42), "%d:%02d" % [int(b.time) / 60, int(b.time) % 60], 18, DIM, font, HORIZONTAL_ALIGNMENT_CENTER, 120)
	if main.paused and not main.menu_open:
		text(Vector2(0, 104), "PAUSE", 40, WARN, bold, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		text(Vector2(0, 130), "Befehle werden trotzdem angenommen. Leertaste setzt fort.", 17, DIM, font, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if main.menu_open:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0.01, 0.03, 0.6))
		var m := size * 0.5 - Vector2(210, 150)
		text(m + Vector2(0, -30), "Menü", 40, TEXT, bold, HORIZONTAL_ALIGNMENT_CENTER, 420)
		button(Rect2(m, Vector2(420, 56)), "Weiter", main.toggle_menu, false, 24)
		button(Rect2(m + Vector2(0, 70), Vector2(420, 50)), "Tempo: x%s" % str(main.speed), main.cycle_speed)
		button(Rect2(m + Vector2(0, 134), Vector2(420, 50)), "Optionen", main.open_options)
		button(Rect2(m + Vector2(0, 198), Vector2(420, 50)), "Tastenübersicht (H)", main.toggle_help)
		button(Rect2(m + Vector2(0, 262), Vector2(420, 50)), leave_label(),
			main.start_deploy if main.campaign.is_empty() else main.withdraw)
		if main.campaign.is_empty():
			button(Rect2(m + Vector2(0, 326), Vector2(420, 50)), "Hauptmenü", main.quit)
	elif not main.show_help and b.time < 30.0:
		_hints(start_hints())


## Texte, die die Kampagne anders braucht.
func start_hints() -> Array:
	if main.bird_view:
		return ["Linksklick: wählen oder Ziel erfassen", "Rechtsklick: bewegen oder angreifen", "Rechts ziehen: Blickrichtung vorgeben", "V: zurück auf die Brücke"]
	return ["1 bis 9: jemanden rufen", "Rechte Maustaste: umsehen, Mausrad: Zoom", "F: aufstehen und hinsetzen", "V: Vogelperspektive, H: Tasten"]


func crew_label(n: int) -> String:
	return "%d %s" % [n, "Alle" if n == 9 else CREW_SHORT[n]]


func leave_label() -> String:
	return "Schlacht neu beginnen" if main.campaign.is_empty() else "Rückzug der ganzen Flotte"


func _hints(lines: Array) -> void:
	var y := size.y - 24.0 * lines.size()
	if main.mode == Main.Mode.BATTLE:
		draw_rect(Rect2(size.x - 370, y - 24, 346, 24.0 * lines.size() + 14), Color(BG, 0.75))
	for l: String in lines:
		text(Vector2(size.x - 530 if main.mode == Main.Mode.BATTLE else 40.0, y), l, 16, DIM,
			font, HORIZONTAL_ALIGNMENT_RIGHT if main.mode == Main.Mode.BATTLE else HORIZONTAL_ALIGNMENT_LEFT, 490)
		y += 24.0


# --- Ergebnis und Hilfe ---------------------------------------------------------

func _end() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0.01, 0.03, 0.66))
	var b := main.battle
	text(Vector2(0, 150), "SIEG" if main.victory else "NIEDERLAGE", 76, GOOD if main.victory else BAD, bold, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	text(Vector2(0, 196), "%s  Dauer %d:%02d" % [main.end_reason, int(b.time) / 60, int(b.time) % 60], 22, DIM, font, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	var x := size.x * 0.5 - 560
	var y := 262.0
	var rows: Array = [null]
	rows.append_array(b.captains)
	rows.append_array(b.fallen)
	panel(Rect2(x, y - 34, 1120, 60 + 74 * rows.size()))
	for h: Array in [["Verband", 20], ["Flaggschiff", 330], ["Schiffe übrig", 590], ["Abschüsse", 740], ["Schaden", 860], ["Erfahrung", 980]]:
		text(Vector2(x + h[1], y), h[0], 16, DIM)
	y += 14
	for i in rows.size():
		var c: Captain = rows[i]
		var s := c.ship if c else b.flagship
		var col: Color = c.data.color if c else SHIELD
		var list: Array = []
		if i <= b.captains.size():
			list = b.ships.filter(func(o: Ship) -> bool: return o.side == 0 and o.wing == i)
		else:
			list = [s]
		if c:
			portrait(Rect2(x + 18, y + 2, 64, 64), c.face, col)
		text(Vector2(x + 96, y + 30), c.data.name if c else "Du", 21, col, bold)
		text(Vector2(x + 96, y + 53), "Stufe %d" % c.info.level if c else "Mutterschiff", 15, DIM)
		var st := "Rumpf %d %%" % int(100.0 * s.hull / s.max_hull)
		if s.state == Ship.St.DEAD: st = "Zerstört, gefallen" if c else "Zerstört"
		elif s.state == Ship.St.GONE: st = "Entkommen"
		elif s.state == Ship.St.RESERVE: st = "Nicht eingesetzt"
		text(Vector2(x + 330, y + 30), s.ship_name, 19, TEXT, bold)
		text(Vector2(x + 330, y + 53), st, 15, BAD if s.state == Ship.St.DEAD else DIM)
		var left := list.filter(func(o: Ship) -> bool: return o.state != Ship.St.DEAD).size()
		var kills := 0
		var dealt := 0.0
		for o: Ship in list:
			kills += o.kills
			dealt += o.damage_dealt
		text(Vector2(x + 590, y + 38), "%d von %d" % [left, list.size()], 20)
		text(Vector2(x + 740, y + 38), str(kills), 20)
		text(Vector2(x + 860, y + 38), str(int(dealt)), 20)
		text(Vector2(x + 980, y + 38), "" if c == null else ("+%d" % c.earned if s.state != Ship.St.DEAD else "gefallen"), 20, BAD if s.state == Ship.St.DEAD else GOOD)
		y += 74
	y -= 14
	if not main.campaign.is_empty():
		button(Rect2(size.x * 0.5 - 330, y + 70, 660, 60), "Zurück auf die Brücke (Eingabe)", main.quit, false, 24)
		return
	button(Rect2(size.x * 0.5 - 330, y + 70, 320, 60), "Neue Schlacht", main.start_deploy, false, 24)
	button(Rect2(size.x * 0.5 - 330, y + 146, 660, 48), "Gegner: %s" % ShipDB.DIFFICULTY[main.difficulty], main.cycle_difficulty)
	button(Rect2(size.x * 0.5 + 10, y + 70, 320, 60), "Hauptmenü", main.quit, false, 24)


func _help() -> void:
	var w := 1180.0
	var h := 640.0
	var o := (size - Vector2(w, h)) * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0.01, 0.03, 0.55))
	draw_rect(Rect2(o, Vector2(w, h)), Color(0.015, 0.035, 0.07, 0.97))
	draw_rect(Rect2(o, Vector2(w, h)), LINE, false, 1.0)
	text(o + Vector2(40, 56), "Tasten in der Schlacht", 30, TEXT, bold)
	text(o + Vector2(w - 340, 54), "H schließt die Übersicht", 18, DIM, font, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	var y := o.y + 104
	for cat: Array in Hotkeys.LIST:
		text(Vector2(o.x + 40, y), cat[0], 21, SHIELD, bold)
		y += 34
		for k: Array in cat[1]:
			if k[2] != "":
				text(Vector2(o.x + 40, y), k[2], 18, WARN, bold)
				text(Vector2(o.x + 160, y), k[3], 18, TEXT)
				y += 32
	var x := o.x + 580
	y = o.y + 104
	for part: Array in [["Auf der Brücke", [["1, 2, 3", "Kommandanten oder deinen Verband rufen"], ["6 bis 9", "Steuer, Waffen, Sensorik, alle Schiffe"], ["1 bis 9", "im Gespräch: Antwort wählen"], ["Rechts halten", "umsehen, mit dem Mausrad heranzoomen"], ["F, dann WASD", "aufstehen und herumgehen"]]],
			["In der Vogelperspektive", [["1, 2, 3", "Kommandanten oder deinen Verband wählen"], ["Linksklick", "wählen, ziehen für mehrere, Feind als Ziel"], ["Rechtsklick", "bewegen oder angreifen, ziehen gibt die Richtung vor"], ["Teil am Ziel", "anklicken: Geschütz, Generator, Triebwerk"], ["WASD, Mausrad", "verschieben und zoomen"]]]]:
		text(Vector2(x, y), part[0], 21, SHIELD, bold)
		y += 34
		for k: Array in part[1]:
			text(Vector2(x, y), k[0], 18, WARN, bold)
			text(Vector2(x + 150, y), k[1], 18, TEXT)
			y += 32
		y += 22
	text(o + Vector2(40, h - 36), "Blaster feuern von selbst. Kapitäne nutzen ihre Fähigkeiten auch allein, wenn du es ihnen nicht vorgibst.", 17, DIM)