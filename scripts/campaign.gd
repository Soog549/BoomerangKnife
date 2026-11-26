extends Control

## ПОХОД (кампания): сезон -> точка (часть сезона) -> 3..12 режимов + квест.
## Данные: assets/data/campaign-route.json (GameState.route_*).
## Карта: топо-подложка сезона + сетка 10x10 и маркеры точек; ниже — панель точки.
## Прогресс сохраняется; пройденный режим можно переигрывать, точка открывается
## по квестовому минимуму предыдущей.

const NAV_H := 104.0
const TOPO := "res://assets/images/maps-top/topo_0%d.jpg"
const CELLS := 10

var _season := 0
var _sel := ""
var _panel: VBoxContainer
var _tabs: HBoxContainer
var _season_title: Label
var _map_bg: TextureRect
var _hint: Label
var _rep: Label


func _ready() -> void:
	if GameState.narrative_node != "":
		GameState.pending_scene = "res://scenes/campaign.tscn"
		get_tree().change_scene_to_file("res://scenes/narrative.tscn")
		return
	AudioManager.play("click")
	theme = UIStyle.make_theme()
	set_process_unhandled_input(true)
	resized.connect(queue_redraw)
	_bg()
	_header()
	_tabs_row()
	_panel_area()
	_refresh()


func _bg() -> void:
	_map_bg = TextureRect.new()
	_map_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_map_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_bg.show_behind_parent = true
	add_child(_map_bg)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.04, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.show_behind_parent = true
	add_child(dim)


func _header() -> void:
	var t := Label.new()
	t.text = tr("ПОХОД")
	t.set_anchors_preset(Control.PRESET_TOP_WIDE)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 24)
	t.add_theme_color_override("font_color", Color(0.95, 0.87, 0.66))
	t.offset_top = 10.0
	t.offset_bottom = 42.0
	add_child(t)
	_season_title = Label.new()
	_season_title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_season_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_season_title.add_theme_font_size_override("font_size", 15)
	_season_title.add_theme_color_override("font_color", Color(0.85, 0.78, 0.52))
	_season_title.offset_top = 40.0
	_season_title.offset_bottom = 62.0
	add_child(_season_title)
	_hint = Label.new()
	_hint.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 11)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
	_hint.text = tr("точка на карте -> режимы -> зачёт; точки открываются по порядку")
	_hint.offset_top = 62.0
	_hint.offset_bottom = 76.0
	add_child(_hint)
	_rep = Label.new()
	_rep.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_rep.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rep.add_theme_font_size_override("font_size", 11)
	_rep.add_theme_color_override("font_color", Color(0.6, 0.9, 0.7, 0.9))
	_rep.offset_top = 76.0
	_rep.offset_bottom = 90.0
	add_child(_rep)


func _tabs_row() -> void:
	_tabs = HBoxContainer.new()
	_tabs.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_tabs.offset_left = 12.0
	_tabs.offset_right = -12.0
	_tabs.offset_top = 96.0
	_tabs.offset_bottom = 136.0
	_tabs.add_theme_constant_override("separation", 6)
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_tabs)
	var seasons := GameState.route_seasons()
	for i in seasons.size():
		var b := Button.new()
		b.text = _roman(i + 1)
		b.custom_minimum_size = Vector2(52, 36)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_on_season.bind(i))
		_tabs.add_child(b)


func _roman(i: int) -> String:
	return ["I", "II", "III", "IV", "V", "VI", "VII"][clampi(i - 1, 0, 6)]


func _panel_area() -> void:
	var pc := PanelContainer.new()
	pc.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	pc.offset_left = 12.0
	pc.offset_right = -12.0
	pc.offset_top = -364.0
	pc.offset_bottom = -NAV_H
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.055, 0.04, 0.94)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.55, 0.42, 0.20)
	sb.set_corner_radius_all(10)
	pc.add_theme_stylebox_override("panel", sb)
	add_child(pc)
	var scroll := ScrollContainer.new()
	pc.add_child(scroll)
	_panel = VBoxContainer.new()
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel.add_theme_constant_override("separation", 6)
	scroll.add_child(_panel)


# ---------- состояние ----------

func _selected_point() -> Dictionary:
	return GameState.route_point_by_id(_sel)


func _on_season(i: int) -> void:
	AudioManager.play("click")
	_season = i
	_sel = ""
	_refresh()


func _refresh() -> void:
	var s := GameState.route_season(_season)
	_season_title.text = str(s.get("title", ""))
	var parts: Array = []
	for f in GameState.faction_list():
		parts.append("%s %d" % [GameState.faction_name(str(f.get("id", ""))), GameState.faction_rep_of(str(f.get("id", "")))])
	_rep.text = tr("РЕПУТАЦИЯ: ") + " · ".join(PackedStringArray(parts))
	var topo := str(TOPO % int(s.get("topo", 1)))
	if ResourceLoader.exists(topo):
		_map_bg.texture = load(topo)
	for i in _tabs.get_child_count():
		var b: Button = _tabs.get_child(i)
		var active := i == _season
		b.modulate = Color(1, 1, 1, 1) if active else Color(1, 1, 1, 0.55)
	if _sel == "":
		var pts: Array = s.get("points", [])
		if not pts.is_empty():
			_sel = str(pts[0].get("id", ""))
	_rebuild_panel()
	queue_redraw()


func _rebuild_panel() -> void:
	for c in _panel.get_children():
		c.queue_free()
	var p := _selected_point()
	if p.is_empty():
		return
	var head := Label.new()
	head.text = str(p.get("title", ""))
	head.add_theme_font_size_override("font_size", 18)
	head.add_theme_color_override("font_color", Color(0.95, 0.84, 0.5))
	_panel.add_child(head)

	var ch: Array = p.get("chapters", [])
	var sub := Label.new()
	sub.add_theme_font_size_override("font_size", 12)
	sub.text = "Главы %d–%d · режимов: %d/%d" % [
		int(ch[0]) if ch.size() > 0 else 0,
		int(ch[-1]) if ch.size() > 0 else 0,
		GameState.route_point_done(p), GameState.route_point_total(p)
	]
	sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	_panel.add_child(sub)

	var q: Dictionary = p.get("quest", {})
	if not q.is_empty():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var ql := Label.new()
		ql.add_theme_font_size_override("font_size", 12)
		ql.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var need := int(q.get("need", 0))
		var done := mini(GameState.route_point_done(p), need)
		var mark := "" if str(p.get("id", "")) not in GameState.route_quests_claimed else " · ЗАБРАНО"
		ql.text = "Квест: %s (%d/%d)%s" % [str(q.get("title", "")), done, need, mark]
		ql.add_theme_color_override("font_color",
			Color(0.55, 0.9, 0.55) if GameState.route_quest_ready(p) else Color(1, 1, 1, 0.7))
		row.add_child(ql)
		if GameState.route_quest_ready(p):
			var b := Button.new()
			b.text = tr("ЗАБРАТЬ +%d") % int(q.get("reward", 0))
			b.custom_minimum_size = Vector2(150, 34)
			b.pressed.connect(_on_claim.bind(p))
			row.add_child(b)
		_panel.add_child(row)

	for m in p.get("modes", []):
		_panel.add_child(_mode_card(p, m))


func _mode_card(point: Dictionary, m: Dictionary) -> Control:
	var kinds := GameState.route_kinds()
	var kind := str(m.get("kind", ""))
	var kdata: Dictionary = kinds.get(kind, {})
	var pid := str(point.get("id", ""))
	var mid := str(m.get("id", ""))
	var done := GameState.route_mode_done(pid, mid)
	var was_last := str(GameState.route_last.get("point", "")) == pid \
		and str(GameState.route_last.get("mode", "")) == mid
	var map_kind := _map_kind(kind)
	var map_title := GameState.map_title(map_kind) if map_kind != "" else ""
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 44)
	b.focus_mode = Control.FOCUS_NONE
	var prefix := "✔ " if done else ("ЗАЧЕСТЬ · " if was_last else "")
	var tail := "" if map_title == "" else "  ·  " + map_title
	b.text = "%s%s · %s%s" % [prefix, tr(str(kdata.get("title", kind))), str(m.get("title", "")), tail]
	b.tooltip_text = tr("карта: %s — кнопка ⟳ рядом меняет карту") % map_title if map_title != "" else ""
	if done:
		b.add_theme_color_override("font_color", Color(0.6, 0.9, 0.6))
	b.pressed.connect(_on_mode.bind(point, m, done or was_last))
	row.add_child(b)
	if map_kind != "":
		var mb := Button.new()
		mb.text = "⟳"
		mb.tooltip_text = tr("сменить карту режима")
		mb.custom_minimum_size = Vector2(44, 44)
		mb.focus_mode = Control.FOCUS_NONE
		mb.pressed.connect(_on_map_next.bind(map_kind))
		row.add_child(mb)
	return row


## Тип режима похода -> тип карты в реестре (assets/data/maps.json).
func _map_kind(kind: String) -> String:
	match kind:
		"knife":
			return "target"
		"dungeons":
			return "dungeon"
		"td", "rts", "survival", "arena", "duel":
			return kind
		_:
			return ""


func _on_map_next(map_kind: String) -> void:
	AudioManager.play("click")
	GameState.map_cycle(map_kind)
	_rebuild_panel()


func _on_mode(point: Dictionary, m: Dictionary, certify: bool) -> void:
	AudioManager.play("click")
	var pid := str(point.get("id", ""))
	if certify:
		GameState.route_mark(pid, str(m.get("id", "")))
		_rebuild_panel()
		queue_redraw()
		return
	GameState.route_launch(pid, m)


func _on_claim(point: Dictionary) -> void:
	var reward := GameState.route_claim_quest(point)
	if reward > 0:
		AudioManager.play("level")
		Toast.show("+" + str(reward) + " монет за квест")
	_rebuild_panel()


# ---------- карта ----------

func _map_rect() -> Rect2:
	var area_h: float = size.y - 128.0 - 372.0
	var side: float = minf(size.x - 24.0, area_h)
	return Rect2(Vector2((size.x - side) * 0.5, 128.0 + (area_h - side) * 0.5), Vector2(side, side))


func _cell_pos(cell: Array) -> Vector2:
	var r := _map_rect()
	var cell_px := r.size.x / float(CELLS)
	var cx := float(cell[0]) if cell.size() > 0 else 0.0
	var cy := float(cell[1]) if cell.size() > 1 else 0.0
	return r.position + (Vector2(cx, cy) + Vector2(0.5, 0.5)) * cell_px


func _draw() -> void:
	var s := GameState.route_season(_season)
	var pts: Array = s.get("points", [])
	if pts.is_empty():
		return
	var r := _map_rect()
	var cell_px := r.size.x / float(CELLS)
	# сетка
	for i in range(CELLS + 1):
		var x := r.position.x + i * cell_px
		var y := r.position.y + i * cell_px
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(1, 1, 1, 0.05))
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(1, 1, 1, 0.05))
	# дорога между точками
	var prev := Vector2.ZERO
	for i in pts.size():
		var p: Dictionary = pts[i]
		var pos := _cell_pos(p.get("cell", [0, 0]))
		if i > 0:
			var unlocked := GameState.route_point_unlocked(_season, i)
			draw_line(prev, pos, Color(0.85, 0.72, 0.4, 0.55 if unlocked else 0.25), 3.0)
		prev = pos
	# маркеры
	for i in pts.size():
		var p: Dictionary = pts[i]
		var pos := _cell_pos(p.get("cell", [0, 0]))
		var unlocked := GameState.route_point_unlocked(_season, i)
		var done := GameState.route_point_done(p) >= GameState.route_point_total(p)
		var selected := str(p.get("id", "")) == _sel
		var col := Color(0.55, 0.55, 0.55, 0.9)
		if done:
			col = Color(0.45, 0.85, 0.5, 0.95)
		elif unlocked:
			col = Color(0.95, 0.8, 0.4, 0.95)
		draw_circle(pos, cell_px * 0.34, Color(0.06, 0.05, 0.04, 0.9))
		draw_arc(pos, cell_px * 0.34, 0, TAU, 32, col, 3.0)
		if selected:
			draw_arc(pos, cell_px * 0.42, 0, TAU, 32, Color(1, 0.97, 0.8, 0.9), 2.0)
		var f := ThemeDB.fallback_font
		var label := "×" if not unlocked else str(i + 1)
		draw_string(f, pos + Vector2(-6, 7), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton):
		return
	var mb := e as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	if mb.position.y > size.y - 380.0:
		return
	var s := GameState.route_season(_season)
	var pts: Array = s.get("points", [])
	var cell_px := _map_rect().size.x / float(CELLS)
	for i in pts.size():
		var p: Dictionary = pts[i]
		if not GameState.route_point_unlocked(_season, i):
			continue
		if mb.position.distance_to(_cell_pos(p.get("cell", [0, 0]))) <= cell_px * 0.45:
			AudioManager.play("click")
			_sel = str(p.get("id", ""))
			_rebuild_panel()
			queue_redraw()
			return
