# Projekt R

Action-RTS im Weltraum. Du führst dein Reich und deine Flotten von der Brücke deines Mutterschiffs aus.
Die Galaxiekarte ist rundenbasiert, die Schlachten laufen in Echtzeit.

## Spielen

1. [ProjektR.zip herunterladen](https://github.com/KrewanXDS/Projekt-R/releases/latest/download/ProjektR.zip) und entpacken.
2. `ProjektR.exe` starten. Windows warnt beim ersten Start, weil die Datei nicht signiert ist: „Weitere Informationen“, dann „Trotzdem ausführen“.

Das war der einzige Download: Beim Start holt sich das Spiel neue Versionen selbst von GitHub (etwa 1 MB) und startet damit neu.
Ohne Netz startet es einfach so. Abschalten kannst du das in den Optionen. Der Ordner muss beschreibbar sein, also nicht unter „Programme“.
Nur wenn sich die Godot-Version ändert, musst du die ZIP noch einmal laden. Das Hauptmenü sagt dir dann Bescheid.

Jeder Stand auf `main` wird geprüft und automatisch als [Release](https://github.com/KrewanXDS/Projekt-R/releases) veröffentlicht.

## Galaxie erobern

Der Holotisch auf der Brücke ist die Galaxiekarte, die Konsolen öffnen Forschung, Schiffbau und Diplomatie.
Vor dem Fenster liegt der Planet des Systems, in dem dein Flaggschiff steht, oder unterwegs der Hyperraum.
Du gewinnst mit 75 Prozent aller Systeme oder wenn der Gegner untergeht.

- **Runden:** Eine Runde ist ein Monat. Flotten ziehen sofort, so weit ihre Reichweite geht. Weite Wege gehen am Ende der nächsten Runden weiter. Beendest du die Runde, ziehen die anderen, danach wird gebaut, geforscht und erobert.
- **Republik:** Menschen und Aliens mit großen, robusten Schiffen, bis zu 25 je Flotte. **Konföderation:** Schwärme leichter Schiffe mit viel Feuerkraft und wenig Schutz, bis zu 50 je Flotte. Dazu kommen neutrale Piraten.
- **Orte:** Planeten, Asteroidenfelder, Nebel, Trümmerfelder und Schwarze Löcher. Jeder Ort entwickelt sich, seine Stufe begrenzt die Gebäude.
- **Knotenpunkte** liegen zentral, beschleunigen Reisen und starten weiter entwickelt. **Einzigartige Orte** (golden) wie die Titanwerften geben besondere Vorteile.
- **Schiffe** schaltest du unter Forschung erst frei und verbesserst sie danach.

| Taste | Wirkung |
| --- | --- |
| H | alle Tasten anzeigen, auch in der Schlacht |
| V | Galaxiekarte oder Brücke |
| Q | in den Kommandosessel setzen oder aufstehen |
| Leertaste, Eingabe | Runde beenden |
| 1 bis 9 | Flotte wählen |
| F, P, G, K, R, L | Forschung, Schiffbau, Flotten, Diplomatie, Reich, Logbuch |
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

- Gelände: Asteroiden und Wracks stoppen Schüsse und bieten Deckung, Trümmer bremsen große Schiffe, Nebel verbirgt
  Schiffe und verhindert das Laden der Schilde, ein Schwarzes Loch zieht alles an.
- Panzerung ist vorn am stärksten und am Heck am schwächsten.
- Ab dem Torpedoschiff aufwärts sind Türme, Schildgeneratoren, Triebwerke, Hangar und Reaktor einzeln zerstörbar.
- Gestartete Staffeln sind eigene Einheiten. Dieselbe Fähigkeit ruft sie zur Reparatur in den Hangar zurück.
- Bis zu 50 Schiffe je Seite, davon 16 gleichzeitig im Feld, der Rest springt nach.

## Entwicklung

Godot 4.8, reines GDScript. Projektordner in Godot öffnen und F5 drücken.

- `scripts/data/`: Werte der Galaxie (`galaxy_db.gd`), der Schiffe und Kapitäne, hier wird ausbalanciert
- `scripts/galaxy/`: Regeln, Erzeugung und KI der Kampagne, laufen auch ohne Bild
- `scripts/hub/`: Brücke, Holotisch und Oberfläche der Kampagne, `map_hotkeys.gd` enthält ihre Tasten
- `scripts/battle/`: Regeln der Schlacht, laufen auch ohne Bild
- `scripts/view/`, `shaders/`: Schiffe, Brücke, Weltraum, Planeten, Effekte
- `scripts/hotkeys.gd`: Tasten in der Schlacht
- `tools/make_audio.py`: erzeugt die Töne neu

Automatische Prüfungen, jeweils nach `godot --headless --`:

- `--autotest=10=1`: zehn Schlachten auf Stufe „Mittel“, mit `=50` am Ende 50 Schiffe je Seite
- `--galaxytest=5=10`: fünf Galaxien je zehn Jahre
- `--hubtest`: jede Taste, alle Fenster, Speichern und zwei Schlachten der Kampagne

Schrift: Exo 2, SIL Open Font License (`fonts/OFL.txt`).
