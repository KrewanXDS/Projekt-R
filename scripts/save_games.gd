class_name SaveGames
## Spielstände in user://spielstaende. Jede Datei: erst Kopfdaten für die Liste, dann der Zustand der Galaxie.

const QUICK := "Schnellstand"
const AUTO := "Automatisch"
const BEFORE_BATTLE := "Vor der Schlacht"


static var dir := "user://spielstaende"


static func save(g: Galaxy, title: String) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var path := "%s/%s.sav" % [dir, title.validate_filename()]
	# Erst daneben schreiben, dann tauschen. So bleibt bei einem Absturz der alte Stand heil.
	var f := FileAccess.open(path + ".neu", FileAccess.WRITE)
	if f == null:
		return false
	f.store_var({"title": title, "player": g.player, "turn": g.turn, "saved": Time.get_datetime_string_from_system(false, true),
		"systems": g.systems_of(g.player).size(), "version": Galaxy.SAVE_VERSION})
	f.store_var(g.to_dict())
	f.close()
	return DirAccess.rename_absolute(path + ".neu", path) == OK


static func next_title() -> String:
	var n := 1
	while FileAccess.file_exists("%s/Spielstand %d.sav" % [dir, n]):
		n += 1
	return "Spielstand %d" % n


## Neueste zuerst.
static func list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var folder := DirAccess.open(dir)
	if folder == null:
		return out
	for file in folder.get_files():
		if not file.ends_with(".sav"):
			continue
		var f := FileAccess.open(dir + "/" + file, FileAccess.READ)
		var head: Variant = f.get_var() if f and f.get_length() > 8 else null
		# Stände älterer Versionen passen nicht mehr zu den Regeln und bleiben außen vor.
		if head is Dictionary and head.has("saved") and int(head.get("version", 1)) == Galaxy.SAVE_VERSION:
			head.path = dir + "/" + file
			head.time = FileAccess.get_modified_time(head.path)
			out.append(head)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.time > b.time)
	return out


## null, wenn die Datei fehlt, beschädigt oder aus einer anderen Version ist.
static func load_game(path: String) -> Galaxy:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 8:
		return null
	f.get_var()
	var state: Variant = f.get_var()
	return Galaxy.from_dict(state) if state is Dictionary else null


static func path_of(title: String) -> String:
	return "%s/%s.sav" % [dir, title.validate_filename()]


static func remove(path: String) -> void:
	DirAccess.remove_absolute(path)
