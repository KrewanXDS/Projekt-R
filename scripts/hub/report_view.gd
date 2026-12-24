class_name ReportView
## Ergebnisfenster nach einer Schlacht auf der Galaxiekarte, für selbst geführte und automatische gleich.
## Aufbau des Berichts: siehe Galaxy._begin_report().

const WIDTH := 980.0
const SINGLE := 12          # bis zu so vielen Schiffen steht jedes einzeln in der Liste


static func build(g: Galaxy, r: Dictionary) -> Control:
	var how: String = "Automatisch ausgetragen" if r.auto else "Selbst geführt"
	if float(r.time) > 0.0:
		how += ", Dauer %d:%02d" % [int(r.time) / 60, int(r.time) % 60]
	var list: Array = [
		UiKit.label(("Sieg bei %s" if r.won else "Niederlage bei %s") % g.systems[r.sys].name, 34, UiKit.GOOD if r.won else UiKit.BAD, true),
		UiKit.label(verdict(r), 19),
		UiKit.label(how, 15, UiKit.DIM),
		UiKit.row([_side(r.sides[0], r.won), _side(r.sides[1], not r.won)], 14)]
	if not r.commanders.is_empty():
		list.append(UiKit.row(r.commanders.map(func(c: Dictionary) -> Control: return _commander(r, c)), 14))
	for n: String in r.get("notes", []):
		list.append(UiKit.label(n, 16))
	list.append(_ships(r))
	return UiKit.column(list, 10)


## Einordnung in einem Satz.
static func verdict(r: Dictionary) -> String:
	var own: float = float(r.sides[0].lost) / maxf(1.0, r.sides[0].ships.size())
	var foe: float = float(r.sides[1].lost) / maxf(1.0, r.sides[1].ships.size())
	if r.won:
		if own == 0.0:
			return "Makelloser Sieg, kein Schiff verloren."
		return "Teuer erkaufter Sieg." if own >= 0.5 else ("Klarer Sieg." if foe - own > 0.4 else "Knapper Sieg.")
	if own >= 1.0:
		return "Kein Schiff ist zurückgekehrt."
	return "Verloren, aber der Gegner hat hohe Verluste." if foe >= 0.5 else "Die Flotte musste das System aufgeben."


static func _hull(ships: Array, key: String) -> float:
	var h := 0.0
	for s: Dictionary in ships:
		h += float(s[key])
	return h / maxf(1.0, ships.size())


static func _side(side: Dictionary, won: bool) -> Control:
	var c := GalaxyDB.empire_color(side.owner)
	var width := (WIDTH - 14.0) * 0.5
	var before := _hull(side.ships, "before")
	var after := _hull(side.ships, "hull")
	var list: Array = [UiKit.row([UiKit.wide(UiKit.label(GalaxyDB.empire_name(side.owner), 21, c, true)), UiKit.label(side.fleet, 15, UiKit.DIM)]),
		UiKit.label("%d von %d Schiffen verloren" % [side.lost, side.ships.size()] if side.lost > 0 else "Alle %d Schiffe überstanden" % side.ships.size(), 17, UiKit.BAD if side.lost > 0 else UiKit.GOOD),
		UiKit.bar(after, c, width - 24.0, 10.0),
		UiKit.label("Zustand der Flotte %d %% → %d %%" % [roundi(before * 100.0), roundi(after * 100.0)], 15, UiKit.DIM)]
	if side.damage > 0.0:
		list.append(UiKit.label("Schaden angerichtet: %s" % _number(side.damage), 15, UiKit.DIM))
	for cls: String in ShipDB.CLASSES:
		var group: Array = side.ships.filter(func(s: Dictionary) -> bool: return s["class"] == cls)
		if group.is_empty():
			continue
		var dead := group.filter(func(s: Dictionary) -> bool: return s.lost).size()
		list.append(UiKit.row([UiKit.wide(UiKit.label("%d × %s" % [group.size(), ShipDB.CLASSES[cls].label], 15), 260),
			UiKit.label("%d verloren" % dead if dead > 0 else "vollzählig", 15, UiKit.BAD if dead > 0 else UiKit.DIM)]))
	for cls: String in ShipDB.CLASSES:
		var group: Array = side.get("defenses", []).filter(func(d: Dictionary) -> bool: return d["class"] == cls)
		if group.is_empty():
			continue
		var dead := group.filter(func(d: Dictionary) -> bool: return d.lost).size()
		var state := _hull(group, "hull")
		list.append(UiKit.row([UiKit.wide(UiKit.label("%d × %s" % [group.size(), ShipDB.CLASSES[cls].label], 15, UiKit.WARN), 260),
			UiKit.label("%d zerstört" % dead if dead > 0 else "steht, %d %%" % roundi(state * 100.0), 15, UiKit.BAD if dead > 0 else UiKit.DIM)]))
	var card := UiKit.card(UiKit.column(list, 5), Color(c, 0.8 if won else 0.3))
	card.custom_minimum_size.x = width
	return card


## Tausender mit Punkt.
static func _number(v: float) -> String:
	var n := roundi(v)
	return str(n) if n < 1000 else "%s.%03d" % [_number(floorf(n / 1000.0)), n % 1000]


static func _commander(r: Dictionary, c: Dictionary) -> Control:
	var led: Array = r.sides[0].ships.filter(func(s: Dictionary) -> bool: return s.wing == c.wing)
	var kills: int = led.reduce(func(n: int, s: Dictionary) -> int: return n + s.kills, 0)
	var gone := led.filter(func(s: Dictionary) -> bool: return s.lost).size()
	var text := "Mit der %s gefallen" % c.ship_name
	if not c.dead:
		text = "+%d Erfahrung" % c.xp + (", jetzt Stufe %d!" % c.level if c.level > c.level_before else ", Stufe %d" % c.level)
	return UiKit.card(UiKit.row([CommanderView.face(c, 64.0), UiKit.column([
		UiKit.label(c.name + (" (neu befördert)" if c.new else ""), 17, UiKit.TEXT, true),
		UiKit.label(text, 16, UiKit.BAD if c.dead else (UiKit.WARN if c.level > c.level_before else UiKit.GOOD)),
		UiKit.label("%d %s, %d von %d Schiffen verloren" % [kills, "Abschuss" if kills == 1 else "Abschüsse", gone, led.size()], 15, UiKit.DIM)], 2)], 10),
		Color(UiKit.BAD if c.dead else UiKit.BLUE, 0.45))


## Eigene Schiffe: kleine Flotten vollständig, bei großen nur, was auffällt.
static func _ships(r: Dictionary) -> Control:
	var all: Array = r.sides[0].ships
	var show: Array = all.duplicate()
	if show.size() > SINGLE:
		show = show.filter(func(s: Dictionary) -> bool: return s.lost or s.flag or s.hull < 0.4 or s.kills >= 2)
	show.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.flag != b.flag:
			return a.flag
		return a.kills > b.kills or a.kills == b.kills and a.damage > b.damage)
	var head: Array = []
	for h: Array in [["Schiff", 190], ["Klasse", 160], ["Verband", 170], ["Rumpf vorher, danach", 250], ["Abschüsse", 90], ["Schaden", 70]]:
		head.append(UiKit.wide(UiKit.label(h[0], 14, UiKit.DIM), h[1]))
	var list: Array = [HSeparator.new(), UiKit.row(head, 8)]
	for s: Dictionary in show:
		var lead := "Mutterschiff" if r.sides[0].ships.any(func(x: Dictionary) -> bool: return x.flag) else ""
		for c: Dictionary in r.commanders:
			if c.wing == s.wing:
				lead = c.name
		var state: Array = [UiKit.bar(s.before, UiKit.DIM, 65), UiKit.bar(s.hull, UiKit.level_color(s.hull), 65),
			UiKit.label("zerstört" if s.lost else "%d %%" % roundi(s.hull * 100.0), 15, UiKit.BAD if s.lost else UiKit.level_color(s.hull))]
		list.append(UiKit.row([UiKit.wide(UiKit.label(("★ " if s.flag else "") + s.name, 16, UiKit.BAD if s.lost else UiKit.TEXT), 190),
			UiKit.wide(UiKit.label(ShipDB.CLASSES[s["class"]].label, 15, UiKit.DIM), 160), UiKit.wide(UiKit.label(lead, 15, UiKit.DIM), 170),
			UiKit.wide(UiKit.row(state, 8), 250), UiKit.wide(UiKit.label(str(s.kills), 16), 90), UiKit.wide(UiKit.label(_number(s.damage) if r.sides[0].damage > 0.0 else "–", 16), 70)], 8))
	var rest := all.size() - show.size()
	if rest > 0:
		list.append(UiKit.label("Dazu %d weitere Schiffe ohne schwere Schäden." % rest, 15, UiKit.DIM))
	return UiKit.column(list, 5)
