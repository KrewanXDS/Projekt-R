class_name UiKit
## Farben, Theme und kleine Bausteine der Oberfläche auf der Brücke.

const BG := Color(0.02, 0.045, 0.085, 0.90)
const LINE := Color(0.35, 0.62, 0.9, 0.55)
const TEXT := Color(0.86, 0.93, 1.0)
const DIM := Color(0.56, 0.68, 0.80)
const GOOD := Color(0.45, 0.92, 0.62)
const WARN := Color(1.0, 0.74, 0.30)
const BAD := Color(1.0, 0.36, 0.28)
const BLUE := Color(0.38, 0.72, 1.0)

static var _bold: Font


static func bold() -> Font:
	if _bold == null:
		var v := FontVariation.new()
		v.base_font = preload("res://fonts/Exo2.ttf")
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 650}
		_bold = v
	return _bold


static func level_color(v: float) -> Color:
	return GOOD if v > 0.6 else (WARN if v > 0.3 else BAD)


static func kind_color(kind: String) -> Color:
	return {"gut": GOOD, "warnung": WARN, "krieg": BAD}.get(kind, BLUE)


static func box(bg: Color, line: Color, pad := 10.0, border := 1) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = line
	b.set_border_width_all(border)
	b.set_content_margin_all(pad)
	return b


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = preload("res://fonts/Exo2.ttf")
	t.default_font_size = 17
	t.set_stylebox("panel", "PanelContainer", box(BG, LINE, 14.0))
	t.set_color("font_color", "Label", TEXT)
	t.set_font("font", "Button", bold())
	for s: Array in [["normal", Color(0.04, 0.09, 0.15, 0.95), LINE], ["hover", Color(0.08, 0.19, 0.31, 0.98), BLUE],
			["pressed", Color(0.10, 0.28, 0.45, 1.0), BLUE], ["disabled", Color(0.03, 0.05, 0.08, 0.8), Color(LINE, 0.2)]]:
		var b := box(s[1], s[2], 6.0)
		b.content_margin_left = 12.0
		b.content_margin_right = 12.0
		t.set_stylebox(s[0], "Button", b)
	t.set_stylebox("focus", "Button", box(Color(BLUE, 0.10), BLUE, 6.0, 2))
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		t.set_stylebox(s, "OptionButton", t.get_stylebox(s, "Button"))
	t.set_font("font", "OptionButton", bold())
	t.set_color("font_color", "OptionButton", TEXT)
	t.set_stylebox("panel", "PopupMenu", box(Color(0.01, 0.025, 0.05, 0.98), LINE, 8.0))
	t.set_stylebox("hover", "PopupMenu", box(Color(0.10, 0.28, 0.45), BLUE, 4.0))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_constant("v_separation", "PopupMenu", 10)
	for s: Array in [["slider", Color(1, 1, 1, 0.12)], ["grabber_area", Color(BLUE, 0.75)], ["grabber_area_highlight", BLUE]]:
		var b := box(s[1], Color.TRANSPARENT, 0.0, 0)
		b.content_margin_top = 3.0
		b.content_margin_bottom = 3.0
		t.set_stylebox(s[0], "HSlider", b)
	for s: Array in [["grabber", TEXT], ["grabber_highlight", Color.WHITE], ["grabber_disabled", DIM]]:
		var img := Image.create_empty(10, 24, false, Image.FORMAT_RGBA8)
		img.fill(s[1])
		t.set_icon(s[0], "HSlider", ImageTexture.create_from_image(img))
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(DIM, 0.6))
	t.set_stylebox("panel", "TooltipPanel", box(Color(0.01, 0.025, 0.05, 0.98), LINE, 10.0))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", 16)
	t.set_stylebox("separator", "HSeparator", box(Color(0, 0, 0, 0), Color(LINE, 0.25), 0.0))
	t.set_stylebox("background", "ProgressBar", box(Color(1, 1, 1, 0.10), Color.TRANSPARENT, 0.0, 0))
	t.set_stylebox("fill", "ProgressBar", box(Color.WHITE, Color.TRANSPARENT, 0.0, 0))
	return t


static func label(text: String, size := 17, c := TEXT, strong := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	if strong:
		l.add_theme_font_override("font", bold())
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	return l


static func wrap(text: String, width: float, size := 17, c := TEXT) -> Label:
	var l := label(text, size, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


## problem: Grund, warum der Knopf gesperrt ist. Steht dann im Hinweistext.
static func button(text: String, what: Callable, tip := "", problem := "", active := false, size := 16) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = problem != ""
	b.tooltip_text = tip + ("\n" if tip != "" and problem != "" else "") + problem
	b.add_theme_font_size_override("font_size", size)
	if active:
		var on := box(Color(0.10, 0.26, 0.42, 0.95), BLUE, 6.0, 2)
		on.content_margin_left = 12.0
		on.content_margin_right = 12.0
		b.add_theme_stylebox_override("normal", on)
	b.pressed.connect(Sound.click)
	b.pressed.connect(what)
	return b


static func bar(v: float, c: Color, width := 120.0, height := 6.0) -> ProgressBar:
	var p := ProgressBar.new()
	p.max_value = 1.0
	p.step = 0.0
	p.value = v
	p.show_percentage = false
	p.custom_minimum_size = Vector2(width, height)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.modulate = c
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


static func row(items: Array, gap := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	for i: Control in items:
		h.add_child(i)
	return h


static func column(items: Array, gap := 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	for i: Control in items:
		v.add_child(i)
	return v


static func wide(c: Control, width := 0.0) -> Control:
	if width > 0.0:
		c.custom_minimum_size.x = width
	else:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func card(content: Control, line := Color(LINE, 0.25)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Color(1, 1, 1, 0.03), line, 9.0))
	p.add_child(content)
	return p
