class_name HudTheme
extends RefCounted
## Warm-aviation light workstation theme and reusable StyleBoxFlat builders.

const BG := Color("f3f5f0")
const INK := Color("23383e")
const MUTED := Color("6e817c")
const ORANGE := Color("ea773d")
const ORANGE_HOVER := Color("f28952")
const ORANGE_PRESS := Color("d6652f")
const NAVY := Color("1f373e")
const BORDER := Color("dce4df")
const SURFACE_ALT := Color("fff1e6")


static func box(
	background: Color,
	border: Color = Color(0, 0, 0, 0),
	radius: int = 10,
	pad_x: int = 14,
	pad_y: int = -1
) -> StyleBoxFlat:
	var py := pad_x if pad_y < 0 else pad_y
	var sb := StyleBoxFlat.new()
	sb.bg_color = background
	sb.border_color = border
	sb.set_border_width_all(1 if border.a > 0.0 else 0)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = py
	sb.content_margin_bottom = py
	return sb


static func build_theme() -> Theme:
	var t := Theme.new()
	var font := FontVariation.new()
	font.base_font = preload("res://assets/fonts/NotoSansTC.ttf")
	font.variation_opentype = {2003265652: 480.0}
	t.default_font = font
	t.default_font_size = 14

	t.set_color("font_color", "Label", INK)
	for prop in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(prop, "Button", INK)
	t.set_color("font_disabled_color", "Button", Color("a3afab"))

	for ctrl_type in ["CheckButton", "OptionButton"]:
		for prop in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(prop, ctrl_type, INK)
		t.set_color("font_disabled_color", ctrl_type, Color("9ba9a0"))

	t.set_stylebox("normal", "Button", box(Color.WHITE, BORDER, 7, 12, 8))
	t.set_stylebox("hover", "Button", box(Color("f7efe6"), Color("e4b18e"), 7, 12, 8))
	t.set_stylebox("pressed", "Button", box(Color("f8e5d5"), ORANGE, 7, 12, 8))
	t.set_stylebox("disabled", "Button", box(Color("f0f3ef"), Color("e1e6df"), 7, 12, 8))
	t.set_stylebox("focus", "Button", box(Color(0, 0, 0, 0), ORANGE, 7, 0, 0))

	t.set_stylebox("panel", "PopupMenu", box(Color.WHITE, BORDER, 8, 10, 8))
	t.set_color("font_color", "PopupMenu", INK)
	t.set_stylebox("panel", "AcceptDialog", box(Color("f6f7f3"), Color("b3c3bb"), 10, 18, 16))
	t.set_stylebox("panel", "Window", box(Color("f6f7f3"), Color("b3c3bb"), 10, 18, 16))
	return t
