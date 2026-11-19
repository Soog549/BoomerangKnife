extends Control


func _ready() -> void:
	theme = UIStyle.make_theme()
	var bg := ColorRect.new()
	bg.color = GameState.ui_bg_color()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var vp: Vector2 = get_viewport_rect().size
	var vb := VBoxContainer.new()
	vb.position = Vector2(32, 40)
	vb.size = Vector2(vp.x - 64, vp.y - 160)
	vb.add_theme_constant_override("separation", 12)
	add_child(vb)

	var t := Label.new()
	t.text = "СЕТЕВАЯ ИГРА · ТЕХНИЧЕСКИЕ РАБОТЫ (скоро)"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 22)
	t.add_theme_color_override("font_color", GameState.accent())
	vb.add_child(t)

	var map_lbl := Label.new()
	map_lbl.text = "КАРТА: RTS-BATTLEFIELD-01 · 3v3/5v5 · одна у всех"
	map_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_lbl.add_theme_font_size_override("font_size", 15)
	map_lbl.add_theme_color_override("font_color", Color(0.35, 0.86, 0.82))
	vb.add_child(map_lbl)
	var _mpv := TextureRect.new()
	_mpv.custom_minimum_size = Vector2(0, 190)
	_mpv.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mpv.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_mpv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/maps-web/rts-battlefield-01.png"):
		_mpv.texture = load("res://assets/maps-web/rts-battlefield-01.png")
	vb.add_child(_mpv)
	var _mnote := Label.new()
	_mnote.text = "RTS-01 · 6400×3600 · 3v3/5v5 (размер карты, не число игроков)"
	_mnote.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mnote.add_theme_font_size_override("font_size", 12)
	_mnote.add_theme_color_override("font_color", Color(0.6, 0.85, 0.8))
	vb.add_child(_mnote)

	var host_b := Button.new()
	host_b.text = "СОЗДАТЬ ИГРУ (хост)"
	host_b.custom_minimum_size = Vector2(0, 54)
	host_b.pressed.connect(func() -> void:
		AudioManager.play("click")
		NetManager.host())
	vb.add_child(host_b)

	var ip_edit := LineEdit.new()
	ip_edit.placeholder_text = "IP хоста, напр. 192.168.0.5"
	ip_edit.custom_minimum_size = Vector2(0, 50)
	vb.add_child(ip_edit)

	var join_b := Button.new()
	join_b.text = "ПОДКЛЮЧИТЬСЯ"
	join_b.custom_minimum_size = Vector2(0, 54)
	join_b.pressed.connect(func() -> void:
		AudioManager.play("click")
		NetManager.join(ip_edit.text.strip_edges()))
	vb.add_child(join_b)

	var state := Label.new()
	state.text = "Отключено"
	state.add_theme_font_size_override("font_size", 14)
	vb.add_child(state)

	var list := Label.new()
	list.add_theme_font_size_override("font_size", 14)
	vb.add_child(list)

	NetManager.connection_state.connect(func(txt: String) -> void: state.text = txt)
	NetManager.players_changed.connect(func(arr: Array) -> void:
		var names: Array = []
		for p in arr:
			names.append(str(p["name"]))
		list.text = "Игроки (%d): %s" % [arr.size(), ", ".join(PackedStringArray(names))])

	var hosts := Label.new()
	hosts.add_theme_font_size_override("font_size", 14)
	hosts.text = "Найденные хосты: —"
	vb.add_child(hosts)
	NetManager.hosts_changed.connect(func(arr: Array) -> void:
		hosts.text = "Найденные хосты: " + (", ".join(PackedStringArray(arr)) if not arr.is_empty() else "—"))
	NetManager.start_discovery()

	var duel_b := Button.new()
	duel_b.text = "НАЧАТЬ ДУЭЛЬ (1v1)"
	duel_b.custom_minimum_size = Vector2(0, 56)
	duel_b.pressed.connect(func() -> void:
		AudioManager.play("click")
		NetManager.stop_discovery()
		get_tree().change_scene_to_file("res://scenes/net_duel.tscn"))
	vb.add_child(duel_b)

	var rts_b := Button.new()
	rts_b.text = "СТРАТЕГИЯ (LAN · 3v3/5v5)"
	rts_b.custom_minimum_size = Vector2(0, 56)
	rts_b.pressed.connect(func() -> void:
		AudioManager.play("click")
		NetManager.stop_discovery()
		get_tree().change_scene_to_file("res://scenes/rts.tscn"))
	vb.add_child(rts_b)

	var rts_note := Label.new()
	rts_note.text = "Карта RTS-01 · 6400×3600 · одна у всех. Сначала Host/Join."
	rts_note.add_theme_font_size_override("font_size", 12)
	rts_note.add_theme_color_override("font_color", Color(0.6, 0.85, 0.8))
	vb.add_child(rts_note)

	var leave_b := Button.new()
	leave_b.text = "ОТКЛЮЧИТЬСЯ"
	leave_b.custom_minimum_size = Vector2(0, 48)
	leave_b.pressed.connect(func() -> void: NetManager.leave())
	vb.add_child(leave_b)

	var back := Button.new()
	back.text = "НАЗАД"
	back.custom_minimum_size = Vector2(200, 52)
	back.position = Vector2(32, vp.y - 92)
	back.pressed.connect(func() -> void:
		NetManager.leave()
		NetManager.stop_discovery()
		get_tree().change_scene_to_file("res://scenes/settings.tscn"))
	add_child(back)
