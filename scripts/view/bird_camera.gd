class_name BirdCamera
extends Camera3D
## Vogelperspektive: WASD schieben, Mausrad zoomen.

var focus := Vector3.ZERO
var zoom := 2300.0
var turn := 0.0
var tilt := deg_to_rad(58)
var _zoom := 2300.0


func _init() -> void:
	fov = 50.0
	near = 2.0
	far = 150000.0


func step(dt: float) -> void:
	var v := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): v.z -= 1.0
	if Input.is_physical_key_pressed(KEY_S): v.z += 1.0
	if Input.is_physical_key_pressed(KEY_A): v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D): v.x += 1.0
	focus += Basis(Vector3.UP, turn) * v * _zoom * 0.9 * dt * float(Settings.value("spiel/kartentempo"))
	focus = focus.clamp(Vector3(-6500, 0, -6500), Vector3(6500, 0, 6500))
	_zoom = lerpf(_zoom, zoom, minf(1.0, dt * 9.0))
	place()


## Beim Heranzoomen wandert die Mitte zu der Stelle unter der Maus.
func wheel(dir: float, mouse: Vector2) -> void:
	var before := zoom
	zoom = clampf(zoom * pow(1.2, dir), 90.0, 8500.0)
	if zoom < before:
		focus = ground(mouse).lerp(focus, zoom / before).clamp(Vector3(-6500, 0, -6500), Vector3(6500, 0, 6500))


func snap() -> void:
	_zoom = zoom
	place()


func place() -> void:
	# Von nah sieht man die Schiffe schräg von der Seite, von fern wie auf einer Karte.
	var flat := deg_to_rad(24.0) * (1.0 - smoothstep(500.0, 4200.0, _zoom))
	var b := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, flat - tilt)
	transform = Transform3D(b, focus + b.z * _zoom)


func ground(screen: Vector2) -> Vector3:
	var from := project_ray_origin(screen)
	var dir := project_ray_normal(screen)
	if dir.y > -0.01:
		return focus
	return from + dir * (-from.y / dir.y)
