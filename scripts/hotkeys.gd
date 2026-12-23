class_name Hotkeys
## Alle Tasten an einer Stelle. Buchstaben gelten so, wie sie auf der Tastatur stehen (QWERTZ).

const LIST := [
	["Allgemein", [
		["pause", [KEY_SPACE], "Leertaste", "Pause, Befehle bleiben möglich"],
		["ansicht", [KEY_V], "V", "Brücke / Vogelperspektive"],
		["schneller", [KEY_PLUS, KEY_KP_ADD], "+", "Zeit schneller"],
		["langsamer", [KEY_MINUS, KEY_KP_SUBTRACT], "-", "Zeit langsamer"],
		["hilfe", [KEY_H], "H", "Tastenübersicht"],
		["ton", [KEY_N], "N", "Ton an / aus"],
		["vollbild", [KEY_F11], "F11", "Vollbild an / aus"],
		["menue", [KEY_ESCAPE], "Esc", "Menü"],
	]],
	["Steuer", [
		["links", [KEY_LEFT], "Pfeil links", "Nach Backbord drehen"],
		["rechts", [KEY_RIGHT], "Pfeil rechts", "Nach Steuerbord drehen"],
		["schub_hoch", [KEY_UP], "Pfeil hoch", "Mehr Schub"],
		["schub_runter", [KEY_DOWN], "Pfeil runter", "Weniger Schub"],
		["kurs", [KEY_C], "C", "Kurs auf das Ziel"],
		["breitseite", [KEY_B], "B", "Breitseite zum Ziel"],
		["stopp", [KEY_X], "X", "Maschinen stopp"],
	]],
	["Waffen und Technik", [
		["ziel_blick", [KEY_T], "T / Linksklick", "Ziel im Fadenkreuz erfassen"],
		["ziel_weiter", [KEY_TAB], "Tab", "Nächstes Ziel"],
		["teilziel", [KEY_R], "R", "Teilziel wechseln"],
		["feuer", [KEY_F], "F", "Feuer frei / einstellen"],
		["torpedo", [KEY_G], "G", "Torpedos abfeuern"],
		["e_waffen", [KEY_6], "6", "Energie auf Waffen"],
		["e_schilde", [KEY_7], "7", "Energie auf Schilde"],
		["e_antrieb", [KEY_8], "8", "Energie auf Antrieb"],
		["e_normal", [KEY_9], "9", "Energie ausgeglichen"],
		["reparatur", [KEY_L], "L", "Reparaturtrupps schicken"],
	]],
	["Flotte", [
		["schiff_1", [KEY_1], "1 bis 5", "Schiff wählen, mit Umschalt mehrere"],
		["schiff_2", [KEY_2], "", ""],
		["schiff_3", [KEY_3], "", ""],
		["schiff_4", [KEY_4], "", ""],
		["schiff_5", [KEY_5], "", ""],
		["alle", [KEY_0], "0", "Alle Schiffe wählen"],
		["o_angriff", [KEY_F1], "F1", "Mein Ziel angreifen"],
		["o_flanke", [KEY_F2], "F2", "Mein Ziel flankieren"],
		["o_folgen", [KEY_F3], "F3", "In Formation folgen"],
		["o_halten", [KEY_F4], "F4", "Position halten"],
		["o_decken", [KEY_F5], "F5", "Flaggschiff decken"],
		["o_rueckzug", [KEY_F6], "F6", "Rückzug"],
		["alpha", [KEY_J], "J", "Eingriffsgruppe Alpha rufen"],
		["beta", [KEY_K], "K", "Eingriffsgruppe Beta rufen"],
		["ja", [KEY_ENTER, KEY_KP_ENTER], "Eingabe", "Bitte des Kapitäns annehmen"],
		["nein", [KEY_BACKSPACE], "Rücktaste", "Bitte ablehnen"],
	]],
]


static func action_for(e: InputEventKey) -> String:
	for cat: Array in LIST:
		for h: Array in cat[1]:
			if e.keycode in h[1]:
				return h[0]
	return ""
