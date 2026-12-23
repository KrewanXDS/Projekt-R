class_name Space
extends Node3D
## Himmel, Sonne, Planet und Bildeinstellungen.

const SUN_DIR := Vector3(0.62, 0.34, -0.42)      # Richtung zur Sonne
const BODY_POS := Vector3(-15000, 1500, -34000)     # höher als Planeten, damit die Konsolen nichts verdecken
const PLANET_POS := Vector3(-21000, -15500, -30000)
const QUALITY: Array[String] = ["Niedrig", "Mittel", "Hoch"]

var env: Environment
var sun: DirectionalLight3D
var planet: MeshInstance3D
var planet_mat: ShaderMaterial
var air: MeshInstance3D
var air_mat: ShaderMaterial
var body: Node3D                     # Asteroiden, Nebel und Ähnliches statt eines Planeten


func _ready() -> void:
	add_to_group("raum")
	var dir := SUN_DIR.normalized()
	sun = DirectionalLight3D.new()
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, -dir)
	sun.light_color = Color(1.0, 0.94, 0.86)
	sun.light_energy = 2.2
	sun.light_angular_distance = 0.3
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 3500.0
	sun.directional_shadow_split_1 = 0.01
	sun.directional_shadow_split_2 = 0.09
	sun.directional_shadow_split_3 = 0.32
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.06
	var fill := DirectionalLight3D.new()             # Widerschein des Planeten
	add_child(fill)
	fill.look_at_from_position(Vector3.ZERO, Vector3(0.35, 0.75, 0.25))
	fill.light_color = Color(0.35, 0.55, 0.9)
	fill.light_cull_mask = 1
	fill.light_energy = 0.65
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY

	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/space_sky.gdshader")
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.38, 0.42, 0.50)
	env.ambient_light_energy = 0.5
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 7.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	_planet(PLANET_POS, 17000.0, dir)
	_dust()


func _planet(pos: Vector3, r: float, dir: Vector3) -> void:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 192
	s.rings = 96
	m.mesh = s
	m.position = pos
	m.rotation = Vector3(1.25, 0.4, 0.5)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/planet.gdshader")
	mat.set_shader_parameter("sun_dir", dir)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	planet = m
	planet_mat = mat
	var a := MeshInstance3D.new()
	var s2 := s.duplicate() as SphereMesh
	s2.radius = r * 1.025
	s2.height = r * 2.05
	a.mesh = s2
	a.position = pos
	var am := ShaderMaterial.new()
	am.shader = preload("res://shaders/atmosphere.gdshader")
	am.set_shader_parameter("sun_dir", dir)
	a.material_override = am
	a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(a)
	air = a
	air_mat = am


## Tauscht den Ort vor dem Fenster. kind wie in GalaxyDB.PLANETS.
func set_planet(kind: String, seed_value: float) -> void:
	if body:
		body.queue_free()
		body = null
	if GalaxyDB.is_planet(kind):
		PlanetLook.apply(planet_mat, kind, seed_value)
		var c := PlanetLook.air(kind)
		air_mat.set_shader_parameter("air", Vector3(c.r, c.g, c.b))
	else:
		body = BodyLook.wide(kind, seed_value, BODY_POS, SUN_DIR.normalized())
		add_child(body)
	show_site(true)


func show_site(on: bool) -> void:
	planet.visible = on and body == null
	air.visible = planet.visible
	if body:
		body.visible = on


func _dust() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.9
	mm.mesh = q
	mm.instance_count = 450
	mm.custom_aabb = AABB(Vector3.ONE * -60000, Vector3.ONE * 120000)
	for i in 450:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(randf(), randf(), randf()) * 700.0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/dust.gdshader")
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func apply_quality(q: int) -> void:
	var vp := get_viewport()
	var own := clampf(Settings.value("grafik/aufloesung"), 0.0, 1.0)
	var res: float = own if own > 0.0 else [0.67, 0.85, 1.0][q]
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if res < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = res
	env.adjustment_brightness = Settings.value("grafik/helligkeit")
	env.glow_enabled = Settings.value("grafik/leuchten")
	vp.msaa_3d = [Viewport.MSAA_2X, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q > 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	env.ssao_enabled = q > 0
	env.ssao_radius = 0.8
	env.ssao_intensity = 1.6
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 8192][q], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q])


## Passende Stufe für die eingebaute Grafikkarte.
static func guess_quality() -> int:
	var gpu := RenderingServer.get_video_adapter_name().to_lower()
	if "1650" in gpu or "1050" in gpu or "1060" in gpu or "vega" in gpu:
		return 1
	if "intel" in gpu or "llvmpipe" in gpu:
		return 0
	return 2
