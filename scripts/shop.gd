extends Control

## НОВЫЙ МАГАЗИН: Рынок (бесплатно) · Лавка (платно) · Кузня.
## Только реальные товары: герои/скины, оружие/щиты, расходники, валюта, наборы.

var _tab := 0
var _content: VBoxContainer
var _tab_buttons: Array = []
var _vp := Vector2(1280, 720)

const GOLD := Color(0.83, 0.66, 0.26)
const TEAL := Color(0.35, 0.86, 0.82)
const CREAM := Color(0.95, 0.9, 0.8)
const DARK := Color(0.04, 0.05, 0.08, 0.94)


func _ready() -> void:
	theme = UIStyle.make_theme()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_vp = get_viewport_rect().size
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var title := Label.new()
	title.text = "ПОКУПКИ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 14)
	title.size = Vector2(_vp.x, 42)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", GOLD)
	add_child(title)

	var wallet := Label.new()
	wallet.text = "МОНЕТЫ %d  ·  КРИСТАЛЛЫ %d  ·  ОСКОЛКИ %d" % [GameState.coins, GameState.crystals, GameState.shards]
	wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wallet.position = Vector2(0, 54)
	wallet.size = Vector2(_vp.x, 24)
	wallet.add_theme_font_size_override("font_size", 14)
	wallet.add_theme_color_override("font_color", CREAM)
	add_child(wallet)

	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.position = Vector2(0, 84)
	tabs.size = Vector2(_vp.x, 42)
	tabs.add_theme_constant_override("separation", 12)
	add_child(tabs)
	var names := ["РЫНОК", "ЛАВКА", "КУЗНЯ"]
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.custom_minimum_size = Vector2(180, 40)
		b.add_theme_font_size_override("font_size", 16)
		var idx: int = i
		b.pressed.connect(func() -> void: _tab = idx; _refresh_tabs(); _build())
		tabs.add_child(b)
		_tab_buttons.append(b)

	var sc := ScrollContainer.new()
	sc.position = Vector2((_vp.x - minf(980.0, _vp.x - 80.0)) * 0.5, 136)
	sc.size = Vector2(minf(980.0, _vp.x - 80.0), _vp.y - 250)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	_content = VBoxContainer.new()
	_content.custom_minimum_size = Vector2(minf(980.0, _vp.x - 80.0), 0)
	_content.add_theme_constant_override("separation", 10)
	sc.add_child(_content)

	var back := Button.new()
	back.text = "НАЗАД"
	back.custom_minimum_size = Vector2(200, 52)
	back.position = Vector2((_vp.x - 200.0) * 0.5, _vp.y - 92.0)
	back.pressed.connect(func() -> void:
		AudioManager.play("click")
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	add_child(back)

	_refresh_tabs()
	_build()


func _refresh_tabs() -> void:
	for i in _tab_buttons.size():
		var b: Button = _tab_buttons[i]
		b.modulate = Color(1, 1, 1, 1) if i == _tab else Color(0.55, 0.55, 0.6, 1)


func _clear() -> void:
	for c in _content.get_children():
		c.queue_free()


func _section(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", GOLD)
	_content.add_child(l)


func _note(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(0.65, 0.85, 0.8))
	_content.add_child(l)


func _card(title: String, sub: String, price: String, btn: String, soon: bool = false) -> void:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = DARK
	sb.border_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 16)
	t.add_theme_color_override("font_color", CREAM)
	v.add_child(t)
	var s := Label.new()
	s.text = sub
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.add_theme_font_size_override("font_size", 12)
	s.add_theme_color_override("font_color", Color(0.7, 0.76, 0.85))
	v.add_child(s)
	var pr := Label.new()
	pr.text = price
	pr.add_theme_font_size_override("font_size", 13)
	pr.add_theme_color_override("font_color", GOLD)
	v.add_child(pr)
	var b := Button.new()
	b.text = btn
	b.custom_minimum_size = Vector2(140, 44)
	b.disabled = soon
	if soon:
		b.text = "СКОРО"
	else:
		b.pressed.connect(func() -> void:
			AudioManager.play("click")
			Toast.show("Демо: " + title))
	h.add_child(b)
	_content.add_child(p)


func _build() -> void:
	_clear()
	if _tab == 0:
		_section("РЫНОК · БЕСПЛАТНО")
		_note("Игру можно пройти без покупок. Здесь только реальные товары: герои/скины, оружие/щиты, расходники, валюта, наборы. Стили не продаются.")
		_section("ГЕРОИ / СКИНЫ")
		_card("Инженер", "Скин героя-рабочего", "900 монет", "КУПИТЬ")
		_card("Рыцарь", "Классический скин", "900 монет", "КУПИТЬ")
		_card("Лучник", "Скин дальнего боя", "900 монет", "КУПИТЬ")
		_section("ОРУЖИЕ / ЩИТЫ")
		_card("Клинок", "Оружие ближнего боя", "600 монет", "КУПИТЬ")
		_card("Щит стража", "Щит с реальными статами", "800 монет", "КУПИТЬ")
		_card("Молот кузнеца", "Тяжёлое оружие", "1200 монет", "КУПИТЬ")
		_section("РАСХОДНИКИ")
		_card("Возрождение", "Один раз за забег", "50 кристаллов", "КУПИТЬ")
		_card("XP-бустер", "На 1 час", "100 монет", "КУПИТЬ")
		_section("ВАЛЮТА")
		_card("100 монет", "За просмотр рекламы", "бесплатно", "ПОЛУЧИТЬ")
		_card("10 кристаллов", "За просмотр рекламы", "бесплатно", "ПОЛУЧИТЬ")
		_section("НАБОРЫ")
		_card("Стартовый", "Скин + оружие + 300 монет", "300 кристаллов", "СКОРО", true)
		_card("Боевой", "Возрождение + XP-бустер", "150 кристаллов", "СКОРО", true)
	elif _tab == 1:
		_center_block("ЛАВКА", "ТЕХ РАБОТЫ", "Платные наборы, кристаллы и подписка появятся после запуска. Без pay-to-win: только косметика и удобство.")
	else:
		_center_block("КУЗНЯ", "ТЕХ РАБОТЫ", "Ковка оружия, апгрейд щитов и переплавка дублей — в разработке.")


func _center_block(title: String, big: String, note: String) -> void:
	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 28)
	t.add_theme_color_override("font_color", GOLD)
	_content.add_child(t)
	var b := Label.new()
	b.text = big
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size", 44)
	b.add_theme_color_override("font_color", TEAL)
	_content.add_child(b)
	var n := Label.new()
	n.text = note
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.add_theme_font_size_override("font_size", 15)
	n.add_theme_color_override("font_color", CREAM)
	_content.add_child(n)
