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
| H | alle Tasten anzeigen |
| Leertaste | Pause, Befehle bleiben möglich |
| V | Brücke oder Vogelperspektive |
| Tab, R | Ziel und Teilziel wählen |
| C, B, X | Kurs aufs Ziel, Breitseite, Stopp |
| G, F | Torpedos, Feuer frei oder einstellen |
| 1 bis 5, 0 | Schiffe wählen |
| F1 bis F6 | Angriff, Flanke, Formation, Halten, Decken, Rückzug |
| J, K | Eingriffsgruppe Alpha oder Beta rufen |
| Eingabe, Rücktaste | Bitte eines Kapitäns annehmen oder ablehnen |

## Entwicklung

Godot 4.8, reines GDScript. Projektordner in Godot öffnen und F5 drücken.

- `scripts/data/`: Werte der Schiffe und Persönlichkeiten der Kapitäne, hier wird ausbalanciert
- `scripts/battle/`: Regeln der Schlacht, laufen auch ohne Bild
- `scripts/view/`, `shaders/`: Schiffe, Brücke, Weltraum, Effekte
- `scripts/hotkeys.gd`: alle Tasten
- `godot --headless -- --autotest=10=1`: zehn Schlachten auf Stufe „Mittel“ automatisch durchspielen
- `tools/make_audio.py`: erzeugt die Töne neu

Schrift: Exo 2, SIL Open Font License (`fonts/OFL.txt`).
