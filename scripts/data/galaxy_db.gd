class_name GalaxyDB
## Alle Werte der Galaxiekarte an einer Stelle. Zum Ausbalancieren nur hier drehen.

const PIRATES := "piraten"
const MAX_SHIPS := 50                # je Flotte
const VICTORY_SHARE := 0.6
const START_YEAR := 2480
const RESOURCES: Array[String] = ["credits", "metall", "forschung"]
const RES_LABEL := {"credits": "Credits", "metall": "Metall", "forschung": "Forschung"}
const RES_COLOR := {
	"credits": Color(1.0, 0.82, 0.4), "metall": Color(0.70, 0.80, 0.92),
	"forschung": Color(0.55, 0.75, 1.0),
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

## Orte, um die ein System liegt. out: Ertrag je Tag auf Stufe 1, max: höchste Stufe, info: Besonderheit.
## Alles ab "asteroiden" ist kein Planet, siehe BODIES.
const PLANETS := {
	"terran": {"label": "Erdähnlich", "out": {"credits": 1.7, "metall": 0.7, "forschung": 0.6}, "max": 5, "info": ""},
	"ozean": {"label": "Ozeanwelt", "out": {"credits": 1.4, "metall": 0.3, "forschung": 1.0}, "max": 5, "info": ""},
	"wueste": {"label": "Wüstenwelt", "out": {"credits": 0.8, "metall": 1.4, "forschung": 0.3}, "max": 5, "info": ""},
	"eis": {"label": "Eiswelt", "out": {"credits": 0.5, "metall": 0.8, "forschung": 1.2}, "max": 5, "info": ""},
	"vulkan": {"label": "Vulkanwelt", "out": {"credits": 0.4, "metall": 2.0, "forschung": 0.4}, "max": 5, "info": ""},
	"gas": {"label": "Gasriese", "out": {"credits": 1.9, "metall": 0.8, "forschung": 0.5}, "max": 5, "info": ""},
	"asteroiden": {"label": "Asteroidenfeld", "out": {"credits": 0.6, "metall": 3.0, "forschung": 0.1}, "max": 3,
		"info": "Deckung: Wer hier verteidigt, hat 15 % mehr Rumpf."},
	"nebel": {"label": "Nebel", "out": {"credits": 0.3, "metall": 0.4, "forschung": 2.0}, "max": 3,
		"info": "Flotten im Nebel sieht nur, wer selbst hier ist. In der Schlacht sind alle Schilde 25 % schwächer."},
	"truemmer": {"label": "Trümmerfeld", "out": {"credits": 1.0, "metall": 1.6, "forschung": 0.8}, "max": 3,
		"info": "Wracks einer alten Schlacht. Wer es zuerst einnimmt, birgt 300 Metall und 200 Credits."},
	"schwarzesloch": {"label": "Schwarzes Loch", "out": {"credits": 0.0, "metall": 0.0, "forschung": 3.2}, "max": 3,
		"info": "Kein Ort zum Leben, aber der beste für Forschung."},
}
const PLANET_ORDER: Array[String] = ["terran", "ozean", "wueste", "eis", "vulkan", "gas"]
const BODIES: Array[String] = ["asteroiden", "asteroiden", "nebel", "truemmer", "schwarzesloch"]     # Asteroiden sind häufiger
const BODY_SHARE := 0.32
const SALVAGE := {"metall": 300.0, "credits": 200.0}
const CAPITAL_OUT := {"credits": 6.0, "metall": 4.5, "forschung": 4.0}
const HUB_OUT := {"credits": 3.0}

## Stufen eines Ortes. Er entwickelt sich von selbst, mit Gebäuden schneller. Seine Stufe begrenzt die Gebäude.
const LEVEL_COST: Array[float] = [260.0, 650.0, 1300.0, 2400.0]      # Entwicklungspunkte bis Stufe 2, 3, 4, 5
const LEVEL_OUT := 0.25                                               # Ertrag des Ortes je Stufe über 1
const DEV_BASE := 1.2
const DEV_PER_BUILDING := 0.3                                        # je Gebäudestufe
const START_LEVEL := {"capital": 3, "hub": 3, "special": 3}

const HUB_SPEED := 1.5               # Tempo auf Routen, die an einem Knotenpunkt beginnen oder enden

## Einzigartige Orte. Jeder kommt höchstens einmal vor. perks gelten für das ganze Reich des Besitzers,
## out nur hier. buildings steht dort schon.
const SPECIALS := {
	"titanwerft": {"label": "Titanwerften", "text": "Schiffe, die hier entstehen, kosten 30 % weniger und sind doppelt so schnell fertig.",
		"perks": {}, "yard_cost": 0.7, "yard_speed": 2.0, "buildings": {"werft": 3}},
	"archiv": {"label": "Archiv der Ersten", "text": "+15 % Forschung im ganzen Reich, dazu 3 Forschung je Tag.",
		"perks": {"forschung": 0.15}, "out": {"forschung": 3.0}, "buildings": {"labor": 1}},
	"boerse": {"label": "Sternenbörse", "text": "+15 % Credits im ganzen Reich, dazu 3 Credits je Tag.",
		"perks": {"credits": 0.15}, "out": {"credits": 3.0}, "buildings": {"handel": 1}},
	"urmine": {"label": "Urmine", "text": "+15 % Metall im ganzen Reich, dazu 4 Metall je Tag.",
		"perks": {"metall": 0.15}, "out": {"metall": 4.0}, "buildings": {"mine": 1}},
	"kristall": {"label": "Fokuskristalle", "text": "+10 % Waffenschaden für alle deine Schiffe.", "perks": {"waffen": 0.10}, "buildings": {}},
	"schildwelt": {"label": "Schildwelt", "text": "+12 % Schilde für alle deine Schiffe. Eine Eroberung dauert doppelt so lang.",
		"perks": {"schilde": 0.12}, "siege": 2.0, "buildings": {"festung": 2}},
	"lazarus": {"label": "Lazarus-Docks", "text": "Deine Flotten reparieren im eigenen Gebiet dreimal so schnell.", "perks": {"reparatur": 2.0}, "buildings": {"werft": 1}},
	"auge": {"label": "Auge der Leere", "text": "Du siehst alle Flotten der Galaxie, auch im Nebel.", "perks": {"sicht": 1.0}, "buildings": {}},
	"sprungtor": {"label": "Altes Sprungtor", "text": "Alle deine Flotten reisen 20 % schneller.", "perks": {"tempo": 0.20}, "buildings": {}},
	"freihafen": {"label": "Freihafen", "text": "Alle 90 Tage schließt sich dir hier kostenlos ein Söldnerschiff an.", "perks": {}, "recruit": 90, "buildings": {"werft": 1}},
}
const SPECIAL_COUNT: Array[int] = [5, 8, 10]                          # je Kartengröße, die Titanwerften sind immer dabei

## Gebäude: je Stufe out dazu. Kosten gelten für Stufe 1 und steigen je Stufe.
const BUILDINGS := {
	"mine": {"label": "Bergwerk", "cost": {"credits": 110, "metall": 40}, "days": 40, "out": {"metall": 1.0}, "text": "+1 Metall je Tag und Stufe"},
	"handel": {"label": "Handelszentrum", "cost": {"credits": 100, "metall": 70}, "days": 40, "out": {"credits": 1.2}, "text": "+1,2 Credits je Tag und Stufe"},
	"labor": {"label": "Forschungslabor", "cost": {"credits": 150, "metall": 60}, "days": 50, "out": {"forschung": 1.0}, "text": "+1 Forschung je Tag und Stufe"},
	"siedlung": {"label": "Siedlungen", "cost": {"credits": 90, "metall": 60}, "days": 40, "out": {"credits": 0.3}, "text": "Der Ort entwickelt sich schneller: +0,8 Entwicklung und +0,3 Credits je Tag und Stufe"},
	"werft": {"label": "Werft", "cost": {"credits": 180, "metall": 160}, "days": 60, "out": {}, "text": "Baut und repariert Schiffe. Höhere Stufen bauen größere Schiffe und arbeiten schneller"},
	"festung": {"label": "Verteidigung", "cost": {"credits": 120, "metall": 140}, "days": 50, "out": {}, "text": "Beschießt Belagerer und verlängert die Eroberung"},
}
const BUILDING_ORDER: Array[String] = ["siedlung", "mine", "handel", "labor", "werft", "festung"]
const MAX_LEVEL := 5
const DEV_PER_SETTLEMENT := 0.8

## speed: Karteneinheiten je Tag, yard: nötige Werftstufe.
## score: Kriegspunkte für den Gegner bei Verlust. support: Kampfwert der Fähigkeiten, der nicht in den Geschützen steckt.
const SHIPS := {
	"fregatte": {"cost": {"credits": 95, "metall": 80}, "days": 20, "upkeep": 0.35, "speed": 15.0, "yard": 1, "score": 0.6, "support": 0.0},
	"torpedoschiff": {"cost": {"credits": 150, "metall": 140}, "days": 30, "upkeep": 0.6, "speed": 13.0, "yard": 1, "score": 1.0, "support": 0.0},
	"reparaturschiff": {"cost": {"credits": 160, "metall": 130}, "days": 30, "upkeep": 0.65, "speed": 13.0, "yard": 2, "score": 1.1, "support": 45.0},
	"kreuzer": {"cost": {"credits": 225, "metall": 210}, "days": 40, "upkeep": 0.9, "speed": 12.0, "yard": 2, "score": 1.5, "support": 0.0},
	"traeger": {"cost": {"credits": 390, "metall": 350}, "days": 60, "upkeep": 1.5, "speed": 10.0, "yard": 3, "score": 2.7, "support": 110.0},
	"schlachtschiff": {"cost": {"credits": 620, "metall": 590}, "days": 85, "upkeep": 2.3, "speed": 9.0, "yard": 3, "score": 4.2, "support": 35.0},
}
const SHIP_ORDER: Array[String] = ["fregatte", "torpedoschiff", "reparaturschiff", "kreuzer", "traeger", "schlachtschiff"]

const TECH_COST: Array[float] = [800.0, 2200.0, 5000.0, 10000.0]
const SHIP_TECH_COST: Array[float] = [1.0, 1.4, 2.6, 5.0]             # mal unlock der Linie
## Jede Linie hat vier Stufen, jede Stufe zählt step dazu. Bei Schiffen (ship) schaltet Stufe 1 die Klasse frei,
## danach zählt jede Stufe step auf Rumpf, Schilde und Waffen dieser Klasse. needs: diese Klasse muss frei sein.
const TECHS := {
	"s_fregatte": {"label": "Fregatte", "group": "Schiffe", "ship": "fregatte", "unlock": 500.0, "step": 0.10, "text": "Fregatten: +10 % Rumpf, Schilde und Waffen",
		"names": ["Fregatte", "Fregatte Mk II", "Fregatte Mk III", "Fregatte Mk IV"]},
	"s_torpedoschiff": {"label": "Torpedoschiff", "group": "Schiffe", "ship": "torpedoschiff", "unlock": 500.0, "step": 0.10, "text": "Torpedoschiffe: +10 % Rumpf, Schilde und Waffen",
		"names": ["Torpedoschiff", "Torpedoschiff Mk II", "Torpedoschiff Mk III", "Torpedoschiff Mk IV"]},
	"s_reparaturschiff": {"label": "Reparaturschiff", "group": "Schiffe", "ship": "reparaturschiff", "unlock": 600.0, "step": 0.10, "text": "Reparaturschiffe: +10 % Rumpf, Schilde und Waffen",
		"names": ["Reparaturschiff", "Reparaturschiff Mk II", "Reparaturschiff Mk III", "Reparaturschiff Mk IV"]},
	"s_kreuzer": {"label": "Kreuzer", "group": "Schiffe", "ship": "kreuzer", "unlock": 800.0, "step": 0.10, "text": "Kreuzer: +10 % Rumpf, Schilde und Waffen",
		"names": ["Kreuzer", "Kreuzer Mk II", "Kreuzer Mk III", "Kreuzer Mk IV"]},
	"s_traeger": {"label": "Hangarschiff", "group": "Schiffe", "ship": "traeger", "needs": "kreuzer", "unlock": 1700.0, "step": 0.10, "text": "Hangarschiffe: +10 % Rumpf, Schilde und Waffen",
		"names": ["Hangarschiff", "Hangarschiff Mk II", "Hangarschiff Mk III", "Hangarschiff Mk IV"]},
	"s_schlachtschiff": {"label": "Schlachtschiff", "group": "Schiffe", "ship": "schlachtschiff", "needs": "kreuzer", "unlock": 2600.0, "step": 0.10, "text": "Schlachtschiffe: +10 % Rumpf, Schilde und Waffen",
		"names": ["Schlachtschiff", "Schlachtschiff Mk II", "Schlachtschiff Mk III", "Schlachtschiff Mk IV"]},
	"waffen": {"label": "Waffen", "group": "Militär", "step": 0.08, "text": "+8 % Waffenschaden",
		"names": ["Fokussierte Laser", "Schwere Railguns", "Plasmaköpfe", "Partikellanzen"]},
	"panzerung": {"label": "Panzerung", "group": "Militär", "step": 0.08, "text": "+8 % Rumpf",
		"names": ["Verbundplatten", "Reaktivpanzer", "Nanokeramik", "Neutronenstahl"]},
	"schilde": {"label": "Schilde", "group": "Militär", "step": 0.08, "text": "+8 % Schilde",
		"names": ["Phasenschild", "Doppelgenerator", "Harmonischer Schild", "Raumfalte"]},
	"antrieb": {"label": "Antrieb", "group": "Militär", "step": 0.10, "text": "+10 % Tempo auf der Karte, +4 % in der Schlacht",
		"names": ["Fusionsantrieb", "Hyperspulen", "Sprungkompass", "Transitkerne"]},
	"flottenbau": {"label": "Flottenbau", "group": "Militär", "step": 0.08, "text": "8 % schnellerer Schiffbau",
		"names": ["Modulbauweise", "Vorfertigung", "Orbitaldocks", "Autowerften"]},
	"bergbau": {"label": "Bergbau", "group": "Wirtschaft", "step": 0.12, "text": "+12 % Metall",
		"names": ["Tiefenbohrer", "Asteroidenfang", "Erzschmelzen", "Kernabbau"]},
	"handel": {"label": "Handel", "group": "Wirtschaft", "step": 0.12, "text": "+12 % Credits",
		"names": ["Freihandel", "Frachtlinien", "Sternenbörse", "Einheitswährung"]},
	"wissenschaft": {"label": "Wissenschaft", "group": "Wirtschaft", "step": 0.10, "text": "+10 % Forschung",
		"names": ["Datennetze", "Quantenrechner", "Denkfabriken", "Künstliche Köpfe"]},
}

## Vorlagen für weitere Kapitäne: Persönlichkeit aus CaptainDB mit neuem Namen.
const CAPTAIN_FIRST: Array[String] = ["Aiko", "Bastian", "Celia", "Dmitri", "Edda", "Farid", "Hanna", "Ivo", "Jamila", "Kasimir", "Lena", "Mateo",
	"Nadia", "Oskar", "Priya", "Ruben", "Selma", "Tarek", "Ute", "Viktor", "Wanda", "Yusuf", "Zoe", "Anselm"]
const CAPTAIN_LAST: Array[String] = ["Adler", "Bianchi", "Castell", "Dahl", "Eriksen", "Falk", "Grigori", "Hadid", "Ito", "Jansen", "Kaya", "Lorenz",
	"Mbeki", "Novak", "Ortega", "Petrov", "Quist", "Rahimi", "Sorensen", "Tamm", "Ulrich", "Vance", "Winter", "Zielinski"]


static func tech_cost(line: String, level: int) -> float:
	var i := clampi(level, 0, TECH_COST.size() - 1)
	return float(TECHS[line].unlock) * SHIP_TECH_COST[i] if TECHS[line].has("ship") else TECH_COST[i]


static func is_planet(kind: String) -> bool:
	return kind in PLANET_ORDER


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
