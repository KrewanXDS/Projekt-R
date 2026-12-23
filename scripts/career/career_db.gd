class_name CareerDB
## Inhalte der Kampagne: Ränge, Missionen, Geschütze und Fertigkeiten. Zum Ausbalancieren nur hier drehen.

## role: kanonier (ein Geschütz), pilot (eigener Jäger), kapitaen (eigenes Schiff), admiral (ganze Schlacht).
## ship: Rolle des Schiffs, auf dem man dient. gun: Eintrag aus GUNS.
const RANKS := [
	{"label": "Kanonier", "role": "kanonier", "ship": "fregatte", "gun": "laser", "post": "Blasterturm auf dem Schiff {schiff}",
		"info": "Du bedienst einen Blasterturm auf einem kleinen Schiff."},
	{"label": "Geschützführer", "role": "kanonier", "ship": "kreuzer", "gun": "kanone", "post": "Geschützturm auf dem Schiff {schiff}",
		"info": "Größeres Schiff, größeres Kaliber: Dir untersteht ein Geschützturm."},
	{"label": "Staffelführer", "role": "pilot", "ship": "traeger", "gun": "", "post": "Jägerstaffel des Mutterschiffs {mutter}",
		"info": "Du fliegst deinen eigenen Jäger und führst eine Staffel."},
	{"label": "Feuerleitoffizier", "role": "kanonier", "ship": "schlachtschiff", "gun": "schwer", "post": "Hauptgeschütz des Mutterschiffs {mutter}",
		"info": "Das Hauptgeschütz des Mutterschiffs hört auf dein Kommando."},
	{"label": "Leutnant", "role": "kapitaen", "ship": "fregatte", "gun": "", "post": "Kommando über das Schiff {schiff}",
		"info": "Dein erstes eigenes Schiff, klein und schnell."},
	{"label": "Korvettenkapitän", "role": "kapitaen", "ship": "torpedo", "gun": "", "post": "Kommando über das Schiff {schiff}",
		"info": "Ein Schiff mit Torpedorohren und größerer Verantwortung."},
	{"label": "Kapitän", "role": "kapitaen", "ship": "kreuzer", "gun": "", "post": "Kommando über das Schiff {schiff}",
		"info": "Ein Kreuzer in der ersten Reihe."},
	{"label": "Kommodore", "role": "admiral", "ship": "traeger", "gun": "", "post": "Kommando über das Mutterschiff {mutter}",
		"info": "Dein eigenes Mutterschiff mit einem kleinen Verband."},
	{"label": "Admiral", "role": "admiral", "ship": "schlachtschiff", "gun": "", "post": "Kommando über die Flotte",
		"info": "Die ganze Flotte hört auf dich."},
]
const ROLE_LABEL := {"kanonier": "Kanonier in Ego-Perspektive", "pilot": "Jägerpilot in Ego-Perspektive", "kapitaen": "Eigenes Schiff unter dem Mutterschiff", "admiral": "Kommando über die ganze Schlacht"}

## Geschütze des Kanoniers. reload: Sekunden je Schuss, heat: Hitze je Schuss, cool: Abkühlung je Sekunde.
const GUNS := {
	"laser": {"label": "Blasterturm", "mount": "laser", "dmg": 30.0, "reload": 0.13, "heat": 0.042, "cool": 0.34, "speed": 2300.0, "size": 1.1, "splash": 0.0,
		"barrels": 2, "bore": 0.11, "special": "Schnellfeuer", "special_info": "Sechs Sekunden doppelte Feuerrate ohne Hitze", "special_cd": 28.0},
	"kanone": {"label": "Geschützturm", "mount": "kanone", "dmg": 270.0, "reload": 0.95, "heat": 0.19, "cool": 0.17, "speed": 2000.0, "size": 2.6, "splash": 45.0,
		"barrels": 3, "bore": 0.2, "special": "Panzerbrecher", "special_info": "Die nächsten drei Schüsse gehen durch Schilde", "special_cd": 32.0},
	"schwer": {"label": "Hauptgeschütz", "mount": "kanone", "dmg": 820.0, "reload": 2.6, "heat": 0.30, "cool": 0.12, "speed": 2700.0, "size": 4.4, "splash": 80.0,
		"barrels": 2, "bore": 0.36, "special": "Lenktorpedos", "special_info": "Vier Torpedos suchen das markierte Ziel", "special_cd": 36.0},
}
const FIGHTER := {"dmg": 40.0, "reload": 0.12, "heat": 0.03, "cool": 0.32, "speed": 1900.0, "size": 0.8, "hp": 420.0,
	"rockets": 6, "rocket_dmg": 340.0, "wing": 6, "wing_hp": 2.4, "refill": 9.0, "lives": 4}

## Fertigkeiten, je Stufe. Punkte gibt es für gewonnene Missionen.
const SKILLS := {
	"waffen": {"label": "Waffen", "info": "+8 % Schaden je Stufe, für dein Geschütz, deinen Jäger und dein Schiff"},
	"technik": {"label": "Technik", "info": "+8 % Rumpf und Schilde je Stufe, Geschütze kühlen schneller"},
	"fuehrung": {"label": "Führung", "info": "+6 % Schaden und Rumpf der eigenen Begleitschiffe und mehr Verdienste für Befehle"},
}
const SKILL_MAX := 5
const MEDALS: Array[String] = ["", "Bronze", "Silber", "Gold"]
const MEDAL_FROM: Array[int] = [0, 120, 260, 420]       # Verdienste je Mission

## Vorgesetzte, Namen und Geschichte je Fraktion. Die Konföderation besteht aus Robotern, ihre Herrscher sind die
## Menschen, die sie gebaut haben ("Erbauer"). boss meldet sich zu Beginn einer Mission, texte ersetzt Missionstexte.
const SIDES := {
	"republik": {"mutter": "Aegis", "admiral": "Admiralin Talvera", "schiffe": ["Komet", "Hammerfest", "Aegis", "Aegis", "Aurora", "Fackel", "Standhaft", "Vessara", "Aegis"],
		"color": Color(0.70, 0.88, 1.0), "feind": "konfoederation",
		"ask": "Wie heißt du?", "hint": "Nachname",
		"intro": "Menschen und Aliens stehen gemeinsam gegen eine Flotte aus Maschinen. Deine Laufbahn beginnt am kleinsten Geschütz der Flotte.",
		"eject": "Rot Eins ist getroffen! Schleudersitz ausgelöst, wir haben ihn!",
		"ende": "Der Krieg ist vorbei, die Maschinen schweigen. Vom Blasterturm bis auf die Brücke des Mutterschiffs: Diesen Weg ist vor dir noch niemand gegangen.",
		"texte": {
			"minen": "Die Roboter der Konföderation haben das alte Schlachtfeld vermint. Räum uns mit deinem Geschütz den Weg, bevor die Minen unsere Schiffe finden.",
			"schwarm": "Dein erster Einsatz im Cockpit. Ihre Schiffe werden von Robotern geführt, und die zielen gut. Fliege nah heran und schalte die Teile aus, die dir das Mutterschiff nennt. Unter ihren Schilden trifft dich fast nichts.",
			"entscheidung": "Alles, was die Konföderation noch hat, steht am Rand des Schwarzen Lochs. Ihre Erbauer geben nicht auf, solange noch eine Maschine kämpft. Heute endet der Krieg.",
		}, "funk": {}},
	"konfoederation": {"mutter": "Acheron", "admiral": "Großkapitän Drask", "schiffe": ["Eris", "Phobos", "Acheron", "Acheron", "Nyx", "Styx", "Hydra", "Skylla", "Acheron"],
		"color": Color(1.0, 0.72, 0.5), "feind": "republik",
		"ask": "Deine Kennung?", "hint": "zum Beispiel K-7",
		"intro": "Du bist ein Roboter. Menschen haben dich gebaut und regieren die Konföderation, geführt wird ihre Flotte von Maschinen wie dir. Dein Dienst beginnt am kleinsten Geschütz.",
		"eject": "Maschine verloren! Dein Kern ist gesichert, wir laden dich in den nächsten Jäger!",
		"ende": "Der Krieg ist vorbei. Gebaut für einen Blasterturm, führst du jetzt die ganze Flotte. Zum ersten Mal fragen die Erbauer eine Maschine, was als Nächstes geschehen soll.",
		"boss": "Gründer Magnus Kharon", "boss_color": Color(1.0, 0.88, 0.66),
		"texte": {
			"feuertaufe": "Du bist frisch aus der Fertigung. Piraten plündern die Versorgungsroute der Erbauer. Zeig an deinem Blasterturm, wofür du gebaut wurdest, und halte die Jäger fern.",
			"schwarm": "Dein Kern sitzt jetzt in einem Jäger. Fliege nah heran und schalte die Teile aus, die dir das Mutterschiff nennt. Unter ihren Schilden trifft dich fast nichts.",
			"bergung": "Ein Kreuzer treibt mit toten Triebwerken im Trümmerfeld. Beschütze ihn, bis die Reparaturdrohnen den Antrieb geflickt haben.",
			"brueckenschlag": "Für diesen Einsatz braucht das Mutterschiff deinen Kern noch einmal in einem Jäger: Ihre Schlachtlinie muss ohne Brücken und Triebwerke dastehen, wenn unsere Verstärkung kommt.",
			"abgrund": "Eine Forschungsflotte der Erbauer muss am Schwarzen Loch vorbei, mit Menschen an Bord, und sein Sog wird stärker. Bring mindestens drei Schiffe heraus.",
			"letzter_befehl": "Das Mutterschiff ist schwer getroffen und treibt antriebslos. {admiral} startet seinen Kern neu. Halte die Linie, bis die Reaktoren wieder laufen.",
			"uebernahme": "Die Erbauer übergeben dir ein Mutterschiff. Die Einheiten, mit denen du gedient hast, führen jetzt die Schiffe neben dir. Räume das Minenfeld und schlage die Vorhut der {feind}.",
			"entscheidung": "Alles, was die Republik noch hat, steht am Rand des Schwarzen Lochs. Ein Ionensturm zieht auf. Die Erbauer sehen zu. Heute endet der Krieg.",
		},
		"funk": {
			"feuertaufe": "Hier sprechen die Erbauer. Du bist die beste Einheit, die wir je gefertigt haben. Enttäusche uns nicht.",
			"schwarm": "Ein Jäger ist ersetzbar, dein Kern nicht. Bring ihn uns zurück.",
			"erstes_kommando": "Eine Maschine mit eigenem Kommando. Der Rat der Erbauer war dagegen. Ich nicht.",
			"abgrund": "An Bord dieser Schiffe sind Menschen. Meine Leute. Bring sie heim.",
			"uebernahme": "Wir haben dich gebaut, um zu zielen. Heute sollst du entscheiden.",
			"entscheidung": "Beende es. Danach reden wir darüber, was du geworden bist.",
		}},
}

## own und foes: Schiffsrollen, das erste Schiff führt. Die Konföderation und Piraten bringen je Begleiter zwei Schiffe.
## goal: vernichten, halten (time), geleit (need), ziele (das feindliche Führungsschiff).
## edge: Stärke der Gegner, die ersten Missionen sind leichter.
## Gimmicks: wellen, minen, sturm (Abstand), werfer, dock (Sekunden), flucht (Sekunden), frachter, lahm, hilfe, sog.
const MISSIONS := [
	{"id": "feuertaufe", "rank": 0, "edge": 0.48, "title": "Feuertaufe", "terrain": "offen", "planet": "terran", "enemy": "piraten",
		"text": "Piraten plündern die Versorgungsroute. Zeig an deinem Blasterturm, was du gelernt hast, und halte ihnen die Jäger vom Leib.",
		"gimmick": "Angriff in Wellen", "own": ["traeger", "fregatte"], "foes": ["fregatte", "fregatte"], "goal": "vernichten",
		"wellen": [{"t": 60.0, "from": "links", "foes": ["fregatte"], "text": "Zweite Welle von Backbord!"}, {"t": 130.0, "from": "rechts", "foes": ["traeger"], "text": "Ein Träger! Achtung, Jäger im Anflug!"}]},
	{"id": "geleitzug", "rank": 0, "edge": 0.75, "title": "Geleitzug", "terrain": "asteroiden", "planet": "asteroiden", "enemy": "piraten",
		"text": "Vier Frachter mit Nachschub müssen durch das Asteroidenfeld. Mindestens zwei müssen ankommen.",
		"gimmick": "Frachter beschützen", "own": ["kreuzer", "fregatte"], "foes": ["torpedo"], "goal": "geleit", "frachter": 4, "need": 2,
		"wellen": [{"t": 40.0, "from": "links", "foes": ["fregatte"], "text": "Sie kommen aus den Asteroiden!"}, {"t": 95.0, "from": "rechts", "foes": ["torpedo"], "text": "Torpedoboote voraus der Frachter!"}]},
	{"id": "minen", "rank": 1, "title": "Minengürtel", "terrain": "truemmer", "planet": "truemmer", "enemy": "feind",
		"text": "{feind} hat das alte Schlachtfeld vermint. Räum uns mit deinem Geschütz den Weg, bevor die Minen unsere Schiffe finden.",
		"gimmick": "Minen: schießen, bevor ein Schiff hineinfährt", "own": ["traeger", "kreuzer", "fregatte"], "foes": ["kreuzer", "torpedo", "fregatte"], "goal": "vernichten", "minen": 46},
	{"id": "ionensturm", "rank": 1, "title": "Ionensturm", "terrain": "nebel", "planet": "gas", "enemy": "feind",
		"text": "Über dem Gasriesen tobt ein Ionensturm. Jede Front reißt allen Schiffen die Schilde weg, unseren und ihren. Nutze die Sekunden danach.",
		"gimmick": "Ionenfronten löschen alle Schilde", "own": ["schlachtschiff", "kreuzer", "torpedo"], "foes": ["schlachtschiff", "kreuzer", "kreuzer"], "goal": "vernichten", "sturm": 42.0},
	{"id": "schwarm", "rank": 2, "edge": 0.85, "title": "Im Schwarm", "terrain": "offen", "planet": "ozean", "enemy": "feind",
		"text": "Dein erster Einsatz im Cockpit. Fliege nah heran und schalte die Teile aus, die dir das Mutterschiff nennt. Unter ihren Schilden trifft dich fast nichts.",
		"gimmick": "Einzelne Teile auf Befehl ausschalten", "own": ["traeger", "kreuzer", "fregatte"], "foes": ["schlachtschiff", "kreuzer", "fregatte"], "goal": "vernichten"},
	{"id": "werfer", "rank": 2, "edge": 0.75, "title": "Der Schildring", "terrain": "asteroiden", "planet": "eis", "enemy": "feind",
		"text": "Ihr Führungsschiff steckt in einem Schild, den drei Begleiter speisen. Solange auch nur einer lebt, ist es unverwundbar. Kleine Jäger kommen dort hin, wo wir nicht hinkommen.",
		"gimmick": "Führungsschiff ist geschützt, bis die Schildwerfer fallen", "own": ["traeger", "kreuzer", "kreuzer"], "foes": ["schlachtschiff", "kreuzer"], "goal": "ziele", "werfer": 3},
	{"id": "falle", "rank": 3, "title": "Die Falle", "terrain": "truemmer", "planet": "wueste", "enemy": "feind",
		"text": "Es war ein Hinterhalt. Der Sprungantrieb braucht vier Minuten. Halte uns mit dem Hauptgeschütz alles vom Leib, was aus den Trümmern kommt.",
		"gimmick": "Durchhalten, Angriffe von allen Seiten", "own": ["schlachtschiff", "kreuzer", "fregatte"], "foes": ["kreuzer", "fregatte"], "goal": "halten", "time": 240.0,
		"wellen": [{"t": 45.0, "from": "hinten", "foes": ["torpedo", "fregatte"], "text": "Kontakte achteraus! Sie haben uns eingekreist!"},
			{"t": 100.0, "from": "links", "foes": ["kreuzer"], "text": "Kreuzer an Backbord!"}, {"t": 160.0, "from": "rechts", "foes": ["torpedo", "kreuzer"], "text": "Noch mehr, an Steuerbord!"}]},
	{"id": "dock", "rank": 3, "title": "Das Dock", "terrain": "offen", "planet": "vulkan", "enemy": "feind",
		"text": "In diesem Dock liegt ein fast fertiges Großkampfschiff der {feind}. In dreieinhalb Minuten laufen seine Reaktoren. Zerstöre es vorher, danach wird es hässlich.",
		"gimmick": "Schiff im Dock wacht nach Ablauf der Zeit auf", "own": ["schlachtschiff", "kreuzer", "torpedo"], "foes": ["schlachtschiff", "kreuzer", "fregatte"], "goal": "ziele", "dock": 210.0},
	{"id": "erstes_kommando", "rank": 4, "title": "Das erste Kommando", "terrain": "asteroiden", "planet": "asteroiden", "enemy": "piraten",
		"text": "Dein eigenes Schiff, dein erster Befehl: Ein Piratenfürst will sich absetzen. Er darf den Sprungpunkt nicht erreichen.",
		"gimmick": "Ziel flieht nach Ablauf der Zeit", "own": ["traeger", "fregatte", "kreuzer"], "foes": ["kreuzer", "fregatte", "torpedo"], "goal": "ziele", "flucht": 260.0},
	{"id": "bergung", "rank": 4, "title": "Bergung", "terrain": "truemmer", "planet": "truemmer", "enemy": "feind",
		"text": "Ein Kreuzer treibt mit toten Triebwerken im Trümmerfeld. Beschütze ihn, bis seine Mannschaft den Antrieb geflickt hat.",
		"gimmick": "Ein manövrierunfähiges Schiff beschützen", "own": ["schlachtschiff", "fregatte", "kreuzer"], "foes": ["kreuzer", "fregatte"], "goal": "halten", "time": 230.0, "lahm": "kreuzer",
		"wellen": [{"t": 60.0, "from": "links", "foes": ["torpedo", "fregatte"], "text": "Sie wollen den Kreuzer! Schneiden Sie ihnen den Weg ab!"}, {"t": 135.0, "from": "vorn", "foes": ["kreuzer", "torpedo"], "text": "Letzte Welle, sie setzen alles auf eine Karte!"}]},
	{"id": "nebeljagd", "rank": 5, "title": "Nebeljagd", "terrain": "nebel", "planet": "nebel", "enemy": "feind",
		"text": "Ihr Kommandeur versteckt sich im Nebel und wartet auf Verstärkung. Finde ihn, bevor er springt.",
		"gimmick": "Verborgene Feinde, das Ziel flieht", "own": ["traeger", "torpedo", "fregatte", "fregatte"], "foes": ["schlachtschiff", "torpedo", "fregatte"], "goal": "ziele", "flucht": 320.0, "versteckt": true},
	{"id": "brueckenschlag", "rank": 5, "edge": 0.85, "title": "Brückenschlag", "role": "pilot", "terrain": "truemmer", "planet": "gas", "enemy": "feind",
		"text": "Für diesen Einsatz brauchen wir einen Piloten, dem wir vertrauen. Noch einmal ins Cockpit: Ihre Schlachtlinie muss ohne Brücken und Triebwerke dastehen, wenn unsere Verstärkung kommt.",
		"gimmick": "Noch einmal im Jäger, Verstärkung nach drei Minuten", "own": ["traeger", "kreuzer"], "foes": ["schlachtschiff", "schlachtschiff", "torpedo"], "goal": "vernichten",
		"hilfe": [{"t": 180.0, "from": "links", "ships": ["schlachtschiff", "kreuzer"], "text": "Die Verstärkung ist da. Gute Arbeit, Staffel!"}]},
	{"id": "abgrund", "rank": 6, "title": "Am Abgrund", "terrain": "schwarzes_loch", "planet": "schwarzesloch", "enemy": "feind",
		"text": "Eine Forschungsflotte muss am Schwarzen Loch vorbei, und sein Sog wird stärker. Bring mindestens drei Schiffe heraus.",
		"gimmick": "Der Sog wächst, Forschungsschiffe beschützen", "own": ["schlachtschiff", "kreuzer", "hilfe"], "foes": ["kreuzer", "torpedo"], "goal": "geleit", "frachter": 5, "need": 3, "sog": true,
		"wellen": [{"t": 70.0, "from": "vorn", "foes": ["kreuzer", "fregatte"], "text": "Neue Kontakte voraus!"}]},
	{"id": "letzter_befehl", "rank": 6, "title": "Der letzte Befehl", "terrain": "truemmer", "planet": "vulkan", "enemy": "feind",
		"text": "Das Mutterschiff ist schwer getroffen und treibt antriebslos. {admiral} ist verwundet. Halte die Linie, bis die Reaktoren wieder laufen.",
		"gimmick": "Das Mutterschiff ist manövrierunfähig", "own": ["schlachtschiff", "kreuzer", "kreuzer", "hilfe"], "foes": ["schlachtschiff", "fregatte"], "goal": "halten", "time": 260.0, "lahm": "mutter",
		"wellen": [{"t": 70.0, "from": "rechts", "foes": ["torpedo", "torpedo"], "text": "Torpedoschiffe! Sie zielen auf das Mutterschiff!"}, {"t": 150.0, "from": "links", "foes": ["kreuzer", "fregatte"], "text": "Sie drehen noch einmal bei!"}]},
	{"id": "uebernahme", "rank": 7, "title": "Übernahme", "terrain": "asteroiden", "planet": "ozean", "enemy": "feind",
		"text": "Du hast das Kommando. Deine alten Kameraden führen jetzt die Schiffe neben dir. Räume das Minenfeld und schlage die Vorhut der {feind}.",
		"gimmick": "Minenfeld, du befehligst den ganzen Verband", "own": ["traeger", "kreuzer", "fregatte", "torpedo", "hilfe"], "foes": ["schlachtschiff", "kreuzer", "fregatte", "torpedo"], "goal": "vernichten", "minen": 30},
	{"id": "zwei_fronten", "rank": 7, "title": "Zwei Fronten", "terrain": "nebel", "planet": "eis", "enemy": "feind",
		"text": "Vor dir die Hauptmacht, und unsere Aufklärung verliert ständig Kontakte im Rücken. Halte eine Reserve bereit.",
		"gimmick": "Angriff in den Rücken", "own": ["traeger", "kreuzer", "kreuzer", "fregatte", "torpedo"], "foes": ["schlachtschiff", "kreuzer", "fregatte"], "goal": "vernichten",
		"wellen": [{"t": 90.0, "from": "hinten", "foes": ["kreuzer", "torpedo"], "text": "Feind im Rücken! Sie sind durch den Nebel gekommen!"}]},
	{"id": "belagerung", "rank": 8, "title": "Die Belagerung", "terrain": "truemmer", "planet": "vulkan", "enemy": "feind",
		"text": "Die Werften der {feind}. Im Dock liegt ihr neues Flaggschiff, geschützt von drei Schildwerfern. In fünf Minuten läuft es aus.",
		"gimmick": "Dock und Schildring zugleich", "own": ["schlachtschiff", "kreuzer", "torpedo", "fregatte", "hilfe", "kreuzer"], "foes": ["schlachtschiff", "kreuzer", "kreuzer", "fregatte"], "goal": "ziele", "werfer": 3, "dock": 300.0},
	{"id": "entscheidung", "rank": 8, "title": "Die Entscheidung", "terrain": "schwarzes_loch", "planet": "schwarzesloch", "enemy": "feind",
		"text": "Alles, was {feind} noch hat, steht am Rand des Schwarzen Lochs. Ein Ionensturm zieht auf. Heute endet der Krieg.",
		"gimmick": "Ionensturm, wachsender Sog, Verstärkung auf beiden Seiten", "own": ["schlachtschiff", "traeger", "kreuzer", "kreuzer", "torpedo", "hilfe", "fregatte"],
		"foes": ["schlachtschiff", "kreuzer", "kreuzer", "torpedo", "traeger", "fregatte"], "goal": "vernichten", "sturm": 60.0, "sog": true,
		"wellen": [{"t": 120.0, "from": "rechts", "foes": ["schlachtschiff", "kreuzer"], "text": "Ihre Reserve springt ein!"}],
		"hilfe": [{"t": 200.0, "from": "links", "ships": ["schlachtschiff", "kreuzer", "fregatte"], "text": "Hier spricht die Dritte Flotte. Sie sehen aus, als könnten Sie Hilfe brauchen."}]},
]
## Wohin die Befehle des Mutterschiffs zielen, für Piloten und Kanoniere.
const PART_TEXT := {
	"triebwerk": "Zerstören Sie ein Triebwerk der {ziel}. Ohne Antrieb entkommt sie uns nicht.",
	"kanone": "Die Geschütztürme der {ziel} machen uns zu schaffen. Schalten Sie einen aus.",
	"laser": "Nehmen Sie der {ziel} die Blastertürme.",
	"schild": "Schildgenerator der {ziel} ausschalten!",
	"bruecke": "Treffen Sie die Brücke der {ziel}! Dann kämpft sie führungslos.",
	"torpedo": "Die {ziel} lädt Torpedos. Zerstören Sie die Rohre!",
	"hangar": "Der Hangar der {ziel} muss weg, bevor die nächste Staffel startet.",
	"reaktor": "Der Reaktor der {ziel} liegt frei. Feuer!",
}


## Wandelt Rollen in Schiffseinträge um. Schwarmfraktionen bringen je Begleiter zwei Schiffe.
static func fleet(roles: Array, faction: String, prefix: String, first_id: int, double_first := false) -> Array:
	var out := []
	var swarm: bool = ShipDB.FACTIONS[faction].form == "konfoederation"
	for i in roles.size():
		for k in (2 if swarm and (i > 0 or double_first) else 1):
			var id := first_id + out.size()
			out.append({"id": id, "name": "%s %d" % [prefix, out.size() + 1], "class": ShipDB.class_of(faction, roles[i]), "captain": "", "hull": 1.0, "pos": Vector3.ZERO})
	return out
