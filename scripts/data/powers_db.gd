class_name PowersDB
## Die kleineren Mächte der Galaxie: ein Heimatsystem, eine Wachflotte und etwas, das sie ihren Freunden bieten.
## Farben und Schiffe stehen in ShipDB.FACTIONS. Zum Ausbalancieren nur hier drehen.

const COUNT: Array[int] = [3, 4, 5]                 # je Kartengröße
const TRUCE_TURNS := 6                              # Dauer eines Waffenstillstands
const GIFT := 100.0
const GIFT_EVERY := 3                               # Runden zwischen zwei Geschenken an dieselbe Macht
const TRADE_VALUE := 5.0                            # ab dieser Beziehung handeln sie
const ALLY_VALUE := 55.0                            # ab dieser Beziehung verbünden sie sich
const ALLY_LEAVE := 20.0                            # darunter verlassen sie das Bündnis
const ALLY_TRADE_TURNS := 4                         # so lange muss der Handel vorher laufen
const HELP_EVERY := 10                              # Runden zwischen zwei Bitten um Verstärkung
const HELP_ROLES: Array[String] = ["kreuzer", "fregatte"]
const GUARD_EVERY := 4                              # so oft ersetzt die Wachflotte ein Schiff
const EMPIRE_TRADE := {"base": 30.0, "system": 3.0}  # Credits je Runde beim Handel zweier Reiche, system zählt fürs kleinere

## planet: Art des Heimatsystems, building steht dort. lean: Beziehung zu Beginn. guard: Rollen der Wachflotte.
## trade: Ertrag des Handels je Runde, perks: Vorteile im Bündnis wie bei GalaxyDB.SPECIALS, recruit: alle so viele Runden ein Schiff.
## lines: Worte des Oberhaupts, fremd gilt, wenn sie mit dem Gegner verbündet sind.
const POWERS := {
	"liga": {
		"home": "Orsa", "planet": "gas", "building": "handel", "text": "Reiche Händler, die an allen Kriegen verdienen und in keinem kämpfen wollen.",
		"lean": {"republik": 5.0, "konfoederation": 5.0}, "trade": {"credits": 70.0}, "perks": {"credits": 0.10}, "perk_text": "+10 % Credits",
		"guard": ["kreuzer", "fregatte", "fregatte", "torpedo", "fregatte"],
		"names": ["Goldwaage", "Dukaten", "Kontor", "Zinseszins", "Handschlag", "Zollfrei", "Glückspfennig", "Freibrief"],
		"ruler": {"name": "Prinzipalin Yara Onassi", "title": "Vorsitzende des Handelsrats", "lines": {
			"frieden": "Guten Tag. Wollt ihr kaufen, verkaufen oder nur drohen? Zwei davon kosten extra.",
			"handel": "Unsere Frachter sind unterwegs. So sieht Vertrauen aus.", "buendnis": "Eure Kriege sind schlecht fürs Geschäft. Also sorgen wir dafür, dass ihr sie gewinnt.",
			"krieg": "Ihr habt soeben jede Kreditlinie in diesem Sektor verloren.", "fremd": "Wir haben anderswo unterschrieben. Nichts Persönliches."}}},
	"konklave": {
		"home": "Selka", "planet": "eis", "building": "labor", "text": "Selkanische Gelehrte, die alles Wissen sammeln und Maschinen misstrauen.",
		"lean": {"republik": 12.0, "konfoederation": -8.0}, "trade": {"forschung": 45.0}, "perks": {"forschung": 0.10, "schilde": 0.05}, "perk_text": "+10 % Forschung, +5 % Schilde",
		"guard": ["kreuzer", "hilfe", "fregatte", "torpedo"],
		"names": ["Stille", "Erkenntnis", "Siebtes Siegel", "Ferne Stimme", "Innere Ruhe", "Lichtlehre", "Vermächtnis", "Horizont"],
		"ruler": {"name": "Seherin Uluvai", "title": "Älteste des Konklaves", "lines": {
			"frieden": "Wir haben euer Kommen berechnet. Euer Anliegen noch nicht.",
			"handel": "Wissen wird mehr, wenn man es teilt. Vergesst das nicht.", "buendnis": "Wir sehen einen Weg, auf dem ihr siegt. Wir gehen ihn mit.",
			"krieg": "Auch diesen Ausgang haben wir gesehen. Er gefällt euch nicht.", "fremd": "Unser Weg führt an der Seite anderer. Kehrt um, solange ihr könnt."}}},
	"clans": {
		"home": "Dhar", "planet": "vulkan", "building": "mine", "text": "Stolze Thurr, die seit Generationen im Fels graben. Sie achten Stärke und halten ihr Wort.",
		"lean": {"republik": -2.0, "konfoederation": 6.0}, "trade": {"metall": 80.0}, "perks": {"metall": 0.10, "waffen": 0.04}, "perk_text": "+10 % Metall, +4 % Waffenschaden",
		"guard": ["kreuzer", "fregatte", "fregatte", "torpedo", "fregatte", "fregatte", "kreuzer", "fregatte"],
		"names": ["Hammerschlag", "Tiefer Stollen", "Eisenherz", "Schlacke", "Amboss", "Grubenlicht", "Felsbrecher", "Funkenflug"],
		"ruler": {"name": "Clanvater Brok Durran", "title": "Thurr, Sprecher der sieben Clans", "lines": {
			"frieden": "Redet laut und kurz. Der Hochofen wartet nicht.",
			"handel": "Euer Geld ist gut, unser Erz ist besser. So bleibt es.", "buendnis": "Wer uns die Hand gibt, bekommt auch die Faust gegen seine Feinde.",
			"krieg": "Kommt nur. Im Berg ist Platz für eure Gräber.", "fremd": "Die Clans haben ihr Wort gegeben. Nicht euch."}}},
	"gilde": {
		"home": "Tarsis", "planet": "asteroiden", "building": "werft", "text": "Schiffbauer, deren Pläne älter sind als beide Reiche.",
		"lean": {"republik": 2.0, "konfoederation": 6.0}, "trade": {"credits": 30.0, "metall": 40.0}, "perks": {"werft": 0.20}, "perk_text": "20 % schnellerer Schiffbau",
		"guard": ["kreuzer", "kreuzer", "torpedo", "fregatte", "fregatte", "fregatte", "hilfe"],
		"names": ["Kiellegung", "Helling", "Meisterstück", "Nietenblech", "Richtfest", "Zirkel", "Lotrecht", "Probefahrt"],
		"ruler": {"name": "Gildemeister Ansgar Holt", "title": "Hüter der alten Baupläne", "lines": {
			"frieden": "Eure Schiffe haben krumme Nähte. Ich wollte es nur gesagt haben.",
			"handel": "Ihr liefert pünktlich. Das kann man nicht von jedem sagen.", "buendnis": "Bringt eure Pläne mit. Wir zeichnen sie neu, diesmal richtig.",
			"krieg": "Wir wissen genau, wo eure Schiffe brechen. Wir haben sie entworfen.", "fremd": "Unsere Docks sind belegt. Von jemandem, der zuerst gefragt hat."}}},
	"nomaden": {
		"home": "Sahr", "planet": "nebel", "building": "siedlung", "text": "Eine wandernde Flotte ohne Planeten. Niemand kennt die alten Routen besser.",
		"lean": {"republik": 6.0, "konfoederation": 0.0}, "trade": {"credits": 35.0, "forschung": 20.0}, "perks": {"tempo": 0.10}, "recruit": 6,
		"perk_text": "Flotten kommen 10 % weiter, alle 6 Runden ein Schiff mit Freiwilligen",
		"guard": ["fregatte", "fregatte", "torpedo", "traeger", "fregatte"],
		"names": ["Wanderer", "Sternstaub", "Letzte Karawane", "Fernweh", "Zugvogel", "Heimatlos", "Lagerfeuer", "Rückenwind"],
		"ruler": {"name": "Wegfinder Ilyas Sahr", "title": "Anführer der Karawane", "lines": {
			"frieden": "Setzt euch ans Feuer. Fremde sind nur Freunde ohne Geschichte.",
			"handel": "Eure Lichter weisen uns den Weg, unsere Karten euch.", "buendnis": "Die Karawane fliegt mit euch. Bis zum letzten Stern.",
			"krieg": "Ihr könnt uns nicht finden. Wir euch schon.", "fremd": "Wir ziehen gerade mit anderen. Der Weg kreuzt sich vielleicht wieder."}}},
}
