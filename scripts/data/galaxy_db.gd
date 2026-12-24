class_name GalaxyDB
## Alle Werte der Galaxiekarte an einer Stelle. Zum Ausbalancieren nur hier drehen.
## Eine Runde ist ein Monat, Erträge und Unterhalt gelten je Runde.

const PIRATES := "piraten"
const VICTORY_SHARE := 0.75
const START_YEAR := 2480
const MONTHS: Array[String] = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]
const RESOURCES: Array[String] = ["credits", "metall", "forschung"]
const RES_LABEL := {"credits": "Credits", "metall": "Metall", "forschung": "Forschung"}
const RES_COLOR := {
	"credits": Color(1.0, 0.82, 0.4), "metall": Color(0.70, 0.80, 0.92),
	"forschung": Color(0.55, 0.75, 1.0),
}

const MAP_SIZES := [["Klein", 20], ["Mittel", 32], ["Groß", 46]]
const DIFFICULTY_INCOME: Array[float] = [0.75, 1.0, 1.3]

## ruler ist das Oberhaupt in Fraktionswahl und Diplomatie, lines sind seine Worte je Verhältnis und Vorschlag (angebot_*).
## bonus wirkt überall, auch in der Schlacht. persona steuert die KI, start sind die Rollen der Startflotte.
const EMPIRES := {
	"republik": {
		"motto": "Menschen und Aliens, vereint unter einem Banner.",
		"ruler": {"name": "Kanzlerin Ilvane", "title": "Selkanerin, vom Senat gewählt", "lines": {
			"krieg": "Ihr habt Maschinen gebaut, die nie gelernt haben aufzuhören. Also halten wir sie auf.",
			"frieden": "Der Senat beobachtet eure Werften genau.",
			"pakt": "Ein Vertrag ist ein Anfang. Haltet ihn.",
			"buendnis": "Wir stehen an eurer Seite, solange ihr an unserer steht.",
			"waffenruhe": "Die Waffen schweigen. Nutzt die Zeit, um nachzudenken.",
			"angebot_waffenruhe": "Beide Seiten müssen ihre Toten bergen. Der Senat schlägt einen Waffenstillstand vor.",
			"angebot_handel": "Handel hat schon ältere Feindschaften beendet. Der Senat würde die Routen öffnen.",
			"angebot_frieden": "Der Senat hat genug Namen auf Gedenktafeln gelesen. Beenden wir diesen Krieg. Jeder behält, was er hält.",
			"angebot_pakt": "Unsere Grenzen sind lang. Ein Nichtangriffspakt würde beiden Seiten Ruhe geben.",
			"angebot_buendnis": "Gemeinsam sind wir stärker. Der Senat bietet euch ein Bündnis an."}},
		"style": "Große, robuste Schiffe in kleinen Flotten. Jedes einzelne zählt.", "bonus_text": "+10 % Forschung",
		"bonus": {"forschung": 0.10}, "aggression": 0.5, "systems": "Sol",
		"start": ["schlachtschiff", "kreuzer", "torpedo", "fregatte", "hilfe", "fregatte"],
		"names": ["Morgenstern", "Hammerfest", "Aurora", "Falke", "Irrlicht", "Komet", "Polaris", "Nordwind", "Seeadler", "Zenit", "Albatros",
			"Beowulf", "Kassiopeia", "Leuchtfeuer", "Prometheus", "Sturmvogel", "Vesta", "Trafalgar", "Xal'Tor", "Ishtari", "Oru-Vael", "Senat",
			"Eintracht", "Freiheit", "Th'Kesh", "Verfassung", "Gerechtigkeit", "Sieben Welten"],
	},
	"konfoederation": {
		"motto": "Wir haben sie gebaut. Sie werden für uns siegen.",
		"ruler": {"name": "Gründer Magnus Kharon", "title": "Mensch, Sprecher der Erbauer", "lines": {
			"krieg": "Für jede Maschine, die ihr zerstört, laufen zwei neue vom Band. Wie viele Söhne und Töchter habt ihr?",
			"frieden": "Unsere Werke stehen still. Vorerst.",
			"pakt": "Meine Maschinen halten sich an jeden Befehl. Auch an diesen Vertrag.",
			"buendnis": "Unsere Schwärme fliegen jetzt auch für euch.",
			"waffenruhe": "Meine Maschinen warten. Sie warten sehr geduldig.",
			"angebot_waffenruhe": "Meine Werke brauchen Wartung und eure Werften auch. Sechs Monate Ruhe, dann sehen wir weiter.",
			"angebot_handel": "Ihr habt Rohstoffe, ich habe Fabriken. Rechnet selbst nach.",
			"angebot_frieden": "Maschinen kann ich ersetzen, Metall nicht. Beenden wir diesen Krieg. Jeder behält, was er hält.",
			"angebot_pakt": "Ich habe den Angriff auf eure Grenze durchrechnen lassen. Er lohnt sich nicht. Schließen wir einen Pakt.",
			"angebot_buendnis": "Eure Köpfe, unsere Maschinen. Die Erbauer bieten euch ein Bündnis an."}},
		"style": "Roboter bemannen die Schiffe, geführt von den Menschen, die sie gebaut haben. Schwärme mit viel Feuerkraft und wenig Schutz.", "bonus_text": "15 % schnellerer Schiffbau",
		"bonus": {"werft": 0.15}, "aggression": 0.8, "systems": "Kharon",
		"start": ["schlachtschiff", "kreuzer", "kreuzer", "torpedo", "torpedo", "hilfe", "traeger", "fregatte", "fregatte", "fregatte", "fregatte", "fregatte"],
		"names": ["Styx", "Acheron", "Lethe", "Phobos", "Deimos", "Eris", "Nyx", "Hydra", "Kokytos", "Tartaros", "Erebos", "Thanatos", "Moros",
			"Keres", "Nemesis", "Hekate", "Typhon", "Charybdis", "Skylla", "Orkus", "Hornisse", "Stachel", "Skorpion", "Viper", "Klinge", "Dorn",
			"Splitter", "Natter", "Sichel", "Reißzahn", "Funke", "Hagel", "Egel", "Wespe", "Schrapnell", "Dolch", "Harpune", "Kralle", "Zorn", "Glut"],
	},
}
## Verhältnis der Reiche zu Beginn: krieg oder frieden.
const START_STATUS := "krieg"
const PIRATE_NAMES: Array[String] = ["Schwarzer Peter", "Galgenvogel", "Rattenkönig", "Blutmond", "Freibeuter", "Knochenmühle",
	"Halsabschneider", "Witwenmacher", "Totengräber", "Rostlaube", "Langfinger", "Wolfsrudel"]

const SYSTEM_NAMES: Array[String] = ["Wega", "Altair", "Rigel", "Deneb", "Antares", "Spica", "Mira", "Atlas", "Castor", "Pollux", "Regulus",
	"Bellatrix", "Mizar", "Alkor", "Shaula", "Thuban", "Sirrah", "Markab", "Algol", "Hamal", "Capella", "Prokyon", "Arktur", "Fomalhaut",
	"Achernar", "Canopus", "Nashira", "Sadalsud", "Zosma", "Tarazed", "Alphard", "Menkar", "Kochab", "Electra", "Maia", "Merope",
	"Taygeta", "Izar", "Gienah", "Kraz", "Nusakan", "Unuk", "Sabik", "Yed", "Rasalas", "Porrima", "Vindemia", "Syrma"]

## Orte, um die ein System liegt. out: Ertrag je Runde auf Stufe 1, max: höchste Stufe, info: Besonderheit.
## Alles ab "asteroiden" ist kein Planet, siehe BODIES.
const PLANETS := {
	"terran": {"label": "Erdähnlich", "out": {"credits": 51.0, "metall": 21.0, "forschung": 18.0}, "max": 5, "info": ""},
	"ozean": {"label": "Ozeanwelt", "out": {"credits": 42.0, "metall": 9.0, "forschung": 30.0}, "max": 5, "info": ""},
	"wueste": {"label": "Wüstenwelt", "out": {"credits": 24.0, "metall": 42.0, "forschung": 9.0}, "max": 5, "info": ""},
	"eis": {"label": "Eiswelt", "out": {"credits": 15.0, "metall": 24.0, "forschung": 36.0}, "max": 5, "info": ""},
	"vulkan": {"label": "Vulkanwelt", "out": {"credits": 12.0, "metall": 60.0, "forschung": 12.0}, "max": 5, "info": ""},
	"gas": {"label": "Gasriese", "out": {"credits": 57.0, "metall": 24.0, "forschung": 15.0}, "max": 5, "info": ""},
	"asteroiden": {"label": "Asteroidenfeld", "out": {"credits": 18.0, "metall": 90.0, "forschung": 3.0}, "max": 3,
		"info": "Deckung: Wer hier verteidigt, hat 15 % mehr Rumpf."},
	"nebel": {"label": "Nebel", "out": {"credits": 9.0, "metall": 12.0, "forschung": 60.0}, "max": 3,
		"info": "Flotten im Nebel sieht nur, wer selbst hier ist. In der Schlacht sind alle Schilde 25 % schwächer."},
	"truemmer": {"label": "Trümmerfeld", "out": {"credits": 30.0, "metall": 48.0, "forschung": 24.0}, "max": 3,
		"info": "Wracks einer alten Schlacht. Wer es zuerst einnimmt, birgt 300 Metall und 200 Credits."},
	"schwarzesloch": {"label": "Schwarzes Loch", "out": {"credits": 0.0, "metall": 0.0, "forschung": 96.0}, "max": 3,
		"info": "Kein Ort zum Leben, aber der beste für Forschung."},
}
const PLANET_ORDER: Array[String] = ["terran", "ozean", "wueste", "eis", "vulkan", "gas"]
const BODIES: Array[String] = ["asteroiden", "asteroiden", "nebel", "truemmer", "schwarzesloch"]     # Asteroiden sind häufiger
const BODY_SHARE := 0.32
const SALVAGE := {"metall": 300.0, "credits": 200.0}
const CAPITAL_OUT := {"credits": 180.0, "metall": 135.0, "forschung": 120.0}
const HUB_OUT := {"credits": 90.0}

## Stufen eines Ortes. Er entwickelt sich von selbst, mit Gebäuden schneller. Seine Stufe begrenzt die Gebäude.
const LEVEL_COST: Array[float] = [9.0, 22.0, 44.0, 80.0]      # Entwicklungspunkte bis Stufe 2, 3, 4, 5
const LEVEL_OUT := 0.25                                               # Ertrag des Ortes je Stufe über 1
const DEV_BASE := 1.2
const DEV_PER_BUILDING := 0.3                                        # je Gebäudestufe
const START_LEVEL := {"capital": 3, "hub": 3, "special": 3}

const HUB_SPEED := 1.5               # so viel weiter kommt man auf Routen, die an einem Knotenpunkt beginnen oder enden

## Einzigartige Orte. Jeder kommt höchstens einmal vor. perks gelten für das ganze Reich des Besitzers,
## out nur hier. buildings steht dort schon.
const SPECIALS := {
	"titanwerft": {"label": "Titanwerften", "text": "Schiffe, die hier entstehen, kosten 30 % weniger und sind doppelt so schnell fertig.",
		"perks": {}, "yard_cost": 0.7, "yard_speed": 2.0, "buildings": {"werft": 3}},
	"archiv": {"label": "Archiv der Ersten", "text": "+15 % Forschung im ganzen Reich, dazu 90 Forschung je Runde.",
		"perks": {"forschung": 0.15}, "out": {"forschung": 90.0}, "buildings": {"labor": 1}},
	"boerse": {"label": "Sternenbörse", "text": "+15 % Credits im ganzen Reich, dazu 90 Credits je Runde.",
		"perks": {"credits": 0.15}, "out": {"credits": 90.0}, "buildings": {"handel": 1}},
	"urmine": {"label": "Urmine", "text": "+15 % Metall im ganzen Reich, dazu 120 Metall je Runde.",
		"perks": {"metall": 0.15}, "out": {"metall": 120.0}, "buildings": {"mine": 1}},
	"kristall": {"label": "Fokuskristalle", "text": "+10 % Waffenschaden für alle deine Schiffe.", "perks": {"waffen": 0.10}, "buildings": {}},
	"schildwelt": {"label": "Schildwelt", "text": "+12 % Schilde für alle deine Schiffe. Eine Eroberung dauert doppelt so lang.",
		"perks": {"schilde": 0.12}, "siege": 2.0, "buildings": {"festung": 2}},
	"lazarus": {"label": "Lazarus-Docks", "text": "Deine Flotten reparieren im eigenen Gebiet dreimal so schnell.", "perks": {"reparatur": 2.0}, "buildings": {"werft": 1}},
	"auge": {"label": "Auge der Leere", "text": "Du siehst alle Flotten der Galaxie, auch im Nebel.", "perks": {"sicht": 1.0}, "buildings": {}},
	"sprungtor": {"label": "Altes Sprungtor", "text": "Alle deine Flotten kommen je Runde 20 % weiter.", "perks": {"tempo": 0.20}, "buildings": {}},
	"freihafen": {"label": "Freihafen", "text": "Alle drei Runden schließt sich dir hier kostenlos ein Söldnerschiff an.", "perks": {}, "recruit": 3, "buildings": {"werft": 1}},
}
const SPECIAL_COUNT: Array[int] = [5, 8, 10]                          # je Kartengröße, die Titanwerften sind immer dabei

## Gebäude: je Stufe out dazu. Kosten gelten für Stufe 1 und steigen je Stufe. turns: Runden für die erste Stufe.
const BUILDINGS := {
	"mine": {"label": "Bergwerk", "cost": {"credits": 110, "metall": 40}, "turns": 1, "out": {"metall": 30.0}, "text": "+30 Metall je Runde und Stufe"},
	"handel": {"label": "Handelszentrum", "cost": {"credits": 100, "metall": 70}, "turns": 1, "out": {"credits": 36.0}, "text": "+36 Credits je Runde und Stufe"},
	"labor": {"label": "Forschungslabor", "cost": {"credits": 150, "metall": 60}, "turns": 2, "out": {"forschung": 30.0}, "text": "+30 Forschung je Runde und Stufe"},
	"siedlung": {"label": "Siedlungen", "cost": {"credits": 90, "metall": 60}, "turns": 1, "out": {"credits": 9.0}, "text": "Der Ort entwickelt sich viel schneller, dazu +9 Credits je Runde und Stufe"},
	"werft": {"label": "Werft", "cost": {"credits": 180, "metall": 160}, "turns": 2, "out": {}, "text": "Baut und repariert Schiffe. Höhere Stufen bauen größere Schiffe und schaffen mehr je Runde"},
	"festung": {"label": "Verteidigung", "cost": {"credits": 120, "metall": 140}, "turns": 2, "out": {}, "text": "Geschützplattformen, ab Stufe 3 eine Raumstation, auf Stufe 5 eine Sternenfestung. Sie kämpfen in Schlachten um das System mit, beschießen Belagerer und verlängern die Eroberung"},
}
const BUILDING_ORDER: Array[String] = ["siedlung", "mine", "handel", "labor", "werft", "festung"]
const MAX_LEVEL := 5
const DEV_PER_SETTLEMENT := 0.8

## work: Bauaufwand, siehe YARD_WORK. range: Karteneinheiten je Runde, yard: nötige Werftstufe.
## score: Kriegspunkte für den Gegner bei Verlust. support: Kampfwert der Fähigkeiten, der nicht in den Geschützen steckt.
## Ein Schiff der Republik ist etwa so viel wert wie zwei der Konföderation in derselben Rolle.
const SHIPS := {
	"r_fregatte": {"cost": {"credits": 135, "metall": 115}, "work": 28.0, "upkeep": 15.0, "range": 180.0, "yard": 1, "score": 0.9, "support": 0.0},
	"r_rakete": {"cost": {"credits": 210, "metall": 195}, "work": 40.0, "upkeep": 25.0, "range": 165.0, "yard": 1, "score": 1.4, "support": 0.0},
	"r_lazarett": {"cost": {"credits": 225, "metall": 180}, "work": 40.0, "upkeep": 27.0, "range": 165.0, "yard": 2, "score": 1.5, "support": 60.0},
	"r_kreuzer": {"cost": {"credits": 315, "metall": 295}, "work": 55.0, "upkeep": 38.0, "range": 155.0, "yard": 2, "score": 2.1, "support": 0.0},
	"r_traeger": {"cost": {"credits": 545, "metall": 490}, "work": 84.0, "upkeep": 63.0, "range": 135.0, "yard": 3, "score": 3.8, "support": 150.0},
	"r_schlacht": {"cost": {"credits": 870, "metall": 825}, "work": 115.0, "upkeep": 96.0, "range": 120.0, "yard": 3, "score": 5.9, "support": 45.0},
	"k_jagd": {"cost": {"credits": 75, "metall": 60}, "work": 18.0, "upkeep": 8.0, "range": 215.0, "yard": 1, "score": 0.4, "support": 0.0},
	"k_torpedo": {"cost": {"credits": 120, "metall": 105}, "work": 26.0, "upkeep": 14.0, "range": 200.0, "yard": 1, "score": 0.7, "support": 0.0},
	"k_stoer": {"cost": {"credits": 125, "metall": 100}, "work": 26.0, "upkeep": 15.0, "range": 190.0, "yard": 2, "score": 0.8, "support": 30.0},
	"k_zerstoerer": {"cost": {"credits": 175, "metall": 165}, "work": 36.0, "upkeep": 21.0, "range": 180.0, "yard": 2, "score": 1.1, "support": 0.0},
	"k_traeger": {"cost": {"credits": 305, "metall": 270}, "work": 55.0, "upkeep": 35.0, "range": 155.0, "yard": 3, "score": 1.9, "support": 75.0},
	"k_lanze": {"cost": {"credits": 485, "metall": 465}, "work": 75.0, "upkeep": 54.0, "range": 145.0, "yard": 3, "score": 2.9, "support": 20.0},
}
const YARD_WORK := 30.0              # schafft eine Werft der Stufe 1 je Runde

const TECH_COST: Array[float] = [800.0, 2200.0, 5000.0, 10000.0]
const SHIP_TECH_COST: Array[float] = [1.0, 1.4, 2.6, 5.0]             # mal unlock der Rolle
const SHIP_TECH_STEP := 0.10
## Schiffsforschung je Rolle. needs: Diese Rolle muss vorher frei sein.
const SHIP_TECHS := {
	"fregatte": {"unlock": 500.0}, "torpedo": {"unlock": 500.0}, "hilfe": {"unlock": 600.0}, "kreuzer": {"unlock": 800.0},
	"traeger": {"unlock": 1700.0, "needs": "kreuzer"}, "schlachtschiff": {"unlock": 2600.0, "needs": "kreuzer"},
}
## Jede Linie hat vier Stufen, jede Stufe zählt step dazu. Bei Schiffen (ship) schaltet Stufe 1 die Klasse frei,
## danach zählt jede Stufe step auf Rumpf, Schilde und Waffen dieser Klasse. needs: diese Klasse muss frei sein.
static var TECHS := _all_techs()
const BASE_TECHS := {
	"waffen": {"label": "Waffen", "group": "Militär", "step": 0.08, "text": "+8 % Waffenschaden",
		"names": ["Fokussierte Laser", "Schwere Railguns", "Plasmaköpfe", "Partikellanzen"]},
	"panzerung": {"label": "Panzerung", "group": "Militär", "step": 0.08, "text": "+8 % Rumpf",
		"names": ["Verbundplatten", "Reaktivpanzer", "Nanokeramik", "Neutronenstahl"]},
	"schilde": {"label": "Schilde", "group": "Militär", "step": 0.08, "text": "+8 % Schilde",
		"names": ["Phasenschild", "Doppelgenerator", "Harmonischer Schild", "Raumfalte"]},
	"antrieb": {"label": "Antrieb", "group": "Militär", "step": 0.10, "text": "+10 % Reichweite auf der Karte, +4 % Tempo in der Schlacht",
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
const ROBOT_SERIES: Array[String] = ["Kobalt", "Titan", "Wolfram", "Chrom", "Vektor", "Axiom", "Delta", "Sigma", "Omega", "Relais", "Ferrum", "Quarz",
	"Kappa", "Nickel", "Impuls", "Tantal"]


## Linien für jede Schiffsklasse ("s_<klasse>") und danach die allgemeinen.
static func _all_techs() -> Dictionary:
	var out := {}
	for id: String in EMPIRES:
		for cls: String in ShipDB.FACTIONS[id].classes:
			var role: Dictionary = SHIP_TECHS[ShipDB.CLASSES[cls].role]
			var label: String = ShipDB.CLASSES[cls].label
			var line := {"label": label, "group": "Schiffe", "ship": cls, "unlock": role.unlock, "step": SHIP_TECH_STEP,
				"text": "+%d %% Rumpf, Schilde und Waffen" % int(SHIP_TECH_STEP * 100.0), "names": [label, label + " Mk II", label + " Mk III", label + " Mk IV"]}
			if role.has("needs"):
				line.needs = ShipDB.class_of(id, role.needs)
			out["s_" + cls] = line
	out.merge(BASE_TECHS)
	return out


## Was dieses Reich erforschen kann.
static func tech_lines(id: String) -> Array:
	return TECHS.keys().filter(func(l: String) -> bool: return not TECHS[l].has("ship") or TECHS[l].ship in ShipDB.FACTIONS[id].classes)


static func max_ships(owner: String) -> int:
	return ShipDB.FACTIONS[owner].fleet_max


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


static func building_turns(id: String, level: int) -> int:
	return int(BUILDINGS[id].turns) + (level - 1) / 2


## Runde 1 ist der Januar START_YEAR.
static func date_text(turn: int) -> String:
	return "%s %d" % [MONTHS[(turn - 1) % 12], START_YEAR + (turn - 1) / 12]


static func turns_text(n: int) -> String:
	return "1 Runde" if n == 1 else "%d Runden" % n


## Name für weitere Kapitäne. In der Konföderation führen Roboter die Schiffe.
static func captain_name(faction: String, rng: RandomNumberGenerator) -> String:
	if faction == "konfoederation":
		return "%s-%d" % [ROBOT_SERIES[rng.randi() % ROBOT_SERIES.size()], rng.randi_range(100, 999)]
	return "%s %s" % [CAPTAIN_FIRST[rng.randi() % CAPTAIN_FIRST.size()], CAPTAIN_LAST[rng.randi() % CAPTAIN_LAST.size()]]


static func empire_name(id: String) -> String:
	return ShipDB.FACTIONS[id].label


## Oberhaupt eines Reichs oder einer kleineren Macht.
static func ruler(id: String) -> Dictionary:
	return EMPIRES[id].ruler if EMPIRES.has(id) else PowersDB.POWERS[id].ruler


static func empire_color(id: String) -> Color:
	return ShipDB.FACTIONS[id].ui if id != "" else Color(0.55, 0.6, 0.68)
