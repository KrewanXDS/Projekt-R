# Projekt R

Action-RTS im Weltraum. Du führst dein Reich und deine Flotten von der Brücke deines Mutterschiffs aus.
Die Galaxiekarte ist rundenbasiert, die Schlachten laufen in Echtzeit.

## Spielen

1. [ProjektR.zip herunterladen](https://github.com/KrewanXDS/Projekt-R/releases/latest/download/ProjektR.zip) und entpacken.
2. `ProjektR.exe` starten. Windows warnt beim ersten Start, weil die Datei nicht signiert ist: „Weitere Informationen“, dann „Trotzdem ausführen“.

Das war der einzige Download: Beim Start holt sich das Spiel neue Versionen selbst von GitHub (etwa 2 MB) und startet damit neu.
Ohne Netz startet es einfach so. Abschalten kannst du das in den Optionen unter „Spiel“. Der Ordner muss beschreibbar sein, also nicht unter „Programme“.
Nur wenn sich die Godot-Version ändert, musst du die ZIP noch einmal laden. Das Hauptmenü sagt dir dann Bescheid.

Jeder Stand auf `main` wird geprüft und automatisch als [Release](https://github.com/KrewanXDS/Projekt-R/releases) veröffentlicht.

## Optionen

Erreichbar im Hauptmenü, mit O auf der Brücke, in der Dienstakte der Kampagne und mit Esc mitten in der Schlacht.

- **Ton:** eigene Regler für Waffen, Explosionen, Funk, Alarm, Schaltflächen und das Brummen des Schiffs, Ausgabegerät, Raumklang, Nachtmodus, Ton im Hintergrund.
- **Grafik:** Stufe, Auflösung der 3D-Ansicht, Leuchteffekte, Helligkeit, Vollbild, VSync, Bildrate begrenzen und anzeigen.
- **Steuerung:** Mausempfindlichkeit, umgekehrte Steuerung im Jäger, Tempo der Karte.
- **Spiel:** automatisches Speichern, Züge der Gegner, Updates.

## Kampagne

Du beginnst in der Republik oder der Konföderation als Kanonier und steigst in 18 Missionen bis zum Admiral auf:

1. **Geschütz** (Kanonier, Geschützführer, später Feuerleitoffizier): Du sitzt in Ego-Perspektive an einem einzelnen Turm, erst auf einer Fregatte, dann auf einem Kreuzer und am Hauptgeschütz des Mutterschiffs.
2. **Jägerstaffel** (Staffelführer): Du fliegst selbst und schaltest auf Befehl des Mutterschiffs Triebwerke, Türme, Schildgeneratoren, Brücken und ganze Schiffe aus.
3. **Eigenes Schiff** (Leutnant bis Kapitän): Du führst ein Schiff im Verband des Mutterschiffs, gesteuert wie in der Schlacht.
4. **Mutterschiff** (Kommodore, Admiral): Du befehligst die ganze Schlacht.

Jede Mission hat eine Besonderheit, zum Beispiel Minen, Ionenstürme, ein Schildring, ein Schiff im Dock oder ein wachsender Sog.
Ausgeführte Befehle, Abschüsse und zerstörte Teile bringen Verdienste und Auszeichnungen, mit Fertigkeitspunkten verbesserst du Waffen, Technik und Führung.

| Taste | am Geschütz | im Jäger |
| --- | --- | --- |
| Maus | zielen | Richtung vorgeben |
| Links, Rechts | feuern, Zieloptik | feuern, Rakete |
| W, S, A, D, Umschalt | | Tempo, seitlich ausweichen, Nachbrenner |
| Q | Spezialschuss | Staffel: Geleit oder Angriff |
| E | nächster Turm | Ziel oder Schiffsteil markieren |

## Galaxie erobern

Der Holotisch auf der Brücke ist die Galaxiekarte, die Konsolen öffnen Forschung, Schiffbau und Diplomatie.
Jede Fraktion hat ihre eigene Brücke mit Besatzung, auf der Brücke in der Schlacht zoomt das Mausrad.
Vor dem Fenster liegt der Planet des Systems, in dem dein Flaggschiff steht, oder unterwegs der Hyperraum.
Du gewinnst mit 75 Prozent aller Systeme oder wenn der Gegner untergeht.

- **Karte:** Das Gebiet eines Reichs ist eine geschlossene Fläche aus seinen Systemen, Routen und dem Raum dazwischen. Zwischen Reichen im Krieg pulsiert die Grenze.
- **Kommandanten (Y):** Bis zu zwei führen neben dem Mutterschiff eigene Verbände. Sie sammeln in Schlachten Erfahrung, bekommen je Stufe einen Fertigkeitspunkt und sterben mit ihrem Flaggschiff. Dann beförderst du ein anderes Schiff. In der Flotte lässt sich jedes Schiff einem Verband zuteilen.
- **Verbände ohne Mutterschiff** ziehen nach deinem Befehl und tragen ihre Schlachten automatisch aus. Nach jeder Schlacht kommt ein Bericht mit Verlusten, Abschüssen und Erfahrung.
- **Runden:** Eine Runde ist ein Monat. Flotten ziehen sofort, so weit ihre Reichweite geht. Weite Wege gehen am Ende der nächsten Runden weiter. Beendest du die Runde, ziehen die anderen, danach wird gebaut, geforscht und erobert.
- **Republik:** Menschen und Aliens mit großen, robusten Schiffen, bis zu 25 je Flotte. **Konföderation:** Roboter, geführt von den Menschen, die sie gebaut haben (den Erbauern). Schwärme leichter Schiffe mit viel Feuerkraft und wenig Schutz, bis zu 50 je Flotte. Dazu kommen neutrale Piraten.
- **Orte:** Planeten, Asteroidenfelder, Nebel, Trümmerfelder und Schwarze Löcher. Jeder Ort entwickelt sich, seine Stufe begrenzt die Gebäude.
- **Knotenpunkte** liegen zentral, beschleunigen Reisen und starten weiter entwickelt. **Einzigartige Orte** (golden) wie die Titanwerften geben besondere Vorteile.
- **Verteidigung** baust du als Gebäude: erst Geschütz- und Torpedoplattformen, ab Stufe 3 eine Raumstation, auf Stufe 5 eine Sternenfestung. Sie stehen in Schlachten um das System im Feld. Zerstörte Anlagen werden in den Runden danach neu gebaut.
- **Kleinere Mächte:** Drei bis fünf unabhängige Welten, zum Beispiel die Handelsliga oder die Bergclans. Geschenke und Handel verbessern die Beziehung, danach sind Bündnisse möglich. Verbündete geben deinem Reich Vorteile, ziehen mit in den Krieg und zählen für den Sieg. Der Gegner umwirbt sie auch.
- **Diplomatie:** Mit dem anderen Reich kannst du Waffenstillstand (6 Runden), Frieden, Handel und Nichtangriffspakte schließen.
- **Ereignisse:** Alle paar Runden kommt etwas dazwischen, etwa ein Aufstand oder ein verlassenes Wrack. Mit 1 bis 3 entscheidest du, die Folgen siehst du sofort, befristete stehen unter Reich.
- **Schiffe** schaltest du unter Forschung erst frei und verbesserst sie danach.
- **Ausrüstung:** Je Schiffsklasse legst du Waffen, Schilde und Antrieb in einem Bauplan fest, bessere Teile brauchen Forschung. Neue Schiffe entstehen danach, vorhandene rüstest du an einer eigenen Werft um. Dein Mutterschiff bekommt eigene Teile, Farben, ein Muster und einen Namen.

| Taste | Wirkung |
| --- | --- |
| H | alle Tasten anzeigen, auch in der Schlacht |
| V | Galaxiekarte oder Brücke |
| Q | in den Kommandosessel setzen oder aufstehen |
| Leertaste, Eingabe | Runde beenden |
| 1 bis 9 | Flotte wählen |
| F, P, I, G, K, R, L | Forschung, Schiffbau, Ausrüstung, Flotten, Diplomatie, Reich, Logbuch |
| Rechtsklick | gewählte Flotte schicken, mit Umschalt Ziele anhängen |
| Tab, U | nächste Flotte, nächste untätige Flotte |
| M, T, X, Z | Flotten vereinen, teilen, anhalten, zur Werft |
| F5, F9 | schnell speichern und laden |

Spielstände und Einstellungen liegen in `%APPDATA%\Godot\app_userdata\Projekt R`.

## Schlacht

| Taste | Wirkung |
| --- | --- |
| 1 bis 9 | auf der Brücke: Kapitäne und Crew rufen, im Gespräch die Antwort wählen |
| Q, E, R | Spezialfähigkeiten |
| J, N | Vorschlag annehmen oder ablehnen |
| G | Eingriffsgruppe rufen |
| 0 | eigene Jägerstaffel rufen oder wählen |
| F | vom Kommandosessel aufstehen, herumgehen (WASD), wieder hinsetzen |
| V | Brücke oder Vogelperspektive |
| Leertaste | Pause, Befehle bleiben möglich |
| H, Esc | Hilfe, Menü |

Auf der Brücke sitzt du im Kommandosessel und führst über Gespräche. In der Vogelperspektive wählst du Schiffe mit
Linksklick und schickst sie mit Rechtsklick los. Rechts gedrückt ziehen gibt vor, wohin der Bug am Ende zeigt.

Im Hauptmenü wählst du für die freie Schlacht deine Seite:

| | Republik (Menschen und Aliens) | Konföderation (Roboter im Dienst ihrer menschlichen Erbauer) |
| --- | --- | --- |
| Art | wenige große Schiffe, starke Schilde und Rümpfe | doppelt so viele Schiffe, doppelter Schaden, wenig Schutz |
| Klein | Geleitfregatte | Jagdkorvette, Torpedoboot |
| Mittel | Raketenkreuzer, Lazarettschiff, Panzerkreuzer | Störschiff, Zerstörer |
| Groß | Flottenträger, Großkampfschiff | Schwarmträger, Lanzenkreuzer |

- Gelände: Asteroiden und Wracks stoppen Schüsse und bieten Deckung, Trümmer bremsen große Schiffe, Nebel verbirgt
  Schiffe und verhindert das Laden der Schilde, ein Schwarzes Loch zieht alles an.
- Panzerung ist vorn am stärksten und am Heck am schwächsten.
- Bei jedem Schiff sind Geschützbatterien, Schildgenerator, Triebwerke, Torpedorohre, Hangar und Kommandobrücke (je Schiff drei bis sieben Teile) einzeln zerstörbar, nur
  bei Jägern und Bombern nicht. Ohne Brücke ist ein Schiff 30 Sekunden lang langsam, ungenau und ohne Fähigkeiten.
- Gestartete Staffeln sind eigene Einheiten. Dieselbe Fähigkeit ruft sie zur Reparatur in den Hangar zurück.
- Republik bis 25 Schiffe, 11 gleichzeitig im Feld. Konföderation und Piraten bis 50, 18 im Feld. Der Rest springt nach.

## Entwicklung

Godot 4.8, reines GDScript. Projektordner in Godot öffnen und F5 drücken.

- `scripts/data/`: Werte der Galaxie (`galaxy_db.gd`), der Schiffe und Kapitäne, hier wird ausbalanciert
- `scripts/data/outfit_db.gd`: Ausrüstung und Farben der Schiffe
- `scripts/galaxy/`: Regeln, Erzeugung und KI des Galaxiemodus, laufen auch ohne Bild
- `scripts/data/powers_db.gd`, `events_db.gd`: kleinere Mächte und Ereignisse, ihre Regeln stehen in `scripts/galaxy/diplomacy.gd` und `events.gd`
- `scripts/hub/`: Brücke, Holotisch und Oberfläche des Galaxiemodus, `map_hotkeys.gd` enthält ihre Tasten
- `scripts/career/`: Kampagne mit Rangaufstieg, `career_db.gd` enthält Ränge, Geschütze und Missionen
- `scripts/battle/`: Regeln der Schlacht, laufen auch ohne Bild
- `scripts/view/`, `shaders/`: Schiffe, Brücke, Weltraum, Planeten, Effekte
- `scripts/hotkeys.gd`: Tasten in der Schlacht
- `patches/`: Patch-Notizen und Bilder fürs Hauptmenü, jede neue Version braucht einen Eintrag (siehe `patches/README.md`)
- `scripts/settings.gd`, `scripts/ui/options_view.gd`: Einstellungen und ihr Fenster, `default_bus_layout.tres` enthält die Tonkanäle
- `tools/make_audio.py`: erzeugt die Töne neu

Automatische Prüfungen, jeweils nach `godot --headless --`:

- `--autotest=10=1=6=0`: zehn Schlachten, Stufe (0 bis 2), Schiffe der Republik (6, 12, 25), eigene Seite (0 Republik, 1 Konföderation)
- `--galaxytest=5=10`: fünf Galaxien je zehn Jahre
- `--hubtest`: jede Taste, alle Fenster, Speichern und zwei Schlachten des Galaxiemodus
- `--careertest=1=18=republik`: die Missionen 1 bis 18 der Kampagne mit einem einfachen Bot, ohne Angaben beide Seiten

Schrift: Exo 2, SIL Open Font License (`fonts/OFL.txt`).
