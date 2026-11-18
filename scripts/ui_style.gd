class_name UIStyle
extends RefCounted

## Единая имперская UI-тема: камень/бронза/золото/бирюза.
## Уровни панелей: 1) плита-основа 2) вставка 3) орнамент/рамка.

const GOLD := Color(0.83, 0.66, 0.26)
const TEAL := Color(0.33, 0.84, 0.80)
const CREAM := Color(0.95, 0.90, 0.80)
const INK := Color(0.04, 0.05, 0.08)


static func _font() -> Font:
	for p in ["res://assets/fonts/IMPERIUM.ttf", "res://assets/fonts/DejaVuSans.ttf"]:
		if ResourceLoader.exists(p):
			return load(p)
	return null


static func _slab(bg: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 8
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func make_theme() -> Theme:
	var t := Theme.new()
	var f := _font()
	if f != null:
		t.default_font = f
	t.default_font_size = 18

	# Button: каменная плита с золотым кантом
	var n := _slab(Color(0.055, 0.065, 0.095, 0.94), Color(GOLD.r, GOLD.g, GOLD.b, 0.75), 2, 10)
	var h := _slab(Color(0.09, 0.11, 0.15, 0.98), Color(GOLD.r, GOLD.g, GOLD.b, 1.0), 2, 10)
	var p := _slab(Color(0.03, 0.04, 0.06, 1.0), Color(TEAL.r, TEAL.g, TEAL.b, 0.9), 2, 10)
	var d := _slab(Color(0.05, 0.05, 0.06, 0.8), Color(0.35, 0.35, 0.4, 0.6), 2, 10)
	t.set_stylebox("normal", "Button", n)
	t.set_stylebox("hover", "Button", h)
	t.set_stylebox("pressed", "Button", p)
	t.set_stylebox("disabled", "Button", d)
	t.set_stylebox("focus", "Button", h)
	t.set_color("font_color", "Button", CREAM)
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_pressed_color", "Button", TEAL)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.5, 0.55))
	t.set_font_size("font_size", "Button", 18)

	# PanelContainer: плита-основа (уровень 1)
	var panel := _slab(Color(0.04, 0.05, 0.08, 0.92), Color(GOLD.r, GOLD.g, GOLD.b, 0.6), 2, 14)
	t.set_stylebox("panel", "PanelContainer", panel)

	# Scroll: тёмный фон + золотая рамка
	var scroll := _slab(Color(0.03, 0.04, 0.06, 0.55), Color(GOLD.r, GOLD.g, GOLD.b, 0.35), 1, 10)
	t.set_stylebox("panel", "ScrollContainer", scroll)

	# Label по умолчанию
	t.set_color("font_color", "Label", CREAM)

	# LineEdit / OptionButton (для настроек)
	var le := _slab(Color(0.05, 0.06, 0.09, 0.95), Color(GOLD.r, GOLD.g, GOLD.b, 0.5), 2, 8)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("normal", "OptionButton", n)
	t.set_stylebox("hover", "OptionButton", h)
	t.set_stylebox("pressed", "OptionButton", p)
	t.set_color("font_color", "OptionButton", CREAM)
	return t


static func level2_style() -> StyleBoxFlat:
	# вставка/панель второго уровня
	return _slab(Color(0.02, 0.03, 0.05, 0.92), Color(TEAL.r, TEAL.g, TEAL.b, 0.45), 1, 8)


static func level3_style() -> StyleBoxFlat:
	# орнамент/рамка третьего уровня
	return _slab(Color(0, 0, 0, 0), Color(GOLD.r, GOLD.g, GOLD.b, 0.9), 3, 12)
