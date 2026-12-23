class_name OptionsView
extends VBoxContainer
## Alle Einstellungen in vier Reitern. Wirkt sofort und liegt auf der Brücke, in der Schlacht und in der Kampagne im
## selben Fenster. Regler laufen ohne Neubau weiter, alles andere baut die Seite neu auf.

const TABS := [["ton", "Ton"], ["grafik", "Grafik"], ["steuerung", "Steuerung"], ["spiel", "Spiel"]]
const LABEL_WIDTH := 330.0
const YES := [["An", true], ["Aus", false]]

static var tab := "ton"

var _seen := -1                       # Settings.revision beim letzten Aufbau
var _keys: Array[String] = []         # Einstellungen der offenen Seite


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	custom_minimum_size.x = 880.0
	_build()


## Auch Tasten wie F11 und N ändern Einstellungen, während das Fenster offen ist.
func _process(_dt: float) -> void:
	if _seen != Settings.revision:
		_build()


func _exit_tree() -> void:
	Settings.save()


func _build() -> void:
	_seen = Settings.revision
	_keys.clear()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var tabs: Array = []
	for t: Array in TABS:
		var b := UiKit.button(t[1], _open.bind(t[0]), "", "", tab == t[0], 19)
		b.custom_minimum_size.y = 46.0
		tabs.append(UiKit.wide(b))
	add_child(UiKit.row(tabs, 6))
	var page := UiKit.column({"ton": _sound, "grafik": _graphics, "steuerung": _controls, "spiel": _game}[tab].call(), 8)
	page.custom_minimum_size.y = 580.0       # gleich hoch, damit die Reiter beim Umschalten stehen bleiben
	add_child(page)
	add_child(HSeparator.new())
	add_child(UiKit.row([UiKit.wide(UiKit.label("Änderungen gelten sofort.", 15, UiKit.DIM)),
		UiKit.button("Diese Seite zurücksetzen", _reset, "", "", false, 15)]))


func _open(id: String) -> void:
	tab = id
	_build()


func _reset() -> void:
	Settings.reset(_keys)
	_apply(tab + "/")
	if tab == "grafik":
		Settings.apply_window()


func _apply(key: String) -> void:
	Settings.apply()
	if key.begins_with("grafik/"):
		get_tree().call_group("raum", "apply_quality", int(Settings.value("grafik/stufe")))


# --- Seiten ---------------------------------------------------------------------

func _sound() -> Array:
	var devices: Array = []
	for d in AudioServer.get_output_device_list():
		devices.append(["Standardgerät von Windows" if d == "Default" else d, d])
	return [_head("Lautstärke"),
		_choice("Ton (N auf der Brücke)", "ton/stumm", [["An", false], ["Stumm", true]]),
		_slider("Gesamt", "ton/laut", 0.0, 1.0, "order"),
		_slider("Waffen", "ton/waffen", 0.0, 1.0, "kanone"),
		_slider("Explosionen und Treffer", "ton/explosionen", 0.0, 1.0, "boom"),
		_slider("Funksprüche", "ton/funk", 0.0, 1.0, "call"),
		_slider("Alarm", "ton/alarm", 0.0, 1.0, "alarm"),
		_slider("Schaltflächen und Befehle", "ton/oberflaeche", 0.0, 1.0, "order"),
		_slider("Brummen des Schiffs", "ton/umgebung", 0.0, 1.0),
		_head("Klang"),
		_list("Ausgabegerät", "ton/geraet", devices),
		_choice("Raumklang", "ton/raumklang", [["Mono", 0], ["Normal", 1], ["Stark", 2]], "Wie deutlich man hört, ob etwas links oder rechts passiert."),
		_choice("Lautstärkeunterschiede", "ton/dynamik", [["Voll", 0], ["Ausgeglichen", 1], ["Nachtmodus", 2]], "Der Nachtmodus dämpft Explosionen und hebt Leises an."),
		_choice("Ton, wenn das Fenster im Hintergrund ist", "ton/im_hintergrund", YES)]


func _graphics() -> Array:
	return [_head("Qualität"),
		_choice("Grafikstufe", "grafik/stufe", [[Space.QUALITY[0], 0], [Space.QUALITY[1], 1], [Space.QUALITY[2], 2]], "Für die GTX 1650 passt Mittel, für die RX 9070 XT Hoch."),
		_choice("Auflösung der 3D-Ansicht", "grafik/aufloesung", [["Nach Stufe", 0.0], ["50 %", 0.5], ["67 %", 0.67], ["85 %", 0.85], ["100 %", 1.0]], "Weniger bringt mehr Bilder pro Sekunde. Texte bleiben scharf."),
		_choice("Leuchteffekte", "grafik/leuchten", YES),
		_slider("Helligkeit", "grafik/helligkeit", 0.6, 1.6),
		_head("Bildschirm"),
		_choice("Vollbild (F11 auf der Brücke)", "grafik/vollbild", YES),
		_choice("VSync", "grafik/vsync", YES, "Verhindert zerrissene Bilder."),
		_choice("Bildrate begrenzen", "grafik/bildlimit", [["Aus", 0], ["60", 60], ["120", 120], ["144", 144]]),
		_choice("Bildrate anzeigen", "grafik/bildrate_zeigen", YES),
		UiKit.label("Grafikkarte: " + RenderingServer.get_video_adapter_name(), 15, UiKit.DIM)]


func _controls() -> Array:
	return [_head("Maus"),
		_slider("Mausempfindlichkeit", "spiel/maus", 0.2, 3.0),
		_choice("Im Jäger oben und unten tauschen", "spiel/jaeger_umkehren", YES),
		_head("Karte und Vogelperspektive"),
		_slider("Tempo beim Verschieben", "spiel/kartentempo", 0.3, 2.5),
		_choice("Galaxiekarte am Bildschirmrand schieben", "spiel/randscrollen", YES)]


func _game() -> Array:
	return [_head("Galaxie erobern"),
		_choice("Automatisch speichern", "karte/autospeichern", [["Aus", 0], ["Jede Runde", 1], ["Alle drei Runden", 2]]),
		_choice("Züge der Gegner zeigen", "karte/gegnerzuege", YES),
		_head("Programm"),
		_choice("Updates beim Start laden", "spiel/updates", YES)]


# --- Bausteine -------------------------------------------------------------------

func _head(text: String) -> Label:
	return UiKit.label(text, 18, UiKit.BLUE, true)


func _name(text: String, tip: String) -> Control:
	var l := UiKit.label(text, 17)
	l.tooltip_text = tip
	return UiKit.wide(l, LABEL_WIDTH)


func _choice(text: String, key: String, options: Array, tip := "") -> Control:
	_keys.append(key)
	var items: Array = [_name(text, tip)]
	for o: Array in options:
		items.append(UiKit.button(o[0], _pick.bind(key, o[1]), tip, "", Settings.value(key) == o[1], 15))
	return UiKit.row(items)


func _list(text: String, key: String, options: Array) -> Control:
	_keys.append(key)
	var b := OptionButton.new()
	b.fit_to_longest_item = false
	b.clip_text = true
	b.custom_minimum_size.x = 440.0
	b.focus_mode = Control.FOCUS_NONE
	for i in options.size():
		b.add_item(options[i][0])
		if options[i][1] == Settings.value(key):
			b.select(i)
	b.item_selected.connect(func(i: int) -> void: _pick(key, options[i][1]))
	return UiKit.row([_name(text, ""), b])


func _pick(key: String, v: Variant) -> void:
	Settings.put(key, v, false)
	_apply(key)
	if key == "grafik/vollbild":
		Settings.apply_window()


## sample: Ton, der beim Loslassen und mit "Test" zu hören ist.
func _slider(text: String, key: String, from: float, to: float, sample := "") -> Control:
	_keys.append(key)
	var s := HSlider.new()
	s.min_value = from
	s.max_value = to
	s.step = 0.05
	s.value = Settings.value(key)
	s.custom_minimum_size = Vector2(360, 30)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var number := UiKit.label("%d %%" % roundi(s.value * 100.0), 17, UiKit.WARN, true)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(v: float) -> void:
		var current := _seen == Settings.revision
		Settings.put(key, v, false)
		if current:
			_seen = Settings.revision          # der Regler zeigt es schon selbst
		number.text = "%d %%" % roundi(v * 100.0)
		_apply(key))
	var items: Array = [_name(text, ""), s, UiKit.wide(number, 64)]
	if sample != "":
		var play := func() -> void:
			if Sound.current:
				Sound.current.ui(sample, -6.0)
		s.drag_ended.connect(func(changed: bool) -> void:
			if changed:
				play.call())
		var b := UiKit.button("Test", play, "", "", false, 14)
		b.pressed.disconnect(Sound.click)      # sonst klickt es in den Ton hinein
		items.append(b)
	return UiKit.row(items)
