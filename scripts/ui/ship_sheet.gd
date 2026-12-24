class_name ShipSheet
## Datenblatt eines Schiffs: Bild, Werte im Vergleich zu allen Klassen, Fähigkeiten, Ausrüstung und Zustand.

const W := 400.0
const STATS := [["Rumpf", "hull"], ["Tempo", "speed"], ["Schilde", "shield"], ["Reichweite", "range"], ["Feuerkraft", "fire"], ["Flugabwehr", "pd"]]

static var _best := {}                 # höchster Wert aller Schiffsklassen, dafür ist der Balken voll


## Schaden aller festen Waffen je Sekunde.
static func fire(spec: Dictionary, power: float) -> float:
	var sum := 0.0
	for k: String in ["laser", "kanone", "torpedo"]:
		var w: Dictionary = ShipDB.WEAPONS[k]
		sum += int(spec[k]) * float(w.dmg) / float(w.reload) * (OutfitDB.gun_factor(spec.fit) if k != "torpedo" else 1.0)
	return sum * power


## Werte einer Klasse. Mit Schiff zählen dessen Boni und Ausrüstung.
static func values(cls: String, s: Ship = null) -> Dictionary:
	var spec: Dictionary = s.spec if s else OutfitDB.spec(cls)
	return {
		"hull": s.max_hull if s else float(spec.hull),
		"shield": s.max_shield if s else float(spec.shield),
		"speed": float(spec.speed) * (s.speed_mod if s else 1.0),
		"range": float(spec.range),
		"pd": float(spec.pd),
		"fire": fire(spec, s.damage_mod if s else float(spec.power)),
	}


static func best(key: String) -> float:
	if _best.is_empty():
		for cls: String in ShipDB.CLASSES:
			if ShipDB.CLASSES[cls].role != DefenseDB.ROLE:
				var v := values(cls)
				for k: String in v:
					_best[k] = maxf(_best.get(k, 0.0), v[k])
	return _best[key]


static func height(cls: String, s: Ship = null) -> float:
	var spec: Dictionary = s.spec if s else OutfitDB.spec(cls)
	return 196.0 + (spec.abilities as Array).size() * 38.0 + (24.0 if s and _outfit(s) != "" else 0.0)


static func _outfit(s: Ship) -> String:
	var o := OutfitDB.clean(s.info.get("outfit", {}))
	return "" if o.is_empty() else OutfitDB.text(o)


## Zeichnet den Inhalt, der Rahmen kommt vom Aufrufer. sub: Zeile unter dem Namen in der Farbe c.
static func draw(hud: Hud, at: Vector2, cls: String, faction: String, title: String, sub: String, c: Color, s: Ship = null) -> void:
	var spec: Dictionary = s.spec if s else OutfitDB.spec(cls)
	var t := ShipIcons.of(cls, faction)
	hud.draw_rect(Rect2(at + Vector2(12, 12), Vector2(136, 78)), Color(c, 0.07))
	if t:
		hud.draw_texture_rect(t, Rect2(at + Vector2(12, 12), Vector2(136, 76.5)), false)
	hud.text_fit(at + Vector2(160, 33), title, 22, W - 172, Hud.TEXT, hud.bold)
	hud.text_fit(at + Vector2(160, 54), spec.label if title != spec.label else ShipDB.FACTIONS[faction].label, 15, W - 172, Hud.DIM)
	hud.text_fit(at + Vector2(160, 76), sub, 15, W - 172, c, hud.bold)
	hud.text_fit(at + Vector2(14, 109), spec.info, 14, W - 28, Hud.DIM)
	var v := values(cls, s)
	for i in STATS.size():
		var key: String = STATS[i][1]
		var p := at + Vector2(14 + (i % 2) * 190.0, 132 + (i / 2) * 22.0)
		hud.text(p, STATS[i][0], 13, Hud.DIM)
		hud.bar(Rect2(p + Vector2(74, -7), Vector2(58, 6)), v[key] / best(key), Hud.SHIELD)
		var n := "%d km" % roundi(v[key] / 100.0) if key == "range" else str(roundi(v[key]))
		hud.text(p + Vector2(134, 0), n, 13, Hud.TEXT, hud.bold, HORIZONTAL_ALIGNMENT_RIGHT, 46)
	var y := at.y + 188.0
	for a: String in spec.abilities:
		var info: Dictionary = ShipDB.ABILITIES[a]
		var p := Vector2(at.x + 20, y + 14)
		hud.draw_colored_polygon([p + Vector2(0, -6), p + Vector2(6, 0), p + Vector2(0, 6), p + Vector2(-6, 0)], Hud.WARN)
		hud.text(Vector2(at.x + 34, y + 13), info.label, 15, Hud.WARN, hud.bold)
		hud.text_fit(Vector2(at.x + 34, y + 30), info.info, 13, W - 48, Hud.DIM)
		y += 38.0
	if s and _outfit(s) != "":
		hud.text_fit(Vector2(at.x + 14, y + 16), "Ausrüstung: " + _outfit(s), 13, W - 28, Hud.GOOD)
