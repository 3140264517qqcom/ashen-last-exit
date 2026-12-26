class_name US
extends RefCounted

## Shared visual language for all of the game's UI.

const C_BG := Color("#071214")
const C_BG2 := Color("#0d1e20")
const C_PANEL := Color(0.035, 0.078, 0.084, 0.94)
const C_PANEL_SOFT := Color(0.04, 0.085, 0.09, 0.74)
const C_BONE := Color("#ece3ce")
const C_BONE_DIM := Color("#c8c2b2")
const C_MUTED := Color("#8c9d97")
const C_FAINT := Color("#5c6f6b")
const C_AMBER := Color("#ff9148")
const C_ORANGE := Color("#e5662c")
const C_TEAL := Color("#7bd3c9")
const C_GREEN := Color("#73dc9c")
const C_RED := Color("#e8543e")
const C_YELLOW := Color("#f2c56a")
const C_LINE := Color(0.42, 0.57, 0.54, 0.32)

const FONT_PATHS := {
	"body": "res://assets/fonts/NotoSansSC-Regular.otf",
	"bold": "res://assets/fonts/NotoSansSC-Bold.otf",
	"serif": "res://assets/fonts/NotoSerifSC-VF.ttf",
	"heavy": "res://assets/fonts/SourceHanSerifSC-Heavy.ttf",
	"mono": "res://assets/fonts/DejaVuSansMono-Bold.ttf",
}

static var _font_cache: Dictionary = {}


static func font(kind: String = "body") -> Font:
	if not _font_cache.has(kind):
		_font_cache[kind] = load(FONT_PATHS.get(kind, FONT_PATHS["body"]))
	return _font_cache[kind]


static func painter_rect(color: Color, radius: int = 0, border: Color = Color.TRANSPARENT, border_w: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	if radius > 0:
		sb.corner_radius_top_left = radius
		sb.corner_radius_top_right = radius
		sb.corner_radius_bottom_left = radius
		sb.corner_radius_bottom_right = radius
	if border_w > 0:
		sb.border_color = border
		sb.border_width_left = border_w
		sb.border_width_right = border_w
		sb.border_width_top = border_w
		sb.border_width_bottom = border_w
	return sb


static func full_rect(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func margin_box(left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_right", right)
	m.add_theme_constant_override("margin_bottom", bottom)
	return m


static func label(text: String, size: int = 20, color: Color = C_BONE, kind: String = "body", shadow: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(kind))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if shadow:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.72))
		l.add_theme_constant_override("shadow_offset_x", 2)
		l.add_theme_constant_override("shadow_offset_y", 3)
	return l


static func label_outline(text: String, size: int, color: Color, kind: String = "bold", outline: int = 4, outline_color: Color = Color(0, 0, 0, 0.6)) -> Label:
	var l := label(text, size, color, kind)
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_outline_color", outline_color)
	return l


static func rich(text: String, size: int = 22, color: Color = C_BONE, kind: String = "serif") -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.selection_enabled = false
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", font(kind))
	r.add_theme_font_override("bold_font", font("bold"))
	r.add_theme_font_override("italics_font", font(kind))
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_font_size_override("italics_font_size", size)
	r.add_theme_color_override("default_color", color)
	r.add_theme_constant_override("line_separation", max(4, int(size * 0.34)))
	r.text = text
	return r


static func button(text: String, font_size: int = 22, kind: String = "bold", align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = align
	b.add_theme_font_override("font", font(kind))
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", C_BONE)
	b.add_theme_color_override("font_hover_color", Color("#fff3db"))
	b.add_theme_color_override("font_pressed_color", C_AMBER)
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.57, 0.55, 0.5))
	var normal := painter_rect(Color(0.025, 0.06, 0.066, 0.84), 3, Color(0.36, 0.5, 0.47, 0.38), 1)
	normal.content_margin_left = 22
	normal.content_margin_right = 22
	normal.content_margin_top = 13
	normal.content_margin_bottom = 13
	var hover := painter_rect(Color(0.08, 0.16, 0.16, 0.96), 3, C_AMBER, 1)
	hover.content_margin_left = 22
	hover.content_margin_right = 22
	hover.content_margin_top = 13
	hover.content_margin_bottom = 13
	hover.border_width_left = 4
	var pressed := hover.duplicate()
	pressed.bg_color = Color(0.12, 0.22, 0.21, 0.98)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", normal)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


static func menu_button(text: String, width: int = 400) -> Button:
	var b := button(text, 27, "bold", HORIZONTAL_ALIGNMENT_LEFT)
	b.custom_minimum_size = Vector2(width, 58)
	var normal := painter_rect(Color(0.025, 0.06, 0.066, 0.62), 2, Color(0.45, 0.58, 0.55, 0.24), 1)
	normal.content_margin_left = 28
	normal.content_margin_right = 20
	normal.content_margin_top = 14
	normal.content_margin_bottom = 14
	var hover := painter_rect(Color(0.11, 0.19, 0.19, 0.94), 2, C_AMBER, 1)
	hover.content_margin_left = 34
	hover.content_margin_right = 20
	hover.content_margin_top = 14
	hover.content_margin_bottom = 14
	hover.border_width_left = 4
	var pressed := hover.duplicate()
	pressed.bg_color = Color(0.18, 0.25, 0.23, 0.98)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	return b


static func panel(bg: Color = C_PANEL, border: Color = C_LINE, radius: int = 4, border_w: int = 1) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", painter_rect(bg, radius, border, border_w))
	return p


static func hline(color: Color = C_LINE, height: int = 1) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(0, height)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func spacer(w: int = 0, h: int = 0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func gradient_rect(colors: Array, offsets: Array, from: Vector2 = Vector2(0, 0.5), to: Vector2 = Vector2(1, 0.5), horizontal: bool = true) -> TextureRect:
	var g := Gradient.new()
	g.colors = PackedColorArray(colors)
	g.offsets = PackedFloat32Array(offsets)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 512
	tex.height = 8 if horizontal else 512
	tex.fill_from = from
	tex.fill_to = to
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func chip(text: String, color: Color = C_AMBER, font_size: int = 15) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := painter_rect(Color(color.r * 0.16, color.g * 0.16, color.b * 0.16, 0.88), 2, Color(color.r, color.g, color.b, 0.5), 1)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	p.add_theme_stylebox_override("panel", sb)
	var l := label(text, font_size, color, "bold")
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func keycap(text: String, color: Color = C_BONE) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := painter_rect(Color(0.85, 0.83, 0.75, 0.1), 4, Color(0.85, 0.83, 0.75, 0.45), 1)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	var l := label(text, 15, color, "mono")
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func separator_label(text: String, color: Color = C_MUTED) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var l := label(text, 14, color, "mono")
	h.add_child(l)
	var line := hline(Color(color.r, color.g, color.b, 0.28), 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(line)
	return h


static func set_margins(sb: StyleBoxFlat, left: int, top: int, right: int, bottom: int) -> StyleBoxFlat:
	sb.content_margin_left = left
	sb.content_margin_top = top
	sb.content_margin_right = right
	sb.content_margin_bottom = bottom
	return sb
