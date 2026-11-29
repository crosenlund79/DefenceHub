## Palette, fonts, theme and small widget helpers for the terminal look.
class_name Look
extends RefCounted

const BG := Color("040907")
const PANEL := Color(0.03, 0.06, 0.047, 0.94)
const LINE := Color("24503a")
const LINE_BRIGHT := Color("5fae7c")
const GREEN := Color("8fd9a6")
const GREEN_DIM := Color("4f8c66")
const TEXT := Color("b3d9bd")
const TEXT_DIM := Color("6a947a")
const AMBER := Color("d9a443")
const AMBER_DIM := Color("8a6a2e")
const RED := Color("d0503f")
const RED_DIM := Color("7a2e26")
const ALIEN := Color("9cc8d0")
const WHITE := Color("e6f2e8")

static var font_body: Font
static var font_bold: Font
static var font_title: Font
static var theme: Theme


static func init() -> void:
	if theme != null:
		return
	font_body = _font("res://assets/fonts/PixelOperatorMono.ttf")
	font_bold = _font("res://assets/fonts/PixelOperator-Bold.ttf")
	font_title = _font("res://assets/fonts/PixelOperator8-Bold.ttf")
	theme = _build_theme()


static func _font(path: String) -> Font:
	var f: FontFile = load(path) if ResourceLoader.exists(path) else null
	if f == null:
		return ThemeDB.fallback_font
	f.hinting = TextServer.HINTING_NONE
	return f


static func box(bg: Color, border: Color, width := 1, margin := 8.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_content_margin_all(margin)
	s.anti_aliasing = false
	return s


static func _build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font_body
	t.default_font_size = 16
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("normal", "Button", box(Color(0.04, 0.09, 0.065, 0.95), LINE, 1, 6))
	t.set_stylebox("hover", "Button", box(Color(0.07, 0.17, 0.11, 0.98), LINE_BRIGHT, 1, 6))
	t.set_stylebox("pressed", "Button", box(Color(0.2, 0.14, 0.04, 0.98), AMBER, 1, 6))
	t.set_stylebox("disabled", "Button", box(Color(0.025, 0.045, 0.035, 0.9), Color(0.12, 0.19, 0.15), 1, 6))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", GREEN)
	t.set_color("font_hover_color", "Button", WHITE)
	t.set_color("font_pressed_color", "Button", AMBER)
	t.set_color("font_disabled_color", "Button", Color(0.28, 0.38, 0.32))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, LINE, 1, 10))
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_font("normal_font", "RichTextLabel", font_body)
	t.set_font("bold_font", "RichTextLabel", font_bold)
	t.set_font_size("normal_font_size", "RichTextLabel", 16)
	t.set_font_size("bold_font_size", "RichTextLabel", 16)
	t.set_stylebox("scroll", "VScrollBar", box(Color(0, 0, 0, 0.25), Color(0, 0, 0, 0), 0, 0))
	t.set_stylebox("grabber", "VScrollBar", box(LINE, LINE, 0, 0))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(LINE_BRIGHT, LINE_BRIGHT, 0, 0))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(AMBER_DIM, AMBER_DIM, 0, 0))
	return t


static func label(text: String, size := 16, color := TEXT, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font != null:
		l.add_theme_font_override("font", font)
	return l


## A bordered panel with a header strip. Returns {panel, body, title}.
static func panel(title: String, accent := GREEN_DIM) -> Dictionary:
	var pc := PanelContainer.new()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	pc.add_child(vb)
	var title_label: Label = null
	if title != "":
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 8)
		var tick := ColorRect.new()
		tick.color = accent
		tick.custom_minimum_size = Vector2(4, 14)
		tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(tick)
		title_label = label(title, 16, accent, font_bold)
		head.add_child(title_label)
		vb.add_child(head)
		vb.add_child(rule())
	return {"panel": pc, "body": vb, "title": title_label}


static func rule(color := LINE) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func place(c: Control, rect: Rect2) -> Control:
	c.position = rect.position
	c.size = rect.size
	return c


static func hex(c: Color) -> String:
	return c.to_html(false)


static func clock(seconds: float) -> String:
	var s := maxi(int(ceil(seconds)), 0)
	return "%02d:%02d" % [s / 60, s % 60]
