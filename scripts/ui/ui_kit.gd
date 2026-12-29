class_name UIKit
extends RefCounted

const RED := Color(0.86, 0.08, 0.12)
const INK := Color(0.93, 0.88, 0.84)


static func _box(bg: Color, border: Color, pad: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(pad)
	return s


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 19
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, _box(Color(0.1, 0.04, 0.05, 0.92), Color(0.35, 0.08, 0.1)))
		t.set_stylebox("hover", type, _box(Color(0.3, 0.03, 0.06, 0.95), RED))
		t.set_stylebox("pressed", type, _box(Color(0.5, 0.03, 0.06), Color(1, 0.4, 0.4)))
		t.set_stylebox("disabled", type, _box(Color(0.08, 0.06, 0.07, 0.7), Color(0.2, 0.15, 0.16)))
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		t.set_color("font_color", type, INK)
		t.set_color("font_hover_color", type, Color.WHITE)
	t.set_stylebox("panel", "PanelContainer", _box(Color(0.045, 0.02, 0.03, 0.93), Color(0.4, 0.05, 0.08), 16))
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
	var l := label(parent, text, size, Color(1, 0.86, 0.84))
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
