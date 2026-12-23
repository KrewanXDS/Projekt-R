class_name App
extends Node
## Wurzel des Spiels: wechselt zwischen der Brücke (Kampagne) und der Schlacht.

var battle: Main


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--galaxytest"):
			GalaxyTest.simulate(get_tree(), int(a.get_slice("=", 1)), int(a.get_slice("=", 2)), int(a.get_slice("=", 3)))
			return
		if a.begins_with("--autotest") or a.begins_with("--shots="):
			add_child(Main.new())
			return
