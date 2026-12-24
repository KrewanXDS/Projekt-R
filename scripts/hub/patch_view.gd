class_name PatchView
## Patch-Notizen im Hauptmenü: das neueste Update als Karte und das Fenster mit allen Versionen.


## Karte rechts im Hauptmenü.
static func card(open: Callable) -> Control:
	var e: Dictionary = PatchLog.all()[0]
	var more := UiKit.button("Alle Updates (P)", open, "", "", false, 17)
	more.focus_mode = Control.FOCUS_ALL
	more.custom_minimum_size.y = 42.0
	var items: Array = [UiKit.row([UiKit.wide(UiKit.label("NEU IN VERSION %s" % e.version, 15, UiKit.WARN, true)), UiKit.label(PatchLog.date_text(e), 15, UiKit.DIM)])]
	if not e.bilder.is_empty():
		items.append(_picture(e.bilder[0], 420.0))
	var title := UiKit.wrap(e.titel, 420.0, 22)
	title.add_theme_font_override("font", UiKit.bold())
	items.append(title)
	items.append(_points(e.punkte.slice(0, 3), 420.0, 15))
	items.append(more)
	return UiKit.column(items, 9)


## Fenster: links die Versionen, rechts die gewählte.
static func page(chosen: int, pick: Callable) -> Control:
	var list: Array = []
	var all := PatchLog.all()
	for i in all.size():
		var b := UiKit.button("%s   %s" % [all[i].version, all[i].titel], pick.bind(i), "", "", i == chosen, 15)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.focus_mode = Control.FOCUS_ALL
		b.custom_minimum_size = Vector2(360, 40)
		if i == chosen:
			b.ready.connect(b.grab_focus)
		list.append(b)
	var e := all[chosen]
	var right: Array = [UiKit.label(e.titel, 28, UiKit.TEXT, true), UiKit.label("Version %s, %s" % [e.version, PatchLog.date_text(e)], 16, UiKit.DIM)]
	for path: String in e.bilder:
		right.append(_picture(path, 800.0))
		if right.size() == 3:                 # das erste Bild oben, weitere unter dem Text
			right.append(_points(e.punkte, 800.0, 18))
	if e.bilder.is_empty():
		right.append(_points(e.punkte, 800.0, 18))
	return UiKit.row([_scroll(UiKit.column(list, 5), 376.0), _scroll(UiKit.column(right, 12), 820.0)], 18)


static func _scroll(content: Control, width: float) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	s.custom_minimum_size = Vector2(width, 740)
	s.add_child(content)
	return s


static func _points(lines: Array, width: float, size: int) -> Control:
	var items: Array = []
	for l: String in lines:
		var mark := UiKit.label("•", size, UiKit.BLUE, true)
		mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		items.append(UiKit.row([mark, UiKit.wrap(l, width - 24.0, size)], 10))
	return UiKit.column(items, 5)


static func _picture(path: String, width: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.custom_minimum_size = Vector2(width, roundf(width * 9.0 / 16.0))
	return t
