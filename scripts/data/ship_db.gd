class_name ShipDB
## Alle Schiffswerte an einer Stelle. Zum Ausbalancieren nur hier drehen.

## Angreifbare Teile ab mittlerer Größe. share: Haltbarkeit als Anteil am Rumpf, bei Triebwerken zusammen.
const PARTS := {
	"kanone": {"label": "Geschützturm", "many": "Geschütztürme", "share": 0.035},
	"laser": {"label": "Blasterturm", "many": "Blastertürme", "share": 0.018},
	"torpedo": {"label": "Torpedorohre", "many": "Torpedorohre", "share": 0.07},
	"hangar": {"label": "Hangar", "many": "Hangar", "share": 0.09},
	"schild": {"label": "Schildgenerator", "many": "Schildgeneratoren", "share": 0.065},
	"triebwerk": {"label": "Triebwerk", "many": "Triebwerke", "share": 0.17},
	"reaktor": {"label": "Reaktor", "many": "Reaktor", "share": 0.11},
}
const PARTS_FROM := 240.0             # ab dieser Schiffslänge gibt es einzelne Teile
## Rumpfschaden je getroffener Seite: Bug, Steuerbord, Heck, Backbord.
const ARMOR: Array[float] = [0.75, 1.0, 1.6, 1.0]
const FACING_LABEL: Array[String] = ["Bug", "Steuerbord", "Heck", "Backbord"]

const FACTIONS := {
	"union": {
		"label": "Terranische Union", "short": "Union", "form": "union",
		"ui": Color(0.45, 0.78, 1.0),
		"bolt": Color(0.25, 0.65, 1.0),
		"hull": Color(0.50, 0.53, 0.56),
		"stripe": Color(0.07, 0.20, 0.42),
		"window": Color(1.0, 0.82, 0.55),
		"engine": Color(0.35, 0.65, 1.0),
	},
	"dominion": {
		"label": "Kharon-Dominion", "short": "Dominion", "form": "dominion",
		"ui": Color(1.0, 0.42, 0.32),
		"bolt": Color(1.0, 0.22, 0.08),
		"hull": Color(0.27, 0.235, 0.22),
		"stripe": Color(0.38, 0.05, 0.03),
		"window": Color(1.0, 0.35, 0.18),
		"engine": Color(1.0, 0.42, 0.15),
	},
	# Liga, Konklave und Piraten nutzen vorerst die Rumpfformen der beiden ersten.
	"liga": {
		"label": "Orion-Handelsliga", "short": "Liga", "form": "union",
		"ui": Color(1.0, 0.80, 0.30),
		"bolt": Color(1.0, 0.70, 0.18),
		"hull": Color(0.52, 0.47, 0.38),
		"stripe": Color(0.50, 0.30, 0.03),
		"window": Color(1.0, 0.88, 0.62),
		"engine": Color(1.0, 0.75, 0.35),
	},
	"konklave": {
		"label": "Aetherisches Konklave", "short": "Konklave", "form": "dominion",
		"ui": Color(0.36, 0.95, 0.66),
		"bolt": Color(0.15, 1.0, 0.50),
		"hull": Color(0.40, 0.44, 0.43),
		"stripe": Color(0.02, 0.28, 0.18),
		"window": Color(0.55, 1.0, 0.80),
		"engine": Color(0.30, 1.0, 0.65),
	},
	"piraten": {
		"label": "Piraten", "short": "Piraten", "form": "dominion",
		"ui": Color(0.80, 0.80, 0.80),
		"bolt": Color(1.0, 0.45, 0.10),
		"hull": Color(0.30, 0.29, 0.27),
		"stripe": Color(0.10, 0.10, 0.10),
		"window": Color(1.0, 0.65, 0.30),
		"engine": Color(1.0, 0.55, 0.20),
	},
}

## laser und kanone feuern von selbst (Standardangriff). abilities löst der Kapitän oder der Spieler aus.
## pd ist die Flugabwehr gegen Jäger.
const CLASSES := {
	"fregatte": {
		"label": "Fregatte", "length": 190.0,
		"hull": 2400.0, "shield": 900.0, "regen": 10.0,
		"speed": 95.0, "turn": 16.0, "accel": 18.0,
		"range": 1300.0, "laser": 8, "kanone": 0, "torpedo": 0, "pd": 30.0,
		"abilities": ["turbo"],
	},
	"torpedoschiff": {
		"label": "Torpedoschiff", "length": 250.0,
		"hull": 2800.0, "shield": 950.0, "regen": 10.0,
		"speed": 72.0, "turn": 11.0, "accel": 11.0,
		"range": 2100.0, "laser": 4, "kanone": 0, "torpedo": 6, "pd": 9.0,
		"abilities": ["torpedos"],
	},
	"reparaturschiff": {
		"label": "Reparaturschiff", "length": 260.0,
		"hull": 3000.0, "shield": 1250.0, "regen": 14.0,
		"speed": 74.0, "turn": 11.0, "accel": 12.0,
		"range": 1700.0, "laser": 4, "kanone": 0, "torpedo": 0, "pd": 14.0,
		"abilities": ["reparatur"],
	},
	"kreuzer": {
		"label": "Kreuzer", "length": 360.0,
		"hull": 4400.0, "shield": 1350.0, "regen": 14.0,
		"speed": 62.0, "turn": 9.0, "accel": 9.0,
		"range": 1550.0, "laser": 8, "kanone": 4, "torpedo": 0, "pd": 16.0,
		"abilities": ["feuersturm", "schildschub"],
	},
	"traeger": {
		"label": "Hangarschiff", "length": 470.0,
		"hull": 5200.0, "shield": 1500.0, "regen": 15.0,
		"speed": 52.0, "turn": 7.0, "accel": 7.0,
		"range": 2600.0, "laser": 6, "kanone": 0, "torpedo": 0, "pd": 22.0,
		"abilities": ["jaeger", "bomber"],
	},
	"schlachtschiff": {
		"label": "Schlachtschiff", "length": 640.0,
		"hull": 11000.0, "shield": 2900.0, "regen": 24.0,
		"speed": 44.0, "turn": 6.0, "accel": 6.0,
		"range": 1750.0, "laser": 14, "kanone": 8, "torpedo": 4, "pd": 20.0,
		"abilities": ["jaeger", "torpedos", "schildschub"],
	},
}

## Spezialfähigkeiten. cd: Abklingzeit, dur: Wirkdauer in Sekunden.
const ABILITIES := {
	"torpedos": {"label": "Torpedosalve", "info": "Alle Rohre auf das Ziel", "cd": 30.0, "dur": 0.0},
	"turbo": {"label": "Turboboost", "info": "Kurz viel schneller und wendiger", "cd": 26.0, "dur": 8.0},
	"reparatur": {"label": "Reparaturfeld", "info": "Heilt Schiffe in der Nähe", "cd": 34.0, "dur": 12.0},
	"feuersturm": {"label": "Feuersturm", "info": "Doppelte Feuerrate", "cd": 38.0, "dur": 9.0},
	"schildschub": {"label": "Schildschub", "info": "Lädt alle Schilde auf", "cd": 45.0, "dur": 0.0},
	"jaeger": {"label": "Jägerstaffel", "info": "Startet Jäger, noch einmal ruft sie zurück", "cd": 1.5, "dur": 0.0},
	"bomber": {"label": "Bomberstaffel", "info": "Startet Bomber, noch einmal ruft sie zurück", "cd": 1.5, "dur": 0.0},
}
const REPAIR_RANGE := 1000.0

## Staffeln der Hangars. repair: Sekunden im Hangar je verlorenem Schiff.
const SQUADRONS := {
	"jaeger": {"count": 8, "hp": 42.0, "speed": 250.0, "turn": 2.1, "reload": 0.55, "range": 620.0, "weapon": "jaeger", "repair": 3.0},
	"bomber": {"count": 5, "hp": 75.0, "speed": 175.0, "turn": 1.4, "reload": 1.0, "range": 760.0, "weapon": "bombe", "repair": 5.0},
}

const WEAPONS := {
	"laser": {"dmg": 11.0, "reload": 1.3, "range": 1900.0, "speed": 1500.0, "acc": 0.72, "size": 1.0},
	"kanone": {"dmg": 62.0, "reload": 5.0, "range": 2500.0, "speed": 1150.0, "acc": 0.62, "size": 2.3},
	"torpedo": {"dmg": 210.0, "reload": 26.0, "range": 2800.0, "speed": 330.0, "acc": 0.95, "size": 2.0},
	"jaeger": {"dmg": 8.0, "reload": 0.0, "range": 700.0, "speed": 1300.0, "acc": 0.85, "size": 0.55},
	"bombe": {"dmg": 95.0, "reload": 0.0, "range": 900.0, "speed": 430.0, "acc": 0.92, "size": 1.3},
}

## Aufstellung der Prototyp-Schlacht. Die Galaxiekarte übergibt eigene Flotten.
const PLAYER_FLEET := [
	{"name": "Morgenstern", "class": "schlachtschiff", "captain": "", "pos": Vector3(0, 0, 2700)},
	{"name": "Hammerfest", "class": "kreuzer", "captain": "brandt", "pos": Vector3(-750, 0, 2450)},
	{"name": "Aurora", "class": "torpedoschiff", "captain": "okafor", "pos": Vector3(750, 0, 2550)},
	{"name": "Falke", "class": "fregatte", "captain": "varga", "pos": Vector3(-1350, 0, 2150)},
	{"name": "Irrlicht", "class": "reparaturschiff", "captain": "lindqvist", "pos": Vector3(-480, 0, 3100)},
	{"name": "Komet", "class": "traeger", "captain": "reyes", "pos": Vector3(600, 0, 3250)},
]
const ENEMY_FLEET := [
	{"name": "Styx", "class": "schlachtschiff", "pos": Vector3(0, 0, -3000)},
	{"name": "Acheron", "class": "traeger", "pos": Vector3(-850, 0, -3100)},
	{"name": "Lethe", "class": "kreuzer", "pos": Vector3(850, 0, -2700)},
	{"name": "Phobos", "class": "fregatte", "pos": Vector3(-1600, 0, -2300)},
	{"name": "Deimos", "class": "fregatte", "pos": Vector3(1600, 0, -2300)},
	{"name": "Eris", "class": "torpedoschiff", "pos": Vector3(-650, 0, -2300)},
]

const DIFFICULTY: Array[String] = ["Leicht", "Mittel", "Schwer"]
## Zusätzliche Feindschiffe je Schwierigkeit.
const ENEMY_EXTRA := [
	[],
	[{"name": "Ker", "class": "torpedoschiff", "pos": Vector3(-1100, 0, -2500)}],
	[{"name": "Nyx", "class": "reparaturschiff", "pos": Vector3(450, 0, -3300)},
		{"name": "Ker", "class": "torpedoschiff", "pos": Vector3(-1100, 0, -2500)},
		{"name": "Hydra", "class": "fregatte", "pos": Vector3(0, 0, -2350)}],
]

## Große Schlachten: So viele Schiffe je Seite sind höchstens gleichzeitig im Feld, der Rest springt nach.
const MAX_FIELD := 16
const FLEET_SIZE := [["Klein", 0], ["Groß", 20], ["Riesig", 50]]
const FILLER: Array[String] = ["fregatte", "kreuzer", "torpedoschiff", "fregatte", "reparaturschiff", "kreuzer", "traeger", "fregatte"]
