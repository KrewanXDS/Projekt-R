class_name ShipDB
## Alle Schiffswerte an einer Stelle. Zum Ausbalancieren nur hier drehen.

## Angreifbare Teile, jedes Schiff hat drei bis sieben. Nur Jäger und Bomber nicht. share: Haltbarkeit als Anteil am Rumpf,
## grow: Zuschlag je 100 Einheiten Schiffslänge.
const PARTS := {
	"kanone": {"label": "Geschützbatterie", "many": "Geschützbatterien", "share": 0.14, "grow": 0.008},
	"torpedo": {"label": "Torpedorohre", "many": "Torpedorohre", "share": 0.10},
	"hangar": {"label": "Hangar", "many": "Hangar", "share": 0.09},
	"schild": {"label": "Schildgenerator", "many": "Schildgenerator", "share": 0.06, "grow": 0.01},
	"triebwerk": {"label": "Triebwerke", "many": "Triebwerke", "share": 0.17},
	"bruecke": {"label": "Kommandobrücke", "many": "Kommandobrücke", "share": 0.07},
}
## Rumpfschaden je getroffener Seite: Bug, Steuerbord, Heck, Backbord.
const ARMOR: Array[float] = [0.75, 1.0, 1.6, 1.0]
const FACING_LABEL: Array[String] = ["Bug", "Steuerbord", "Heck", "Backbord"]

## classes: Schiffstypen, immer in der Reihenfolge von ROLES. fleet_max: Schiffe je Flotte auf der Karte.
## field: Schiffe gleichzeitig im Feld, der Rest springt nach.
## In der Schlacht zählt die Seite, nicht die Fraktion: 0 sind immer die eigenen Schiffe, 1 immer die Feinde.
## ui: Beschriftung und Licht, bolt: Schüsse, paint: Bemalung und Triebwerke.
const SIDES: Array[Dictionary] = [
	{"ui": Color(0.36, 0.74, 1.0), "bolt": Color(0.22, 0.62, 1.0), "paint": {"stripe": Color(0.03, 0.17, 0.48), "engine": Color(0.30, 0.62, 1.0)}},
	{"ui": Color(1.0, 0.25, 0.18), "bolt": Color(1.0, 0.16, 0.06), "paint": {"stripe": Color(0.60, 0.035, 0.02), "engine": Color(1.0, 0.30, 0.10)}},
]
## Eigene Verbände: Mutterschiff, erster und zweiter Kommandant. Kein Ton in der Nähe von Rot.
const WING_COLORS: Array[Color] = [Color(0.36, 0.74, 1.0), Color(0.42, 1.0, 0.55), Color(0.35, 0.98, 0.95)]

const FACTIONS := {
	"republik": {
		"label": "Republik", "short": "Republik", "form": "republik",
		"info": "Menschen und Aliens. Große, stark geschützte Schiffe in kleinen Flotten.",
		"classes": ["r_fregatte", "r_rakete", "r_lazarett", "r_kreuzer", "r_traeger", "r_schlacht"],
		"fleet_max": 25, "field": 11,
		"ui": Color(0.45, 0.78, 1.0),
		"bolt": Color(0.25, 0.65, 1.0),
		"hull": Color(0.60, 0.585, 0.54),
		"stripe": Color(0.05, 0.19, 0.40),
		"window": Color(1.0, 0.84, 0.60),
		"engine": Color(0.35, 0.65, 1.0),
	},
	"konfoederation": {
		"label": "Konföderation", "short": "Konföderation", "form": "konfoederation",
		"info": "Roboter im Dienst ihrer menschlichen Erbauer. Viele leichte Schiffe, viel Feuerkraft, wenig Schutz.",
		"classes": ["k_jagd", "k_torpedo", "k_stoer", "k_zerstoerer", "k_traeger", "k_lanze"],
		"fleet_max": 50, "field": 18,
		"ui": Color(1.0, 0.50, 0.26),
		"bolt": Color(1.0, 0.26, 0.08),
		"hull": Color(0.40, 0.365, 0.34),
		"stripe": Color(0.50, 0.13, 0.02),
		"window": Color(1.0, 0.42, 0.18),
		"engine": Color(1.0, 0.46, 0.15),
	},
	# Piraten fahren erbeutete Schiffe der Konföderation.
	"piraten": {
		"label": "Piraten", "short": "Piraten", "form": "konfoederation",
		"info": "Plünderer ohne Heimat.",
		"classes": ["k_jagd", "k_torpedo", "k_stoer", "k_zerstoerer", "k_traeger", "k_lanze"],
		"fleet_max": 50, "field": 18,
		"ui": Color(0.80, 0.80, 0.80),
		"bolt": Color(0.75, 1.0, 0.25),
		"hull": Color(0.42, 0.37, 0.28),
		"stripe": Color(0.10, 0.10, 0.10),
		"window": Color(0.85, 1.0, 0.45),
		"engine": Color(0.75, 0.95, 0.35),
	},
	# Kleinere Mächte, siehe PowersDB. Sie fahren Schiffe der beiden großen Werftschulen in eigenen Farben.
	"liga": {
		"label": "Handelsliga von Orsa", "short": "Handelsliga", "form": "republik",
		"info": "Händler mit gut bezahlten Wachschiffen.",
		"classes": ["r_fregatte", "r_rakete", "r_lazarett", "r_kreuzer", "r_traeger", "r_schlacht"],
		"fleet_max": 25, "field": 11,
		"ui": Color(0.95, 0.90, 0.35), "bolt": Color(1.00, 0.90, 0.30), "hull": Color(0.60, 0.56, 0.42),
		"stripe": Color(0.45, 0.36, 0.05), "window": Color(1.00, 0.90, 0.60), "engine": Color(1.00, 0.85, 0.40),
	},
	"konklave": {
		"label": "Konklave der Seher", "short": "Konklave", "form": "republik",
		"info": "Gelehrte Selkaner hinter starken Schilden.",
		"classes": ["r_fregatte", "r_rakete", "r_lazarett", "r_kreuzer", "r_traeger", "r_schlacht"],
		"fleet_max": 25, "field": 11,
		"ui": Color(0.74, 0.56, 1.00), "bolt": Color(0.70, 0.40, 1.00), "hull": Color(0.52, 0.50, 0.60),
		"stripe": Color(0.24, 0.10, 0.42), "window": Color(0.85, 0.75, 1.00), "engine": Color(0.70, 0.50, 1.00),
	},
	"clans": {
		"label": "Bergclans von Dhar", "short": "Bergclans", "form": "konfoederation",
		"info": "Thurr in umgebauten Erzfrachtern.",
		"classes": ["k_jagd", "k_torpedo", "k_stoer", "k_zerstoerer", "k_traeger", "k_lanze"],
		"fleet_max": 50, "field": 18,
		"ui": Color(0.48, 0.86, 0.44), "bolt": Color(0.50, 1.00, 0.35), "hull": Color(0.36, 0.40, 0.33),
		"stripe": Color(0.10, 0.28, 0.08), "window": Color(0.80, 1.00, 0.60), "engine": Color(0.50, 1.00, 0.40),
	},
	"gilde": {
		"label": "Werftgilde Tarsis", "short": "Werftgilde", "form": "konfoederation",
		"info": "Schiffbauer mit eigenen Meisterstücken.",
		"classes": ["k_jagd", "k_torpedo", "k_stoer", "k_zerstoerer", "k_traeger", "k_lanze"],
		"fleet_max": 50, "field": 18,
		"ui": Color(0.28, 0.88, 0.82), "bolt": Color(0.30, 1.00, 0.90), "hull": Color(0.42, 0.47, 0.47),
		"stripe": Color(0.03, 0.30, 0.29), "window": Color(0.70, 1.00, 0.95), "engine": Color(0.30, 0.90, 0.85),
	},
	"nomaden": {
		"label": "Karawane der Sahr", "short": "Nomaden", "form": "republik",
		"info": "Eine wandernde Flotte ohne Planeten.",
		"classes": ["r_fregatte", "r_rakete", "r_lazarett", "r_kreuzer", "r_traeger", "r_schlacht"],
		"fleet_max": 25, "field": 11,
		"ui": Color(1.00, 0.58, 0.76), "bolt": Color(1.00, 0.45, 0.70), "hull": Color(0.55, 0.47, 0.48),
		"stripe": Color(0.42, 0.10, 0.22), "window": Color(1.00, 0.80, 0.85), "engine": Color(1.00, 0.50, 0.70),
	},
}

const ROLES: Array[String] = ["fregatte", "torpedo", "hilfe", "kreuzer", "traeger", "schlachtschiff"]

## laser und kanone feuern von selbst (Standardangriff). abilities löst der Kapitän oder der Spieler aus.
## length: Größenverhältnisse nach dem Vorbild von Empire at War. Ein Großkampfschiff ist gut zehnmal so lang wie
## eine Korvette und über hundertmal so lang wie ein Jäger.
## power: Faktor auf jeden Schaden. pd ist die Flugabwehr gegen Jäger.
## Richtwert: Ein Schiff der Republik ist so viel wert wie zwei der Konföderation in derselben Rolle.
const CLASSES := {
	"r_fregatte": {
		"label": "Geleitfregatte", "role": "fregatte", "faction": "republik", "length": 260.0,
		"info": "Zäher Begleiter, schießt Staffeln und Torpedos ab",
		"hull": 4900.0, "shield": 1900.0, "regen": 18.0, "power": 1.0,
		"speed": 82.0, "turn": 13.0, "accel": 13.0,
		"range": 1400.0, "laser": 10, "kanone": 0, "torpedo": 0, "pd": 40.0,
		"abilities": ["sperrfeuer"],
	},
	"r_rakete": {
		"label": "Raketenkreuzer", "role": "torpedo", "faction": "republik", "length": 410.0,
		"info": "Schwere Torpedosalven aus großer Entfernung",
		"hull": 5750.0, "shield": 2100.0, "regen": 18.0, "power": 1.0,
		"speed": 64.0, "turn": 9.0, "accel": 9.0,
		"range": 2200.0, "laser": 6, "kanone": 0, "torpedo": 8, "pd": 12.0,
		"abilities": ["torpedos"],
	},
	"r_lazarett": {
		"label": "Lazarettschiff", "role": "hilfe", "faction": "republik", "length": 450.0,
		"info": "Repariert Rumpf, Schilde und zerstörte Teile in der Nähe",
		"hull": 6250.0, "shield": 2600.0, "regen": 24.0, "power": 1.0,
		"speed": 64.0, "turn": 9.0, "accel": 9.0,
		"range": 1700.0, "laser": 6, "kanone": 0, "torpedo": 0, "pd": 18.0,
		"abilities": ["reparatur"],
	},
	"r_kreuzer": {
		"label": "Panzerkreuzer", "role": "kreuzer", "faction": "republik", "length": 750.0,
		"info": "Hält die Linie und schützt seine Nachbarn",
		"hull": 9500.0, "shield": 3000.0, "regen": 24.0, "power": 1.0,
		"speed": 52.0, "turn": 7.0, "accel": 7.0,
		"range": 1600.0, "laser": 10, "kanone": 8, "torpedo": 0, "pd": 18.0,
		"abilities": ["schildwall", "feuersturm"],
	},
	"r_traeger": {
		"label": "Flottenträger", "role": "traeger", "faction": "republik", "length": 1075.0,
		"info": "Startet Jäger und schwere Bomber",
		"hull": 11250.0, "shield": 3400.0, "regen": 26.0, "power": 1.0,
		"speed": 44.0, "turn": 5.5, "accel": 5.5,
		"range": 2600.0, "laser": 12, "kanone": 0, "torpedo": 0, "pd": 30.0,
		"abilities": ["jaeger", "bomber", "schildschub"],
	},
	"r_schlacht": {
		"label": "Großkampfschiff", "role": "schlachtschiff", "faction": "republik", "length": 1400.0,
		"info": "Schwimmende Festung, das Rückgrat jeder Flotte",
		"hull": 21900.0, "shield": 5500.0, "regen": 41.0, "power": 1.0,
		"speed": 36.0, "turn": 4.6, "accel": 4.6,
		"range": 1850.0, "laser": 18, "kanone": 14, "torpedo": 4, "pd": 26.0,
		"abilities": ["jaeger", "torpedos", "schildwall"],
	},
	"k_jagd": {
		"label": "Jagdkorvette", "role": "fregatte", "faction": "konfoederation", "length": 120.0,
		"info": "Sehr schnell, greift am Heck an",
		"hull": 2860.0, "shield": 840.0, "regen": 10.0, "power": 2.0,
		"speed": 125.0, "turn": 23.0, "accel": 30.0,
		"range": 1200.0, "laser": 6, "kanone": 0, "torpedo": 0, "pd": 16.0,
		"abilities": ["turbo"],
	},
	"k_torpedo": {
		"label": "Torpedoboot", "role": "torpedo", "faction": "konfoederation", "length": 150.0,
		"info": "Zwei große Rohre und kaum etwas darum herum",
		"hull": 3080.0, "shield": 840.0, "regen": 10.0, "power": 2.0,
		"speed": 98.0, "turn": 16.0, "accel": 18.0,
		"range": 2000.0, "laser": 2, "kanone": 0, "torpedo": 4, "pd": 5.0,
		"abilities": ["torpedos"],
	},
	"k_stoer": {
		"label": "Störschiff", "role": "hilfe", "faction": "konfoederation", "length": 205.0,
		"info": "Lähmt Schilde und Geschütze der Feinde in der Nähe",
		"hull": 3470.0, "shield": 1290.0, "regen": 14.0, "power": 2.0,
		"speed": 96.0, "turn": 15.0, "accel": 17.0,
		"range": 1100.0, "laser": 4, "kanone": 0, "torpedo": 0, "pd": 9.0,
		"abilities": ["stoerfeld"],
	},
	"k_zerstoerer": {
		"label": "Zerstörer", "role": "kreuzer", "faction": "konfoederation", "length": 390.0,
		"info": "Überlädt seine Geschütze auf Kosten der Schilde",
		"hull": 5320.0, "shield": 1400.0, "regen": 13.0, "power": 2.0,
		"speed": 78.0, "turn": 12.0, "accel": 13.0,
		"range": 1500.0, "laser": 6, "kanone": 4, "torpedo": 0, "pd": 9.0,
		"abilities": ["ueberladung"],
	},
	"k_traeger": {
		"label": "Schwarmträger", "role": "traeger", "faction": "konfoederation", "length": 650.0,
		"info": "Offenes Gerüst voller Drohnen",
		"hull": 6380.0, "shield": 1570.0, "regen": 14.0, "power": 2.0,
		"speed": 64.0, "turn": 9.0, "accel": 9.0,
		"range": 2500.0, "laser": 4, "kanone": 0, "torpedo": 0, "pd": 12.0,
		"abilities": ["drohnen"],
	},
	"k_lanze": {
		"label": "Lanzenkreuzer", "role": "schlachtschiff", "faction": "konfoederation", "length": 850.0,
		"info": "Ein Schiff, gebaut um ein einziges Geschütz",
		"hull": 12320.0, "shield": 2690.0, "regen": 19.0, "power": 2.0,
		"speed": 56.0, "turn": 8.0, "accel": 8.0,
		"range": 2000.0, "laser": 8, "kanone": 4, "torpedo": 0, "pd": 12.0,
		"abilities": ["lanze", "ueberladung"],
	},
	# Verteidigungsanlagen: unbeweglich, gebaut auf der Galaxiekarte. Welche Stufe was aufstellt, steht in DefenseDB.
	"r_plattform": {
		"label": "Geschützplattform", "role": "anlage", "faction": "republik", "length": 170.0,
		"info": "Schwere Zwillingstürme auf einer gepanzerten Scheibe",
		"hull": 3000.0, "shield": 1150.0, "regen": 14.0, "power": 1.0,
		"speed": 0.0, "turn": 0.0, "accel": 0.0,
		"range": 2400.0, "laser": 4, "kanone": 4, "torpedo": 0, "pd": 16.0,
		"abilities": [],
	},
	"r_torpedoplattform": {
		"label": "Torpedoplattform", "role": "anlage", "faction": "republik", "length": 170.0,
		"info": "Feuert Torpedosalven auf alles in Reichweite",
		"hull": 2700.0, "shield": 1000.0, "regen": 12.0, "power": 1.0,
		"speed": 0.0, "turn": 0.0, "accel": 0.0,
		"range": 2600.0, "laser": 4, "kanone": 0, "torpedo": 6, "pd": 10.0,
		"abilities": ["torpedos"],
	},
	"r_station": {
		"label": "Raumstation", "role": "anlage", "faction": "republik", "length": 820.0,
		"info": "Hält die Stellung, startet Jäger und schießt Bomber ab",
		"hull": 17000.0, "shield": 4600.0, "regen": 36.0, "power": 1.0,
		"speed": 0.0, "turn": 0.0, "accel": 0.0,
		"range": 2400.0, "laser": 16, "kanone": 10, "torpedo": 0, "pd": 40.0,
		"abilities": ["jaeger", "sperrfeuer"],
	},
	"r_festung": {
		"label": "Sternenfestung", "role": "anlage", "faction": "republik", "length": 1250.0,
		"info": "Die stärkste Anlage der Republik, mit Jägern und Bombern",
		"hull": 27000.0, "shield": 6400.0, "regen": 48.0, "power": 1.0,
		"speed": 0.0, "turn": 0.0, "accel": 0.0,
		"range": 2500.0, "laser": 22, "kanone": 18, "torpedo": 6, "pd": 50.0,
		"abilities": ["jaeger", "bomber", "schildwall"],
	},
	"k_plattform": {
		"label": "Geschützplattform", "role": "anlage", "faction": "konfoederation", "length": 130.0,
		"info": "Drei Klingen um ein Geschütz, billig und bissig",
		"hull": 1900.0, "shield": 600.0, "regen": 8.0, "power": 2.0,
		"speed": 0.0, "turn": 0.0, "accel": 0.0,
		"range": 2300.0, "laser": 2, "kanone": 3, "torpedo": 0, "pd": 8.0,
		"abilities": [],
	},
	"k_torpedoplattform": {
		"label": "Torpedoplattform", "role": "anlage", "faction": "konfoederation", "length": 130.0,
		"info": "Offene Rohre an einem Gerüst",
		"hull": 1700.0, "shield": 520.0, "regen": 7.0, "power": 2.0,
		"speed": 0.0, "turn": 0.0, "accel": 0.0,
		"range": 2500.0, "laser": 2, "kanone": 0, "torpedo": 4, "pd": 5.0,
		"abilities": ["torpedos"],
	},
	"k_station": {
		"label": "Raumstation", "role": "anlage", "faction": "konfoederation", "length": 700.0,
		"info": "Ein Drohnennest mit schweren Geschützen",
		"hull": 10500.0, "shield": 2200.0, "regen": 18.0, "power": 2.0,
		"speed": 0.0, "turn": 0.0, "accel": 0.0,
		"range": 2300.0, "laser": 10, "kanone": 6, "torpedo": 0, "pd": 20.0,
		"abilities": ["drohnen", "stoerfeld"],
	},
	"k_festung": {
		"label": "Sternenfestung", "role": "anlage", "faction": "konfoederation", "length": 1050.0,
		"info": "Drohnennest und Waffenturm in einem",
		"hull": 16500.0, "shield": 3200.0, "regen": 25.0, "power": 2.0,
		"speed": 0.0, "turn": 0.0, "accel": 0.0,
		"range": 2500.0, "laser": 14, "kanone": 10, "torpedo": 4, "pd": 26.0,
		"abilities": ["drohnen", "stoerfeld", "ueberladung"],
	},
}


static func class_of(faction: String, role: String) -> String:
	return FACTIONS[faction].classes[ROLES.find(role)]


## Spezialfähigkeiten. cd: Abklingzeit, dur: Wirkdauer in Sekunden.
const ABILITIES := {
	"torpedos": {"label": "Torpedosalve", "info": "Alle Rohre auf das Ziel", "cd": 30.0, "dur": 0.0},
	"turbo": {"label": "Turboboost", "info": "Kurz viel schneller und wendiger", "cd": 26.0, "dur": 8.0},
	"reparatur": {"label": "Reparaturfeld", "info": "Heilt Schiffe in der Nähe", "cd": 34.0, "dur": 12.0},
	"feuersturm": {"label": "Feuersturm", "info": "Doppelte Feuerrate", "cd": 38.0, "dur": 9.0},
	"schildschub": {"label": "Schildschub", "info": "Lädt alle Schilde auf", "cd": 45.0, "dur": 0.0},
	"sperrfeuer": {"label": "Sperrfeuer", "info": "Zerstört Staffeln und Torpedos im Umkreis", "cd": 32.0, "dur": 10.0},
	"schildwall": {"label": "Schildwall", "info": "Schiffe in der Nähe nehmen nur halben Schaden", "cd": 48.0, "dur": 10.0},
	"stoerfeld": {"label": "Störfeld", "info": "Feinde in der Nähe feuern langsamer, ihre Schilde laden nicht", "cd": 36.0, "dur": 12.0},
	"ueberladung": {"label": "Überladung", "info": "Mehr als doppelter Schaden, die eigenen Schilde fallen aus", "cd": 40.0, "dur": 9.0},
	"lanze": {"label": "Lanze", "info": "Ein einziger, verheerender Schuss nach vorn", "cd": 34.0, "dur": 0.0},
	"drohnen": {"label": "Drohnenschwarm", "info": "Startet Drohnen, noch einmal ruft sie zurück", "cd": 1.5, "dur": 0.0},
	"jaeger": {"label": "Jägerstaffel", "info": "Startet Jäger, noch einmal ruft sie zurück", "cd": 1.5, "dur": 0.0},
	"bomber": {"label": "Bomberstaffel", "info": "Startet Bomber, noch einmal ruft sie zurück", "cd": 1.5, "dur": 0.0},
}
const LEADERLESS := 30.0              # so lange braucht die Notbrücke nach Verlust der Kommandobrücke
const REPAIR_RANGE := 1000.0
const WALL_RANGE := 1000.0
const JAM_RANGE := 1300.0
const FLAK_RANGE := 1100.0

## Staffeln der Hangars. repair: Sekunden im Hangar je verlorenem Schiff.
const SQUADRON_LABEL := {"jaeger": "Jäger", "bomber": "Bomber", "drohnen": "Drohnen"}
const SQUADRONS := {
	"drohnen": {"count": 14, "hp": 26.0, "speed": 265.0, "turn": 2.4, "reload": 0.5, "range": 600.0, "weapon": "jaeger", "repair": 1.6},
	"jaeger": {"count": 8, "hp": 42.0, "speed": 250.0, "turn": 2.1, "reload": 0.55, "range": 620.0, "weapon": "jaeger", "repair": 3.0},
	"bomber": {"count": 5, "hp": 75.0, "speed": 175.0, "turn": 1.4, "reload": 1.0, "range": 760.0, "weapon": "bombe", "repair": 5.0},
}

const WEAPONS := {
	"laser": {"dmg": 11.0, "reload": 1.3, "range": 1900.0, "speed": 1500.0, "acc": 0.72, "size": 1.0},
	"kanone": {"dmg": 62.0, "reload": 5.0, "range": 2500.0, "speed": 1150.0, "acc": 0.62, "size": 2.3},
	"torpedo": {"dmg": 210.0, "reload": 26.0, "range": 2800.0, "speed": 330.0, "acc": 0.95, "size": 2.0},
	"lanze": {"dmg": 1150.0, "reload": 34.0, "range": 2600.0, "speed": 4200.0, "acc": 0.95, "size": 7.0},
	"jaeger": {"dmg": 8.0, "reload": 0.0, "range": 700.0, "speed": 1300.0, "acc": 0.85, "size": 0.55},
	"bombe": {"dmg": 95.0, "reload": 0.0, "range": 900.0, "speed": 430.0, "acc": 0.92, "size": 1.3},
}

## Freie Schlacht: Reihenfolge der Rollen, das erste Schiff führt.
const LINEUP: Array[String] = ["schlachtschiff", "kreuzer", "torpedo", "fregatte", "hilfe", "traeger", "fregatte", "kreuzer", "fregatte", "torpedo", "kreuzer", "fregatte"]
## Nach so vielen Schiffen folgt das nächste Führungsschiff. Die Republik setzt auf große Schiffe.
const FLAG_EVERY := {"republik": 9, "konfoederation": 12, "piraten": 12}
const NAMES := {
	"republik": ["Morgenstern", "Hammerfest", "Aurora", "Wächter", "Samariter", "Komet", "Thal Oruun", "Standhaft", "Vessara", "Fackel", "Bollwerk", "Ishtaal"],
	"konfoederation": ["Styx", "Lethe", "Eris", "Phobos", "Nyx", "Acheron", "Deimos", "Ker", "Hydra", "Moros", "Skylla", "Lamia"],
}
const DIFFICULTY: Array[String] = ["Leicht", "Mittel", "Schwer"]
## Stärke der Gegner je Schwierigkeit, als Anteil der eigenen Flotte.
const ENEMY_SHARE: Array[float] = [0.8, 1.0, 1.15]
## [Name, Schiffe der Republik], die Konföderation bringt doppelt so viele.
const FLEET_SIZE := [["Klein", 6], ["Groß", 12], ["Riesig", 25]]


## Stellt eine Flotte für die freie Schlacht zusammen. captains: Personen, leer beim Gegner.
static func lineup(faction: String, n: int, captains: Array = []) -> Array:
	var out := []
	for i in n:
		var base: String = NAMES[faction][i % NAMES[faction].size()]
		var turn := i / int(NAMES[faction].size())
		var role := LINEUP[i % LINEUP.size()]
		if i > 0:
			var lead: bool = i % FLAG_EVERY[faction] == 0 and (i != 12 or n >= 18)
			if lead:
				role = "schlachtschiff"
			elif role == "schlachtschiff":
				role = "kreuzer"
		out.append({"id": out.size(), "name": base if turn == 0 else "%s %d" % [base, turn + 1],
			"class": class_of(faction, role), "captain": captains[(i - 1) % captains.size()] if i > 0 and not captains.is_empty() else ""})
	return out

