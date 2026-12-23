# Projekt R

Action-RTS im Weltraum. Du führst deine Flotte von der Brücke deines Flaggschiffs aus.
Aktueller Stand: **Schlacht-Prototyp**, um das Gameplay zu testen.

## Spielen

1. [ProjektR.zip herunterladen](https://github.com/KrewanXDS/Projekt-R/releases/latest/download/ProjektR.zip) und entpacken.
2. `ProjektR.exe` starten. Windows warnt beim ersten Start, weil die Datei nicht signiert ist: „Weitere Informationen“, dann „Trotzdem ausführen“.

Für ein Update reicht es, `ProjektR.pck` zu ersetzen, solange die Godot-Version gleich bleibt.

## Wichtigste Tasten

| Taste | Wirkung |
| --- | --- |
| 1 bis 9 | auf der Brücke: Kapitäne und Crew rufen, im Gespräch die Antwort wählen |
| Q, E, R | Spezialfähigkeiten |
| J, N | Vorschlag annehmen oder ablehnen |
| G | Eingriffsgruppe rufen |
| V | Brücke oder Vogelperspektive |
| Leertaste | Pause, Befehle bleiben möglich |
| H, Esc | Hilfe, Menü |

Auf der Brücke sitzt du im Kommandosessel und führst über Gespräche. In der Vogelperspektive wählst du Schiffe mit
Linksklick und schickst sie mit Rechtsklick los.

## Entwicklung

Godot 4.8, reines GDScript. Projektordner in Godot öffnen und F5 drücken.

- `scripts/data/`: Werte der Schiffe und Persönlichkeiten der Kapitäne, hier wird ausbalanciert
- `scripts/battle/`: Regeln der Schlacht, laufen auch ohne Bild
- `scripts/view/`, `shaders/`: Schiffe, Brücke, Weltraum, Effekte
- `scripts/hotkeys.gd`: alle Tasten
- `godot --headless -- --autotest=10=1`: zehn Schlachten auf Stufe „Mittel“ automatisch durchspielen
- `tools/make_audio.py`: erzeugt die Töne neu

Schrift: Exo 2, SIL Open Font License (`fonts/OFL.txt`).
