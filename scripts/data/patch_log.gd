class_name PatchLog
## Patch-Notizen aus patches/. Je Version eine Datei <Version>.json und Bilder <Version>.jpg, <Version>_2.jpg und so weiter.
## Wer eine Version veröffentlicht, legt nur diese Dateien an. HubTest bricht ab, wenn sie fehlen.

const DIR := "res://patches"

static var _all: Array[Dictionary] = []


## Neueste zuerst: {version, titel, datum, punkte, bilder}. Einträge für spätere Versionen bleiben verborgen.
static func all() -> Array[Dictionary]:
	if _all.is_empty():
		var current := number(ProjectSettings.get_setting("application/config/version"))
		var files := ResourceLoader.list_directory(DIR)
		for f in files:
			var version := f.trim_suffix(".json")
			if version == f or number(version) > current:
				continue
			var data: Variant = (load("%s/%s" % [DIR, f]) as JSON).data
			if not data is Dictionary:
				continue
			var entry: Dictionary = data.duplicate()
			entry.version = version
			entry.bilder = []
			for image in files:
				var base := image.get_basename()
				if image.get_extension() in ["jpg", "png", "webp"] and (base == version or base.begins_with(version + "_")):
					entry.bilder.append("%s/%s" % [DIR, image])
			entry.bilder.sort_custom(func(a: String, b: String) -> bool: return a.get_basename() < b.get_basename())
			_all.append(entry)
		_all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return number(a.version) > number(b.version))
	return _all


## "0.10.1" -> 10001, damit 0.10 nach 0.9 kommt.
static func number(version: String) -> int:
	var p := version.split(".")
	var n := 0
	for i in 3:
		n = n * 1000 + (p[i].to_int() if i < p.size() else 0)
	return n


## "2026-12-24" -> "24.12.2026"
static func date_text(entry: Dictionary) -> String:
	var p := str(entry.get("datum", "")).split("-")
	p.reverse()
	return ".".join(p)
