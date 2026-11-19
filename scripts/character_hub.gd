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
