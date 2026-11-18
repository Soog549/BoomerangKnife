extends Control

func _ready() -> void:
	theme = UIStyle.make_theme()
	var vp: Vector2 = get_viewport_rect().size
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.10)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var _map := TextureRect.new()
	_map.texture = load("res://assets/maps-web/dungeon-01.png")
	_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_map.modulate = Color(1, 1, 1, 0.55)
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_map)
	var title := Label.new()
	title.text = "ПОДЗЕМЕЛЬЯ ИМПЕРИИ"
	title.position = Vector2(30, 20)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.85, 0.7, 0.3))
	add_child(title)
	var sub := Label.new()
	sub.text = "Режимы как сюжетные подлокации"
	sub.position = Vector2(30, 54)
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(0.7, 0.8, 0.9))
	add_child(sub)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.position = Vector2(30, 88)
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	add_child(grid)
	var d: Dictionary = GameState.dungeons()
	var arr = d.get("dungeons", []) if d is Dictionary else []
	for it in arr:
		if not (it is Dictionary):
			continue
		var b := Button.new()
		b.text = str(it.get("title", ""))
		b.custom_minimum_size = Vector2(400, 92)
		var sc := str(it.get("scene", ""))
		b.pressed.connect(func() -> void:
			if sc != "":
				get_tree().change_scene_to_file(sc))
		if sc.find("rts.tscn") >= 0 and not GameState.is_strategy_unlocked():
			b.text = b.text + "  × (3 главы)"
			b.disabled = true
		if sc.find("net_screen") >= 0:
			b.text = b.text + "  ⚙ ТЕХ.РАБОТЫ"
			b.disabled = true
		grid.add_child(b)
	var back := Button.new()
	back.text = "НАЗАД"
	back.custom_minimum_size = Vector2(220, 54)
	back.position = Vector2(30, vp.y - 74)
	back.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/training.tscn"))
	add_child(back)
