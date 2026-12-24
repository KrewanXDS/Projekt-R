class_name ShipIcons
extends Node
## Kleine Bilder der Schiffsklassen für Karten und Listen, einmal aus den echten Modellen aufgenommen.

const SIZE := Vector2i(256, 144)

static var cache := {}                 # Klasse + Fraktion -> Texture2D
var _open: Array = []


## Bestellt Bilder für diese Klassen. Sie erscheinen nach wenigen Bildern von selbst.
func want(faction: String, classes: Array) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for cls: String in classes:
		if not cache.has(cls + faction) and [cls, faction] not in _open:
			_open.append([cls, faction])
	if not _open.is_empty() and get_child_count() == 0:
		_take()


static func of(cls: String, faction: String) -> Texture2D:
	return cache.get(cls + faction)


func _take() -> void:
	var view := SubViewport.new()
	view.size = SIZE
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.68, 0.9)
	env.environment.ambient_light_energy = 0.7
	view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 2.2
	sun.rotation = Vector3(-0.9, 0.7, 0)
	view.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 1.0
	cam.far = 9000.0
	view.add_child(cam)
	while not _open.is_empty():
		var job: Array = _open.pop_front()
		var s := Ship.new()
		view.add_child(s)
		s.setup(null, {"id": 0, "name": "Bild", "class": job[0], "hull": 1.0}, 0, job[1])
		s.visual.step(0.02)
		cam.size = s.length * 0.62
		cam.look_at_from_position(Vector3(1.0, 0.95, -0.35) * s.length * 2.0, Vector3.ZERO)
		cam.current = true
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		cache[job[0] + job[1]] = ImageTexture.create_from_image(view.get_texture().get_image())
		s.queue_free()
	view.queue_free()
