class_name UIKit
extends RefCounted

const RED := Color(0.86, 0.08, 0.12)
const INK := Color(0.93, 0.88, 0.84)


static var _fonts := {}


## Cinzel for headings and buttons; symbols it lacks come from the default font.
static func font(weight: int = 700) -> Font:
	if not _fonts.has(weight):
		var f: FontFile = load("res://assets/fonts/cinzel-latin-%d-normal.woff2" % weight)
		f.fallbacks = [ThemeDB.fallback_font]
		_fonts[weight] = f
	return _fonts[weight]


static func _box(bg: Color, border: Color, pad: int = 10, radius: int = 9, glow: Color = Color(0, 0, 0, 0.45), size: int = 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.border_width_bottom = 3
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.shadow_color = glow
	s.shadow_size = size
	return s


## A 3D button face. The text moves down with the face when it is pressed.
static func raised(state: String, slim: bool = false) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = load("res://assets/ui/btn_%s.png" % state)
	s.texture_margin_left = 17
	s.texture_margin_right = 17
	s.texture_margin_top = 22
	s.texture_margin_bottom = 24
	var push: float = {"pressed": 6.0, "disabled": 1.0}.get(state, 0.0)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = (3.0 if slim else 5.0) + push
	s.content_margin_bottom = (11.0 if slim else 15.0) - push
	return s


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 19
	# Raised buttons that sink when clicked.
	for type in ["Button", "OptionButton"]:
		for state in ["normal", "hover", "pressed", "disabled"]:
			t.set_stylebox(state, type, raised(state, type == "OptionButton"))
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		t.set_color("font_color", type, INK)
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_pressed_color", type, Color(1, 0.9, 0.82))
		t.set_color("font_disabled_color", type, Color(0.5, 0.43, 0.43))
		t.set_color("font_outline_color", type, Color(0, 0, 0, 0.75))
		t.set_constant("outline_size", type, 4)
	t.set_font("font", "Button", font())
	var panel := _box(Color(0.052, 0.024, 0.036, 0.94), Color(0.52, 0.2, 0.18), 18, 16, Color(0, 0, 0, 0.65), 22)
	panel.border_width_top = 3
	panel.border_width_bottom = 1
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "PopupMenu", _box(Color(0.09, 0.035, 0.05, 0.99), Color(0.6, 0.2, 0.2), 8))
	t.set_stylebox("hover", "PopupMenu", _box(Color(0.42, 0.04, 0.09), RED, 2, 4))
	t.set_color("font_color", "PopupMenu", INK)
	t.set_stylebox("panel", "TooltipPanel", _box(Color(0.1, 0.03, 0.05, 0.98), Color(0.9, 0.3, 0.3), 8))
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_stylebox("tab_selected", "TabContainer", _box(Color(0.42, 0.04, 0.09), Color(1, 0.4, 0.35), 9))
	t.set_stylebox("tab_hovered", "TabContainer", _box(Color(0.25, 0.04, 0.07), RED, 9))
	t.set_stylebox("tab_unselected", "TabContainer", _box(Color(0.1, 0.045, 0.06), Color(0.3, 0.12, 0.14), 9))
	t.set_stylebox("panel", "TabContainer", _box(Color(0.03, 0.015, 0.025, 0.7), Color(0.3, 0.1, 0.12), 14))
	t.set_font("font", "TabContainer", font())
	t.set_stylebox("slider", "HSlider", _box(Color(0.16, 0.08, 0.1), Color(0.35, 0.12, 0.14), 3, 4, Color(0, 0, 0, 0), 0))
	for area in ["grabber_area", "grabber_area_highlight"]:
		t.set_stylebox(area, "HSlider", _box(Color(0.75, 0.07, 0.12), Color(1, 0.35, 0.35), 3, 4, Color(0, 0, 0, 0), 0))
	for bar in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", bar, _box(Color(0.08, 0.04, 0.05), Color(0, 0, 0, 0), 4, 4, Color(0, 0, 0, 0), 0))
		for grab in ["grabber", "grabber_highlight", "grabber_pressed"]:
			t.set_stylebox(grab, bar, _box(Color(0.55, 0.1, 0.14), Color(1, 0.35, 0.35), 4, 4, Color(0, 0, 0, 0), 0))
	t.set_color("font_color", "Label", INK)
	t.set_color("default_color", "RichTextLabel", INK)
	return t


static func label(parent: Node, text: String, size: int = 19, color: Color = INK, centre: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if centre:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


static func title(parent: Node, text: String, size: int = 52) -> Label:
	var l := label(parent, text, size, Color(1, 0.88, 0.82))
	l.add_theme_font_override("font", font(900))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_y", 4)
	l.add_theme_color_override("font_outline_color", Color(0.45, 0.0, 0.03))
	l.add_theme_constant_override("outline_size", 14)
	return l


## A button that grows on hover and clicks audibly.
static func button(parent: Node, text: String, action: Callable, width: int = 260) -> Button:
	var b := Button.new()
	b.text = text
	b.name = text.to_pascal_case() if text != "" else "button"
	b.custom_minimum_size = Vector2(width, 44)
	b.mouse_entered.connect(func():
		b.pivot_offset = b.size / 2
		b.create_tween().tween_property(b, "scale", Vector2(1.05, 1.05), 0.1))
	b.mouse_exited.connect(func(): b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.1))
	b.pressed.connect(func(): Audio.play("click"))
	b.pressed.connect(action)
	parent.add_child(b)
	return b


static func vbox(parent: Node, sep: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	parent.add_child(v)
	return v


static func hbox(parent: Node, sep: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(h)
	return h


static func full_center(parent: Node) -> CenterContainer:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


static func panel(parent: Node) -> PanelContainer:
	var p := PanelContainer.new()
	parent.add_child(p)
	return p
