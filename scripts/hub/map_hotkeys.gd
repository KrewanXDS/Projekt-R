class_name MapHotkeys
## Tasten auf der Brücke und an der Galaxiekarte. Format wie Hotkeys.LIST.

const LIST := [
	["Runde und Ansicht", [
		["runde", [KEY_SPACE], "Leertaste", "Runde beenden, auch mit Eingabe"],
		["ansicht", [KEY_V], "V", "Galaxiekarte / Brücke"],
		["sessel", [KEY_Q], "Q", "In den Kommandosessel, aufstehen"],
		["benutzen", [KEY_E], "E", "Brücke: Station benutzen"],
		["flaggschiff", [KEY_HOME], "Pos1", "Karte: zum Flaggschiff"],
		["zentrieren", [KEY_C], "C", "Karte: zur Auswahl"],
		["ereignis", [KEY_J], "J", "Karte: zum letzten Ereignis"],
	]],
	["Stationen", [
		["forschung", [KEY_F], "F", "Forschung"],
		["schiffbau", [KEY_P], "P", "Schiffbau"],
		["ausruestung", [KEY_I], "I", "Ausrüstung, Farben und Name"],
		["flotten", [KEY_G], "G", "Flotten"],
		["kommandanten", [KEY_Y], "Y", "Kommandanten auswählen und leveln"],
		["diplomatie", [KEY_K], "K", "Diplomatie und Kriege"],
		["reich", [KEY_R], "R", "Reich und Planeten"],
		["logbuch", [KEY_L], "L", "Logbuch"],
		["naechster_bau", [KEY_B], "B", "Nächstes System ohne Bauauftrag"],
	]],
	["Flotten", [
		["flotte_weiter", [KEY_TAB], "Tab", "Nächste Flotte"],
		["untaetig", [KEY_U], "U", "Nächste untätige Flotte"],
		["flotte_1", [KEY_1, KEY_F1], "1 bis 9", "Flotte 1 bis 9 wählen"],
		["flotte_2", [KEY_2, KEY_F2], "", ""],
		["flotte_3", [KEY_3, KEY_F3], "", ""],
		["flotte_4", [KEY_4, KEY_F4], "", ""],
		["flotte_5", [KEY_5], "", ""],
		["flotte_6", [KEY_6], "", ""],
		["flotte_7", [KEY_7], "", ""],
		["flotte_8", [KEY_8], "", ""],
		["flotte_9", [KEY_9], "", ""],
		["vereinen", [KEY_M], "M", "Flotten im System vereinen"],
		["teilen", [KEY_T], "T", "Markierte Schiffe abteilen"],
		["stopp", [KEY_X], "X", "Weg löschen"],
		["werft", [KEY_Z], "Z", "Zur nächsten Werft, reparieren"],
	]],
	["Schlachtmeldung", [
		["ja", [KEY_ENTER, KEY_KP_ENTER], "Eingabe", "Selbst führen, annehmen"],
		["automatisch", [KEY_A], "A", "Automatisch auswerten"],
		["nein", [KEY_BACKSPACE], "Rücktaste", "Ausweichen, ablehnen"],
	]],
	["Spiel", [
		["schnellspeichern", [KEY_F5], "F5", "Schnell speichern"],
		["schnellladen", [KEY_F9], "F9", "Schnellstand laden"],
		["optionen", [KEY_O], "O", "Optionen"],
		["hilfe", [KEY_H], "H", "Diese Übersicht"],
		["ton", [KEY_N], "N", "Ton an / aus"],
		["vollbild", [KEY_F11], "F11", "Vollbild an / aus"],
		["menue", [KEY_ESCAPE], "Esc", "Schließen, Menü"],
	]],
]


static func action_for(e: InputEventKey) -> String:
	for cat: Array in LIST:
		for h: Array in cat[1]:
			if e.keycode in h[1]:
				return h[0]
	return ""


## Tastenname einer Aktion für Beschriftungen.
static func label(action: String) -> String:
	for cat: Array in LIST:
		for h: Array in cat[1]:
			if h[0] == action:
				return h[2]
	return ""
