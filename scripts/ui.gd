extends RefCounted
## Ortak arayüz parçaları.

const INK := Color(0.16, 0.1, 0.05)
const PAPER := Color(0.93, 0.88, 0.74)
const NEWS := Color(0.88, 0.86, 0.78)
const DARK := Color(0.07, 0.07, 0.08, 0.94)
const RED_INK := Color(0.62, 0.08, 0.05)


## Türkçe büyük harf (i → İ, ı → I).
static func upper(value: String) -> String:
	return value.replace("i", "İ").replace("ı", "I").to_upper()


## Siyah beyaz fotoğraf görünümü.
static func grey() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; void fragment() { float g = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11)); float n = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.99, 78.23))) * 43758.5); COLOR.rgb = vec3(clamp((g - 0.45) * 1.15 + 0.47 + (n - 0.5) * 0.07, 0.0, 1.0)); }"
	var m := ShaderMaterial.new()
	m.shader = shader
	return m


static func style(bg: Color, border: Color = Color.TRANSPARENT, margin: int = 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(8)
	s.set_content_margin_all(margin)
	if border.a > 0.0:
		s.set_border_width_all(3)
		s.border_color = border
	return s


static func panel(parent: Node, bg: Color, border: Color = Color.TRANSPARENT, margin: int = 16) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style(bg, border, margin))
	parent.add_child(p)
	return p


static func label(parent: Node, text: String, size: int = 18, color: Color = Color.WHITE,
		align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## Uzun metinler için satır kaydıran etiket.
static func text(parent: Node, content: String, size: int = 18, color: Color = Color.WHITE,
		width: float = 0.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := label(parent, content, size, color, align)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func vbox(parent: Node, gap: int = 8) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	parent.add_child(b)
	return b


static func hbox(parent: Node, gap: int = 12) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	parent.add_child(b)
	return b


static func button(parent: Node, content: String, action: Callable, color: Color = Color(0.3, 0.18, 0.08)) -> Button:
	var b := Button.new()
	b.text = content
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(170, 42)
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_stylebox_override("normal", style(color, Color.TRANSPARENT, 8))
	b.add_theme_stylebox_override("hover", style(color.lightened(0.18), Color.TRANSPARENT, 8))
	b.add_theme_stylebox_override("pressed", style(color.darkened(0.2), Color.TRANSPARENT, 8))
	b.add_theme_stylebox_override("disabled", style(Color(0.4, 0.4, 0.4), Color.TRANSPARENT, 8))
	b.add_theme_color_override("font_color", Color(0.97, 0.94, 0.85))
	b.pressed.connect(action)
	parent.add_child(b)
	return b


static func rule(parent: Node, color: Color = INK) -> void:
	var line := ColorRect.new()
	line.color = color
	line.custom_minimum_size = Vector2(0, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)
