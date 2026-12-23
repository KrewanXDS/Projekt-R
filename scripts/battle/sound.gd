class_name Sound
extends Node3D
## Spielt die Töne aus audio/. Alle Dateien erzeugt tools/make_audio.py.

const FILES := ["laser", "kanone", "torpedo", "boom", "hyper", "order", "call", "alarm", "hit", "hum"]

var streams := {}
var pool: Array[AudioStreamPlayer3D] = []
var flat: Array[AudioStreamPlayer] = []
var next3d := 0
var next2d := 0
var hum: AudioStreamPlayer
var last := {}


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
	hum.stream = streams.hum
	hum.volume_db = -20.0
	hum.finished.connect(hum.play)
	add_child(hum)


func play_at(what: String, pos: Vector3, db := 0.0) -> void:
	if pool.is_empty():
		return
	var p := pool[next3d]
	next3d = (next3d + 1) % pool.size()
	p.stream = streams[what]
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
	if flat.is_empty():
		return
	var p := flat[next2d]
	next2d = (next2d + 1) % flat.size()
	p.stream = streams[what]
	p.volume_db = db
	p.play()
