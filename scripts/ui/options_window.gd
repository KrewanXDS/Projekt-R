class_name OptionsWindow
extends Control
## Die Optionen als Fenster über allem anderen, für Schlacht und Kampagne. Auf der Brücke zeigt HubUi dieselbe Ansicht.


static func open(layer: Node) -> void:
	layer.add_child(OptionsWindow.new())


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	var shade := ColorRect.new()
	shade.color = Color(0, 0.01, 0.03, 0.7)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	panel.add_child(UiKit.column([UiKit.row([UiKit.wide(UiKit.label("Optionen", 24, UiKit.TEXT, true)),
		UiKit.button("Schließen", queue_free, "Esc", "", false, 14)]), HSeparator.new(), OptionsView.new()], 10))


## Solange das Fenster offen ist, kommt keine Taste im Spiel an.
func _unhandled_key_input(e: InputEvent) -> void:
	if (e as InputEventKey).keycode == KEY_ESCAPE and e.is_pressed():
		queue_free()
	get_viewport().set_input_as_handled()
