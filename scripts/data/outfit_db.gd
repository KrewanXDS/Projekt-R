class_name OutfitDB
## Ausrüstung und Farben der Schiffe im Galaxiemodus. Zum Ausbalancieren nur hier drehen.
## Eine Ausrüstung ist ein Dictionary Platz -> Bauteil. Fehlt ein Platz, gilt die Serie.
## Jedes Bauteil tauscht Stärken gegen Schwächen, damit keines immer das beste ist.

const SLOTS := {"waffen": "Waffen", "schilde": "Schilde und Rumpf", "antrieb": "Antrieb"}
const SERIES := "serie"

## mult: Faktoren auf Klassenwerte. add: Geschütze dazu oder weg. fit: Wirkung in der Schlacht und auf der Karte, siehe FIT.
## needs: [Forschungslinie, Stufe]. share: Preis als Anteil der Schiffskosten. only: Mindestwerte der Klasse, damit es passt.
const ITEMS := {
	"waffen": {
		"serie": {"label": "Serienbewaffnung", "text": "Ausgewogen auf jede Entfernung", "share": 0.0},
		"schnell": {"label": "Schnellfeuergeschütze", "text": "Feuern 25 % schneller, reichen aber 20 % weniger weit", "share": 0.10,
			"mult": {"range": 0.8}, "fit": {"reload": 0.8, "reach": 0.8}},
		"lang": {"label": "Langstreckengeschütze", "text": "30 % mehr Reichweite und genauer, feuern 8 % langsamer", "share": 0.10,
			"mult": {"range": 1.25}, "fit": {"reload": 1.08, "reach": 1.3, "acc": 0.08}},
		"flak": {"label": "Flugabwehr", "text": "Zweieinhalbfacher Schaden an Jägern, Bombern und Drohnen, Geschütze 10 % schwächer", "share": 0.08,
			"mult": {"pd": 2.5}, "fit": {"dmg": 0.9}},
		"ionen": {"label": "Ionengeschütze", "text": "60 % mehr Schaden an Schilden, 20 % weniger am Rumpf", "share": 0.12, "needs": ["waffen", 1],
			"fit": {"vs_shield": 1.6, "vs_hull": 0.8}},
		"panzer": {"label": "Panzerbrecher", "text": "30 % mehr Schaden an Rumpf und Teilen, 25 % weniger an Schilden", "share": 0.12, "needs": ["waffen", 1],
			"fit": {"vs_shield": 0.75, "vs_hull": 1.3}},
		"schwer": {"label": "Schwere Türme", "text": "Vier Blastertürme weichen vier großen Geschütztürmen, Wendigkeit sinkt um 15 %", "share": 0.16, "needs": ["waffen", 2],
			"only": {"laser": 6}, "add": {"laser": -4, "kanone": 4}, "mult": {"turn": 0.85, "pd": 0.7}},
		"rohre": {"label": "Zusätzliche Torpedorohre", "text": "Die Hälfte mehr Torpedos je Salve, Rumpf 8 % schwächer", "share": 0.16, "needs": ["waffen", 2],
			"only": {"torpedo": 4}, "mult": {"torpedo": 1.5, "hull": 0.92}},
	},
	"schilde": {
		"serie": {"label": "Serienschilde", "text": "Ausgewogener Schutz", "share": 0.0},
		"stark": {"label": "Verstärkte Schilde", "text": "35 % stärkere Schilde, 10 % langsamer", "share": 0.12,
			"mult": {"shield": 1.35, "speed": 0.9}},
		"platten": {"label": "Panzerplatten", "text": "20 % mehr Rumpf, 25 % schwächere Schilde", "share": 0.10,
			"mult": {"hull": 1.2, "shield": 0.75}},
		"lader": {"label": "Schnelllader", "text": "Schilde laden doppelt so schnell, halten aber 15 % weniger", "share": 0.10, "needs": ["schilde", 1],
			"mult": {"regen": 2.0, "shield": 0.85}},
		"haertung": {"label": "Gehärtete Schilde", "text": "Halten Torpedos, Bomben und Lanzen fast ganz auf, laden 30 % langsamer", "share": 0.12, "needs": ["schilde", 2],
			"mult": {"regen": 0.7}, "fit": {"hard": 0.95, "worth": 1.05}},
	},
	"antrieb": {
		"serie": {"label": "Serientriebwerke", "text": "Zuverlässig und sparsam", "share": 0.0},
		"sprint": {"label": "Hochleistungstriebwerke", "text": "25 % schneller in der Schlacht, Rumpf 6 % schwächer", "share": 0.10,
			"mult": {"speed": 1.25, "accel": 1.3, "hull": 0.94}},
		"duesen": {"label": "Manöverdüsen", "text": "Dreht 45 % schneller, Höchsttempo 5 % niedriger", "share": 0.08,
			"mult": {"turn": 1.45, "accel": 1.3, "speed": 0.95}},
		"sprung": {"label": "Weitsprungantrieb", "text": "30 % mehr Reichweite auf der Karte, in der Schlacht 8 % langsamer. Das langsamste Schiff bestimmt die Flotte.", "share": 0.12, "needs": ["antrieb", 1],
			"mult": {"speed": 0.92}, "fit": {"jump": 1.3}},
		"panzer": {"label": "Gepanzerte Triebwerke", "text": "Triebwerke halten dreimal so viel aus, 6 % langsamer", "share": 0.08, "needs": ["antrieb", 1],
			"mult": {"speed": 0.94}, "fit": {"engine": 3.0, "worth": 1.03}},
	},
}

## Wirkung ohne Ausrüstung. reach und reload gelten nur für Geschütze, hard ist der Anteil, den Schilde von Torpedos schlucken,
## engine die Haltbarkeit der Triebwerke, jump die Reichweite auf der Karte, worth ein Aufschlag auf den Kampfwert.
const FIT := {"dmg": 1.0, "reload": 1.0, "reach": 1.0, "acc": 0.0, "vs_shield": 1.0, "vs_hull": 1.0, "hard": 0.55, "engine": 1.0, "jump": 1.0, "worth": 1.0}

static var _cache := {}


static func item(slot: String, id: String) -> Dictionary:
	return ITEMS[slot].get(id, ITEMS[slot].serie)


## Nur eingebaute Teile, Serie und Unbekanntes fallen weg. So sind gleiche Ausrüstungen auch gleich.
static func clean(outfit: Dictionary) -> Dictionary:
	var out := {}
	for slot: String in SLOTS:
		var id: String = outfit.get(slot, SERIES)
		if id != SERIES and ITEMS[slot].has(id):
			out[slot] = id
	return out


static func fits(cls: String, slot: String, id: String) -> bool:
	var only: Dictionary = item(slot, id).get("only", {})
	return only.keys().all(func(k: String) -> bool: return int(ShipDB.CLASSES[cls][k]) >= int(only[k]))


## Der Teil der Ausrüstung, der auf die Klasse passt.
static func fitting(cls: String, outfit: Dictionary) -> Dictionary:
	var out := clean(outfit)
	for slot: String in out.keys():
		if not fits(cls, slot, out[slot]):
			out.erase(slot)
	return out


## Klassenwerte samt Ausrüstung, dazu "fit". Nicht verändern, die Werte werden geteilt.
static func spec(cls: String, outfit := {}) -> Dictionary:
	var key := cls
	for slot: String in SLOTS:
		key += "|" + str(outfit.get(slot, SERIES))
	if _cache.has(key):
		return _cache[key]
	var s: Dictionary = ShipDB.CLASSES[cls].duplicate()
	var fit: Dictionary = FIT.duplicate()
	for slot: String in SLOTS:
		var i := item(slot, outfit.get(slot, SERIES))
		for k: String in i.get("add", {}):
			s[k] = maxi(0, int(s[k]) + int(i.add[k]))
		for k: String in i.get("mult", {}):
			s[k] = int(s[k] * i.mult[k]) if s[k] is int else float(s[k]) * float(i.mult[k])
		for k: String in i.get("fit", {}):
			if k in ["acc", "hard"]:
				fit[k] = i.fit[k]
			else:
				fit[k] *= float(i.fit[k])
	s["fit"] = fit
	_cache[key] = s
	return s


## Schaden der Geschütze je Sekunde gegenüber der Serie, über Schilde und Rumpf gemittelt. Reichweite zählt zum Teil.
static func gun_factor(fit: Dictionary) -> float:
	return float(fit.dmg) / float(fit.reload) * (0.35 * float(fit.vs_shield) + 0.65 * float(fit.vs_hull)) * (1.0 + (float(fit.reach) - 1.0) * 0.5)


static func cost(cls: String, slot: String, id: String) -> Dictionary:
	var out := {}
	for r: String in GalaxyDB.SHIPS[cls].cost:
		out[r] = roundi(float(GalaxyDB.SHIPS[cls].cost[r]) * float(item(slot, id).share))
	return out


## Kosten aller Teile in to, die in from fehlen. Ausbauen auf Serie ist umsonst.
static func change_cost(cls: String, from: Dictionary, to: Dictionary) -> Dictionary:
	var out := {"credits": 0, "metall": 0}
	for slot: String in SLOTS:
		var id: String = to.get(slot, SERIES)
		if id != from.get(slot, SERIES):
			var c := cost(cls, slot, id)
			for r: String in c:
				out[r] += c[r]
	return out


static func text(outfit: Dictionary) -> String:
	var parts: Array[String] = []
	for slot: String in SLOTS:
		if outfit.get(slot, SERIES) != SERIES:
			parts.append(item(slot, outfit[slot]).label)
	return ", ".join(parts) if not parts.is_empty() else "Serienausrüstung"


# --- Farben des Mutterschiffs ---------------------------------------------------

## Reihenfolge wie "pattern" in shaders/hull.gdshader.
const PATTERNS: Array[String] = ["Bänder", "Rennstreifen", "Farbiger Bug", "Splittertarnung", "Zweifarbig", "Ohne Muster"]
const PAINT_PARTS := {"hull": "Rumpf", "stripe": "Muster", "engine": "Triebwerke"}
const PRESETS := [
	["Nachtwache", {"hull": Color(0.10, 0.11, 0.13), "stripe": Color(0.55, 0.40, 0.10), "engine": Color(1.0, 0.70, 0.25), "pattern": 1}],
	["Karmesin", {"hull": Color(0.62, 0.60, 0.57), "stripe": Color(0.42, 0.02, 0.03), "engine": Color(1.0, 0.32, 0.20), "pattern": 2}],
	["Smaragd", {"hull": Color(0.32, 0.36, 0.34), "stripe": Color(0.02, 0.28, 0.15), "engine": Color(0.30, 1.0, 0.60), "pattern": 4}],
	["Polarlicht", {"hull": Color(0.70, 0.73, 0.76), "stripe": Color(0.03, 0.30, 0.42), "engine": Color(0.30, 0.90, 1.0), "pattern": 3}],
	["Imperator", {"hull": Color(0.20, 0.17, 0.26), "stripe": Color(0.30, 0.06, 0.45), "engine": Color(0.72, 0.40, 1.0), "pattern": 0}],
]


static func default_paint(faction: String) -> Dictionary:
	var f: Dictionary = ShipDB.FACTIONS[faction]
	return {"hull": f.hull, "stripe": f.stripe, "engine": f.engine, "pattern": 0}


static func paint(faction: String, livery: Dictionary) -> Dictionary:
	return default_paint(faction).merged(livery, true)
