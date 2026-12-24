class_name DefenseDB
## Verteidigungsanlagen: Was das Gebäude "festung" je Stufe auf das Schlachtfeld stellt. Zum Ausbalancieren nur hier drehen.
## Die Werte der Anlagen selbst stehen als Rolle "anlage" in ShipDB.CLASSES.

const ROLE := "anlage"
const MAX_LEVEL := 5
## Je Stufe der Verteidigung: Klassen und Anzahl. Die Konföderation baut mehr, dafür schwächere Anlagen.
## Kleinere Mächte bauen in der Form ihrer Schiffe (ShipDB.FACTIONS form).
const SETS := {
	"republik": [
		{"r_plattform": 2},
		{"r_plattform": 3, "r_torpedoplattform": 1},
		{"r_station": 1, "r_plattform": 2, "r_torpedoplattform": 1},
		{"r_station": 1, "r_plattform": 4, "r_torpedoplattform": 2},
		{"r_festung": 1, "r_plattform": 4, "r_torpedoplattform": 2},
	],
	"konfoederation": [
		{"k_plattform": 3},
		{"k_plattform": 4, "k_torpedoplattform": 2},
		{"k_station": 1, "k_plattform": 4, "k_torpedoplattform": 2},
		{"k_station": 1, "k_plattform": 6, "k_torpedoplattform": 3},
		{"k_festung": 1, "k_plattform": 6, "k_torpedoplattform": 4},
	],
}
## Freie Schlacht: [Name, [eigene Stufe, feindliche Stufe]]
const CHOICES := [["keine", [0, 0]], ["deine Raumstation", [3, 0]], ["feindliche Raumstation", [0, 3]], ["Festungen auf beiden Seiten", [5, 5]]]
const POWER := 0.9                    # Kampfwert gegenüber einem gleich starken Schiff, denn Anlagen können nicht folgen
const REPAIR := 0.2                   # Anteil des Rumpfs je Runde, zerstörte Anlagen werden so auch neu gebaut
const READY := 0.35                   # ab diesem Rumpf ist eine zerstörte Anlage wieder einsatzbereit


## Alle Anlagen einer Stufe: [{key, class, name}]. key bleibt gleich, solange es die Anlage gibt, und merkt sich ihre Schäden.
static func list(faction: String, level: int) -> Array:
	var out := []
	if level <= 0 or not ShipDB.FACTIONS.has(faction):
		return out
	var line: Dictionary = SETS[ShipDB.FACTIONS[faction].form][mini(level, MAX_LEVEL) - 1]
	var n := 0                          # Plattformen beider Arten zählen durch, ihre Art steht im Ziel darunter
	for cls: String in line:
		for i: int in line[cls]:
			n += int(not is_station(cls))
			var label: String = ShipDB.CLASSES[cls].label
			out.append({"key": "%s%d" % [cls, i + 1], "class": cls, "name": label if is_station(cls) else "Plattform %d" % n})
	return out


static func is_station(cls: String) -> bool:
	return cls.ends_with("_station") or cls.ends_with("_festung")


## Platz jeder Anlage im Feld: Stationen hinter der eigenen Linie, Plattformen in einem Bogen davor.
## side 0 steht bei +Z, side 1 bei -Z.
static func places(classes: Array, side: int) -> Array[Vector3]:
	var n := classes.filter(func(c: String) -> bool: return not is_station(c)).size()
	var out: Array[Vector3] = []
	var i := 0
	for cls: String in classes:
		var p := Vector3(0, -60, 3750)
		if not is_station(cls):
			# Von der Mitte abwechselnd nach außen, die äußeren stehen weiter zurück.
			var k := (float(i / 2) + (0.5 if n % 2 == 0 else float((i + 1) / 2 - i / 2))) * (1.0 if i % 2 == 0 else -1.0)
			p = Vector3(k * minf(1050.0, 4600.0 / maxf(1.0, n - 1.0)), -40.0 + 45.0 * (i % 3), 1450.0 + absf(k) * 190.0)
			i += 1
		out.append(p if side == 0 else Vector3(-p.x, p.y, -p.z))
	return out


## Kurzer Text für die Karte, etwa "Raumstation, 2 × Geschützplattform".
static func summary(faction: String, level: int) -> String:
	if level <= 0 or not ShipDB.FACTIONS.has(faction):
		return "keine"
	var parts: Array[String] = []
	var line: Dictionary = SETS[ShipDB.FACTIONS[faction].form][mini(level, MAX_LEVEL) - 1]
	for cls: String in line:
		var label: String = ShipDB.CLASSES[cls].label
		parts.append(label if line[cls] == 1 else "%d × %s" % [line[cls], label])
	return ", ".join(parts)
