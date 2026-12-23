class_name App
extends Node
## Wurzel des Spiels: wechselt zwischen der Brücke (Kampagne, Hauptmenü) und der Schlacht.

var hub: Hub
var battle: Main
var _fps := Label.new()
var career: CareerMenu                  # nur, solange der Kampagnenmodus läuft


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--galaxytest"):
			GalaxyTest.simulate(get_tree(), int(a.get_slice("=", 1)), int(a.get_slice("=", 2)), int(a.get_slice("=", 3)))
			return
		if a.begins_with("--autotest") or a.begins_with("--shots="):
			add_child(Main.new())
			return
		if a.begins_with("--careertest") or a.begins_with("--careershots"):
			CareerTest.run(self, a)
			return
	randomize()
	_fps_label()
	hub = Hub.new()
	hub.battle_wanted.connect(start_battle)
	hub.single_battle_wanted.connect(start_battle.bind({}))
	hub.career_wanted.connect(start_career, CONNECT_DEFERRED)
	add_child(hub)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hubtest"):
			var parts := a.split("=")
			HubTest.run(self, parts[1] if parts.size() > 1 else "", parts[2] if parts.size() > 2 else "")
			return
	Settings.apply_window()


func _fps_label() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_fps.position = Vector2(12, 52)
	_fps.add_theme_color_override("font_color", UiKit.GOOD)
	_fps.add_theme_color_override("font_outline_color", Color.BLACK)
	_fps.add_theme_constant_override("outline_size", 6)
	layer.add_child(_fps)


func _process(_dt: float) -> void:
	_fps.visible = Settings.value("grafik/bildrate_zeigen")
	if _fps.visible:
		_fps.text = "%d Bilder/s" % Engine.get_frames_per_second()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		Settings.focused = what == NOTIFICATION_APPLICATION_FOCUS_IN
		Settings.apply()


## setup leer: einzelne Schlacht ohne Kampagne.
func start_battle(setup: Dictionary) -> void:
	remove_child(hub)
	battle = Main.new()
	battle.campaign = setup
	battle.left.connect(_battle_left, CONNECT_DEFERRED)
	add_child(battle)


func _battle_left(result: Dictionary) -> void:
	battle.queue_free()
	remove_child(battle)
	battle = null
	add_child(hub)
	hub.space.apply_quality(Settings.value("grafik/stufe"))
	hub.bridge.cam.current = true
	if not result.is_empty():
		hub.battle_done(result)


# --- Kampagne vom Kanonier zum Admiral (scripts/career/) -----------------------------

func start_career() -> void:
	if hub:
		remove_child(hub)
	career = CareerMenu.new()
	career.mission_wanted.connect(_start_mission, CONNECT_DEFERRED)
	career.left.connect(_career_left, CONNECT_DEFERRED)
	add_child(career)


func _start_mission(setup: Dictionary) -> void:
	remove_child(career)
	battle = CareerMain.new()
	battle.campaign = setup
	battle.left.connect(_mission_left, CONNECT_DEFERRED)
	add_child(battle)


func _mission_left(result: Dictionary) -> void:
	battle.queue_free()
	remove_child(battle)
	battle = null
	add_child(career)
	career.activate()
	career.mission_done(result)


func _career_left() -> void:
	career.queue_free()
	remove_child(career)
	career = null
	add_child(hub)
	hub.space.apply_quality(Settings.value("grafik/stufe"))
	hub.bridge.cam.current = true
