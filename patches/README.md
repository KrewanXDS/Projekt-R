# Patch-Notizen

Jede veröffentlichte Version bekommt hier zwei Dateien. Das Hauptmenü findet sie von selbst, Code muss niemand ändern.

1. `0.11.0.json`, der Name ist genau `config/version` aus `project.godot`:

   ```json
   {
   	"titel": "Kurzer Titel",
   	"datum": "2026-12-24",
   	"punkte": ["Was der Spieler Neues bekommt, in einem Satz", "Zwei bis vier Punkte, die ersten drei stehen im Hauptmenü"]
   }
   ```

2. `0.11.0.jpg`, ein Bild aus dem Spiel im Format 16:9, am besten 1280 × 720. Weitere Bilder heißen `0.11.0_2.jpg`, `0.11.0_3.jpg`.

Danach einmal `godot --headless --import` ausführen und die neue `.jpg.import` mit einchecken. `--hubtest` schlägt fehl, wenn zur aktuellen Version Notizen oder Bild fehlen.
