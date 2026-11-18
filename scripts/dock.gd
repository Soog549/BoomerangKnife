extends Node
## Единая нижняя HUD-панель (Dock) + под-худы. Концепт: WC/Diablo/DST —
## тёмное панно, золотая рамка, акцент режима, секции, чипы, тултипы.

const BAR_H := 40.0
const SHEET_H := 448.0
const SAFE_BOTTOM := 44.0
const GOLD := Color(0.83, 0.66, 0.26)

var layer: CanvasLayer
var _overlay: Control = null
var _sheet: Panel = null
var _bar: ColorRect = null
var _line: ColorRect = null
var _badge: Label = null
var _hb: HBoxContainer = null
var _mini: Button = null
var _expanded := true
var _is_menu := false
var _is_battle := false
var _buttons: Array = []
var _accent := GOLD


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_install_symbol_fallback()
	layer = CanvasLayer.new()
	layer.layer = 95
	add_child(layer)
	_build_bar()


func _install_symbol_fallback() -> void:
	var sym: FontFile = load("res://assets/fonts/DejaVuSans.ttf")
	if sym == null:
		return
	for p in ["res://assets/fonts/neucha_regular.ttf", "res://assets/fonts/IMPERIUM.ttf"]:
		var f: FontFile = load(p)
		if f is FontFile and f.fallbacks.is_empty():
			f.fallbacks = [sym]


func _build_bar() -> void:
	var y := UIKit.H - BAR_H - SAFE_BOTTOM
	var back := ColorRect.new()
	back.color = Color(0.03, 0.04, 0.07, 0.92)
	back.position = Vector2(0, y)
	back.size = Vector2(UIKit.W, BAR_H)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(back)
	var line := ColorRect.new()
	line.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.9)
	line.position = Vector2(0, y - 2)
	line.size = Vector2(UIKit.W, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(line)
	_bar = back
	_line = line
	_badge = Label.new()
	_badge.text = "◆ ИМПЕРИЯ"
	_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge.position = Vector2(12, y + 4)
	_badge.size = Vector2(120, BAR_H - 8)
	_badge.add_theme_font_size_override("font_size", 12)
	_badge.add_theme_color_override("font_color", GOLD)
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_badge)
	var hb := HBoxContainer.new()
	hb.position = Vector2(134, y + 2)
	hb.size = Vector2(UIKit.W - 140, BAR_H - 4)
	hb.add_theme_constant_override("separation", 6)
	layer.add_child(hb)
	_hb = hb
	_mini = Button.new()
	_mini.text = "◆ HUD"
	_mini.visible = false
	_mini.position = Vector2(UIKit.W - 132, y)
	_mini.size = Vector2(118, BAR_H - 4)
	_mini.add_theme_font_size_override("font_size", 13)
	_mini.add_theme_color_override("font_color", Color(0.95, 0.88, 0.7))
	_mini.pressed.connect(func() -> void: _set_expanded(not _expanded))
	layer.add_child(_mini)
	var defs := []
	if _is_phone():
		defs = [
			[tr("◀ НАЗАД"), _on_back, "Назад"],
			[tr("⌂ ГЛАВНАЯ"), _on_home, "Меню"],
			[tr("⋯ ЕЩЁ"), func() -> void: _open("more"), "Ещё разделы"],
			[tr("? ПОМОЩЬ"), func() -> void: _open("help"), "Помощь"],
		]
	else:
		defs = [
			[tr("◀ НАЗАД"), _on_back, "Вернуться на предыдущий экран"],
			[tr("⌂ ГЛАВНАЯ"), _on_home, "Главное меню"],
			[tr("⚙ НАСТРОЙКИ"), func() -> void: _open("settings"), "Быстрые настройки"],
			[tr("★ ПРОФИЛЬ"), func() -> void: _open("profile"), "Карточка героя и прогресс"],
			[tr("◆ СВЯЗЬ"), func() -> void: _open("social"), "Игроки: подарки, письма, отзыв"],
			[tr("? ПОМОЩЬ"), func() -> void: _open("help"), "Управление и карта"],
		]
	for d in defs:
		var b := Button.new()
		b.text = str(d[0])
		b.custom_minimum_size = Vector2(0, BAR_H - 4)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Color(0.95, 0.88, 0.7))
		b.tooltip_text = str(d[2])
		b.pressed.connect(d[1])
		_buttons.append(b)
		hb.add_child(b)


func _process(_dt: float) -> void:
	var cs := get_tree().current_scene
	if cs == null:
		return
	var p := cs.scene_file_path
	if p != "" and p != _last_path:
		if _last_path != "":
			_history.append(_last_path)
		_last_path = p
		_close()
		_apply_mode(p)
		var root := get_parent()
		if root != null and root.get_child_count() > 0:
			root.move_child(self, root.get_child_count() - 1)


var _history: Array = []
var _last_path := ""


func _go(scene: String) -> void:
	_close()
	get_tree().change_scene_to_file(scene)


func _on_back() -> void:
	if _history.size() > 0:
		_go(str(_history.pop_back()))
	else:
		_go("res://scenes/main_menu.tscn")


func _on_home() -> void:
	_history.clear()
	_go("res://scenes/main_menu.tscn")


func _apply_mode(path: String) -> void:
	var mode := "ИМПЕРИЯ"
	var col := GOLD
	if path.find("main_menu") >= 0:
		mode = "МЕНЮ"
		col = Color(0.92, 0.8, 0.42)
	elif path.find("training") >= 0:
		mode = "ТРЕНИРОВКА"
		col = Color(0.42, 0.86, 0.86)
	elif path.find("rts") >= 0:
		mode = "СТРАТЕГИЯ"
		col = Color(1.0, 0.56, 0.3)
	elif path.find("td") >= 0:
		mode = "БАШНИ"
		col = Color(0.52, 0.9, 0.52)
	elif path.find("survival") >= 0:
		mode = "ВЫЖИВАНИЕ"
		col = Color(0.76, 0.52, 1.0)
	elif path.find("adventure") >= 0:
		mode = "ПРИКЛЮЧЕНИЕ"
		col = Color(1.0, 0.76, 0.32)
	elif path.find("campaign") >= 0:
		mode = "КАМПАНИЯ"
		col = Color(0.95, 0.8, 0.4)
	elif path.find("settings") >= 0:
		mode = "НАСТРОЙКИ"
		col = Color(0.62, 0.76, 0.96)
	elif path.find("profile") >= 0 or path.find("collection") >= 0 or path.find("loadout") >= 0:
		mode = "ПРОФИЛЬ"
		col = Color(0.8, 0.62, 1.0)
	elif path.find("dungeons") >= 0:
		mode = "ПОДЗЕМЕЛЬЯ"
		col = Color(0.92, 0.52, 0.52)
	elif path.find("quiz") >= 0:
		mode = "КВИЗ"
		col = Color(0.52, 0.82, 1.0)
	elif path.find("mission") >= 0:
		mode = "МИССИЯ"
		col = Color(1.0, 0.7, 0.36)
	elif path.find("net") >= 0:
		mode = "СЕТЬ"
		col = Color(0.62, 0.62, 0.62)
	elif path.find("game") >= 0:
		mode = "АРЕНА"
		col = Color(0.46, 0.86, 0.96)
	_accent = col
	if _line != null:
		_line.color = Color(col.r, col.g, col.b, 0.9)
	if _badge != null:
		_badge.text = "◆ " + mode
		_badge.add_theme_color_override("font_color", col)
	if _bar != null:
		_bar.color = Color(0.03, 0.04, 0.07, 0.92).lerp(Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 0.92), 0.3)
	for b in _buttons:
		if b is Button:
			(b as Button).add_theme_color_override("font_color", col.lerp(Color(1, 1, 1), 0.35))
	var _compact := path.find("main_menu") >= 0
	_is_battle = false
	for _bm in ["rts", "td.tscn", "game.tscn", "survival", "adventure", "mob_arena", "duel_arena", "endless", "editor"]:
		if path.find(_bm) >= 0:
			_compact = true
			_is_battle = true
	_is_menu = _compact
	if path.find("chapter_intro") >= 0 or path.find("chapter_outro") >= 0 or path.find("cutscene") >= 0 or path.find("tv_cutscene") >= 0 or path.find("comic_reader") >= 0 or path.find("campaign") >= 0 or path.find("mission") >= 0:
		_set_expanded(false)
		return
	if path.find("main_menu") >= 0:
		visible = false
		return
	visible = true
	_set_expanded(not _is_menu)


func _set_expanded(v: bool) -> void:
	_expanded = v
	var _cs := get_tree().current_scene
	if _cs != null and is_instance_valid(_cs) and _cs.has_method("set_dock_inset"):
		_cs.call("set_dock_inset", 0.0)
	var y := UIKit.H - BAR_H - SAFE_BOTTOM
	if _bar != null:
		_bar.visible = v
	if _line != null:
		_line.visible = v
	if _badge != null:
		_badge.visible = v
	if _hb != null:
		_hb.visible = v
	if _mini != null:
		if _is_menu:
			_mini.visible = true
			if _is_battle:
				_mini.position = Vector2(UIKit.W * 0.5 - 59.0, UIKit.H - 196.0)
				_mini.size = Vector2(118, BAR_H - 4)
				_mini.text = "▼ HUD" if v else "◆ HUD"
			elif v:
				_mini.text = "▼ СКРЫТЬ"
				_mini.position = Vector2(UIKit.W - 176, y - BAR_H - 6)
				_mini.size = Vector2(162, BAR_H - 4)
			else:
				_mini.text = "◆ HUD"
				_mini.position = Vector2(UIKit.W - 132, y)
				_mini.size = Vector2(118, BAR_H - 4)
		else:
			_mini.visible = false


func _on_dim_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
		_close()


func _sheet_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.09, 0.98)
	sb.border_color = Color(_accent.r, _accent.g, _accent.b, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(10)
	return sb


func _open(kind: String) -> void:
	_close()
	var vp := Vector2(UIKit.W, UIKit.H)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.58)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_input)
	_overlay.add_child(dim)
	var sheet := Panel.new()
	sheet.position = Vector2(0, vp.y)
	sheet.size = Vector2(vp.x, SHEET_H)
	sheet.add_theme_stylebox_override("panel", _sheet_style())
	_overlay.add_child(sheet)
	_sheet = sheet

	var stripe := ColorRect.new()
	stripe.color = Color(_accent.r, _accent.g, _accent.b, 0.9)
	stripe.position = Vector2(0, 0)
	stripe.size = Vector2(vp.x, 3)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(stripe)

	var vb := VBoxContainer.new()
	vb.position = Vector2(28, 14)
	vb.size = Vector2(vp.x - 56, SHEET_H - 28)
	vb.add_theme_constant_override("separation", 8)
	sheet.add_child(vb)

	var title := Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", _accent.lerp(Color(1, 1, 1), 0.25))
	vb.add_child(title)

	match kind:
		"settings":
			title.text = "НАСТРОЙКИ"
			_build_settings(vb)
		"profile":
			title.text = "ПРОФИЛЬ"
			_build_profile(vb)
		"social":
			title.text = "СВЯЗЬ · ИГРОКИ"
			_build_social(vb)
		"more":
			title.text = "ЕЩЁ"
			_build_more(vb)
		_:
			title.text = "ПОМОЩЬ · КАРТА"
			_build_help(vb)

	var close := Button.new()
	close.text = "ЗАКРЫТЬ"
	close.custom_minimum_size = Vector2(0, 44)
	close.pressed.connect(_close)
	vb.add_child(close)

	var tw := create_tween()
	tw.tween_property(sheet, "position:y", vp.y - SHEET_H - BAR_H - SAFE_BOTTOM, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _close() -> void:
	if _overlay == null or not is_instance_valid(_overlay):
		_overlay = null
		_sheet = null
		return
	var ov := _overlay
	var sh := _sheet
	_overlay = null
	_sheet = null
	if sh != null and is_instance_valid(sh):
		var tw := create_tween()
		tw.tween_property(sh, "position:y", UIKit.H, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			if is_instance_valid(ov):
				ov.queue_free())
	else:
		ov.queue_free()


func _num(key: String, dflt: int) -> int:
	var v = GameState.get(key)
	if v == null:
		return dflt
	return int(v)


func _strv(key: String, dflt: String) -> String:
	var v = GameState.get(key)
	if v == null:
		return dflt
	return str(v)


func _hdr(vb: Node, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", _accent.lerp(Color(1, 1, 1), 0.2))
	vb.add_child(l)
	var ln := ColorRect.new()
	ln.color = Color(_accent.r, _accent.g, _accent.b, 0.35)
	ln.custom_minimum_size = Vector2(0, 1)
	vb.add_child(ln)


func _lbl(vb: Node, text: String, size: int = 16) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(l)
	return l


func _slider_row(vb: Node, name: String, value: float, cb: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := Label.new()
	l.text = name
	l.custom_minimum_size = Vector2(168, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(0, 26)
	var val := Label.new()
	val.text = "%d%%" % int(value)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.custom_minimum_size = Vector2(52, 0)
	val.add_theme_color_override("font_color", _accent.lerp(Color(1, 1, 1), 0.4))
	s.value_changed.connect(func(x: float) -> void:
		val.text = "%d%%" % int(x)
		cb.call(x))
	row.add_child(s)
	row.add_child(val)
	vb.add_child(row)


func _toggle_row(vb: Node, name: String, on: bool, cb: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := Label.new()
	l.text = name
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var c := CheckButton.new()
	c.button_pressed = on
	c.toggled.connect(cb)
	row.add_child(c)
	vb.add_child(row)


func _build_settings(vb: Node) -> void:
	_hdr(vb, "ЗВУК")
	_slider_row(vb, "Общая громкость", GameState.volume * 100.0, func(v: float) -> void:
		GameState.volume = v / 100.0
		GameState.save_settings()
		AudioManager.update_volumes())
	_slider_row(vb, "Музыка", GameState.music_volume * 100.0, func(v: float) -> void:
		GameState.music_volume = v / 100.0
		GameState.save_settings()
		AudioManager.update_volumes())
	_slider_row(vb, "Звуки", GameState.sfx_volume * 100.0, func(v: float) -> void:
		GameState.sfx_volume = v / 100.0
		GameState.save_settings()
		AudioManager.update_volumes())
	_hdr(vb, "ЭФФЕКТЫ")
	_toggle_row(vb, "Тряска экрана", GameState.shake_enabled, func(on: bool) -> void:
		GameState.shake_enabled = on
		GameState.save_settings())
	_toggle_row(vb, "Частицы", GameState.particles_enabled, func(on: bool) -> void:
		GameState.particles_enabled = on
		GameState.save_settings())
	var b := Button.new()
	b.text = "ВСЕ НАСТРОЙКИ →"
	b.custom_minimum_size = Vector2(0, 42)
	b.pressed.connect(func() -> void: _go("res://scenes/settings.tscn"))
	vb.add_child(b)


func _avatar_tex() -> Texture2D:
	var idx := clampi(GameState.avatar, 0, 21)
	var p := "res://assets/images/avatars/avatar_%d.png" % idx
	if ResourceLoader.exists(p):
		return load(p)
	return null


func _build_profile(vb: Node) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	var nm := Label.new()
	nm.text = GameState.player_name
	nm.add_theme_font_size_override("font_size", 22)
	info.add_child(nm)
	var lv := Label.new()
	lv.text = "ГЕРОЙ ИМПЕРИИ"
	lv.add_theme_font_size_override("font_size", 15)
	lv.add_theme_color_override("font_color", _accent.lerp(Color(1, 1, 1), 0.3))
	info.add_child(lv)
	top.add_child(info)
	vb.add_child(top)

	_hdr(vb, "КАЗНА")
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 10)
	chips.add_child(_chip("МОНЕТЫ", str(GameState.coins), Color(1.0, 0.86, 0.4)))
	chips.add_child(_chip("КРИСТАЛЛЫ", str(GameState.crystals), Color(0.5, 0.85, 1.0)))
	vb.add_child(chips)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_nav_btn("ПРОФИЛЬ →", "res://scenes/profile.tscn"))
	row.add_child(_nav_btn("КОЛЛЕКЦИЯ →", "res://scenes/collection.tscn"))
	row.add_child(_nav_btn("СНАРЯЖЕНИЕ →", "res://scenes/loadout.tscn"))
	vb.add_child(row)


func _chip(name: String, value: String, col: Color) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var l := Label.new()
	l.text = name
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(0.65, 0.7, 0.8))
	box.add_child(l)
	var v := Label.new()
	v.text = value
	v.add_theme_font_size_override("font_size", 18)
	v.add_theme_color_override("font_color", col)
	box.add_child(v)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(18, 0)
	box.add_child(pad)
	return box


func _nav_btn(text: String, scene: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 42)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void: _go(scene))
	return b


func _build_help(vb: Node) -> void:
	_hdr(vb, "УПРАВЛЕНИЕ")
	_lbl(vb, "Бросок: тап/свайп по экрану. Нож возвращается — лови ритм.", 16)
	_lbl(vb, "Стратегия: рамка выделения, приказы юнитам, добыча ресурсов.", 16)
	_lbl(vb, "Оборона: ставь башни у дороги, не пускай врагов к базе.", 16)
	_hdr(vb, "РАЗДЕЛЫ")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_nav_btn("КАК ИГРАТЬ →", "res://scenes/how_to_play.tscn"))
	row.add_child(_nav_btn("КАРТА →", "res://scenes/locations.tscn"))
	vb.add_child(row)


func _build_social(vb: Node) -> void:
	_hdr(vb, "ИГРОКИ РЯДОМ")
	var players := [
		{"name": "Лорд Кай", "st": "онлайн", "col": Color(0.3, 0.62, 1.0)},
		{"name": "Мира", "st": "онлайн", "col": Color(0.88, 0.48, 0.82)},
		{"name": "Гром", "st": "оффлайн", "col": Color(0.55, 0.57, 0.62)},
	]
	for pl in players:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var av := Panel.new()
		av.custom_minimum_size = Vector2(46, 46)
		var avst := StyleBoxFlat.new()
		var avcol: Color = pl["col"]
		avst.bg_color = avcol.darkened(0.25)
		avst.set_corner_radius_all(8)
		av.add_theme_stylebox_override("panel", avst)
		var inl := Label.new()
		inl.text = str(pl["name"]).substr(0, 1)
		inl.add_theme_font_size_override("font_size", 22)
		inl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		inl.set_anchors_preset(Control.PRESET_FULL_RECT)
		av.add_child(inl)
		row.add_child(av)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm := Label.new()
		nm.text = str(pl["name"])
		nm.add_theme_font_size_override("font_size", 16)
		info.add_child(nm)
		var stl := Label.new()
		stl.text = str(pl["st"])
		stl.add_theme_font_size_override("font_size", 12)
		stl.add_theme_color_override("font_color", (Color(0.5, 0.9, 0.6) if str(pl["st"]) == "онлайн" else Color(0.6, 0.6, 0.65)))
		info.add_child(stl)
		row.add_child(info)
		var pname := str(pl["name"])
		var gb := Button.new()
		gb.text = "ПОДАРИТЬ 50"
		gb.custom_minimum_size = Vector2(140, 40)
		gb.pressed.connect(func() -> void: _gift(pname))
		row.add_child(gb)
		var mb := Button.new()
		mb.text = "НАПИСАТЬ"
		mb.custom_minimum_size = Vector2(120, 40)
		mb.pressed.connect(func() -> void: Toast.show("Сообщение для %s отправлено (демо)" % pname))
		row.add_child(mb)
		vb.add_child(row)

	_hdr(vb, "ВХОДЯЩИЕ")
	var inc := HBoxContainer.new()
	inc.add_theme_constant_override("separation", 10)
	var cnt := int(GameState.get_meta("gifts_received", 0))
	var il := Label.new()
	il.text = "Подарков в ящике: %d" % cnt
	il.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	il.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inc.add_child(il)
	var cb := Button.new()
	cb.text = "ЗАБРАТЬ +50"
	cb.custom_minimum_size = Vector2(160, 40)
	cb.disabled = cnt <= 0
	cb.pressed.connect(_claim_gift)
	inc.add_child(cb)
	vb.add_child(inc)

	_hdr(vb, "ОБРАТНАЯ СВЯЗЬ")
	var fb := HBoxContainer.new()
	fb.add_theme_constant_override("separation", 10)
	var f1 := Button.new()
	f1.text = "ОТЗЫВ"
	f1.custom_minimum_size = Vector2(0, 40)
	f1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f1.pressed.connect(func() -> void: Toast.show("Спасибо! Отзыв принят (демо)"))
	fb.add_child(f1)
	var f2 := Button.new()
	f2.text = "СООБЩИТЬ О БАГЕ"
	f2.custom_minimum_size = Vector2(0, 40)
	f2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f2.pressed.connect(func() -> void: Toast.show("Баг записан в бэклог (демо)"))
	fb.add_child(f2)
	vb.add_child(fb)
	_lbl(vb, "Сеть в ТЕХ.РАБОТАХ — демо-режим, данные локальные.", 12)


func _is_phone() -> bool:
	var sz := DisplayServer.screen_get_size()
	var a := int(sz.x)
	var b := int(sz.y)
	var mn := a if a < b else b
	var mx := a if a > b else b
	if mn <= 0:
		return false
	return float(mx) / float(mn) >= 1.9


func _build_more(vb: Node) -> void:
	_hdr(vb, "НАСТРОЙКИ И СВЯЗЬ")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var b1 := Button.new()
	b1.text = tr("⚙ НАСТРОЙКИ")
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b1.custom_minimum_size = Vector2(0, 46)
	b1.pressed.connect(func() -> void: _open("settings"))
	row.add_child(b1)
	var b2 := Button.new()
	b2.text = tr("★ ПРОФИЛЬ")
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b2.custom_minimum_size = Vector2(0, 46)
	b2.pressed.connect(func() -> void: _open("profile"))
	row.add_child(b2)
	var b3 := Button.new()
	b3.text = tr("◆ СВЯЗЬ")
	b3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b3.custom_minimum_size = Vector2(0, 46)
	b3.pressed.connect(func() -> void: _open("social"))
	row.add_child(b3)
	vb.add_child(row)
	_lbl(vb, "Компактный режим телефона: меньше кнопок, больше переходов.", 12)


func _gift(to_name: String) -> void:
	var c := _coins()
	if c < 50:
		Toast.show("Мало монет (нужно 50)")
		return
	_set_coins(c - 50)
	GameState.set_meta("gifts_sent", int(GameState.get_meta("gifts_sent", 0)) + 1)
	Toast.show("Подарок отправлен: %s +50" % to_name)


func _claim_gift() -> void:
	var cnt := int(GameState.get_meta("gifts_received", 0))
	if cnt <= 0:
		return
	GameState.set_meta("gifts_received", cnt - 1)
	_set_coins(_coins() + 50)
	Toast.show("Подарок получен: +50")


func _coins() -> int:
	var c = GameState.get("coins")
	return int(c) if c != null else 0


func _set_coins(v: int) -> void:
	GameState.set("coins", v)
