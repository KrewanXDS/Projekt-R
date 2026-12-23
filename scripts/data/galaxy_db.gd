class_name GalaxyDB
## Alle Werte der Galaxiekarte an einer Stelle. Zum Ausbalancieren nur hier drehen.

const PIRATES := "piraten"
const MAX_SHIPS := 6                 # je Flotte, so viele führt der Spieler auch in der Schlacht
const VICTORY_SHARE := 0.6
const START_YEAR := 2480
const RESOURCES: Array[String] = ["credits", "metall", "besatzung", "forschung"]
const RES_LABEL := {"credits": "Credits", "metall": "Metall", "besatzung": "Besatzung", "forschung": "Forschung"}
const RES_COLOR := {
	"credits": Color(1.0, 0.82, 0.4), "metall": Color(0.70, 0.80, 0.92),
	"besatzung": Color(0.55, 0.92, 0.65), "forschung": Color(0.55, 0.75, 1.0),
}

const MAP_SIZES := [["Klein", 20], ["Mittel", 32], ["Groß", 46]]
const DIFFICULTY_INCOME: Array[float] = [0.75, 1.0, 1.3]

## bonus wirkt überall, auch in der Schlacht. persona steuert die KI.
const EMPIRES := {
	"union": {
		"motto": "Demokratisch, wissenschaftlich, zäh.", "bonus_text": "+15 % Forschung",
		"bonus": {"forschung": 0.15}, "aggression": 0.35,
		"systems": "Sol", "names": ["Morgenstern", "Hammerfest", "Aurora", "Falke", "Irrlicht", "Komet", "Polaris", "Nordwind", "Seeadler",
			"Zenit", "Albatros", "Beowulf", "Kassiopeia", "Windsbraut", "Leuchtfeuer", "Orkan", "Prometheus", "Sturmvogel", "Vesta", "Trafalgar"],
	},
	"dominion": {
		"motto": "Stärke ist das einzige Gesetz.", "bonus_text": "+10 % Waffenschaden",
		"bonus": {"waffen": 0.10}, "aggression": 0.9,
		"systems": "Kharon", "names": ["Styx", "Acheron", "Lethe", "Phobos", "Deimos", "Eris", "Nyx", "Hydra", "Kokytos", "Tartaros",
			"Erebos", "Thanatos", "Moros", "Keres", "Nemesis", "Hekate", "Typhon", "Charybdis", "Skylla", "Orkus"],
	},
	"liga": {
		"motto": "Jeder Krieg hat seinen Preis.", "bonus_text": "+20 % Credits",
		"bonus": {"credits": 0.20}, "aggression": 0.25,
		"systems": "Meridian", "names": ["Goldader", "Fortuna", "Merkur", "Karavelle", "Zinsfuß", "Kontor", "Hansestern", "Wechselkurs", "Bernstein",
			"Seidenstraße", "Mäzen", "Dukaten", "Monsun", "Agio", "Levante", "Safran", "Kogge", "Prägstock", "Gewürzwind", "Tresor"],
	},
	"konklave": {
		"motto": "Der Äther lenkt, wir folgen.", "bonus_text": "+10 % Schilde",
		"bonus": {"schilde": 0.10}, "aggression": 0.55,
		"systems": "Aetheria", "names": ["Offenbarung", "Litanei", "Vesper", "Psalm", "Seraph", "Reliquie", "Kathedra", "Gelübde", "Monstranz",
			"Choral", "Hymnus", "Orakel", "Prophet", "Zeloth", "Ewiges Licht", "Requiem", "Pilger", "Vigil", "Askese", "Segen"],
	},
}
const PIRATE_NAMES: Array[String] = ["Schwarzer Peter", "Galgenvogel", "Rattenkönig", "Blutmond", "Freibeuter", "Knochenmühle",
	"Halsabschneider", "Witwenmacher", "Totengräber", "Rostlaube", "Langfinger", "Wolfsrudel"]

const SYSTEM_NAMES: Array[String] = ["Wega", "Altair", "Rigel", "Deneb", "Antares", "Spica", "Mira", "Atlas", "Castor", "Pollux", "Regulus",
	"Bellatrix", "Mizar", "Alkor", "Shaula", "Thuban", "Sirrah", "Markab", "Algol", "Hamal", "Capella", "Prokyon", "Arktur", "Fomalhaut",
	"Achernar", "Canopus", "Nashira", "Sadalsud", "Zosma", "Tarazed", "Alphard", "Menkar", "Kochab", "Electra", "Maia", "Merope",
	"Taygeta", "Izar", "Gienah", "Kraz", "Nusakan", "Unuk", "Sabik", "Yed", "Rasalas", "Porrima", "Vindemia", "Syrma"]

## out: Ertrag je Tag. colors gehen an shaders/planet.gdshader.
const PLANETS := {
	"terran": {"label": "Erdähnlich", "out": {"credits": 1.7, "metall": 0.7, "besatzung": 0.8, "forschung": 0.6}},
	"ozean": {"label": "Ozeanwelt", "out": {"credits": 1.4, "metall": 0.3, "besatzung": 0.6, "forschung": 1.0}},
	"wueste": {"label": "Wüstenwelt", "out": {"credits": 0.8, "metall": 1.4, "besatzung": 0.5, "forschung": 0.3}},
	"eis": {"label": "Eiswelt", "out": {"credits": 0.5, "metall": 0.8, "besatzung": 0.3, "forschung": 1.2}},
	"vulkan": {"label": "Vulkanwelt", "out": {"credits": 0.4, "metall": 2.0, "besatzung": 0.2, "forschung": 0.4}},
	"gas": {"label": "Gasriese", "out": {"credits": 1.9, "metall": 0.8, "besatzung": 0.1, "forschung": 0.5}},
}
const PLANET_ORDER: Array[String] = ["terran", "ozean", "wueste", "eis", "vulkan", "gas"]
const CAPITAL_OUT := {"credits": 6.0, "metall": 4.5, "besatzung": 2.5, "forschung": 4.0}

## Gebäude: je Stufe out dazu. Kosten gelten für Stufe 1 und steigen je Stufe.
const BUILDINGS := {
	"mine": {"label": "Bergwerk", "cost": {"credits": 110, "metall": 40}, "days": 40, "out": {"metall": 1.0}, "text": "+1 Metall je Tag und Stufe"},
	"handel": {"label": "Handelszentrum", "cost": {"credits": 100, "metall": 70}, "days": 40, "out": {"credits": 1.2}, "text": "+1,2 Credits je Tag und Stufe"},
	"labor": {"label": "Forschungslabor", "cost": {"credits": 150, "metall": 60}, "days": 50, "out": {"forschung": 1.0}, "text": "+1 Forschung je Tag und Stufe"},
	"akademie": {"label": "Flottenakademie", "cost": {"credits": 90, "metall": 50}, "days": 40, "out": {"besatzung": 0.8}, "text": "+0,8 Besatzung je Tag und Stufe"},
	"werft": {"label": "Werft", "cost": {"credits": 180, "metall": 160}, "days": 60, "out": {}, "text": "Baut und repariert Schiffe. Stufe 1: Fregatten, 2: Kreuzer, 3: Schlachtschiffe"},
	"festung": {"label": "Verteidigung", "cost": {"credits": 120, "metall": 140}, "days": 50, "out": {}, "text": "Beschießt Belagerer und verlängert die Eroberung"},
}
const BUILDING_ORDER: Array[String] = ["mine", "handel", "labor", "akademie", "werft", "festung"]
const MAX_LEVEL := 3

## speed: Karteneinheiten je Tag, yard: nötige Werftstufe.
## score: Kriegspunkte für den Gegner bei Verlust. support: Kampfwert der Fähigkeiten, der nicht in den Geschützen steckt.
const SHIPS := {
	"fregatte": {"cost": {"credits": 120, "metall": 100, "besatzung": 25}, "days": 30, "upkeep": 0.5, "speed": 15.0, "yard": 1, "score": 1.0, "support": 0.0},
	"torpedoschiff": {"cost": {"credits": 190, "metall": 170, "besatzung": 35}, "days": 45, "upkeep": 0.85, "speed": 13.0, "yard": 2, "score": 1.6, "support": 0.0},
	"reparaturschiff": {"cost": {"credits": 200, "metall": 160, "besatzung": 45}, "days": 45, "upkeep": 0.9, "speed": 13.0, "yard": 2, "score": 1.8, "support": 45.0},
	"kreuzer": {"cost": {"credits": 280, "metall": 260, "besatzung": 60}, "days": 60, "upkeep": 1.3, "speed": 12.0, "yard": 2, "score": 2.5, "support": 0.0},
	"traeger": {"cost": {"credits": 480, "metall": 430, "besatzung": 120}, "days": 90, "upkeep": 2.1, "speed": 10.0, "yard": 3, "tech": ["flottenbau", 1], "score": 4.5, "support": 110.0},
	"schlachtschiff": {"cost": {"credits": 750, "metall": 720, "besatzung": 160}, "days": 120, "upkeep": 3.2, "speed": 9.0, "yard": 3, "tech": ["flottenbau", 2], "score": 7.0, "support": 35.0},
}
const SHIP_ORDER: Array[String] = ["fregatte", "torpedoschiff", "reparaturschiff", "kreuzer", "traeger", "schlachtschiff"]

const TECH_COST: Array[float] = [800.0, 2200.0, 5000.0, 10000.0]
## Jede Linie hat vier Stufen, jede Stufe zählt step dazu.
const TECHS := {
	"waffen": {"label": "Waffen", "group": "Militär", "step": 0.08, "text": "+8 % Waffenschaden",
		"names": ["Fokussierte Laser", "Schwere Railguns", "Plasmaköpfe", "Partikellanzen"]},
	"panzerung": {"label": "Panzerung", "group": "Militär", "step": 0.08, "text": "+8 % Rumpf",
		"names": ["Verbundplatten", "Reaktivpanzer", "Nanokeramik", "Neutronenstahl"]},
	"schilde": {"label": "Schilde", "group": "Militär", "step": 0.08, "text": "+8 % Schilde",
		"names": ["Phasenschild", "Doppelgenerator", "Harmonischer Schild", "Raumfalte"]},
	"antrieb": {"label": "Antrieb", "group": "Militär", "step": 0.10, "text": "+10 % Tempo auf der Karte, +4 % in der Schlacht",
		"names": ["Fusionsantrieb", "Hyperspulen", "Sprungkompass", "Transitkerne"]},
	"flottenbau": {"label": "Flottenbau", "group": "Militär", "step": 0.08, "text": "8 % schnellerer Schiffbau",
		"names": ["Modulbauweise", "Großkampfschiffe", "Orbitaldocks", "Autowerften"], "special": {1: "Schaltet Hangarschiffe frei", 2: "Schaltet Schlachtschiffe frei"}},
	"bergbau": {"label": "Bergbau", "group": "Wirtschaft", "step": 0.12, "text": "+12 % Metall",
		"names": ["Tiefenbohrer", "Asteroidenfang", "Erzschmelzen", "Kernabbau"]},
	"handel": {"label": "Handel", "group": "Wirtschaft", "step": 0.12, "text": "+12 % Credits",
		"names": ["Freihandel", "Frachtlinien", "Sternenbörse", "Einheitswährung"]},
	"wissenschaft": {"label": "Wissenschaft", "group": "Wirtschaft", "step": 0.10, "text": "+10 % Forschung",
		"names": ["Datennetze", "Quantenrechner", "Denkfabriken", "Künstliche Köpfe"]},
	"bauwesen": {"label": "Bauwesen", "group": "Wirtschaft", "step": 0.10, "text": "10 % schnellerer Ausbau",
		"names": ["Fertigbau", "Baudrohnen", "Megastrukturen", "Selbstbau"], "special": {1: "Gebäude bis Stufe 2", 2: "Gebäude bis Stufe 3"}},
	"ausbildung": {"label": "Ausbildung", "group": "Wirtschaft", "step": 0.12, "text": "+12 % Besatzung",
		"names": ["Simulatoren", "Offiziersschule", "Veteranenkorps", "Kriegsakademie"]},
}

## Vorlagen für weitere Kapitäne: Persönlichkeit aus CaptainDB mit neuem Namen.
const CAPTAIN_FIRST: Array[String] = ["Aiko", "Bastian", "Celia", "Dmitri", "Edda", "Farid", "Hanna", "Ivo", "Jamila", "Kasimir", "Lena", "Mateo",
	"Nadia", "Oskar", "Priya", "Ruben", "Selma", "Tarek", "Ute", "Viktor", "Wanda", "Yusuf", "Zoe", "Anselm"]
const CAPTAIN_LAST: Array[String] = ["Adler", "Bianchi", "Castell", "Dahl", "Eriksen", "Falk", "Grigori", "Hadid", "Ito", "Jansen", "Kaya", "Lorenz",
	"Mbeki", "Novak", "Ortega", "Petrov", "Quist", "Rahimi", "Sorensen", "Tamm", "Ulrich", "Vance", "Winter", "Zielinski"]


static func tech_cost(level: int) -> float:
	return TECH_COST[clampi(level, 0, TECH_COST.size() - 1)]


## Kosten für den Ausbau auf diese Stufe.
static func building_cost(id: String, level: int) -> Dictionary:
	var out := {}
	for r: String in BUILDINGS[id].cost:
		out[r] = roundi(float(BUILDINGS[id].cost[r]) * (1.0 + 1.2 * (level - 1)))
	return out


static func cost_text(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for r: String in cost:
		parts.append("%d %s" % [int(cost[r]), RES_LABEL[r]])
	return ", ".join(parts)


## 1. Januar START_YEAR ist Tag 0. Jeder Monat hat 30 Tage.
static func date_text(day: float) -> String:
	var d := int(day)
	return "%d.%d.%d" % [d % 30 + 1, (d / 30) % 12 + 1, START_YEAR + d / 360]


static func empire_name(id: String) -> String:
	return ShipDB.FACTIONS[id].label


static func empire_color(id: String) -> Color:
	return ShipDB.FACTIONS[id].ui if id != "" else Color(0.55, 0.6, 0.68)
