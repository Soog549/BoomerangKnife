extends Control

## Хаб персонажа: 5 стел вокруг героя + переходы.

func _ready() -> void:
	theme = UIStyle.make_theme()
	var vp := get_viewport_rect().size
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var title := Label.new()
	title.text = "ГЕРОЙ · ВЕРН"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 54)
	title.size = Vector2(vp.x, 38)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.83, 0.66, 0.26))
	add_child(title)


	var info := PanelContainer.new()
	info.position = Vector2(20, 110)
	info.size = Vector2(360, 190)
	info.add_theme_stylebox_override("panel", UIStyle.level2_style())
	add_child(info)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	info.add_child(vb)
	var l1 := Label.new()
	l1.text = "УРОВЕНЬ %d" % GameState.player_level
	l1.add_theme_font_size_override("font_size", 20)
	l1.add_theme_color_override("font_color", Color(0.83, 0.66, 0.26))
	vb.add_child(l1)
	var l2 := Label.new()
	l2.text = "ОПЫТ %d / 100" % (GameState.player_xp % 100)
	l2.add_theme_font_size_override("font_size", 14)
	vb.add_child(l2)
	var l3 := Label.new()
	l3.text = "МОНЕТЫ %d · КРИСТАЛЛЫ %d" % [GameState.coins, GameState.crystals]
	l3.add_theme_font_size_override("font_size", 14)
	vb.add_child(l3)
	var _w := str(GameState.equipped.get("weapon", ""))
	var _s := str(GameState.equipped.get("shield", ""))
	var _wn := "—"
	var _sn := "—"
	if _w != "":
		_wn = str(Economy.find_equipment(_w).get("name", _w))
	if _s != "":
		_sn = str(Economy.find_equipment(_s).get("name", _s))
	var l4 := Label.new()
	l4.text = "ОРУЖИЕ: %s" % _wn
	l4.add_theme_font_size_override("font_size", 13)
	vb.add_child(l4)
	var l5 := Label.new()
	l5.text = "ЩИТ: %s" % _sn
	l5.add_theme_font_size_override("font_size", 13)
	vb.add_child(l5)
	var l6 := Label.new()
	l6.text = "СТИЛЬ: %s" % GameState.style_pack.to_upper()
	l6.add_theme_font_size_override("font_size", 13)
	vb.add_child(l6)

	var hp := "res://assets/images/packs/%s/hero-front.png" % GameState.style_pack
	if not ResourceLoader.exists(hp):
		hp = "res://assets/images/classes_full/warrior.png"
	var hero := TextureRect.new()
	if ResourceLoader.exists(hp):
		hero.texture = load(hp)
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero.position = Vector2(vp.x * 0.40, vp.y * 0.28)
	hero.size = Vector2(vp.x * 0.20, vp.y * 0.58)
	hero.modulate = Color(1, 1, 1, 0.55)
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hero)

	var items := [
		["ПЕРСОНАЖ", "res://scenes/profile.tscn", 0.18, 0.28],
		["ИНВЕНТАРЬ", "res://scenes/inventory.tscn", 0.18, 0.52],
		["СНАРЯЖЕНИЕ", "res://scenes/loadout.tscn", 0.82, 0.28],
		["ГЛИФЫ", "res://scenes/glyphs.tscn", 0.82, 0.52],
		["НАВЫКИ", "res://scenes/skills.tscn", 0.50, 0.78],
	]
	for it in items:
		var b := Button.new()
		b.text = str(it[0])
		b.custom_minimum_size = Vector2(280, 58)
		b.size = Vector2(280, 58)
		b.position = Vector2(vp.x * float(it[2]) - 140.0, vp.y * float(it[3]) - 29.0)
		var path := str(it[1])
		b.pressed.connect(func() -> void:
			AudioManager.play("click")
			get_tree().change_scene_to_file(path))
		add_child(b)

	var back := Button.new()
	back.text = "НАЗАД"
	back.custom_minimum_size = Vector2(200, 52)
	back.position = Vector2((vp.x - 200.0) * 0.5, vp.y - 80.0)
	back.pressed.connect(func() -> void:
		AudioManager.play("click")
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	add_child(back)
