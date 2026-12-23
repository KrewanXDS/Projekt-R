class_name Settings
## Einstellungen des Spielers. Liegen in user://einstellungen.cfg und gelten für Karte und Schlacht.

const FILE := "user://einstellungen.cfg"
const DEFAULTS := {
	"grafik/stufe": -1,              # -1: beim ersten Start nach Grafikkarte wählen
	"grafik/vollbild": true,
	"grafik/vsync": true,
	"grafik/bildlimit": 0,
	"ton/laut": 0.8,
	"ton/stumm": false,
	"spiel/gegner": 1,
	"spiel/maus": 1.0,
	"spiel/randscrollen": false,
	"spiel/updates": true,           # liest auch updater.gd
	"karte/autospeichern": 1,        # 0 aus, 1 monatlich, 2 alle drei Monate
	"karte/pause_ereignis": true,
}

static var _values := {}


static func value(key: String) -> Variant:
	if _values.is_empty():
		_values = DEFAULTS.duplicate()
		var c := ConfigFile.new()
		if c.load(FILE) == OK:
			for k: String in DEFAULTS:
				var v: Variant = c.get_value(k.get_slice("/", 0), k.get_slice("/", 1), DEFAULTS[k])
				if typeof(v) == typeof(DEFAULTS[k]):
					_values[k] = v
		if int(_values["grafik/stufe"]) < 0:
			_values["grafik/stufe"] = Space.guess_quality()
	return _values[key]


static func put(key: String, v: Variant) -> void:
	value(key)
	_values[key] = v
	var c := ConfigFile.new()
	for k: String in _values:
		c.set_value(k.get_slice("/", 0), k.get_slice("/", 1), _values[k])
	c.save(FILE)


## Ton und Bildausgabe. Die Grafikstufe setzt Space.apply_quality().
static func apply() -> void:
	AudioServer.set_bus_mute(0, value("ton/stumm"))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, float(value("ton/laut")))))
	Engine.max_fps = value("grafik/bildlimit")
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if value("grafik/vsync") else DisplayServer.VSYNC_DISABLED)


static func apply_window() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value("grafik/vollbild") else DisplayServer.WINDOW_MODE_WINDOWED)


static func toggle_fullscreen() -> void:
	put("grafik/vollbild", not value("grafik/vollbild"))
	apply_window()


static func toggle_mute() -> void:
	put("ton/stumm", not value("ton/stumm"))
	apply()
