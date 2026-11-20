class_name UniversalHotbar
extends Control

## Универсальный мульти-переключаемый хотбар.
## Режим задаёт страницы и слоты, хотбар рисует и ловит ввод.
## pages: [{"name": "БОЙ", "slots": [{"id","label","cd","cd_max","active","enabled"}]}]

signal slot_pressed(id: String)
signal page_changed(index: int)

const SLOT := 56.0
const GAP := 6.0
const PAD := 34.0
const TABS_H := 22.0
const COLS := 8

var pages: Array = []
var page := 0
var _font: Font = null
var _slot_tex: Texture2D = null
var _hm := {}  # id -> hand metadata (cd/cd_max/active/enabled)


func setup(p: Array, start_page: int = 0, font: Font = null) -> void:
	pages = p
	page = clampi(start_page, 0, max(0, p.size() - 1))
	_font = font if font != null else ThemeDB.fallback_font
	_slot_tex = null
	if ResourceLoader.exists("res://assets/hud/button-frame.png"):
		_slot_tex = load("res://assets/hud/button-frame.png")
	custom_minimum_size = Vector2(PAD * 2.0 + COLS * SLOT + (COLS - 1) * GAP, TABS_H + 6.0 + SLOT)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func set_cooldown(id: String, cd: float, cd_max: float) -> void:
	_hm[id] = {"cd": maxf(0.0, cd), "cd_max": maxf(0.001, cd_max)}


func set_active(id: String, on: bool) -> void:
	var m: Dictionary = _hm.get(id, {})
	m["active"] = on
	_hm[id] = m


func _slots() -> Array:
	if page < 0 or page >= pages.size():
		return []
	return pages[page].get("slots", [])


func _slot_rect(i: int) -> Rect2:
	return Rect2(PAD + float(i) * (SLOT + GAP), TABS_H + 6.0, SLOT, SLOT)


func _tab_rect(i: int) -> Rect2:
	return Rect2(PAD + float(i) * 96.0, 0.0, 90.0, TABS_H)


func _draw() -> void:
	var f := _font if _font != null else ThemeDB.fallback_font
	# общая панель хотбара: тёмная плита, золотая рамка, углы
	var full := Rect2(Vector2.ZERO, size)
	draw_rect(full, Color(0.03, 0.045, 0.07, 0.92))
	draw_rect(full.grow(-1.0), Color(0.10, 0.14, 0.20, 0.9))
	draw_rect(full, Color(0.83, 0.66, 0.26, 0.95), false, 2.0)
	draw_rect(full.grow(-4.0), Color(0.40, 0.75, 0.80, 0.30), false, 1.0)
	draw_line(full.position + Vector2(2, 2), Vector2(full.end.x - 2, full.position.y + 2), Color(1, 0.95, 0.8, 0.18), 1.0)
	for p in [full.position, Vector2(full.end.x, full.position.y), Vector2(full.position.x, full.end.y), full.end]:
		var sx := 1.0 if p.x < full.get_center().x else -1.0
		var sy := 1.0 if p.y < full.get_center().y else -1.0
		draw_line(p, p + Vector2(12.0 * sx, 0), Color(0.95, 0.80, 0.40, 0.95), 2.0)
		draw_line(p, p + Vector2(0, 12.0 * sy), Color(0.95, 0.80, 0.40, 0.95), 2.0)
	for i in pages.size():
		var tr := _tab_rect(i)
		var on := i == page
		draw_rect(tr, Color(0.04, 0.05, 0.07, 0.92) if not on else Color(0.10, 0.13, 0.18, 0.96))
		draw_rect(tr, Color(0.83, 0.66, 0.26, 0.95) if on else Color(0.5, 0.55, 0.65, 0.45), false, 1.0)
		draw_string(f, tr.position + Vector2(6, 16), str(pages[i].get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 0.95, 0.85) if on else Color(0.7, 0.75, 0.85))
	var slots := _slots()
	for i in slots.size():
		var r := _slot_rect(i)
		var s: Dictionary = slots[i]
		var id := str(s.get("id", ""))
		var m: Dictionary = _hm.get(id, {})
		var enabled := bool(s.get("enabled", true))
		var active := bool(m.get("active", s.get("active", false)))
		if _slot_tex != null:
			draw_texture_rect(_slot_tex, r, false)
		else:
			draw_rect(r, Color(0.05, 0.06, 0.09, 0.95))
		draw_rect(r, Color(0.33, 0.84, 0.80, 0.95) if active else Color(0.83, 0.66, 0.26, 0.35), false, 2.0)
		var lab := str(s.get("label", "?"))
		draw_rect(Rect2(r.position + Vector2(4, r.size.y - 16), Vector2(r.size.x - 8, 13)), Color(0.02, 0.03, 0.05, 0.82))
		draw_string(f, Vector2(r.position.x, r.position.y + r.size.y - 5), lab.substr(0, 6), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 9, Color(1, 1, 1) if enabled else Color(0.55, 0.55, 0.6))
		var cd := float(m.get("cd", 0.0))
		var cdm := float(m.get("cd_max", 1.0))
		if cd > 0.0:
			var frac := clampf(cd / cdm, 0.0, 1.0)
			draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * frac)), Color(0, 0, 0, 0.55))
			draw_string(f, r.position + Vector2(18, 38), str(int(ceil(cd))), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.85, 0.4))
		if not enabled:
			draw_rect(r, Color(0, 0, 0, 0.45))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and Input.is_emulating_mouse_from_touch():
		return
	var pos := Vector2(-1, -1)
	var hit := false
	if e is InputEventScreenTouch and e.pressed:
		pos = e.position
		hit = true
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		pos = e.position
		hit = true
	if not hit:
		return
	for i in pages.size():
		if _tab_rect(i).has_point(pos):
			page = i
			page_changed.emit(page)
			queue_redraw()
			accept_event()
			return
	var slots := _slots()
	for i in slots.size():
		if _slot_rect(i).has_point(pos):
			var s: Dictionary = slots[i]
			if bool(s.get("enabled", true)):
				slot_pressed.emit(str(s.get("id", "")))
			accept_event()
			return
	accept_event()


func _unhandled_key_input(e: InputEvent) -> void:
	# клавиши 1-8 заняты группами RTS; страницы — тапом
	pass
