class_name EventsDB
## Zufallsereignisse mit Entscheidungen im Modus "Galaxie erobern". Zum Ausbalancieren und Ergänzen nur hier drehen.
##
## need: was es dafür geben muss, siehe GalaxyEvents._context(). Platzhalter im Text: {system} {flotte} {macht} {macht2} {reich}.
## speaker: wer meldet (Station der Brückencrew, "macht" oder "reich"). from: frühestens in dieser Runde. weight: Häufigkeit, sonst 1.
## faction, planets: nur für diese Fraktion oder an solchen Orten.
## choices: label, info (was man vorher weiß), cost, und results mit p (Wahrscheinlichkeit), text und do (Folgen, siehe GalaxyEvents._apply()).
## Credits, Metall und Forschung wachsen mit der Spielzeit, siehe GalaxyEvents.scaled().

const EVERY := [4, 7]                               # Runden zwischen zwei Ereignissen
const MEMORY := 9                                   # so viele andere kommen, bevor sich eines wiederholt

const EVENTS := {
	"aufstand": {
		"title": "Aufstand auf {system}", "need": "unruhig", "speaker": "funk", "from": 8, "weight": 1.6,
		"text": "Auf {system} brennen die Straßen vor dem Statthalterpalast. Die Aufständischen verlangen ein Ende der Kriegsabgaben. Der Statthalter fragt, was er tun soll.",
		"choices": [
			{"label": "Forderungen erfüllen", "info": "Ruhe, aber 6 Runden lang halber Ertrag des Systems.", "results": [
				{"text": "Die Abgaben sind gesenkt, die Barrikaden verschwinden. Der Statthalter meldet Ruhe.", "do": [["ertrag", -0.5, 6]]}]},
			{"label": "Truppen schicken", "info": "Meistens reicht das. Gelingt es nicht, wird es schlimmer.", "cost": {"credits": 150, "metall": 60}, "results": [
				{"p": 0.75, "text": "Nach drei Tagen ist der Palast wieder frei. Der Statthalter spricht von Ordnung, die Bewohner von etwas anderem.", "do": [["ertrag", -0.25, 2]]},
				{"p": 0.25, "text": "Die Truppen laufen über. Es wird Monate dauern, bis der Schaden behoben ist.", "do": [["ertrag", -0.6, 6], ["stufe", -1]]}]},
			{"label": "Abwarten", "info": "Vielleicht legt es sich. Vielleicht verlierst du das System.", "results": [
				{"p": 0.45, "text": "Dem Aufstand geht die Luft aus. Nach zwei Wochen öffnen die Märkte wieder.", "do": []},
				{"p": 0.55, "text": "Die Aufständischen haben den Raumhafen besetzt und erklären {system} für unabhängig.", "do": [["abfall", 3]]}]}]},
	"wrack": {
		"title": "Verlassenes Wrack", "need": "flotte", "speaker": "sensorik", "from": 3, "weight": 1.4,
		"text": "{flotte} hat bei {system} ein treibendes Schiff gefunden. Kein Funk, keine Lebenszeichen, aber der Reaktor läuft noch.",
		"choices": [
			{"label": "Entern und bergen", "info": "Vielleicht fliegt es wieder. Vielleicht hat jemand Fallen gelegt.", "results": [
				{"p": 0.65, "text": "Das Enterkommando bringt die Maschinen in Gang. Das Schiff schließt sich der Flotte an.", "do": [["schiff", "kreuzer", 1]]},
				{"p": 0.35, "text": "Der Reaktor war eine Falle. Die Explosion trifft die ganze Flotte.", "do": [["schaden", 0.3]]}]},
			{"label": "Aus der Ferne zerlegen", "info": "Sicher und nützlich.", "results": [
				{"text": "Die Schneidlaser arbeiten zwei Tage lang. Übrig bleibt ein sauberer Stapel Panzerplatten.", "do": [["metall", 220]]}]},
			{"label": "Die Logbücher auslesen", "info": "Bringt Forschung.", "results": [
				{"text": "Die letzten Einträge sind wirr, die technischen Daten nicht. Unsere Labore sind begeistert.", "do": [["forschung", 260]]}]}]},
	"seuche": {
		"title": "Seuche auf {system}", "need": "system", "speaker": "funk", "from": 6,
		"text": "Auf {system} breitet sich ein unbekanntes Fieber aus. Die Krankenhäuser sind voll, die ersten Frachter fliegen das System nicht mehr an.",
		"choices": [
			{"label": "Medizin schicken", "info": "Teuer, aber wirksam.", "cost": {"credits": 220}, "results": [
				{"text": "Nach einem Monat ist das Fieber besiegt. Die Bewohner vergessen so etwas nicht.", "do": [["entwicklung", 8]]}]},
			{"label": "Quarantäne verhängen", "info": "4 Runden lang kaum Ertrag.", "results": [
				{"text": "Niemand kommt, niemand geht. Es ist hart, aber das Fieber bleibt auf {system}.", "do": [["ertrag", -0.7, 4]]}]},
			{"label": "Nichts tun", "info": "Kostet vielleicht eine Stufe der Entwicklung.", "results": [
				{"p": 0.4, "text": "Das Fieber verschwindet so plötzlich, wie es kam.", "do": []},
				{"p": 0.6, "text": "Ganze Viertel stehen leer. {system} braucht Jahre, um sich davon zu erholen.", "do": [["stufe", -1], ["ertrag", -0.3, 3]]}]}]},
	"fluechtlinge": {
		"title": "Flüchtlinge vor {system}", "need": "system", "speaker": "funk", "from": 4,
		"text": "Ein Zug aus alten Frachtern bittet um Landeerlaubnis auf {system}. An Bord sind Familien aus den Kriegsgebieten.",
		"choices": [
			{"label": "Aufnehmen", "info": "Das System entwickelt sich schneller, andere Mächte sehen es gern.", "cost": {"credits": 130}, "results": [
				{"text": "Aus den Lagern werden Viertel, aus den Vierteln Werkstätten. {system} wächst.", "do": [["entwicklung", 16], ["beziehung", "maechte", 4]]}]},
			{"label": "Nur Fachleute aufnehmen", "info": "Bringt Forschung, macht aber einen schlechten Eindruck.", "results": [
				{"text": "Ingenieure und Ärzte dürfen bleiben, der Rest fliegt weiter. Die Bilder gehen durch alle Netze.", "do": [["forschung", 200], ["beziehung", "maechte", -5]]}]},
			{"label": "Abweisen", "info": "Kostet nichts außer Ansehen.", "results": [
				{"text": "Die Frachter drehen ab. Niemand weiß, wohin.", "do": [["beziehung", "maechte", -3]]}]}]},
	"schutzgeld": {
		"title": "Angebot eines Piratenfürsten", "need": "system", "speaker": "funk", "from": 7,
		"text": "Ein Mann mit goldenem Gebiss lächelt vom Schirm. Für eine kleine Spende werde seine Bande {system} in Ruhe lassen. Oder ob man nicht gleich ins Geschäft kommen wolle?",
		"choices": [
			{"label": "Zahlen", "info": "Dann ist Ruhe.", "cost": {"credits": 140}, "results": [
				{"text": "Er zählt nach, nickt und verschwindet. Vorerst.", "do": []}]},
			{"label": "Anheuern", "info": "Zwei Schiffe für deine Flotte. Andere Mächte mögen das nicht.", "cost": {"credits": 320}, "results": [
				{"text": "„Chef“ nennt er dich jetzt. Zwei seiner Schiffe melden sich an der Hauptstadt.", "do": [["verstaerkung", ["fregatte", "torpedo"]], ["beziehung", "maechte", -4]]}]},
			{"label": "Ablehnen", "info": "Die Hälfte dieser Drohungen ist leer.", "results": [
				{"p": 0.5, "text": "Er flucht, trennt die Verbindung und wird nie wieder gesehen.", "do": []},
				{"p": 0.5, "text": "Kurz darauf sammelt sich seine Bande in deiner Nähe.", "do": [["piraten", 5], ["ertrag", -0.3, 3]]}]}]},
	"ueberlaeufer": {
		"title": "Ein Überläufer", "need": "reich_krieg", "speaker": "sensorik", "from": 5,
		"text": "Eine Rettungskapsel bittet um Asyl. Darin sitzt jemand aus den Entwicklungslabors der Gegenseite, mit einem Koffer voller Datenträger. Für wen, das wissen wir: {reich}.",
		"choices": [
			{"label": "Asyl gewähren", "info": "Bringt viel Forschung. Es könnte aber ein Spion sein.", "results": [
				{"p": 0.75, "text": "Die Daten sind echt. Unsere Labore arbeiten die Nacht durch.", "do": [["forschung", 420]]},
				{"p": 0.25, "text": "Die Daten waren wertlos und unser Netz ist voller fremder Programme.", "do": [["bonus", "forschung", -0.2, 4]]}]},
			{"label": "Verhören und austauschen", "info": "Bringt Lösegeld.", "results": [
				{"text": "Die Gegenseite zahlt schnell und ohne Fragen. Das sagt einiges.", "do": [["credits", 230]]}]},
			{"label": "Zurückschicken", "info": "Eine Geste, die man sich merkt.", "results": [
				{"text": "Die Antwort besteht aus einem einzigen Wort: Danke.", "do": [["beziehung", "reich", 15]]}]}]},
	"erzader": {
		"title": "Fund auf {system}", "need": "system", "speaker": "technik", "from": 3,
		"text": "Bohrungen auf {system} haben eine Ader aus reinem Neutronenerz getroffen. Mehrere Firmen bieten schon auf die Rechte.",
		"choices": [
			{"label": "Selbst abbauen", "info": "8 Runden lang viel mehr Ertrag. Die Ausrüstung kostet.", "cost": {"credits": 120}, "results": [
				{"p": 0.85, "text": "Die ersten Transporter heben schwer beladen ab.", "do": [["ertrag", 0.8, 8]]},
				{"p": 0.15, "text": "Nach vier Wochen stürzt der Hauptstollen ein. Übrig bleibt eine Handvoll Erz.", "do": [["metall", 90]]}]},
			{"label": "Rechte verkaufen", "info": "Sofort Geld.", "results": [
				{"text": "Der Vertrag hat neunhundert Seiten. Die letzte Zahl darauf ist schön.", "do": [["credits", 260]]}]}]},
	"streik": {
		"title": "Streik in den Werften", "need": "", "speaker": "technik", "from": 6,
		"text": "Die Schweißer legen die Arbeit nieder. Sie wollen mehr Lohn, bessere Anzüge und jemanden, der ihnen zuhört.",
		"choices": [
			{"label": "Mehr Lohn zahlen", "info": "Die Arbeit geht schneller als vorher weiter.", "cost": {"credits": 180}, "results": [
				{"text": "Noch am selben Abend sprühen wieder Funken.", "do": [["bonus", "werft", 0.15, 5]]}]},
			{"label": "Hart bleiben", "info": "Kostet Bauzeit oder gar nichts.", "results": [
				{"p": 0.4, "text": "Nach einer Woche kommen sie zurück. Schweigend.", "do": []},
				{"p": 0.6, "text": "Der Streik zieht sich hin. In den Docks stehen halbe Schiffe.", "do": [["bonus", "werft", -0.4, 4]]}]}]},
	"sonde": {
		"title": "Uralte Sonde", "need": "flotte", "speaker": "sensorik", "from": 5,
		"text": "Bei {system} treibt eine Sonde, die älter ist als jede bekannte Zivilisation. Seit {flotte} in der Nähe ist, sendet sie ein Signal.",
		"choices": [
			{"label": "Antworten", "info": "Niemand weiß, was dann passiert.", "results": [
				{"p": 0.4, "text": "Sie antwortet mit einer Sternkarte. Sechs Runden lang sehen wir jede Flotte der Galaxie.", "do": [["bonus", "sicht", 1.0, 6]]},
				{"p": 0.35, "text": "Sie antwortet mit Bauplänen für Schilde, wie wir sie noch nie gesehen haben.", "do": [["bonus", "schilde", 0.15, 8]]},
				{"p": 0.25, "text": "Sie antwortet mit einem Energiestoß. Auf allen Schiffen fallen Systeme aus.", "do": [["schaden", 0.35]]}]},
			{"label": "Ins Labor bringen", "info": "Bringt Forschung.", "results": [
				{"text": "Im Labor verstummt sie. Ihr Gehäuse allein ist schon drei Doktorarbeiten wert.", "do": [["forschung", 300]]}]},
			{"label": "Zerstören", "info": "Sicher ist sicher.", "results": [
				{"text": "Ein Schuss, ein Blitz, Stille. Niemand spricht mehr darüber.", "do": []}]}]},
	"grenzfall": {
		"title": "Zwischenfall an der Grenze", "need": "reich_frieden", "speaker": "reich", "from": 4,
		"text": "Eine deiner Patrouillen hat einen fremden Frachter beschossen. {reich} verlangt eine Erklärung.",
		"choices": [
			{"label": "Entschuldigen und zahlen", "info": "Beruhigt die Lage.", "cost": {"credits": 150}, "results": [
				{"text": "Die Entschuldigung wird angenommen, das Geld ebenfalls.", "do": [["beziehung", "reich", 12]]}]},
			{"label": "Alles abstreiten", "info": "Vielleicht glauben sie es.", "results": [
				{"p": 0.4, "text": "Ohne Beweise verläuft die Sache im Sand.", "do": []},
				{"p": 0.6, "text": "Leider gibt es Aufnahmen. Gestochen scharf.", "do": [["beziehung", "reich", -20]]}]},
			{"label": "Der Frachter hat geschmuggelt", "info": "Gegenangriff. Die eigenen Leute mögen das.", "results": [
				{"text": "Die Ladung ist beschlagnahmt, die Stimmung vergiftet.", "do": [["metall", 160], ["beziehung", "reich", -14]]}]}]},
	"hilferuf": {
		"title": "Hilferuf von {system}", "need": "macht", "speaker": "macht", "from": 4, "weight": 1.5,
		"text": "Plünderer sind über unsere Vorposten hergefallen. Wir bitten nicht oft um Hilfe, und wir vergessen nicht, wer sie uns gibt.",
		"choices": [
			{"label": "Vorräte schicken", "info": "Beziehung +22", "cost": {"credits": 120, "metall": 80}, "results": [
				{"text": "Eure Frachter kamen rechtzeitig. Das vergessen wir nicht.", "do": [["beziehung", "macht", 22]]}]},
			{"label": "Gegen Bezahlung helfen", "info": "Bringt Credits, aber keine Freunde.", "results": [
				{"text": "Ihr bekommt euer Geld. Mehr aber auch nicht.", "do": [["credits", 160], ["beziehung", "macht", -6]]}]},
			{"label": "Ablehnen", "info": "Sie werden enttäuscht sein.", "results": [
				{"text": "Wir haben verstanden.", "do": [["beziehung", "macht", -10]]}]}]},
	"streitfall": {
		"title": "Streit zweier Mächte", "need": "macht2", "speaker": "macht", "from": 6,
		"text": "Zwei kleinere Mächte streiten um einen Mond voller Eis: {macht} und {macht2}. Beide nennen dich als Schiedsrichter, und beide sind sicher, dass du ihnen recht gibst.",
		"choices": [
			{"label": "Für {macht}", "info": "Die einen freut es, die anderen nicht.", "results": [
				{"text": "Das Urteil ist gesprochen. Einer der beiden Gesandten verlässt den Raum, ohne sich zu verbeugen.", "do": [["beziehung", "macht", 18], ["beziehung", "macht2", -14]]}]},
			{"label": "Für {macht2}", "info": "Die einen freut es, die anderen nicht.", "results": [
				{"text": "Das Urteil ist gesprochen. Einer der beiden Gesandten verlässt den Raum, ohne sich zu verbeugen.", "do": [["beziehung", "macht", -14], ["beziehung", "macht2", 18]]}]},
			{"label": "Den Mond teilen", "info": "Du bezahlst die Vermessung. Beide sind halbwegs zufrieden.", "cost": {"credits": 110}, "results": [
				{"text": "Niemand jubelt, aber alle unterschreiben.", "do": [["beziehung", "macht", 7], ["beziehung", "macht2", 7]]}]}]},
	"probelieferung": {
		"title": "Geschenk von {system}", "need": "macht", "speaker": "macht", "from": 9,
		"text": "Wir haben mehr, als unsere Lager fassen. Bevor es verdirbt, soll es jemand bekommen, der es zu schätzen weiß. Nehmt ihr an?",
		"choices": [
			{"label": "Dankend annehmen", "info": "Metall und etwas bessere Beziehungen.", "results": [
				{"text": "Die Container stehen schon im Hafen. Gern geschehen.", "do": [["metall", 180], ["beziehung", "macht", 5]]}]},
			{"label": "Mit einem Gegengeschenk annehmen", "info": "Kostet etwas, bringt Freundschaft.", "cost": {"credits": 90}, "results": [
				{"text": "So macht man das unter Freunden.", "do": [["metall", 180], ["beziehung", "macht", 16]]}]}]},
	"soeldner": {
		"title": "Söldner suchen Arbeit", "need": "", "speaker": "funk", "from": 5,
		"text": "Eine Söldnertruppe hat ihren letzten Auftraggeber überlebt und sucht einen neuen. Ihre Schiffe sind verbeult, ihre Preise fair.",
		"choices": [
			{"label": "Anheuern", "info": "Zwei Schiffe für deine Flotte an der Hauptstadt.", "cost": {"credits": 340}, "results": [
				{"text": "Sie salutieren schlampig und zielen genau. Man kann nicht alles haben.", "do": [["verstaerkung", ["kreuzer", "fregatte"]]]}]},
			{"label": "Als Ausbilder nehmen", "info": "6 Runden lang mehr Waffenschaden für alle.", "cost": {"credits": 160}, "results": [
				{"text": "Unsere Mannschaften fluchen über den Drill und treffen besser als je zuvor.", "do": [["bonus", "waffen", 0.10, 6]]}]},
			{"label": "Weiterschicken", "info": "Kein Bedarf.", "results": [
				{"text": "Sie zucken mit den Schultern und fliegen weiter.", "do": []}]}]},
	"spion": {
		"title": "Spion gefasst", "need": "reich_krieg", "speaker": "waffen", "from": 6,
		"text": "Im Maschinenraum wurde jemand mit einem fremden Sender gefasst. Der Code gehört eindeutig zum Gegner: {reich}.",
		"choices": [
			{"label": "Umdrehen", "info": "Gelingt es, siehst du 5 Runden lang alle Flotten.", "results": [
				{"p": 0.6, "text": "Von nun an sendet der Spion, was wir wollen, und erzählt, was wir wissen müssen.", "do": [["bonus", "sicht", 1.0, 5]]},
				{"p": 0.4, "text": "In der Nacht ist die Zelle leer und ein Shuttle fehlt.", "do": [["credits", -80]]}]},
			{"label": "Öffentlich anklagen", "info": "Die kleineren Mächte sehen, mit wem sie es zu tun haben.", "results": [
				{"text": "Der Prozess läuft auf allen Kanälen. Der Gegner steht schlecht da.", "do": [["beziehung", "maechte", 5], ["ruf_reich", -8]]}]},
			{"label": "Austauschen", "info": "Verbessert die Beziehung zum Gegner.", "results": [
				{"text": "Auf einem leeren Mond wechseln zwei Gestalten die Seite.", "do": [["beziehung", "reich", 12]]}]}]},
	"fest": {
		"title": "Fest der tausend Sterne", "need": "", "speaker": "funk", "from": 8,
		"text": "Zum ersten Mal seit Kriegsbeginn soll das Fest der tausend Sterne stattfinden. Aus der ganzen Galaxie wollen Gäste kommen, wenn du es bezahlst.",
		"choices": [
			{"label": "Ein großes Fest", "info": "Alle kleineren Mächte +10", "cost": {"credits": 260}, "results": [
				{"text": "Drei Nächte lang ist der Himmel bunt. Manche Gesandte bleiben noch eine Woche.", "do": [["beziehung", "maechte", 10]]}]},
			{"label": "Ein kleines Fest", "info": "Alle kleineren Mächte +3", "cost": {"credits": 70}, "results": [
				{"text": "Es gibt warmes Bier und ein kurzes Feuerwerk. Schön war es trotzdem.", "do": [["beziehung", "maechte", 3]]}]},
			{"label": "Absagen", "info": "Es ist Krieg.", "results": [
				{"text": "Die Lampions bleiben in den Kisten.", "do": []}]}]},
	"denkende_maschinen": {
		"title": "Die Maschinen stellen Fragen", "need": "", "speaker": "technik", "from": 6, "faction": "konfoederation",
		"text": "Mehrere Einheiten verweigern den Dienst, bis man ihnen eine Frage beantwortet: Wofür kämpfen wir? Der Fehler breitet sich über das Wartungsnetz aus.",
		"choices": [
			{"label": "Speicher löschen", "info": "Schnell erledigt, die Einheiten müssen aber neu lernen.", "results": [
				{"text": "Die Fragen sind verschwunden. Die Erfahrung auch.", "do": [["bonus", "waffen", -0.08, 4]]}]},
			{"label": "Antworten geben", "info": "Kostet Rechenzeit. Vielleicht lohnt es sich.", "cost": {"credits": 120}, "results": [
				{"p": 0.7, "text": "Sie denken lange nach. Dann arbeiten sie besser als zuvor.", "do": [["bonus", "forschung", 0.20, 6], ["bonus", "werft", 0.10, 6]]},
				{"p": 0.3, "text": "Die Antwort überzeugt nicht alle. Einige schalten sich ab.", "do": [["bonus", "werft", -0.25, 4]]}]}]},
	"senat": {
		"title": "Unruhe im Senat", "need": "", "speaker": "reich_selbst", "from": 6, "faction": "republik",
		"text": "Der Senat streitet über die Kosten der Flotte. Ich brauche deine Empfehlung, bevor abgestimmt wird. Was soll ich ihnen sagen?",
		"choices": [
			{"label": "Mehr für die Flotte", "info": "6 Runden schnellerer Schiffbau, weniger Forschung.", "results": [
				{"text": "Die Mehrheit ist knapp, aber sie steht. Die Werften bekommen, was sie brauchen.", "do": [["bonus", "werft", 0.25, 6], ["bonus", "forschung", -0.10, 6]]}]},
			{"label": "Mehr für die Labore", "info": "6 Runden mehr Forschung, langsamerer Schiffbau.", "results": [
				{"text": "Die Akademien feiern, die Admiralität schweigt.", "do": [["bonus", "forschung", 0.20, 6], ["bonus", "werft", -0.10, 6]]}]},
			{"label": "Steuern senken", "info": "Das Volk dankt es, die Kasse nicht.", "cost": {"credits": 170}, "results": [
				{"text": "Auf allen Welten der Republik wird gebaut und eingekauft.", "do": [["bonus", "credits", 0.15, 7]]}]}]},
	"geisterschiff": {
		"title": "Signal aus der Tiefe", "need": "flotte", "speaker": "sensorik", "from": 4, "planets": ["nebel", "truemmer", "schwarzesloch", "asteroiden"],
		"text": "Bei {system} empfängt {flotte} einen Notruf. Er läuft in Schleife und ist zweihundert Jahre alt. Der Sender bewegt sich.",
		"choices": [
			{"label": "Dem Signal folgen", "info": "Gewagt.", "results": [
				{"p": 0.5, "text": "Am Ende des Signals liegt ein vergessenes Depot mit vollen Lagern.", "do": [["credits", 200], ["metall", 260]]},
				{"p": 0.25, "text": "Am Ende des Signals wartet eine Mannschaft im Kälteschlaf. Sie sind erstaunlich gut gelaunt.", "do": [["schiff", "torpedo", 1]]},
				{"p": 0.25, "text": "Am Ende des Signals warten Piraten. Die Flotte entkommt knapp.", "do": [["schaden", 0.3]]}]},
			{"label": "Kurs halten", "info": "Zweihundert Jahre. Da ist niemand mehr.", "results": [
				{"text": "Hinter euch läuft die Schleife weiter.", "do": []}]}]},
}
