extends Control

## АРХИВ: связка книга/комикс/видео внутри игры.

var season := "S1"
var body: VBoxContainer
var _open_dlg: AcceptDialog = null
var _secret_feedback := ""


func _ready() -> void:
	theme = UIStyle.make_theme()
	var vp: Vector2 = get_viewport_rect().size
	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.045, 0.065)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var title := Label.new()
	title.text = "СЕКРЕТЫ ВЕРНА · КНИГА / КОМИКС / ВИДЕО"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 18)
	title.size = Vector2(vp.x, 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.83, 0.66, 0.26))
	add_child(title)

	var tabs := HBoxContainer.new()
	tabs.position = Vector2(0, 70)
	tabs.size = Vector2(vp.x, 42)
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 10)
	add_child(tabs)
	for s in ["S1", "S2"]:
		var b := Button.new()
		b.text = "СЕЗОН " + s
		b.custom_minimum_size = Vector2(150, 42)
		var key: String = s
		b.pressed.connect(func() -> void:
			AudioManager.play("click")
			season = key
			_render())
		tabs.add_child(b)

	var cb := Button.new()
	cb.text = "◆ КОМИКС"
	cb.custom_minimum_size = Vector2(170, 42)
	cb.pressed.connect(func() -> void:
		AudioManager.play("click")
		GameState.comic_chapter = clampi(GameState.chapter_index() + 1, 1, 36)
		get_tree().change_scene_to_file("res://scenes/comic_reader.tscn"))
	tabs.add_child(cb)

	var sc := ScrollContainer.new()
	var col_w: float = minf(980.0, vp.x - 80.0)
	var col_x: float = (vp.x - col_w) * 0.5
	sc.position = Vector2(col_x, 124)
	sc.size = Vector2(col_w, vp.y - 210)
	add_child(sc)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	sc.add_child(body)

	var back := Button.new()
	back.text = tr("НАЗАД")
	back.custom_minimum_size = Vector2(200, 52)
	back.position = Vector2((vp.x - 200.0) * 0.5, vp.y - 78)
	_dock_back = back
	_dock_back_y = back.position.y
	back.pressed.connect(func() -> void:
		AudioManager.play("click")
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	add_child(back)

	_render()


func _chapters() -> Array:
	var canon: Dictionary = GameState.transmedia.get("canon", {})
	var arr = canon.get("chapters", [])
	if typeof(arr) != TYPE_ARRAY or arr.is_empty():
		arr = GameState.CAMPAIGN
	return arr


func _campaign_for(ch: Dictionary) -> Dictionary:
	var n := int(ch.get("n", 0))
	if n >= 1 and n <= GameState.CAMPAIGN.size():
		return GameState.CAMPAIGN[n - 1]
	return {}


func _render() -> void:
	if body == null:
		return
	for c in body.get_children():
		c.queue_free()

	var head := Label.new()
	head.text = "СЕЗОН %s · %s" % [season, "ПАМЯТЬ" if season == "S1" else "ТЬМА"]
	head.add_theme_font_size_override("font_size", 16)
	head.add_theme_color_override("font_color", Color(0.17, 0.83, 0.78))
	body.add_child(head)

	for ch in _chapters():
		if str(ch.get("season", "S1")) != season:
			continue
		var camp := _campaign_for(ch)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)

		var story := str(camp.get("story", ""))
		if story != "" and ResourceLoader.exists(story):
			var tex := TextureRect.new()
			tex.texture = load(story)
			tex.custom_minimum_size = Vector2(104, 148)
			tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tex.clip_contents = true
			row.add_child(tex)

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var t := Label.new()
		t.text = "ГЛ.%d · %s" % [int(ch.get("n", 0)), str(ch.get("title", ""))]
		t.add_theme_font_size_override("font_size", 16)
		t.add_theme_color_override("font_color", Color(1.0, 0.88, 0.62))
		col.add_child(t)
		var loc := Label.new()
		loc.text = "локация: " + str(ch.get("loc", ""))
		loc.add_theme_font_size_override("font_size", 11)
		loc.add_theme_color_override("font_color", Color(0.17, 0.83, 0.78))
		col.add_child(loc)
		var sm := Label.new()
		sm.text = str(ch.get("summary", ""))
		sm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sm.add_theme_font_size_override("font_size", 12)
		col.add_child(sm)
		row.add_child(col)

		var b := Button.new()
		b.text = "ОТКРЫТЬ"
		b.custom_minimum_size = Vector2(110, 44)
		var cap: Dictionary = ch
		b.pressed.connect(func() -> void:
			AudioManager.play("click")
			_open_chapter(cap))
		row.add_child(b)
		body.add_child(row)

	var vh := Label.new()
	vh.text = "ВИДЕО · АНИМАТИКИ"
	vh.add_theme_font_size_override("font_size", 16)
	vh.add_theme_color_override("font_color", Color(0.17, 0.83, 0.78))
	body.add_child(vh)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for ep in ["ep01", "ep02", "ep03", "ep04", "ep05", "ep06", "ep07", "ep08", "ep09", "s2e1", "s2e2"]:
		var p := "res://assets/images/story/video-%s.jpg" % ep
		if not ResourceLoader.exists(p):
			continue
		var cell := VBoxContainer.new()
		var im := TextureRect.new()
		im.texture = load(p)
		im.custom_minimum_size = Vector2(196, 110)
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		im.clip_contents = true
		cell.add_child(im)
		var lb := Label.new()
		lb.text = ep.to_upper()
		lb.add_theme_font_size_override("font_size", 12)
		cell.add_child(lb)
		grid.add_child(cell)

	var sh := Label.new()
	sh.text = "СЕКРЕТЫ ПАМЯТИ · коды из книги/комикса/видео"
	sh.add_theme_font_size_override("font_size", 16)
	sh.add_theme_color_override("font_color", Color(0.17, 0.83, 0.78))
	body.add_child(sh)
	var canon: Dictionary = GameState.transmedia.get("canon", {})
	var secs = canon.get("secrets", [])
	if typeof(secs) == TYPE_ARRAY:
		for s in secs:
			var found: bool = GameState.secret_found(str(s.get("id", "")))
			var row := HBoxContainer.new()
			var mark := Label.new()
			mark.text = "✓" if found else "◆"
			mark.custom_minimum_size = Vector2(28, 0)
			mark.add_theme_color_override("font_color", Color(0.4, 0.9, 0.7) if found else Color(0.83, 0.66, 0.26))
			row.add_child(mark)
			var lab := Label.new()
			lab.text = (str(s.get("title", "")) if found else "??? · " + str(s.get("hint", "")))
			lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lab.add_theme_font_size_override("font_size", 13)
			row.add_child(lab)
			body.add_child(row)
	var ih := HBoxContainer.new()
	ih.add_theme_constant_override("separation", 8)
	var le := LineEdit.new()
	le.placeholder_text = "Слово Верна"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.custom_minimum_size = Vector2(0, 44)
	ih.add_child(le)
	var open := Button.new()
	open.text = "ОТКРЫТЬ"
	open.custom_minimum_size = Vector2(130, 44)
	open.pressed.connect(func() -> void:
		AudioManager.play("click")
		_try_secret(le.text))
	ih.add_child(open)
	body.add_child(ih)
	var fb := Label.new()
	fb.text = _secret_feedback
	fb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fb.add_theme_font_size_override("font_size", 12)
	fb.add_theme_color_override("font_color", Color(0.95, 0.88, 0.72))
	body.add_child(fb)


func _try_secret(code: String) -> void:
	var r: Dictionary = GameState.try_secret(code)
	if r.is_empty():
		_secret_feedback = "Не то слово. Подсказка — в книге, комиксе или титрах видео."
	elif bool(r.get("already", false)):
		_secret_feedback = "Это слово уже открыто."
	else:
		_secret_feedback = "Открыто: %s · +%d монет, +%d кристаллов" % [
			str(r.get("title", "")), int(r.get("coins", 0)), int(r.get("crystals", 0))]
	_render()


func _open_chapter(ch: Dictionary) -> void:
	var camp := _campaign_for(ch)
	var ex := str(ch.get("excerpt", "")).strip_edges()
	var extra := ("\n\n— ИЗ КНИГИ —\n" + ex) if ex != "" else ""
	_show_media(str(ch.get("title", "")),
		str(camp.get("story", "")),
		"%s\n\nЛокация: %s\n\n%s%s" % [str(ch.get("summary", "")), str(ch.get("loc", "")), _lines(ch), extra])


func _lines(ch: Dictionary) -> String:
	var arr = ch.get("lines", [])
	if typeof(arr) != TYPE_ARRAY:
		return ""
	var out := []
	for i in mini(4, arr.size()):
		var ln: Dictionary = arr[i]
		out.append("%s: %s" % [str(ln.get("who", "")), str(ln.get("text", ""))])
	return "\n".join(out)


func _show_media(title: String, img: String, text: String) -> void:
	if _open_dlg != null and is_instance_valid(_open_dlg):
		return
	var dlg := AcceptDialog.new()
	_open_dlg = dlg
	dlg.title = title
	dlg.ok_button_text = "ЗАКРЫТЬ"
	dlg.min_size = Vector2i(580, 780)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.custom_minimum_size = Vector2(540, 0)
	if img != "" and ResourceLoader.exists(img):
		var tex := TextureRect.new()
		tex.texture = load(img)
		tex.custom_minimum_size = Vector2(0, 430)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex.clip_contents = true
		vb.add_child(tex)
	var lab := Label.new()
	lab.text = text
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.add_theme_font_size_override("font_size", 15)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 250)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_child(lab)
	sc.add_child(lv)
	vb.add_child(sc)
	dlg.add_child(vb)
	dlg.confirmed.connect(func() -> void:
		_open_dlg = null
		dlg.queue_free())
	dlg.close_requested.connect(func() -> void:
		_open_dlg = null
		dlg.queue_free())
	add_child(dlg)
	dlg.popup_centered()

var _dock_back: Button = null
var _dock_back_y := 0.0


func set_dock_inset(px: float) -> void:
	if _dock_back != null and is_instance_valid(_dock_back):
		_dock_back.position.y = _dock_back_y - px
