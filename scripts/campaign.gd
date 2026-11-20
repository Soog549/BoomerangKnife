extends Control
## Кампания-РПГ: 36 эпизодов S1–S5, каждый — «встреча» одного из режимов.

var _story_open := false
var _rows: Array = []
var _tap_start := Vector2.ZERO
var _tap_ms := 0


func _input(e: InputEvent) -> void:
	if _story_open:
		return
	var pressed := false
	var pos := Vector2.ZERO
	if e is InputEventScreenTouch:
		pressed = e.pressed
		pos = e.position
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		pressed = e.pressed
		pos = e.position
	else:
		return
	if pressed:
		_tap_start = get_viewport().get_mouse_position()
		_tap_ms = Time.get_ticks_msec()
		return
	# release: короткий тап без сдвига (координаты канваса, а не окна)
	var rel := get_viewport().get_mouse_position()
	if Time.get_ticks_msec() - _tap_ms > 700:
		return
	if rel.distance_to(_tap_start) > 28.0:
		return
	for item in _rows:
		var r: Control = item["row"]
		if is_instance_valid(r) and r.is_visible_in_tree() and r.get_global_rect().has_point(rel):
			AudioManager.play("level")
			_story(int(item["idx"]))
			get_viewport().set_input_as_handled()
			return


func _ready() -> void:
	theme = UIStyle.make_theme()
	var _working := ["mob_arena.tscn", "td.tscn", "rts.tscn", "game.tscn"]
	for _e in GameState.CAMPAIGN:
		var _sc := str(_e.get("scene", ""))
		var _ok := false
		for _w in _working:
			if _sc.find(_w) >= 0:
				_ok = true
		if not _ok:
			var _m := str(_e.get("scene", ""))
			if _m.find("quiz") >= 0 or _m.find("locations") >= 0:
				_e["scene"] = "res://scenes/game.tscn"
			elif _m.find("survival") >= 0:
				_e["scene"] = "res://scenes/td.tscn"
			else:
				_e["scene"] = "res://scenes/mob_arena.tscn"
	AudioManager.play("click")
	var vp: Vector2 = get_viewport_rect().size
	var map := TextureRect.new()
	var mp := "res://assets/images/worlds/map-imperia.png"
	if ResourceLoader.exists(mp):
		map.texture = load(mp)
	map.set_anchors_preset(Control.PRESET_FULL_RECT)
	map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05, 0.78)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var title := Label.new()
	title.text = tr("КАМПАНИЯ · СЕЗОН 1 · 5 ТОМОВ · 36 ГЛАВ")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 20)
	title.size = Vector2(vp.x, 36)
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", GameState.accent())
	add_child(title)

	var sub := Label.new()
	sub.text = tr("Пройдено: %d из %d") % [GameState.campaign_done_count(), GameState.CAMPAIGN.size()]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(0, 60)
	sub.size = Vector2(vp.x, 24)
	sub.add_theme_font_size_override("font_size", 14)
	add_child(sub)

	var prog := ProgressBar.new()
	prog.max_value = float(maxi(1, GameState.CAMPAIGN.size()))
	prog.value = float(GameState.campaign_done_count())
	prog.show_percentage = false
	prog.position = Vector2(vp.x * 0.5 - 150.0, 86.0)
	prog.size = Vector2(300.0, 6.0)
	add_child(prog)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(16, 104)
	scroll.size = Vector2(vp.x - 32, vp.y - 208)
	add_child(scroll)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	scroll.add_child(vb)

	var next_idx := -1
	for i in GameState.CAMPAIGN.size():
		if GameState.campaign_unlocked(i) and i not in GameState.campaign_done:
			next_idx = i
			break
	var next_row: Control = null
	var last_act := ""
	for i in GameState.CAMPAIGN.size():
		var idx: int = i
		var e: Dictionary = GameState.CAMPAIGN[i]
		var ch := _chapter(int(e.get("chapter", i + 1)))
		var act := str(ch.get("act", ""))
		if act != "" and act != last_act:
			last_act = act
			var ah := Label.new()
			ah.text = "ТОМ %s · %s" % [act, str(ch.get("act_title", ""))]
			ah.add_theme_font_size_override("font_size", 13)
			ah.add_theme_color_override("font_color", Color(0.83, 0.66, 0.26))
			vb.add_child(ah)
		var unlocked: bool = GameState.campaign_unlocked(idx)
		var done: bool = idx in GameState.campaign_done
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(0, 96)
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.add_theme_constant_override("separation", 8)
		var info := Label.new()
		var status := "ГОТОВО" if done else ("ЗАКРЫТО" if not unlocked else ("СЛЕДУЮЩИЙ" if idx == next_idx else ""))
		var line := "%s %s · %s" % [str(e["ep"]), tr(str(e["title"])), _mode_badge(str(e["scene"]))]
		if status != "":
			line += "  —  " + status
		info.text = line
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_font_size_override("font_size", 15)
		info.modulate = Color(1, 1, 1, 1.0 if unlocked else 0.5)
		if idx == next_idx:
			info.add_theme_color_override("font_color", GameState.accent())
		info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 2)
		col.add_child(info)
		var sm := Label.new()
		sm.text = str(e.get("summary", "")) + "\nЦЕЛЬ: " + _goal(str(e["scene"])) + " · " + str(e.get("modifier", "")) + " · " + str(e.get("weather", "")) + " · волн: " + str(e.get("waves", 5)) + (" · босс" if str(e.get("boss", "")) == "да" else "")
		sm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sm.add_theme_font_size_override("font_size", 11)
		sm.add_theme_color_override("font_color", Color(0.72, 0.78, 0.9, 0.85))
		sm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(sm)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(col)
		if idx == next_idx:
			next_row = holder
		if unlocked:
			var b := Button.new()
			b.text = tr("СНОВА") if done else tr("НАЧАТЬ")
			b.custom_minimum_size = Vector2(130, 50)
			b.pressed.connect(func() -> void:
				AudioManager.play("level")
				_story(idx))
			row.add_child(b)
		holder.add_child(row)
		if unlocked:
			# невидимая кнопка на всю строку: тап открывает главу (надёжно на Android)
			var hit := Button.new()
			hit.flat = true
			hit.modulate = Color(1, 1, 1, 0)
			hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			hit.pressed.connect(func() -> void:
				AudioManager.play("level")
				_story(idx))
			holder.add_child(hit)
		vb.add_child(holder)

	# автоскролл выполняется после раскладки (в конце _ready)


	var back := Button.new()
	back.text = tr("НАЗАД")
	back.custom_minimum_size = Vector2(200, 52)
	back.position = Vector2((vp.x - 200) * 0.5, vp.y - 96)
	_back = back
	_back_y = vp.y - 96.0
	back.pressed.connect(func() -> void:
		AudioManager.play("click")
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	add_child(back)

	# автоскролл к следующей главе — после раскладки (иначе прыгает не туда)
	if next_row != null:
		await get_tree().process_frame
		await get_tree().process_frame
		if is_instance_valid(scroll) and is_instance_valid(next_row):
			scroll.ensure_control_visible(next_row)


func _chapter(n: int) -> Dictionary:
	var arr = GameState.transmedia.get("canon", {}).get("chapters", [])
	if typeof(arr) == TYPE_ARRAY:
		for ch in arr:
			if int(ch.get("n", -1)) == n:
				return ch
	return {}


func _story(idx: int) -> void:
	if _story_open:
		return
	_story_open = true
	var e: Dictionary = GameState.CAMPAIGN[idx]
	var cl := CanvasLayer.new()
	cl.layer = 30
	add_child(cl)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.86)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var p1 := Control.new()
	p1.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(p1)
	var p2 := Control.new()
	p2.set_anchors_preset(Control.PRESET_FULL_RECT)
	p2.visible = false
	root.add_child(p2)

	# СТРАНИЦА 1 — КОМИКС (страницы главы)
	var pages: Array = []
	var chn := int(e.get("chapter", idx + 1))
	var _cover := "res://assets/covers-web/ch%02d.jpg" % chn
	if not ResourceLoader.exists(_cover):
		_cover = str(e.get("card", ""))
	if _cover != "" and ResourceLoader.exists(_cover):
		pages.append(_cover)
	for p in range(1, 21):
		var cp := "res://assets/story-web/ch%02d-%02d.jpg" % [chn, p]
		if ResourceLoader.exists(cp):
			pages.append(cp)
	if pages.is_empty():
		var story_path := str(e.get("story", ""))
		if story_path != "" and ResourceLoader.exists(story_path):
			pages.append(story_path)
	var hdr := Label.new()
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hdr.offset_top = 2.0
	hdr.add_theme_font_size_override("font_size", 17)
	hdr.add_theme_color_override("font_color", Color(0.9, 0.8, 0.5))
	p1.add_child(hdr)
	var tex := TextureRect.new()
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	tex.offset_left = 40.0
	tex.offset_right = -40.0
	tex.offset_top = 24.0
	tex.offset_bottom = -110.0
	p1.add_child(tex)
	var page_i := [0]
	var upd := func() -> void:
		if pages.is_empty():
			hdr.text = "%s · %s" % [str(e["ep"]), tr(str(e["title"]))]
			return
		tex.texture = load(pages[page_i[0]])
		hdr.text = "%s · %s · КОМИКС %d/%d" % [str(e["ep"]), tr(str(e["title"])), page_i[0] + 1, pages.size()]
	upd.call()
	# тап по картинке: справа — далее, слева — назад
	tex.mouse_filter = Control.MOUSE_FILTER_STOP
	tex.gui_input.connect(func(ev: InputEvent) -> void:
		var pos := Vector2.ZERO
		var hit := false
		if ev is InputEventScreenTouch and ev.pressed:
			pos = ev.position
			hit = true
		elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			pos = ev.position
			hit = true
		if not hit or pages.is_empty():
			return
		if pos.x > tex.size.x * 0.5:
			if page_i[0] < pages.size() - 1:
				page_i[0] += 1
				upd.call()
		elif page_i[0] > 0:
			page_i[0] -= 1
			upd.call())
	var dalee := Button.new()
	dalee.text = tr("ДАЛЕЕ →")
	dalee.custom_minimum_size = Vector2(240, 60)
	dalee.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dalee.offset_left = -120.0
	dalee.offset_right = 120.0
	dalee.offset_top = -92.0
	dalee.offset_bottom = -28.0
	dalee.pressed.connect(func() -> void:
		if page_i[0] < pages.size() - 1:
			page_i[0] += 1
			upd.call()
		else:
			p1.visible = false
			p2.visible = true)
	p1.add_child(dalee)

	# СТРАНИЦА 2 — ТЕКСТ + НАЧАТЬ
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 40.0
	vb.offset_right = -40.0
	vb.offset_top = 16.0
	vb.offset_bottom = -96.0
	vb.add_theme_constant_override("separation", 10)
	p2.add_child(vb)
	var mode := Label.new()
	mode.text = "РЕЖИМ: %s" % _mode_badge(str(e["scene"]))
	mode.add_theme_font_size_override("font_size", 15)
	mode.add_theme_color_override("font_color", Color(0.17, 0.83, 0.78))
	vb.add_child(mode)
	var goal := Label.new()
	goal.text = "ЦЕЛЬ: " + _goal(str(e["scene"]))
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal.add_theme_font_size_override("font_size", 15)
	goal.add_theme_color_override("font_color", Color(0.83, 0.66, 0.26))
	vb.add_child(goal)
	var sum := Label.new()
	sum.text = str(e.get("summary", ""))
	sum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sum.add_theme_font_size_override("font_size", 18)
	sum.add_theme_color_override("font_color", Color(0.95, 0.88, 0.72))
	vb.add_child(sum)
	var chh := _chapter(int(e.get("chapter", idx + 1)))
	var ex := str(chh.get("excerpt", "")).strip_edges()
	if ex != "":
		var exl := Label.new()
		exl.text = "— ИЗ КНИГИ —\n" + ex
		exl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		exl.add_theme_font_size_override("font_size", 12)
		exl.add_theme_color_override("font_color", Color(0.78, 0.82, 0.9))
		vb.add_child(exl)
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.offset_left = -300.0
	bar.offset_right = 300.0
	bar.offset_top = -84.0
	bar.offset_bottom = -24.0
	bar.add_theme_constant_override("separation", 12)
	p2.add_child(bar)
	var bback := Button.new()
	bback.text = tr("← КОМИКС")
	bback.custom_minimum_size = Vector2(190, 58)
	bback.pressed.connect(func() -> void: p2.visible = false; p1.visible = true)
	bar.add_child(bback)
	var vbtn := Button.new()
	vbtn.text = tr("ГОЛОС")
	vbtn.custom_minimum_size = Vector2(140, 58)
	vbtn.pressed.connect(func() -> void:
		var ap := AudioStreamPlayer.new()
		var apath := "res://assets/audio/chapter-intros/ch%02d.ogg" % int(e.get("chapter", 1))
		if ResourceLoader.exists(apath):
			ap.stream = load(apath)
			add_child(ap)
			ap.finished.connect(ap.queue_free)
			ap.play())
	vbtn.visible = false
	bar.add_child(vbtn)
	var bgo := Button.new()
	bgo.text = tr("НАЧАТЬ")
	bgo.custom_minimum_size = Vector2(220, 58)
	bgo.pressed.connect(func() -> void:
		_story_open = false
		cl.queue_free()
		GameState.campaign_launch(idx))
	bar.add_child(bgo)
	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close_btn.offset_left = -56.0
	close_btn.offset_right = -12.0
	close_btn.offset_top = 10.0
	close_btn.offset_bottom = 52.0
	close_btn.pressed.connect(func() -> void: _story_open = false; cl.queue_free())
	root.add_child(close_btn)


func _goal(scene: String) -> String:
	match scene:
		"res://scenes/mob_arena.tscn":
			return "Победи волны и сохрани жизнь."
		"res://scenes/td.tscn":
			return "Не пропусти врагов к ядру."
		"res://scenes/rts.tscn":
			return "Собери армию и снеси врага."
		"res://scenes/survival.tscn":
			return "Продержись до утра."
		"res://scenes/quiz.tscn":
			return "Ответь на 4 из 5."
		"res://scenes/adventure.tscn":
			return "Иди по меткам, говори с NPC, собери искры."
		"res://scenes/locations.tscn":
			return "Выбери сторону — это повлияет на финал."
	return "Пройди главу."


var _back: Button = null
var _back_y := 0.0


func set_dock_inset(px: float) -> void:
	if _back != null and is_instance_valid(_back):
		_back.position.y = _back_y - px


func _mode_badge(scene: String) -> String:
	match scene:
		"res://scenes/mob_arena.tscn":
			return tr("АРЕНА")
		"res://scenes/td.tscn":
			return tr("ОБОРОНА")
		"res://scenes/rts.tscn":
			return tr("СТРАТЕГИЯ")
		"res://scenes/adventure.tscn":
			return tr("ПРИКЛЮЧЕНИЕ")
		"res://scenes/survival.tscn":
			return tr("ВЫЖИВАНИЕ")
		"res://scenes/quiz.tscn":
			return tr("ВИКТОРИНА")
		"res://scenes/locations.tscn":
			return tr("ВЫБОР")
		"res://scenes/main_menu.tscn":
			return tr("ЭПИЛОГ")
	return ""
