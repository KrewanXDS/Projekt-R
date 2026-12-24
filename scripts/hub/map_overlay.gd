class_name MapOverlay
extends Control
## Beschriftung der Galaxiekarte: Namen, Flottenstärken, Routen und Auswahlrahmen.

var hub: Hub
var font: Font = preload("res://fonts/Exo2.ttf")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _text(p: Vector2, s: String, size_px: int, c: Color, w := 200.0) -> void:
	var at := p - Vector2(w * 0.5, 0)
	draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_CENTER, w, size_px, 6, Color(0, 0.01, 0.03, 0.85 * c.a))
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_CENTER, w, size_px, c)


func _draw() -> void:
	if hub.galaxy == null or hub.bridge == null:
		return
	if hub.view == Hub.View.BRIDGE:
		if not hub.ui.wants_mouse():
			_crosshair()
		return
	if hub._blend < 0.9:
		return
	var g := hub.galaxy
	var cam := hub.bridge.cam
	var near := clampf(inverse_lerp(2.6, 1.0, hub._zoom), 0.0, 1.0)
	_empire_names(cam, near)
	_reach(cam)
	_routes(cam)
	for s: Dictionary in g.systems:
		var p := cam.unproject_position(hub.map.system_point(s.id))
		if not Rect2(Vector2.ZERO, size).grow(80).has_point(p):
			continue
		var c := GalaxyDB.empire_color(s.owner)
		var below := p + Vector2(0, 22.0 + 38.0 / hub._zoom)
		_text(below, ("★ " if s.capital else "") + s.name, 15 + int(near * 3.0) + (3 if s.hub else 0), c.lerp(Color.WHITE, 0.35))
		# Darunter, was den Ort ausmacht. Aus der Ferne nur das Wichtige.
		if s.special != "" or (s.hub and near > 0.2) or near > 0.55:
			below.y += 16
			var what: String = GalaxyDB.SPECIALS[s.special].label if s.special != "" else ("Knotenpunkt" if s.hub else GalaxyDB.PLANETS[s.planet].label)
			_text(below, what + (", Stufe %d" % int(s.level) if near > 0.55 else ""), 13, UiKit.WARN if s.special != "" else Color(0.72, 0.84, 0.95, 0.9))
		if near > 0.55 and s.owner == g.player:
			var parts: Array[String] = []
			if not s.build.is_empty():
				parts.append("%s, %s" % [GalaxyDB.BUILDINGS[s.build.what].label, GalaxyDB.turns_text(s.build.left)])
			if not s.yard.is_empty():
				parts.append("%s, %s" % [ShipDB.CLASSES[s.yard[0]["class"]].label, GalaxyDB.turns_text(g.yard_turns(s, 0))])
			for i in parts.size():
				_text(below + Vector2(0, 17 + i * 15), parts[i], 12, Color(0.7, 0.82, 0.95, 0.9))
	for id: int in hub.map.ships:
		_fleet(cam, g.fleet(id))
	if hub.box_from != Vector2.INF:
		var r := Rect2(hub.box_from, get_local_mouse_position() - hub.box_from).abs()
		if r.size.length() > 10.0:
			draw_rect(r, Color(0.4, 0.8, 1.0, 0.10))
			draw_rect(r, Color(0.4, 0.75, 1.0), false, 1.0)


## Große Namen über den Reichen, aus der Nähe blenden sie aus.
func _empire_names(cam: Camera3D, near: float) -> void:
	var fade := 1.0 - smoothstep(0.35, 0.65, near)
	if fade <= 0.0:
		return
	for id: String in hub.map.name_spots:
		var p := cam.unproject_position(hub.map.global_transform * (hub.map.name_spots[id] as Vector3))
		var title := " ".join(GalaxyDB.empire_name(id).to_upper().split(""))
		var c := GalaxyDB.empire_color(id).lerp(Color.WHITE, 0.25)
		draw_string(font, p + Vector2(-400, 10), title, HORIZONTAL_ALIGNMENT_CENTER, 800, 30, Color(c, 0.5 * fade))


func _fleet(cam: Camera3D, f: Dictionary) -> void:
	if f.is_empty():
		return
	var g := hub.galaxy
	var p := cam.unproject_position(hub.map.fleet_point(f.id))
	if not Rect2(Vector2.ZERO, size).grow(40).has_point(p):
		return
	var c := GalaxyDB.empire_color(f.owner)
	var on: bool = f.id in hub.selected
	# Fähnchen mit Schiffszahl und Zustand
	var o := p + Vector2(10, -26)
	var flag: bool = f.owner == g.player and f.ships.any(func(s: Dictionary) -> bool: return s.flag)
	var label := ("★ " if flag else "") + str(f.ships.size())
	var w := 16.0 + font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var r := Rect2(o, Vector2(w, 20))
	draw_line(p, o + Vector2(0, 20), Color(c, 0.7), 1.0)
	draw_rect(r, Color(0.01, 0.03, 0.06, 0.88))
	draw_rect(r, Color.WHITE if on else c, false, 2.0 if on else 1.0)
	draw_string(font, o + Vector2(8, 15), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, c.lerp(Color.WHITE, 0.4))
	draw_rect(Rect2(o + Vector2(0, 21), Vector2(w * g.fleet_hull(f), 2)), UiKit.level_color(g.fleet_hull(f)))
	if f.retreat:
		_text(o + Vector2(w * 0.5, -5), "Rückzug", 12, UiKit.WARN, 90)
	if on:
		draw_arc(p, 20.0, 0, TAU, 40, Color(0.75, 1.0, 0.85, 0.9), 1.5, true)


## Was die gewählte Flotte in dieser Runde noch erreicht.
func _reach(cam: Camera3D) -> void:
	for id: int in hub.reachable:
		var p := cam.unproject_position(hub.map.system_point(id))
		draw_circle(p, 21.0, Color(0.45, 1.0, 0.70, 0.10))
		draw_arc(p, 21.0, 0, TAU, 40, Color(0.45, 1.0, 0.70, 0.55), 1.5, true)


func _routes(cam: Camera3D) -> void:
	var g := hub.galaxy
	for id in hub.selected:
		var f := g.fleet(id)
		if f.is_empty() or f.owner != g.player:
			continue
		var stops: Array = f.path
		if stops.is_empty():
			continue
		var last := cam.unproject_position(hub.map.fleet_point(id))
		for n: int in stops:
			var q := cam.unproject_position(hub.map.system_point(n))
			draw_dashed_line(last, q, Color(0.55, 1.0, 0.75, 0.85), 2.0, 9.0)
			last = q
		draw_arc(last, 26.0, 0, TAU, 40, Color(0.55, 1.0, 0.75, 0.9), 2.0, true)
		_text(last + Vector2(0, -34), "in %s" % GalaxyDB.turns_text(g.eta(f)) if g.eta(f) > 0 else "diese Runde", 14, Color(0.7, 1.0, 0.82))


func _crosshair() -> void:
	var c := size * 0.5
	draw_arc(c, 9.0, 0, TAU, 32, Color(0.8, 0.95, 1.0, 0.6), 1.5, true)
	draw_circle(c, 1.6, Color(0.9, 1.0, 1.0, 0.9))
	if hub.station >= 0:
		var s: Array = Hub.STATIONS[hub.station]
		_text(c + Vector2(0, 72), "E oder Klick: %s" % s[1], 19, Color(0.85, 1.0, 0.92), 500)
