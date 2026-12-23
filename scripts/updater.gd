class_name Updater
extends Control
## Startszene: holt vor dem Spiel die neueste ProjektR.pck aus den GitHub-Releases und startet damit neu.
## Hängt absichtlich von keinem anderen Skript ab, damit sich auch eine fehlerhafte Version noch aktualisieren kann.

const GAME := "res://scenes/app.tscn"
const RELEASES := "https://github.com/KrewanXDS/Projekt-R/releases/"
const SETTINGS := "user://einstellungen.cfg"

## Hinweis fürs Hauptmenü, wenn ein Update nicht von selbst ging.
static var note := ""

var _source := RELEASES
var _text := Label.new()
var _bar := ProgressBar.new()
var _http := HTTPRequest.new()
var _skipped := false

signal _answered(ok: bool, body: PackedByteArray)


static func build() -> int:
	return ProjectSettings.get_setting("application/config/build", 0)


static func version_text() -> String:
	var v: String = ProjectSettings.get_setting("application/config/version")
	return "Version %s, Stand %d" % [v, build()] if build() > 0 else "Version %s" % v


## So heißt die Godot-Version auch in version.json, z. B. "4.8-stable".
static func engine() -> String:
	var v := Engine.get_version_info()
	return "%d.%d%s-%s" % [v.major, v.minor, ".%d" % v.patch if v.patch > 0 else "", v.status]


static func open_download() -> void:
	OS.shell_open(RELEASES + "latest")


func _ready() -> void:
	print("Projekt R, ", version_text())
	if _wanted():
		_build_screen()
		if await _update():
			_restart()
			return
	get_tree().change_scene_to_file.call_deferred(GAME)


func _wanted() -> bool:
	var wanted := OS.has_feature("template")
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--update-from="):
			return false    # Prüfläufe und der Neustart nach einem Update
		_source = a.trim_prefix("--update-from=")
		wanted = true
	var c := ConfigFile.new()
	c.load(SETTINGS)
	return wanted and build() > 0 and c.get_value("spiel", "updates", true) == true


## true, wenn die neue Datei an ihrem Platz liegt.
func _update() -> bool:
	var info := await _version()
	if int(info.get("build", 0)) <= build():
		return false
	if info.get("engine", "") != engine():
		note = "Es gibt eine neue Version, die du einmal ganz herunterladen musst."
		return false
	_text.text = "Version %s, Stand %d wird geladen …  Esc überspringt" % [info.get("version", ""), int(info.build)]
	_bar.show()
	var data := await _get_file("download/%s/ProjektR.pck" % info.get("tag", ""), 180.0)
	if _skipped:
		return false
	if data.is_empty():
		note = "Das Update konnte nicht geladen werden. Beim nächsten Start versucht es das Spiel erneut."
		return false
	return _install(data, info.get("sha256", ""))


func _version() -> Dictionary:
	var json := JSON.new()
	json.parse((await _get_file("latest/download/version.json", 6.0)).get_string_from_utf8())
	return json.data if json.data is Dictionary else {}


## Leer bei jedem Fehler, auch ohne Netz.
func _get_file(path: String, timeout: float) -> PackedByteArray:
	if _skipped:
		return PackedByteArray()
	_http.timeout = timeout
	if _http.request(_source + path) != OK:
		return PackedByteArray()
	var answer: Array = await _answered
	return answer[1] if answer[0] else PackedByteArray()


## Tauscht die Datei neben der .exe. Danach darf das laufende Spiel nichts mehr nachladen, es muss neu starten.
func _install(data: PackedByteArray, sha256: String) -> bool:
	var exe := OS.get_executable_path()
	var pck := exe.get_base_dir().path_join(exe.get_file().get_basename() + ".pck")
	var fresh := pck + ".neu"
	var old := pck + ".alt"
	note = "Das Update ließ sich nicht speichern. Liegt das Spiel in einem Ordner, in den du schreiben darfst?"
	var f := FileAccess.open(fresh, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(data)
	f.close()
	if FileAccess.get_sha256(fresh) != sha256:
		DirAccess.remove_absolute(fresh)
		note = "Das Update kam beschädigt an. Beim nächsten Start versucht es das Spiel erneut."
		return false
	if FileAccess.file_exists(old):
		DirAccess.remove_absolute(old)
	if DirAccess.rename_absolute(pck, old) != OK:
		return false
	if DirAccess.rename_absolute(fresh, pck) != OK:
		DirAccess.rename_absolute(old, pck)
		return false
	return true


func _restart() -> void:
	var args := PackedStringArray(["--", "--updated"])
	if DisplayServer.get_name() == "headless":
		args.insert(0, "--headless")
	OS.set_restart_on_exit(true, args)
	get_tree().quit()


func _build_screen() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(0.01, 0.015, 0.03)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	center.add_child(column)
	_text.text = "Suche nach Updates …"
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.add_theme_font_size_override("font_size", 22)
	column.add_child(_text)
	_bar.custom_minimum_size = Vector2(560, 10)
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.hide()
	column.add_child(_bar)
	add_child(_http)
	_http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		_answered.emit(result == HTTPRequest.RESULT_SUCCESS and code == 200, body))


func _process(_delta: float) -> void:
	if _http.get_body_size() > 0:
		_bar.value = float(_http.get_downloaded_bytes()) / _http.get_body_size()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _http.is_inside_tree() and not _skipped:
		_skipped = true
		_http.cancel_request()
		_answered.emit(false, PackedByteArray())
