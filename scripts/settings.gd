class_name Settings
## Einstellungen des Spielers. Liegen in user://einstellungen.cfg und gelten für Karte und Schlacht.

const DEFAULTS := {
	"grafik/stufe": -1,              # -1: beim ersten Start nach Grafikkarte wählen
	"grafik/vollbild": true,
	"grafik/vsync": true,
	"grafik/bildlimit": 0,
	"grafik/aufloesung": 0.0,        # Anteil der Bildschirmauflösung, 0: nach Grafikstufe
	"grafik/helligkeit": 1.0,
	"grafik/leuchten": true,
	"grafik/bildrate_zeigen": false,
	"ton/laut": 0.8,
	"ton/waffen": 1.0,               # Anteile je Bus, siehe BUSES
	"ton/explosionen": 1.0,
	"ton/funk": 1.0,
	"ton/alarm": 1.0,
	"ton/oberflaeche": 1.0,
	"ton/umgebung": 1.0,
	"ton/stumm": false,
	"ton/im_hintergrund": true,      # false: stumm, solange ein anderes Fenster vorn ist
	"ton/geraet": "Default",
	"ton/raumklang": 1,              # 0 Mono, 1 normal, 2 stark
	"ton/dynamik": 0,                # Index in DYNAMICS
	"spiel/gegner": 1,
	"spiel/maus": 1.0,
	"spiel/jaeger_umkehren": false,
	"spiel/kartentempo": 1.0,
	"spiel/randscrollen": false,
	"spiel/updates": true,           # liest auch updater.gd
	"karte/autospeichern": 1,        # 0 aus, 1 jede Runde, 2 alle drei Runden
	"karte/gegnerzuege": true,
}

## Bus aus default_bus_layout.tres -> Einstellung seiner Lautstärke.
const BUSES := {"Master": "ton/laut", "Waffen": "ton/waffen", "Explosionen": "ton/explosionen", "Funk": "ton/funk",
	"Alarm": "ton/alarm", "Oberflaeche": "ton/oberflaeche", "Umgebung": "ton/umgebung"}
## Schwelle, Verhältnis und Ausgleich des Kompressors. Er senkt laute Stellen und hebt danach alles an.
## Godot rechnet den Überschuss mal 2,08: 1.47 wirkt wie 3 zu 1, 1.73 wie 8 zu 1, ab 1.92 würde Lautes leiser als Leises.
const DYNAMICS := [[0.0, 1.0, 0.0], [-20.0, 1.47, 5.0], [-32.0, 1.73, 12.0]]

static var file := "user://einstellungen.cfg"
static var revision := 0             # steigt mit jeder Änderung
static var focused := true           # setzt App
static var _values := {}


static func value(key: String) -> Variant:
	if _values.is_empty():
		_values = DEFAULTS.duplicate()
		var c := ConfigFile.new()
		if c.load(file) == OK:
			for k: String in DEFAULTS:
				var v: Variant = c.get_value(k.get_slice("/", 0), k.get_slice("/", 1), DEFAULTS[k])
				if typeof(v) == typeof(DEFAULTS[k]):
					_values[k] = v
		if int(_values["grafik/stufe"]) < 0:
			_values["grafik/stufe"] = Space.guess_quality()
	return _values[key]


## Ohne store erst mit dem nächsten save() auf der Platte, z. B. solange ein Regler gezogen wird.
static func put(key: String, v: Variant, store := true) -> void:
	value(key)
	_values[key] = v
	revision += 1
	if store:
		save()


static func reset(keys: Array[String]) -> void:
	for k in keys:
		put(k, DEFAULTS[k] if k != "grafik/stufe" else Space.guess_quality(), false)
	save()


static func save() -> void:
	value("ton/laut")
	var c := ConfigFile.new()
	for k: String in _values:
		c.set_value(k.get_slice("/", 0), k.get_slice("/", 1), _values[k])
	c.save(file)


## Ton und Bildausgabe. Die Grafikstufe setzt Space.apply_quality().
static func apply() -> void:
	_apply_sound()
	Engine.max_fps = value("grafik/bildlimit")
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if value("grafik/vsync") else DisplayServer.VSYNC_DISABLED)


static func _apply_sound() -> void:
	for bus: String in BUSES:
		var i := AudioServer.get_bus_index(bus)
		var v := clampf(value(BUSES[bus]), 0.0, 1.0)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.001, v)))
		AudioServer.set_bus_mute(i, v <= 0.0 or bus == "Master" and (value("ton/stumm") or not focused and not value("ton/im_hintergrund")))
	var kind := clampi(value("ton/dynamik"), 0, DYNAMICS.size() - 1)
	var c := AudioServer.get_bus_effect(0, 0) as AudioEffectCompressor
	c.threshold = DYNAMICS[kind][0]
	c.ratio = DYNAMICS[kind][1]
	c.gain = DYNAMICS[kind][2]
	AudioServer.set_bus_effect_enabled(0, 0, kind > 0)
	# Ein abgezogenes Headset bleibt gemerkt, solange spielt das Standardgerät.
	var device: String = value("ton/geraet")
	if device not in AudioServer.get_output_device_list():
		device = "Default"
	if AudioServer.output_device != device:
		AudioServer.output_device = device


static func apply_window() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value("grafik/vollbild") else DisplayServer.WINDOW_MODE_WINDOWED)


static func toggle_fullscreen() -> void:
	put("grafik/vollbild", not value("grafik/vollbild"))
	apply_window()


static func toggle_mute() -> void:
	put("ton/stumm", not value("ton/stumm"))
	apply()
