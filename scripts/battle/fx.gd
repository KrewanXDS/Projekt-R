class_name Fx
extends Node3D
## Effekte mit einem MultiMesh. Jeder Eintrag ist ein zur Kamera gedrehtes Quadrat.

const MAX := 1100
const SMOKE_MAX := 750         # darüber hinaus kein weiterer Rauch, Einschläge gehen vor
enum T { FLASH, FIRE, RING, HYPER, SMOKE }

class P:
	var pos: Vector3
	var vel: Vector3
	var size: float
	var age := 0.0
	var life: float
	var type: int
	var seed: float
	var color: Color

var battle: Battle
var parts: Array[P] = []
var mm: MultiMesh
var light: OmniLight3D
var light_e := 0.0


func _ready() -> void:
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	mm.mesh = q
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3.ONE * -40000, Vector3.ONE * 80000)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/fx.gdshader")
	mi.material_override = mat
	add_child(mi)
	light = OmniLight3D.new()
	light.light_energy = 0.0
	light.light_color = Color(1.0, 0.65, 0.35)
	add_child(light)


func _add(type: int, pos: Vector3, size: float, life: float, color: Color, vel := Vector3.ZERO) -> void:
	if parts.size() >= MAX:
		return
	var p := P.new()
	p.type = type
	p.pos = pos
	p.size = size
	p.life = life
	p.color = color
	p.vel = vel
	p.seed = randf()
	parts.append(p)


func muzzle(pos: Vector3, color: Color, size: float) -> void:
	_add(T.FLASH, pos, 9.0 * size, 0.12, color)


func impact(pos: Vector3, color: Color, size: float) -> void:
	_add(T.FLASH, pos, 16.0 * size, 0.28, color)


func hull_hit(pos: Vector3, dmg: float) -> void:
	_add(T.FIRE, pos, clampf(sqrt(dmg) * 3.2, 7.0, 45.0), randf_range(0.5, 0.9), Color.WHITE, _rnd() * 9.0)


## Rauchwolke, die an ihrem Ort bleibt. Aus vielen wird die Fahne hinter einem fahrenden Schiff.
func smoke(pos: Vector3, size: float, life: float) -> void:
	if parts.size() < SMOKE_MAX:
		_add(T.SMOKE, pos, size, life, Color.WHITE, _rnd() * size * 0.05 + Vector3(0, size * 0.22, 0))


func explosion(pos: Vector3, size: float, ring := true) -> void:
	_add(T.FIRE, pos, size, randf_range(0.9, 1.5), Color.WHITE, _rnd() * size * 0.1)
	_add(T.FLASH, pos, size * 1.8, 0.25, Color(1.0, 0.7, 0.4))
	if ring and size > 60.0:
		_add(T.RING, pos, size * 3.0, 1.4, Color(0.6, 0.75, 1.0))


func ring(pos: Vector3, size: float, color: Color) -> void:
	_add(T.RING, pos, size, 1.6, color)


## Kette grüner Funken vom Reparaturschiff zum Ziel.
func repair_spark(from: Vector3, to: Vector3) -> void:
	for i in 7:
		_add(T.FLASH, from.lerp(to, i / 6.0), 9.0 if i < 6 else 22.0, 0.45, Color(0.3, 1.0, 0.55))


## Energiestrahl von einem Schildwerfer zum geschützten Schiff.
func shield_beam(from: Vector3, to: Vector3, color: Color) -> void:
	for i in 14:
		_add(T.FLASH, from.lerp(to, i / 13.0), 26.0, 0.7, color)


func hyper_flash(pos: Vector3, size: float) -> void:
	_add(T.HYPER, pos, size * 2.6, 1.0, Color.WHITE)


func ship_death(s: Ship) -> void:
	battle.sound.play_at("boom", s.position, 8.0)
	for i in 14:
		battle.after(i * 0.16 + randf() * 0.15, func() -> void:
			var q := Vector3(randf_range(-0.7, 0.7), randf_range(-0.5, 0.5), randf_range(-0.9, 0.9)) * s.half_size
			explosion(s.global_transform * q, s.length * randf_range(0.10, 0.2), false))
	battle.after(2.3, func() -> void:
		explosion(s.position, s.length * 0.75)
		for i in 9:
			smoke(s.global_transform * (_rnd() * s.half_size * 0.8), s.length * randf_range(0.16, 0.3), randf_range(5.0, 9.0))
		_add(T.RING, s.position, s.length * 3.2, 2.2, Color(1.0, 0.6, 0.35))
		light.position = s.position + Vector3(0, s.length * 0.4, 0)
		light.omni_range = s.length * 6.0
		light_e = 60.0
		battle.sound.play_at("boom", s.position, 14.0))


func _rnd() -> Vector3:
	return Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))


func step(dt: float) -> void:
	var i := 0
	while i < parts.size():
		var p := parts[i]
		p.age += dt / p.life
		p.pos += p.vel * dt
		if p.age >= 1.0:
			parts[i] = parts[parts.size() - 1]
			parts.pop_back()
		else:
			i += 1
	light_e = move_toward(light_e, 0.0, dt * 28.0)
	light.light_energy = light_e


func render() -> void:
	mm.visible_instance_count = parts.size()
	for i in parts.size():
		var p := parts[i]
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * p.size), p.pos))
		mm.set_instance_color(i, p.color)
		mm.set_instance_custom_data(i, Color(p.age, p.type, p.seed, 0))
