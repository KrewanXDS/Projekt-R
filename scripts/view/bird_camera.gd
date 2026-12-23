class_name BirdCamera
extends Camera3D
## Vogelperspektive: WASD schieben, Mausrad zoomen, Q und E drehen.

var focus := Vector3.ZERO
var zoom := 3600.0
var turn := 0.0
var tilt := deg_to_rad(58)
var _zoom := 3600.0


func _init() -> void:
	fov = 50.0
	near = 5.0
	far = 150000.0


func step(dt: float, rotate_keys := true) -> void:
	var v := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): v.z -= 1.0
	if Input.is_physical_key_pressed(KEY_S): v.z += 1.0
	if Input.is_physical_key_pressed(KEY_A): v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D): v.x += 1.0
	focus += Basis(Vector3.UP, turn) * v * _zoom * 0.9 * dt
	focus = focus.clamp(Vector3(-6500, 0, -6500), Vector3(6500, 0, 6500))
	if rotate_keys:
		if Input.is_physical_key_pressed(KEY_Q): turn -= dt * 1.3
		if Input.is_physical_key_pressed(KEY_E): turn += dt * 1.3
	_zoom = lerpf(_zoom, zoom, minf(1.0, dt * 9.0))
	place()


func wheel(dir: float) -> void:
	zoom = clampf(zoom * pow(1.16, dir), 420.0, 9500.0)


func snap() -> void:
	_zoom = zoom
	place()


func place() -> void:
	var b := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -tilt)
	transform = Transform3D(b, focus + b.z * _zoom)


func ground(screen: Vector2) -> Vector3:
	var from := project_ray_origin(screen)
	var dir := project_ray_normal(screen)
	if dir.y > -0.01:
		return focus
	return from + dir * (-from.y / dir.y)
