class_name App
extends Node
## Wurzel des Spiels: wechselt zwischen der Brücke (Kampagne, Hauptmenü) und der Schlacht.

var hub: Hub
var battle: Main


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--galaxytest"):
			GalaxyTest.simulate(get_tree(), int(a.get_slice("=", 1)), int(a.get_slice("=", 2)), int(a.get_slice("=", 3)))
			return
		if a.begins_with("--autotest") or a.begins_with("--shots="):
			add_child(Main.new())
			return
	randomize()
	hub = Hub.new()
	hub.battle_wanted.connect(start_battle)
	hub.single_battle_wanted.connect(start_battle.bind({}))
	add_child(hub)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hubtest"):
			var parts := a.split("=")
			HubTest.run(self, parts[1] if parts.size() > 1 else "", parts[2] if parts.size() > 2 else "")
			return
	Settings.apply_window()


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
