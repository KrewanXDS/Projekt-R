class_name Sound
extends Node3D
## Spielt die Töne aus audio/. Alle Dateien erzeugt tools/make_audio.py.

const FILES := ["laser", "kanone", "torpedo", "boom", "hyper", "order", "call", "alarm", "hit", "hum"]

## Töne ohne Eintrag gehören zu den Waffen. Die Busse stehen in default_bus_layout.tres.
const BUS := {"boom": "Explosionen", "hit": "Explosionen", "hyper": "Explosionen", "call": "Funk", "alarm": "Alarm",
	"order": "Oberflaeche", "hum": "Umgebung"}

static var current: Sound              # der Ton der Szene, die gerade läuft

var humming := false
var streams := {}
var pool: Array[AudioStreamPlayer3D] = []
var flat: Array[AudioStreamPlayer] = []
var next3d := 0
var next2d := 0
var hum: AudioStreamPlayer
var last := {}


func _enter_tree() -> void:
	current = self
	if humming and hum:                  # verstummt, wenn die Szene zwischendurch entfernt war
		hum.play.call_deferred()


func _exit_tree() -> void:
	if current == self:
		current = null


## Klick auf eine Schaltfläche, egal in welcher Szene.
static func click() -> void:
	if current:
		current.ui("order", -10.0)


static func bus_of(what: String) -> String:
	return BUS.get(what, "Waffen")


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for f: String in FILES:
		streams[f] = load("res://audio/%s.wav" % f)
	for i in 28:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 260.0
		p.max_distance = 6500.0
		p.attenuation_filter_cutoff_hz = 9000.0
		add_child(p)
		pool.append(p)
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		flat.append(p)
	hum = AudioStreamPlayer.new()
	var loop := streams.hum as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	hum.stream = loop
	hum.bus = "Umgebung"
	hum.volume_db = -20.0
	add_child(hum)


func start_hum() -> void:
	humming = true
	if hum:
		hum.play()


func play_at(what: String, pos: Vector3, db := 0.0) -> void:
	if pool.is_empty():
		return
	var p := pool[next3d]
	next3d = (next3d + 1) % pool.size()
	p.stream = streams[what]
	p.bus = bus_of(what)
	p.panning_strength = float(Settings.value("ton/raumklang"))
	p.position = pos
	p.volume_db = db
	p.pitch_scale = randf_range(0.9, 1.1)
	p.play()


func shot(kind: String, pos: Vector3, own: bool) -> void:
	var db := -4.0 if own else -9.0
	if kind == "jaeger":
		db = -17.0
	# Höchstens alle paar Millisekunden ein Schuss je Art, sonst wird es Brei.
	var now := Time.get_ticks_msec()
	if now - int(last.get(kind, 0)) < 45:
		return
	last[kind] = now
	play_at({"jaeger": "laser", "bombe": "torpedo", "lanze": "kanone"}.get(kind, kind), pos, db)


func ui(what: String, db := -8.0) -> void:
	# Schaltflächen klicken selbst, ihre Aktion oft noch einmal: nur einer davon soll zu hören sein.
	var now := Time.get_ticks_msec()
	if flat.is_empty() or now - int(last.get(what, -100)) < 40:
		return
	last[what] = now
	var p := flat[next2d]
	next2d = (next2d + 1) % flat.size()
	p.stream = streams[what]
	p.bus = bus_of(what)
	p.volume_db = db
	p.play()
