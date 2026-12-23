class_name Hotkeys
## Alle Tasten der Schlacht an einer Stelle. Es sind bewusst wenige.
## Buchstaben gelten so, wie sie auf der Tastatur stehen (QWERTZ).

const LIST := [
	["Überall", [
		["pause", [KEY_SPACE], "Leertaste", "Pause, Befehle bleiben möglich"],
		["ansicht", [KEY_V], "V", "Brücke / Vogelperspektive"],
		["faehigkeit_1", [KEY_Q], "Q  E  R", "Spezialfähigkeiten auslösen"],
		["faehigkeit_2", [KEY_E], "", ""],
		["faehigkeit_3", [KEY_R], "", ""],
		["eingriff", [KEY_G], "G", "Eingriffsgruppe rufen"],
		["staffel", [KEY_0, KEY_KP_0], "0", "Nächste eigene Jägerstaffel rufen oder wählen"],
		["sitz", [KEY_F], "F", "Vom Kommandosessel aufstehen / hinsetzen"],
		["ja", [KEY_J, KEY_ENTER, KEY_KP_ENTER], "J", "Ja, einverstanden"],
		["nein", [KEY_N, KEY_BACKSPACE], "N", "Nein"],
		["hilfe", [KEY_H], "H", "Diese Übersicht"],
		["menue", [KEY_ESCAPE], "Esc", "Zurück / Menü"],
	]],
]


static func action_for(e: InputEventKey) -> String:
	for cat: Array in LIST:
		for h: Array in cat[1]:
			if e.keycode in h[1]:
				return h[0]
	return ""


## Ziffer 1 bis 9, auch vom Ziffernblock. 0, wenn es keine ist.
static func digit(e: InputEventKey) -> int:
	if e.keycode >= KEY_1 and e.keycode <= KEY_9:
		return e.keycode - KEY_0
	if e.keycode >= KEY_KP_1 and e.keycode <= KEY_KP_9:
		return e.keycode - KEY_KP_0
	return 0
